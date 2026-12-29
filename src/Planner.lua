-- No game APIs or mutations of the inventory snapshot. The same planner runs for
-- online characters, offline characters, and the disposable demo roster.
local _, A = ...

A.Slots = {1, 2, 3, 15, 5, 9, 10, 6, 7, 8, 11, 12, 13, 14, 16, 17}
A.SlotNames = {
    [1]="Head", [2]="Neck", [3]="Shoulders", [5]="Chest", [6]="Waist",
    [7]="Legs", [8]="Feet", [9]="Wrists", [10]="Hands", [11]="Ring 1",
    [12]="Ring 2", [13]="Trinket 1", [14]="Trinket 2", [15]="Back",
    [16]="Main hand", [17]="Off hand",
}

local armor = {
    INVTYPE_HEAD=1, INVTYPE_NECK=2, INVTYPE_SHOULDER=3, INVTYPE_CHEST=5, INVTYPE_ROBE=5,
    INVTYPE_WAIST=6, INVTYPE_LEGS=7, INVTYPE_FEET=8, INVTYPE_WRIST=9, INVTYPE_HAND=10,
    INVTYPE_FINGER=11, INVTYPE_TRINKET=13, INVTYPE_CLOAK=15,
}
local weapons = {
    INVTYPE_2HWEAPON="two", INVTYPE_RANGED="two", INVTYPE_RANGEDRIGHT="two",
    INVTYPE_WEAPON="one", INVTYPE_WEAPONMAINHAND="caster", INVTYPE_WEAPONOFFHAND="one",
    INVTYPE_HOLDABLE="off", INVTYPE_SHIELD="shield",
}
local priority = { equip=3, bag=2, bank=1 }
local qualified = { conquest=true, tier=true, craft=true }
-- Honor and Bloody Token pieces have the same current PvP scaling. Their
-- source stays distinct for display, prices and tie breaking.
local starter = { honor=true, bloody=true }
local rank = { conquest=7, tier=7, craft=7, bloody=6, honor=6, old=4, other=3, unknown=2 }

local function weapon(item)
    return item and (item.weapon or weapons[item.equipLoc])
end

local function inventory(c)
    local items, equipped, index = {}, {}, {}
    for _, item in ipairs(c.items or {}) do
        local key = item.uid or item
        local i = index[key] or (#items + 1)
        -- A cached bank snapshot may still contain a recently withdrawn item.
        if not items[i] or (priority[item.loc] or 0) > (priority[items[i].loc] or 0) then
            items[i], index[key] = item, i
        end
    end
    for _, item in ipairs(items) do
        if item.loc == "equip" and item.slot then equipped[item.slot] = item end
    end
    return items, equipped, index
end

local function layout(c, choices, items, equipped, index)
    local spec = choices.spec or c.spec
    local fury = c.class == "WARRIOR" and spec == 72
    local setup = choices.setup
    local mh, oh = choices[16] or {}, choices[17] or {}
    local main = items[index[mh.pin]] or equipped[16]
    local off = items[index[oh.pin]] or equipped[17]
    local m = mh.weapon == "dualTwo" and "two" or mh.weapon or weapon(main)
    local o = oh.weapon == "dualTwo" and "two" or oh.weapon or weapon(off)
    local unresolved = false
    if not setup or setup == "auto" then
        if not m and not o then
            local score = 0
            for _, item in ipairs(items) do
                local w = weapon(item)
                local value = (rank[item.kind] or 1) * 10 + (priority[item.loc] or 0)
                if w and w ~= "off" and w ~= "shield" and item.equipLoc ~= "INVTYPE_WEAPONOFFHAND"
                    and value > score then
                    score, m = value, w
                end
            end
        end
        unresolved = not m and not o
        if m == "two" then setup = fury and o == "two" and "titan" or "twohand"
        elseif o == "shield" then setup = "shield"
        elseif o == "off" or (not o and m == "caster") then setup = "offhand"
        else setup = "dual" end
    end
    if setup == "titan" and not fury then setup = "twohand" end
    if setup == "twohand" or setup == "titan" then
        return setup, "two", setup == "titan" and "two" or nil
    end
    local mainType = (m == "caster" or (not m and setup == "offhand")) and "caster" or "one"
    return setup, mainType, setup == "shield" and "shield" or setup == "offhand" and "off" or "one", unresolved
end

local function fits(row, item)
    local slot = row.slot
    if row.skipped then return false end
    if slot < 16 then
        local actual = armor[item.equipLoc] or item.slot
        if slot == 11 or slot == 12 then return actual == 11 or actual == 12 end
        if slot == 13 or slot == 14 then return actual == 13 or actual == 14 end
        return actual == slot
    end
    local w = weapon(item)
    if slot == 16 and item.equipLoc == "INVTYPE_WEAPONOFFHAND" then return false end
    if slot == 17 and (item.equipLoc == "INVTYPE_WEAPONMAINHAND" or w == "caster") then return false end
    if slot == 17 and row.weapon == "two" and item.equipLoc ~= "INVTYPE_2HWEAPON" then return false end
    if slot == 16 and row.weapon ~= "two" then return w == "one" or w == "caster" end
    return row.weapon == w
end

local function completes(row, item)
    if not item or row.mode == "ignore" then return false end
    local choice = row.choice
    if choice.replace and choice.replace[item.uid] then return false end
    if choice.pin then return item.uid == choice.pin end
    if row.mode == "keep" then return item == row.equipped end
    if row.targetID and item.id ~= row.targetID then return false end
    if choice.weapon == row.weapon and choice.weapon and choice.weapon ~= weapon(item) then return false end
    if row.mode == "auto" then return qualified[item.kind] == true end
    if starter[row.mode] then return starter[item.kind] == true end
    if row.mode == "conquest" and item.kind == "tier" then return true end
    return row.mode == item.kind
end

-- An explicit purchase requests a new copy. Exclude the matching instances
-- already owned, including spare rings and weapons, without hiding unrelated
-- items that could later gain PvP scaling. Automatic targets never snapshot.
function A.PurchaseChoice(row, mode)
    if mode=="keep" then return {mode="keep"} end
    local old=row.choice
    if row.mode==mode and not row.done then return old end
    local choice={mode=mode}
    if old.weapon~="dualTwo" or mode=="conquest" then choice.weapon=old.weapon end
    if mode==row.mode or (mode=="conquest" and row.mode=="auto") then choice.cost=old.cost end
    if mode=="honor" and row.mode=="auto" then choice.cost=old.honorCost end
    local request={mode=mode,choice=choice,weapon=row.weapon,
        targetID=mode=="conquest" and row.targetID or nil}
    local excluded
    for _,item in ipairs(row.candidates) do
        if item.uid and completes(request,item) then
            excluded=excluded or {}
            excluded[item.uid]=true
        end
    end
    choice.replace=excluded
    return choice
end

-- Maximum-weight matching from slots to instances, with one extra capacity
-- constraint per unique-equipped category. A reverse edge lets a later slot
-- reclaim a candidate from an earlier slot (e.g. one particular ring is pinned).
local function connect(a, b, capacity, score)
    local f = {from=a, to=b, cap=capacity, score=score}
    local r = {from=b, to=a, cap=0, score=-score}
    f.back, r.back = r, f
    a[#a+1], b[#b+1] = f, r
    return f
end

local function augment(source, sink)
    local queue, queued, dist, prev = {source}, {[source]=true}, {[source]=0}, {}
    local i = 1
    while i <= #queue do
        local node = queue[i]
        i, queued[node] = i + 1, nil
        for _, edge in ipairs(node) do
            local to, score = edge.to, dist[node] + edge.score
            if edge.cap > 0 and to ~= source and (not dist[to] or score > dist[to]) then
                dist[to], prev[to] = score, edge
                if not queued[to] and to ~= sink then
                    queue[#queue+1], queued[to] = to, true
                end
            end
        end
    end
    if not dist[sink] or dist[sink] <= 0 then return false end
    while sink ~= source do
        local edge = prev[sink]
        edge.cap, edge.back.cap = edge.cap - 1, edge.back.cap + 1
        sink = edge.from
    end
    return true
end

local function score(row, item, ownership)
    local location = item == row.equipped and 4 or (priority[item.loc] or 0)
    if ownership then return qualified[item.kind] and 1000 + location or nil end
    -- Keep an equivalent equipped piece ahead of a spare. At equal location,
    -- prefer the exact source requested by an explicit starter target.
    local value = (rank[item.kind] or 1) * 10 + location * 2
    if starter[row.mode] and row.mode == item.kind then value = value + 1 end
    -- Pins and completed targets take priority. Then allocate starter gear
    -- where it saves an Honor purchase, even across the two ring slots.
    -- Each weight dominates all lower tie breakers across 16 slots.
    if completes(row, item) then
        if row.choice.pin or row.mode == "keep" then return 100000000 + value end
        return 1000000 + (row.mode ~= "auto" and 40000 or 0) + value
    end
    if row.autoHonor and starter[item.kind] then return 2000 + value end
    return value
end

local function assign(rows, field)
    local source, sink, nodes, groups, edges = {}, {}, {}, {}, {}
    local ownership = field == "owned"
    for _, slot in ipairs(A.Slots) do
        local row = rows[slot]
        if #row.candidates > 0 and (ownership or row.mode ~= "ignore") and row.independent then
            -- Most armor has neither a competing slot nor a shared limit.
            -- Avoid building a flow graph for those slots on large rosters.
            local best = 0
            for _, item in ipairs(row.candidates) do
                local value = score(row, item, ownership)
                if value and value > best then row[field], best = item, value end
            end
        elseif #row.candidates > 0 and (ownership or row.mode ~= "ignore") then
            local start = {}
            connect(source, start, 1, 0)
            for _, item in ipairs(row.candidates) do
                local value = score(row, item, ownership)
                if value then
                    if not nodes[item] then
                        local group = item.unique
                        if group and not groups[group] then
                            groups[group] = {}
                            connect(groups[group], sink, item.uniqueLimit or 1, 0)
                        end
                        nodes[item] = {}
                        connect(nodes[item], groups[group] or sink, 1, 0)
                    end
                    local edge = connect(start, nodes[item], 1, value)
                    edge.row, edge.item = row, item
                    edges[#edges+1] = edge
                end
            end
        end
    end
    while augment(source, sink) do end
    for _, edge in ipairs(edges) do
        if edge.cap == 0 then edge.row[field] = edge.item end
    end
end

local function issue(p, message, currency)
    p.partial = true
    p.issues[#p.issues+1] = message
    if currency then currency.partial = true end
end

local function resource(amount)
    return {need=0, owned=amount or 0, used=0, buy=0}
end

local function useStock(r)
    r.used = math.min(r.need, r.owned)
    r.buy = r.need - r.used
end

local function wallet(c, key)
    local info = c.currency and c.currency[key]
    local amount = info and info.amount
    return {gross=0, credit=0, balance=amount or 0, unknown=amount == nil, partial=false}
end

local function settle(p, w, name)
    w.cost = math.max(0, w.gross - w.credit)
    w.net = math.max(0, w.cost - w.balance)
    if w.unknown and w.cost > 0 then issue(p, name.." balance unknown", w) end
end

local function purchase(p, row, season)
    local cost = row.mode == "auto" and "conquest" or row.mode
    if cost == "keep" then
        row.issue = row.choice.pin and "Pinned piece unavailable" or "Nothing equipped to keep"
        issue(p, A.SlotNames[row.slot].." - "..row.issue)
        return
    end
    local key = row.targetID and "dualTwo" or row.weapon or row.slot
    local price = row.choice.cost or (season[cost] and season[cost][key])
    row.cost, row.price = cost, price
    local w = cost == "craft" and p.conquest or p[cost]
    if row.unresolved and not row.choice.cost then
        row.price, row.issue = nil, "Choose a weapon setup"
        issue(p, A.SlotNames[row.slot].." - "..row.issue, w)
        return
    end
    for _, item in ipairs(row.candidates) do
        if (not item.kind or item.kind == "unknown")
            and not (row.choice.replace and row.choice.replace[item.uid]) then
            row.unverified = true
            row.issue = "Item type unverified. Estimate includes a possible replacement."
            issue(p, A.SlotNames[row.slot].." - "..row.issue, w)
            break
        end
    end
    if price == nil then
        row.issue = cost == "craft" and "Heraldry requirement unknown" or "Price unknown"
        issue(p, A.SlotNames[row.slot].." - "..row.issue, w)
    elseif cost == "craft" then
        p.heraldry.need = p.heraldry.need + price
    else
        w.gross = w.gross + price
        if cost == "conquest" and price > 0 and row.weapon and not row.unresolved and season.token then
            local tokens = season.token[key]
            if tokens and tokens > 0 then
                row.tokens = tokens
                p.tokens.need = p.tokens.need + tokens
            end
        end
    end
end

local function needsHonor(row)
    if not row.autoHonor or row.cost ~= "conquest" or row.unverified then return false end
    local item = row.best
    return not item or item.kind == "other" or item.kind == "old"
end

local function credits(p, stock, season)
    local h, t, w = p.heraldry, p.tokens, p.conquest
    useStock(h)
    if h.need > 0 then
        if not stock.heraldry then issue(p, "Heraldry stock unknown", w) end
        if not season.heraldry then issue(p, "Conquest per Heraldry unknown", w) end
        w.gross = w.gross + h.need * (season.heraldry or 0)
        w.credit = h.used * (season.heraldry or 0)
    end
    if t.need == 0 then return end
    if not stock.token then issue(p, "Weapon token stock unknown", w) end
    -- At most two purchases. Cover the most expensive affordable one first.
    local a, b = p.rows[16], p.rows[17]
    if (b.price or 0) > (a.price or 0)
        or (a.price == b.price and needsHonor(b) and not needsHonor(a)) then a, b = b, a end
    for _, row in ipairs({a, b}) do
        if row.tokens and row.tokens <= t.owned - t.used then
            t.used = t.used + row.tokens
            row.credit = row.price
            w.credit = w.credit + row.price
        end
    end
    -- A lone token cannot cover a two-token weapon, but it still reduces
    -- the number of additional tokens needed for that redemption.
    t.buy = math.max(0, t.need - t.owned)
end

-- Keep the final upgrade in the Conquest budget, including its token credit.
-- Only the next purchase is displayed in Gear. Never persist a temporary
-- target: the next inventory scan can advance this slot independently.
local function starterGear(p, season)
    for _, slot in ipairs(A.Slots) do
        local r = p.rows[slot]
        if r.autoHonor and r.unverified then p.honor.partial = true end
        if needsHonor(r) and not r.credit then
            r.upgrade = {cost=r.cost, price=r.price}
            r.target, r.cost = "honor", "honor"
            local key = r.weapon or slot
            r.price = r.choice.honorCost or (season.honor and season.honor[key])
            if r.unresolved then
                r.price, p.honor.partial = nil, true
            elseif not r.price then
                r.issue = "Honor price unknown"
                issue(p, A.SlotNames[slot].." - "..r.issue, p.honor)
            else
                p.honor.gross = p.honor.gross + r.price
            end
        end
    end
end

-- Both gear views use the same interpretation of stored item data.
-- Only the equipped copy contributes to gem and settings totals.
local function socketDetails(r, item, c, season, checkSockets)
    local slot = r.slot
    r.settingSlot = season.settingInventorySlots[slot]
    local jewelry = season.jewelrySlots[slot]
    -- Disabling socket purchases must not hide sockets that already exist,
    -- including legacy snapshots with a gem state but no socket count.
    if r.settingSlot and not checkSockets and (not item or
        (item.socket ~= "gem" and item.socket ~= "empty" and (item.socketCount or 0) == 0)) then
        return
    end
    if not item then
        if r.settingSlot or jewelry then r.socket = c.items and "absent" or "unknown" end
    else
        r.socket = item.socket
        if r.socket == "gem" or r.socket == "empty" then
            -- Older snapshots recorded only a single socket on setting gear.
            r.socketCount = item.socketCount or 1
            r.gemCount = item.gemCount or (r.socket == "gem" and r.socketCount or 0)
            r.empty = math.max(0, r.socketCount - r.gemCount)
        elseif not r.socket and jewelry then
            r.socket = item.socketCount == 0 and "noSocket" or "unknown"
        elseif not r.socket and r.settingSlot then
            r.socket = "unknown"
        end
    end
end

-- Saved links work for offline alts too. The second field is the permanent
-- enchant, independent of temporary weapon buffs and the following gem IDs.
local function enchantState(item)
    local id = item.enchantID -- Demo items have no real hyperlink.
    if item.link then
        local field = item.link:match("item:%d+:(%-?%d*):")
        id = field == "" and 0 or tonumber(field)
    end
    if not id then return "unknown" end
    return id == 0 and "missing" or "applied"
end

local function enhancements(r, item, c, season, checkSockets)
    socketDetails(r, item, c, season, checkSockets)
    if item and season.enchantSlots[r.slot] then
        local kind = weapon(item)
        if kind ~= "shield" and kind ~= "off" then r.enchant = enchantState(item) end
    end
end

-- A purchase can be covered by a piece in storage. Only the equipped
-- instance assigned to this slot can make the slot itself complete.
local function slotStatus(r, c)
    if r.skipped or r.mode == "ignore" then return "ignored" end
    if not c.items or c.stale then return "unknown" end
    local item = r.equipped
    if not item then return "wrong" end
    if not r.done or r.best ~= item then
        if item.kind == "unknown" and not r.choice.pin
            and not (r.choice.replace and r.choice.replace[item.uid]) then return "unknown" end
        return "wrong"
    end
    if r.enchant == "missing" or r.socket == "none" or r.socket == "pve" or (r.empty or 0) > 0 then
        return "unfinished"
    end
    if r.enchant == "unknown" or r.socket == "unknown" then return "unknown" end
    return "complete"
end

local function sockets(p, c, stock, season)
    local s = {socketed=0, missing=0, owned=stock.setting or 0, buy=0, empty=0,
        gems=0, gemUnknown=0, settingSlots=0, jewelbinders=0,
        deferred=0, unknown=0, ignored=0, absent=0, ineligible=0, partial=false, honor=0, optionalHonor=0}
    p.sockets = s
    for _, slot in ipairs(A.Slots) do
        local r = p.rows[slot]
        enhancements(r, r.equipped, c, season, p.checkSockets)
        if r.best ~= r.equipped then
            r.bestDetails = {slot=slot}
            enhancements(r.bestDetails, r.best, c, season, p.checkSockets)
        end
        s.gems = s.gems + (r.gemCount or 0)
        s.empty = s.empty + (r.empty or 0)
        if r.socket == "unknown" then s.gemUnknown = s.gemUnknown + 1 end
        r.slotStatus = slotStatus(r, c)
        if r.settingSlot then
            s.settingSlots = s.settingSlots + 1
            if r.socket == "empty" or r.socket == "gem" then
                s.socketed = s.socketed + 1
            end
        end
        if r.settingSlot and p.checkSockets then
            local state = r.socket
            if state == "unknown" or state == "absent" or state == "ineligible" then
                s[state] = s[state] + 1
            end
            if r.mode == "ignore" then s.ignored = s.ignored + 1
            elseif state == "unknown" then
                s.partial = true
                issue(p, A.SlotNames[slot].." - socket unknown", p.honor)
            elseif state ~= "absent" and (not r.done or r.best ~= r.equipped) then
                r.deferred = true
                s.deferred = s.deferred + 1
            elseif state == "pve" then
                -- Miasmic Jewelbinders do not use PvP stock, Honor or reagents.
                s.jewelbinders = s.jewelbinders + 1
            elseif state == "none" then s.missing = s.missing + 1 end
        end
    end
    if not p.checkSockets then return end
    if c.scanPending or not c.items then
        s.partial, p.honor.partial = true, true
    elseif s.missing > 0 and not stock.setting then
        s.partial = true
        issue(p, "Setting stock unknown", p.honor)
    else
        s.buy = math.max(0, s.missing - s.owned)
    end
    if s.buy > 0 then
        if not season.setting then issue(p, "Honor per setting unknown", p.honor) end
        if not season.perSetting then issue(p, "Reagents per setting unknown", p.honor) end
        s.honor = s.buy * (season.setting or 0)
        p.honor.gross = p.honor.gross + s.honor
        p.reagent.need = s.buy * (season.perSetting or 0)
        useStock(p.reagent)
        if p.reagent.need > 0 and not stock.reagent then issue(p, "Reagent stock unknown", p.honor) end
        if p.reagent.buy > 0 and not season.reagent then issue(p, "Optional reagent price unknown", p.honor) end
        s.optionalHonor = p.reagent.buy * (season.reagent or 0)
    end
end

function A.Plan(c, choices, season, honorFirst, checkSockets)
    choices, season = choices or c.choices or {}, season or A.Season
    local stock = c.stock or {}
    local items, equipped, index = inventory(c)
    local setup, main, off, unresolved = layout(c, choices, items, equipped, index)
    local p = {
        rows={}, slots=0, owned=0, equipped=0, bags=0, bank=0, finished=0, targets=0,
        setup=setup, issues={}, partial=false, honorFirst=honorFirst ~= false, checkSockets=checkSockets ~= false,
        conquest=wallet(c,"cq"), bloody=wallet(c,"bt"), honor=wallet(c,"honor"),
        heraldry=resource(stock.heraldry), tokens=resource(stock.token), reagent=resource(stock.reagent),
    }
    if c.scanPending or not c.items then
        issue(p, "Inventory scan pending")
        p.conquest.partial, p.bloody.partial = true, true
    end
    if choices.setup == "titan" and setup ~= "titan" then
        issue(p, "Two two-handers require Fury Warrior")
    end
    for _, slot in ipairs(A.Slots) do
        local choice = choices[slot] or {}
        local row = {
            slot=slot, choice=choice, mode=choice.pin and "keep" or choice.mode or "auto",
            equipped=equipped[slot], candidates={}, skipped=slot == 17 and not off, done=false,
            independent=slot < 11 or slot == 15, unresolved=slot >= 16 and unresolved,
        }
        if slot == 16 then row.weapon = main elseif slot == 17 then row.weapon = off end
        if row.weapon and setup == "titan" and choice.weapon == "dualTwo"
            and (row.mode == "auto" or row.mode == "conquest") then
            row.targetID = season.dualTwoID
        end
        if row.mode == "auto" and choice.replace then row.mode = "conquest" end
        -- Legacy automatic price overrides are in Conquest. A specific Fury
        -- weapon is also an explicit request for a Conquest purchase.
        row.autoHonor = p.honorFirst and row.mode == "auto" and not choice.cost
            and not row.targetID and not c.scanPending and not c.stale
        p.rows[slot] = row
        for _, item in ipairs(items) do
            if fits(row, item) then
                row.candidates[#row.candidates+1] = item
                if item.unique then row.independent = false end
            end
        end
    end
    -- Ownership ignores the shopping goals. A crafted replacement target must
    -- never remove the currently equipped Conquest piece from the owned count.
    assign(p.rows, "owned")
    assign(p.rows, "best")
    for _, slot in ipairs(A.Slots) do
        local r = p.rows[slot]
        -- The implicit plan accepts equivalent PvP crafts and tier. Its label
        -- follows the assigned piece, independently of the current gear view.
        r.done = completes(r, r.best)
        r.target = r.mode
        if r.mode == "auto" then
            r.target = r.done and r.best.kind == "craft" and "craft" or "conquest"
        end
        if not r.skipped then
            p.slots = p.slots + 1
            if r.owned then
                p.owned = p.owned + 1
                local where = r.owned.loc == "equip" and "equipped" or r.owned.loc == "bank" and "bank" or "bags"
                p[where] = p[where] + 1
            end
            if r.mode ~= "ignore" then
                p.targets = p.targets + 1
                if not c.items then r.issue = "Awaiting first inventory scan"
                elseif r.done then p.finished = p.finished + 1
                else purchase(p, r, season) end
            end
        end
    end
    credits(p, stock, season)
    if p.honorFirst then starterGear(p, season) end
    sockets(p, c, stock, season)
    settle(p, p.conquest, "Conquest")
    settle(p, p.bloody, "Bloody Token")
    settle(p, p.honor, "Honor")
    return p
end
