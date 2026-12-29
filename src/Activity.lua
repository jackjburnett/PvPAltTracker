local _, A = ...
local P, Q, D = C_PvP or {}, C_QuestLog or {}, C_DateAndTime or {}

-- CONQUEST_BRACKET_INDEXES in Blizzard_FrameXMLBase/Constants.lua, ordered here for the roster.
A.Queues = {
    {key="bg",    name="Random Battleground",      short="BG",    icon=236396},
    {key="epic",  name="Random Epic Battleground", short="Epic",  icon=236389},
    {key="skirm", name="Arena Skirmish",           short="Skirm", icon=132147},
    {key="brawl", name="PvP Brawl",                short="Brawl", icon=132337},
    {key="solo",  name="Solo Shuffle",             short="Solo",  icon=236320, bracket=7, perSpec=true},
    {key="two",   name="2v2 Arena",                short="2v2",   icon=236319, bracket=1},
    {key="three", name="3v3 Arena",                short="3v3",   icon=236321, bracket=2},
    {key="rbg",   name="Rated Battlegrounds 10v10", short="RBG", icon=236373, bracket=4},
    {key="blitz", name="Battleground Blitz",       short="Blitz", icon=236393, bracket=9, perSpec=true},
}
A.ActivityEvents = {
    "PVP_BRAWL_INFO_UPDATED", "PVP_REWARDS_UPDATE", "PVP_TYPES_ENABLED",
    "PVP_RATED_STATS_UPDATE", "PVP_MATCH_COMPLETE", "CURRENCY_DISPLAY_UPDATE",
    "QUEST_LOG_UPDATE", "QUEST_ACCEPTED", "QUEST_TURNED_IN", "QUEST_REMOVED",
    "GOSSIP_SHOW", "QUEST_GREETING", "QUEST_DETAIL", "PLAYER_LEVEL_UP",
}
local currencies = {cq=1602, honor=1792, bt=2123}
local byID, queueByKey = {}, {}
for _, def in ipairs(A.Weeklies) do
    for i, id in ipairs(def.ids) do
        byID[id] = {group=def, name=def.variants and def.variants[i] or def.name}
    end
end
for _, def in ipairs(A.Queues) do queueByKey[def.key] = def end

-- Never compare, stringify, or persist a restricted value.
local function safe(value)
    if issecretvalue and issecretvalue(value) then return nil end
    return value
end

local function read(fn, ...)
    if not fn then return nil end
    local ok, value = pcall(fn, ...)
    if ok then return safe(value) end
    return nil
end

local function cell(status, source, detail, now)
    return {status=status, source=source, detail=detail, at=now}
end

local function inLog(entry)
    return entry and entry.id and (entry.status == "ready" or entry.status == "progress")
end

-- Keep exact IDs for reconciliation, even if two prior rotations from one
-- group coexist. The roster needs just one previous column per group.
local function previousCells(c)
    local previous = {}
    for _, def in ipairs(A.Weeklies) do
        local details, latest = {}, nil
        for _, id in ipairs(def.ids) do
            local q = c.carryovers[id]
            if q and not q.missing then
                if not latest or q.since > latest.since then latest = q end
                local reason = q.inferred and "Previous inferred from a different current variant."
                    or "Recorded before the weekly reset."
                if q.pending then reason = reason .. " Last known, awaiting a fresh log." end
                details[#details+1] = (q.detail or byID[id].name) .. "\n" .. reason
            end
        end
        if latest then
            local entry = cell(latest.status, latest.source, table.concat(details, "\n"), latest.at)
            entry.id, entry.progress = latest.id, latest.progress
            entry.pending, entry.inferred = latest.pending, latest.inferred
            previous[def.key] = entry
        end
    end
    c.previousWeekly = previous
end

local function carry(c, entry, since, inferred)
    c.carryovers = c.carryovers or {}
    entry.since, entry.inferred, entry.pending = since, inferred, not inferred
    c.carryovers[entry.id] = entry
end

-- This function also runs on offline records. Never fill an offline cell from the active player.
function A.Expire(c, now)
    if c.dailyReset and now >= c.dailyReset then
        c.daily, c.dailyReset = {}, nil
    end
    if c.weeklyReset and now >= c.weeklyReset then
        for id, q in pairs(c.carryovers or {}) do
            if q and not q.missing then q.pending = true else c.carryovers[id] = nil end
        end
        for _, entry in pairs(c.weekly or {}) do
            if inLog(entry) and byID[entry.id] then carry(c, entry, c.weeklyReset, false) end
            for _, q in ipairs(entry.undated or {}) do carry(c, q, c.weeklyReset, false) end
        end
        if c.carryovers then previousCells(c) end
        c.weekly, c.weeklyReset = {}, nil
        for _, info in pairs(c.currency or {}) do info.weeklyEarned = nil end
    end
end

local function prepare(c, now)
    A.Expire(c, now)
    c.daily, c.weekly = c.daily or {}, c.weekly or {}
    if not c.dailyReset then
        local seconds = read(D.GetSecondsUntilDailyReset)
        if seconds and seconds > 0 then c.dailyReset = now + seconds end
    end
    if not c.weeklyReset then
        local seconds = read(D.GetSecondsUntilWeeklyReset)
        if seconds and seconds > 0 then c.weeklyReset = now + seconds end
    end
end

-- Keep collecting automatic evidence underneath a manual correction, even when reloading.
local function automatic(c, key)
    local entry = c.daily[key]
    if entry and entry.manual then return entry.auto end
    return entry
end

local function put(c, key, entry)
    local current = c.daily[key]
    if current and current.manual then current.auto = entry else c.daily[key] = entry end
end

function A.Manual(c, key, status)
    if not queueByKey[key] then return end
    local now = GetServerTime()
    prepare(c, now)
    local auto = automatic(c, key)
    if status == nil then
        c.daily[key] = auto
    elseif c.dailyReset and (status == "available" or status == "done") then
        local entry = cell(status, "Manual", "Correction until the next daily reset.", now)
        entry.manual, entry.auto = true, auto
        c.daily[key] = entry
    end
end

local function flag(c, key, won, source, detail, now, closed)
    local prev = automatic(c, key)
    if not c.dailyReset then return end
    if prev and prev.status == "done" and not prev.preview then
        -- A reward preview is provisional. Confirmed wins survive late updates.
        if not (won and source == "C_PvP.GetPVPActiveMatchPersonalRatedInfo" and prev.source ~= source) then return end
    end
    if not closed and type(won) ~= "boolean" then return end
    -- A result can precede the server's daily flag update. Don't silently revert to Available.
    if prev and prev.observed and not won then return end
    local entry = cell(closed and "unavailable" or won and "done" or "available", source, detail, now)
    if prev then entry.observed, entry.matchID = prev.observed, prev.matchID end
    put(c, key, entry)
end

-- One win is enough for the daily Blitz objective. It does not prove a
-- specific payout. Other queues still need their own daily confirmation.
function A.Observe(c, key, matchID)
    if not queueByKey[key] or key == "solo" or not safe(matchID) then return false end
    local now = GetServerTime()
    prepare(c, now)
    local prev = automatic(c, key)
    if not c.dailyReset or (prev and prev.status == "done" and not prev.preview) then return false end
    if key ~= "blitz" and prev and prev.matchID then return false end
    local entry
    if key == "blitz" then
        entry = cell("done", "PVP_MATCH_COMPLETE", "Your team won a rated Battleground Blitz today.", now)
    else
        entry = cell("unknown", "PVP_MATCH_COMPLETE", "Win observed today. Daily credit awaits confirmation.", now)
    end
    entry.observed, entry.matchID = true, matchID
    put(c, key, entry)
    return true
end

local function matchKey()
    if read(P.IsRatedSoloShuffle) then return "solo" end
    local blitz = read(P.IsRatedSoloRBG)
    if blitz then return "blitz" end
    if read(P.IsRatedBattleground) and blitz == false then return "rbg" end
    if read(P.IsRatedArena) and read(P.IsRatedSoloShuffle) == false and GetBattlefieldStatus then
        for i=1, read(GetMaxBattlefieldID) or 0 do
            local ok, status, _, size, rated = pcall(GetBattlefieldStatus, i)
            if ok and safe(status) == "active" and safe(rated) then
                if safe(size) == 2 then return "two" end
                if safe(size) == 3 then return "three" end
            end
        end
    end
    return nil, blitz == nil
end

-- Only retry a result for a completion event we actually received today.
-- An old scoreboard can remain open across the daily reset.
local pendingBlitz
local function matchResult(c, winner, duration, now, completed)
    if completed then pendingBlitz = nil end
    if read(C_Commentator and C_Commentator.IsSpectating) then return end
    local key, blitzUnknown = matchKey()
    if completed and c.dailyReset and (key == "blitz" or blitzUnknown) then
        pendingBlitz = {player=c, reset=c.dailyReset, at=now, winner=winner}
    end
    if not key then return end
    if key ~= "blitz" then pendingBlitz = nil end
    local info = read(P.GetPVPActiveMatchPersonalRatedInfo)
    if info and safe(info.hasWonBracketToday) == true then
        pendingBlitz = nil
        flag(c, key, true, "C_PvP.GetPVPActiveMatchPersonalRatedInfo",
            "Server reports a bracket win today. Payout is separate.", now)
    elseif key == "blitz" then
        local result = pendingBlitz
        if not result or result.player ~= c or result.reset ~= c.dailyReset or now-result.at > 60 then
            pendingBlitz = nil
            return
        end
        -- Mirror Blizzard's scoreboard. Blitz teams can differ from the
        -- player's racial faction. A draw or an unreadable team is not a win.
        if result.winner == nil then result.winner = read(P.GetActiveMatchWinner) end
        local team = read(GetBattlefieldArenaFaction)
        if result.winner == nil or team == nil then return end
        if (team == 0 or team == 1) and team == result.winner then
            A.Observe(c, key, "blitz/"..result.at)
        end
        pendingBlitz = nil
    elseif key ~= "solo" and (winner == 0 or winner == 1) and winner == read(GetBattlefieldArenaFaction) then
        A.Observe(c, key, key .. "/" .. (now - (duration or 0)))
    end
end

local enabled, statsReady, statsSpec, refreshAfterMatch = {}, false, nil, false

-- Blizzard's fourth return is the base currency list. The fifth return
-- describes role incentives, which must never be added to the win preview.
-- Call via read() so a restricted or unavailable preview can't abort a scan.
local function conquestQuantity(getRewards)
    if not getRewards then return end
    local _, _, _, rewards = getRewards()
    if type(safe(rewards)) ~= "table" then return end
    local amount
    for _, reward in ipairs(rewards) do
        if type(safe(reward)) ~= "table" then return end
        local id = safe(reward.id)
        if not id then return end
        if id == currencies.cq then
            local quantity = safe(reward.quantity)
            if type(quantity) ~= "number" or amount then return end
            amount = quantity
        end
    end
    return amount
end

-- Match Blizzard's PvP tooltip. GetRatedSoloRBGRewards can return 15000
-- for 150 Conquest. Wallet balances are already in display units.
local function conquestPreview(getRewards, prices)
    local raw = read(conquestQuantity, getRewards)
    if not raw then return end
    local info = read(C_CurrencyInfo and C_CurrencyInfo.GetBasicCurrencyInfo, currencies.cq, raw)
    local shown = info and safe(info.displayAmount)
    if type(shown) == "number" and shown ~= raw then return shown, raw end
    -- The currency helper may be unavailable at login. Only convert exact
    -- known Blitz previews in hundredths, never arbitrary currency values.
    if prices and (raw == prices.first * 100 or raw == prices.subsequent * 100) then
        return raw / 100, raw
    end
    return raw, raw
end

local function blitzFallback(c, now)
    if not c.dailyReset or enabled.blitz == false then return end
    local prev = automatic(c, "blitz")
    if prev and not prev.preview and (prev.status == "done" or prev.status == "available") then return end
    local prices = A.Season.blitzConquest
    local amount = conquestPreview(P.GetRatedSoloRBGRewards, prices)
    if not amount or not prices or (amount ~= prices.first and amount ~= prices.subsequent) then return end
    local done = amount == prices.subsequent
    local entry = cell(done and "done" or "available", "C_PvP.GetRatedSoloRBGRewards",
        "Inferred from the "..amount.." Conquest preview for "..(done and "a repeat win." or "the first win."), now)
    entry.preview = amount
    put(c, "blitz", entry)
end

-- A diagnostic read must not advance any daily or rating snapshots.
function A.RatedDebug()
    if InCombatLockdown and InCombatLockdown() then return "Live flags deferred in combat." end
    local info = read(P.GetPVPActiveMatchPersonalRatedInfo)
    local flags = {"Active bracket today = "..tostring(info and safe(info.hasWonBracketToday)), "Rated #9"}
    if GetPersonalRatedInfo then
        for _, q in ipairs(A.Queues) do
            if q.bracket then
                local ok, _, _, _, _, _, _, _, _, won = pcall(GetPersonalRatedInfo, q.bracket)
                flags[#flags+1] = q.short.."="..(ok and tostring(safe(won)) or "?")
            end
        end
    end
    local function preview(name, getRewards, prices)
        local amount, raw = conquestPreview(getRewards, prices)
        flags[#flags+1] = name.." CQ preview="..tostring(amount or "?")..
            (raw and (" (raw "..raw..")") or "")
    end
    preview("Blitz", P.GetRatedSoloRBGRewards, A.Season.blitzConquest)
    preview("RBG", P.GetRatedBGRewards)
    return table.concat(flags,"  ")
end
function A.RequestActivity()
    if InCombatLockdown and InCombatLockdown() then return end
    refreshAfterMatch = false
    read(RequestRatedInfo)
    read(RequestPVPOptionsEnabled)
    read(RequestPVPRewards)
    read(RequestRandomBattlegroundInstanceInfo)
end

local function rated(c, def, now)
    local key, index = def.key, def.bracket
    local closed = enabled[key] == false
    if closed then
        flag(c, key, nil, "PVP_TYPES_ENABLED", "Rated queue disabled.", now, true)
    end
    if not statsReady or not GetPersonalRatedInfo then return end
    local ok, rating, _, _, played, _, _, _, _, won, _, _, rounds = pcall(GetPersonalRatedInfo, index)
    if not ok then return end
    if not closed then
        local detail = "Bracket win flag. Daily meaning inferred from the rated info structure. Payout not verified."
        if key == "solo" then detail = detail.." Individual rounds do not establish credit." end
        flag(c, key, safe(won), "GetPersonalRatedInfo(" .. index .. ") #9", detail, now)
    end
    rating, played, rounds = safe(rating), safe(played), safe(rounds)
    if type(rating) ~= "number" or rating < 0 or type(played) ~= "number" then return end
    local r = c.ratings[key] or {}
    local unrated = rating == 0 and played == 0 and (key ~= "solo" or (rounds or 0) == 0)
    if def.perSpec then
        local id = c.spec
        if not id or id == 0 or (statsSpec and id ~= statsSpec) then return end
        r.specs, r.specNames = r.specs or {}, r.specNames or {}
        r.specUnrated, r.specAt = r.specUnrated or {}, r.specAt or {}
        r.spec, r.specs[id], r.specUnrated[id], r.specAt[id] = id, rating, unrated, now
        if c.specName then r.specNames[id] = c.specName end
        if GetSpecializationInfoByID then
            local success, _, name = pcall(GetSpecializationInfoByID, id)
            if success and safe(name) then r.specNames[id] = name end
        end
    end
    r.value, r.unrated, r.at = rating, unrated, now
    c.ratings[key] = r
end

local function random(c, key, method, now)
    local info = read(P[method])
    if not info then return end
    local win = safe(info.hasRandomWinToday)
    local closed = safe(info.canQueue) == false and win ~= true
    flag(c, key, win, "C_PvP." .. method, closed and "Queue unavailable." or "Daily random win flag.", now, closed)
end

local function brawl(c, now)
    local info = read(P.GetAvailableBrawlInfo)
    if not info or safe(info.canQueue) ~= true then
        local special = read(P.GetSpecialEventBrawlInfo)
        if special and safe(special.canQueue) then info = special end
    end
    if not info then return nil end -- PVP_BRAWL_INFO_UPDATED will follow.
    if safe(info.canQueue) == false then
        flag(c, "brawl", nil, "C_PvP.GetAvailableBrawlInfo", "Brawl closed.", now, true)
        return false
    end
    if safe(info.shouldHideRewardIcon) then
        local prev = automatic(c, "brawl")
        if c.dailyReset and (not prev or prev.status ~= "done") then
            put(c, "brawl", cell("unknown", "C_PvP.GetAvailableBrawlInfo",
                "Blizzard hides this Brawl's reward preview.", now))
        end
    elseif safe(info.brawlType) and P.GetBrawlRewards then
        local ok, _, _, _, _, _, won = pcall(P.GetBrawlRewards, info.brawlType)
        if ok then
            flag(c, "brawl", safe(won), "C_PvP.GetBrawlRewards #6",
                (safe(info.name) or "Brawl") .. " · Server win flag", now)
        end
    end
    return safe(info.canQueue)
end

local function updateCurrencies(c, now)
    c.currency = c.currency or {}
    for key, id in pairs(currencies) do
        local info = read(C_CurrencyInfo and C_CurrencyInfo.GetCurrencyInfo, id)
        if info and type(safe(info.quantity)) == "number" then
            c.currency[key] = {
                amount=info.quantity, earned=safe(info.totalEarned), cap=safe(info.maxQuantity),
                weeklyCap=safe(info.maxWeeklyQuantity), weeklyEarned=safe(info.quantityEarnedThisWeek),
                totalEarned=safe(info.useTotalEarnedForMaxQty), at=now, icon=safe(info.iconFileID),
            }
        end
    end
end

local function questEntry(id, status, source, now, detail, progress)
    local title = byID[id].name .. " (#" .. id .. ")"
    local entry = cell(status, source, detail and title .. "\n" .. detail or title, now)
    entry.id, entry.progress = id, progress
    return entry
end

local function weekly(c, id, status, source, now, detail, progress)
    local desc = byID[id]
    if not desc then return end
    local group = desc.group
    local previous = c.weekly[group.key]
    if previous and previous.status == "done" then return end
    local entry = questEntry(id, status, source, now, detail, progress)
    entry.current = status == "offered" or status == "done" or source == "QUEST_ACCEPTED"
        or (previous and previous.id == id and previous.current)
    if entry.current and inLog(previous) and previous.id ~= id and not previous.current then
        -- A newly installed tracker may first see the old variant in the log
        -- and learn the current one from an offer or acceptance afterwards.
        carry(c, previous, now, true)
        previousCells(c)
    end
    c.weekly[group.key] = entry
end

local function offer(c, id, source, now)
    if not byID[id] then return end
    local group = byID[id].group
    local prev = c.weekly[group.key]
    if not prev or prev.status == "unavailable" or prev.status == "unknown" or prev.status == "offered"
        or (inLog(prev) and not prev.current and prev.id ~= id) then
        weekly(c, id, "offered", source, now)
    end
end

-- Capture the actual list while the interaction is open. QUEST_LOG_UPDATE may arrive after it closes.
local function board(c, event, now)
    local ids, recognized = {}, false
    if event == "GOSSIP_SHOW" then
        local available = read(C_GossipInfo and C_GossipInfo.GetAvailableQuests)
        if not available then return end
        for _, quest in ipairs(available) do
            local id = safe(quest) and safe(quest.questID)
            if not id then return end
            ids[id] = true
        end
    else
        local count = read(GetNumAvailableQuests)
        if not count or not GetAvailableQuestInfo then return end
        for i=1,count do
            local ok, _, _, _, _, id = pcall(GetAvailableQuestInfo, i)
            if not ok or not safe(id) then return end
            ids[id] = true
        end
    end
    for id in pairs(ids) do
        if byID[id] and byID[id].group.board then recognized = true end
        offer(c, id, event, now)
    end
    -- Only interpret absence on the actual quest giver's list. A shared quest isn't a rotation.
    local guid = read(UnitGUID, "npc")
    local npc = guid and guid:match("^Creature%-%d+%-%d+%-%d+%-%d+%-(%d+)%-")
    if not recognized and tonumber(npc) ~= A.QuestGiver then return end
    for _, def in ipairs(A.Weeklies) do
        local prev = c.weekly[def.key]
        if def.board and (not prev or prev.status == "unknown" or prev.status == "unavailable") then
            c.weekly[def.key] = cell("unavailable", event, "Absent from the last PvP quest list for this character.", now)
        end
    end
end

local function objectives(id)
    local detail, progress = {}, nil
    for _, obj in ipairs(read(Q.GetQuestObjectives, id) or {}) do
        if safe(obj) then
            local text, kind = safe(obj.text), safe(obj.type)
            local count, total = safe(obj.numFulfilled), safe(obj.numRequired)
            local value
            if kind == "progressbar" then
                local percent = read(GetQuestProgressBarPercent, id)
                if percent then value = math.floor(percent) .. "%" end
            end
            if not value and count and total and total > 0 then value = count .. "/" .. total end
            if value and not progress then
                -- Preserve exact counts on hover even for long Honor objectives.
                progress = value
                if #value > 6 and count and total and total > 0 then
                    progress = math.floor(count * 100 / total) .. "%"
                end
            end
            if text and text ~= "" then
                if value and not text:find(value, 1, true) then text = text .. " (" .. value .. ")" end
                detail[#detail+1] = text
            elseif value then
                detail[#detail+1] = value
            end
        end
    end
    return #detail > 0 and table.concat(detail, "\n") or nil, progress
end

-- A bonus sign proves the rotation is active, not that this character
-- qualifies for the associated quest. Preserve stronger direct evidence.
local function checkBonus(c,def,now)
    for i,spell in ipairs(def.signs) do
        if read(C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID,spell) then
            local entry=cell("unknown","Bonus event aura "..spell,
                def.variants[i].." is active. Check the Adventure Guide for eligibility.",now)
            entry.active,entry.id=true,def.ids[i]
            c.weekly[def.key]=entry
            return
        end
    end
    local prior=c.weekly[def.key]
    if not (prior and prior.active) then
        c.weekly[def.key]=cell("unknown","No bonus event confirmed",
            "Excluded until a PvP bonus sign, offer, log entry or hand-in is observed.",now)
    end
end

local function readLogged(id, old, now)
    local ready = read(Q.IsComplete, id)
    local detail, progress = objectives(id)
    if inLog(old) and old.id == id and (ready == nil or (not detail and not ready and old.progress)) then
        return old
    end
    local q = questEntry(id, ready and "ready" or "progress", "Quest log", now, detail, progress)
    if old and old.id == id then q.current = old.current end
    return q
end

local function scanWeekly(c, def, activeBrawl, level, now)
    local old, active, completed = c.weekly[def.key], {}, nil
    for _, id in ipairs(def.ids) do
        local previous = c.carryovers and c.carryovers[id]
        if previous then
            -- A temporary miss at login should not make an old ID current
            -- when it reappears. Only QUEST_ACCEPTED proves a fresh copy.
            local logged = read(Q.IsOnQuest, id)
            if logged then
                local q = readLogged(id, previous, now)
                q.since, q.inferred = previous.since, previous.inferred
                q.pending, q.missing = nil, nil
                c.carryovers[id] = q
            elseif logged == false then
                previous.missing = true
            end
        elseif previous == nil and not (old and old.status == "done" and old.id == id) then
            if read(Q.IsOnQuest, id) then
                local q = readLogged(id, old, now)
                if old and (old.current or old.status == "done") and old.id ~= id then
                    carry(c, q, now, true)
                else
                    active[#active+1] = q
                end
            elseif (not old or not old.current or old.id == id) and read(Q.IsQuestFlaggedCompleted, id) then
                completed = id
            end
        end
    end
    if old and old.status == "done" then return end
    if completed then
        -- A different completed variant can identify the rotation on first
        -- install. Never let it replace a witnessed current acceptance.
        for _, q in ipairs(active) do carry(c, q, now, true) end
        weekly(c, completed, "done", "C_QuestLog.IsQuestFlaggedCompleted", now, "Turned in this week.")
        return
    elseif #active == 1 then
        c.weekly[def.key] = active[1]
        return
    elseif #active > 1 then
        -- QuestInfo has no acceptance date. Never infer week from table order.
        local details = {"Several variants in the log. Check current offers to identify the rotation."}
        for _, q in ipairs(active) do details[#details+1] = q.detail end
        local entry = cell("unknown", "Quest log", table.concat(details, "\n"), now)
        entry.undated = active
        c.weekly[def.key] = entry
        return
    end
    -- Don't erase a known acceptance on a transient log miss. QUEST_REMOVED invalidates it.
    if old and (old.status == "ready" or old.status == "progress" or old.status == "offered") then return end
    if level and level > 0 and level < A.WeeklyLevel then
        c.weekly[def.key] = cell("unavailable", "UnitLevel", "Requires level " .. A.WeeklyLevel .. ".", now)
    elseif def.signs then
        checkBonus(c,def,now)
    elseif def.key == "brawlQuest" and activeBrawl == false then
        c.weekly[def.key] = cell("unavailable", "C_PvP.GetAvailableBrawlInfo", "Brawl closed.", now)
    elseif not old or old.source == "UnitLevel" or (def.key == "brawlQuest" and activeBrawl and old.status == "unavailable") then
        local detail = def.board and "Check the quest list at Zerella in Silvermoon." or "No current offer recorded."
        c.weekly[def.key] = cell("unknown", "No offer seen", detail, now)
    end
end

function A.ActivityEvent(c, event, ...)
    if event == "PVP_RATED_STATS_UPDATE" then
        statsReady = true
        statsSpec = read(PlayerUtil and PlayerUtil.GetCurrentSpecID)
    elseif event == "PVP_TYPES_ENABLED" then
        local _, rbg, arena, solo, blitz = ...
        enabled = {two=safe(arena), three=safe(arena), rbg=safe(rbg), solo=safe(solo), blitz=safe(blitz)}
    elseif event == "PVP_MATCH_COMPLETE" then
        local winner, duration = ...
        local now = GetServerTime()
        prepare(c, now)
        matchResult(c, safe(winner), safe(duration), now, true)
        refreshAfterMatch = true
    elseif event == "GOSSIP_SHOW" or event == "QUEST_GREETING" or event == "QUEST_DETAIL"
        or event == "QUEST_TURNED_IN" or event == "QUEST_ACCEPTED" or event == "QUEST_REMOVED" then
        local now = GetServerTime()
        prepare(c, now)
        if not c.weeklyReset then return end
        local id = safe(...)
        if c.carryovers and c.carryovers[id] ~= nil then
            if event == "QUEST_ACCEPTED" then
                c.carryovers[id] = nil
                previousCells(c)
            elseif event == "QUEST_TURNED_IN" or event == "QUEST_REMOVED" then
                -- Either event can arrive first. Suppress subsequent events
                -- and the old completion flag until reset or a fresh accept.
                c.carryovers[id] = false
                previousCells(c)
                return
            end
        end
        if event == "GOSSIP_SHOW" or event == "QUEST_GREETING" then
            board(c, event, now)
        elseif event == "QUEST_DETAIL" then
            offer(c, read(GetQuestID), event, now)
        elseif event == "QUEST_TURNED_IN" then
            weekly(c, id, "done", event, now, "Turned in this week.")
        elseif event == "QUEST_ACCEPTED" then
            weekly(c, id, "progress", event, now)
        elseif byID[id] then
            local key = byID[id].group.key
            local prev = c.weekly[key]
            if prev and prev.id == id and prev.status ~= "done" then
                c.weekly[key] = cell("unknown", event, "Removed from quest log. Check the offer again.", now)
            end
        end
    end
end

function A.ScanActivity(c)
    if InCombatLockdown and InCombatLockdown() then return end
    local now = GetServerTime()
    prepare(c, now)
    if refreshAfterMatch then A.RequestActivity() end
    updateCurrencies(c, now)
    c.ratings = c.ratings or {}
    if Enum and Enum.PvPMatchState and read(P.GetActiveMatchState) == Enum.PvPMatchState.Complete then
        -- Recheck the explicit server field after a reload or a restricted result event.
        -- Never backdate an observation from a scoreboard with an unknown completion time.
        matchResult(c, nil, nil, now)
    end
    random(c, "bg", "GetRandomBGInfo", now)
    random(c, "epic", "GetRandomEpicBGInfo", now)
    flag(c, "skirm", read(P.HasArenaSkirmishWinToday), "C_PvP.HasArenaSkirmishWinToday", "Daily skirmish flag.", now)
    local activeBrawl = brawl(c, now)
    for _, def in ipairs(A.Queues) do
        if def.bracket then rated(c, def, now) end
        if def.key == "blitz" then blitzFallback(c, now) end
        if c.dailyReset and not automatic(c, def.key) then
            local reason = def.bracket and "No daily flag received for this bracket." or "Waiting for PvP reward data."
            if def.key == "blitz" then
                reason = "No Blitz win flag or recognised Conquest preview. Use /pvat refresh to check again."
            end
            put(c, def.key, cell("unknown", "No flag", reason, now))
        end
    end
    statsReady = false
    if c.weeklyReset then
        local level = read(UnitLevel, "player")
        for _, def in ipairs(A.Weeklies) do scanWeekly(c, def, activeBrawl, level, now) end
        if c.carryovers then previousCells(c) end
    end
end
