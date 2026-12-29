local name,A=...
local events=CreateFrame("Frame")
local live,player,bankOpen
local dirtyItems,request,queued,waiting=false,false,false,false
local retries,resetAt,resetToken=0,nil,0
local supported=A.SeasonKey(A.Season.expansion,A.Season.display)
local function readable(v) return not issecretvalue or not issecretvalue(v) end
local function read(fn,...)
    if not fn then return nil end
    local ok,v=pcall(fn,...)
    if ok and readable(v) then return v end
    return nil
end
local function say(s) print("|cffffcf75PvP Alt Tracker|r  "..s) end
local function expire(now)
    for _,c in pairs(live.chars) do A.Expire(c,now) end
end

local function identify()
    local guid=read(UnitGUID,"player")
    local n,r=UnitFullName("player")
    local _,class=UnitClass("player")
    if not guid or not readable(n) or not n or not readable(class) or not class then return end
    local season= A.SeasonKey(read(C_SeasonInfo.GetCurrentDisplaySeasonExpansion),read(C_PvP.GetUIDisplaySeason))
    if season then
        A.StartSeason(live,season)
        live.unsupported=season~=supported
    end
    A.current=guid
    if live.unsupported then player=nil return end
    player=A.Visit(live,guid,season or live.season)
    player.name,player.realm,player.class=n,readable(r) and r and r~="" and r or GetRealmName(),class
    player.seen=GetServerTime()
    local index=read(C_SpecializationInfo.GetSpecialization)
    if index and index>0 then
        local id,title,_,icon=C_SpecializationInfo.GetSpecializationInfo(index)
        if readable(id) and id and id>0 and readable(title) and readable(icon) then
            player.spec,player.specName,player.specIcon=id,title,icon
        end
    end
    return true
end

local schedule
local function armReset(now)
    local boundary
    for _,c in pairs(live.chars) do
        for _,key in ipairs({"dailyReset","weeklyReset"}) do
            if c[key] and (not boundary or c[key]<boundary) then boundary=c[key] end
        end
    end
    if not boundary or boundary==resetAt then return end
    resetAt,resetToken=boundary,resetToken+1
    local token=resetToken
    C_Timer.After(math.max(1,boundary-now+1),function()
        if token~=resetToken then return end
        resetAt=nil
        expire(GetServerTime())
        schedule(false,true)
    end)
end
local function scan()
    queued=false
    if InCombatLockdown() then waiting=true return end
    waiting=false
    local now=GetServerTime()
    expire(now)
    if identify() then
        if request then
            request=false
            A.RequestActivity()
        end
        A.ScanActivity(player)
        local previousLevel,previousPvp=player.ilvl,player.ilvlPvp
        A.ScanLevel(player)
        -- Adding a PvP bonus can leave the slot, GUID and PvE level untouched.
        if dirtyItems or previousLevel~=player.ilvl or previousPvp~=player.ilvlPvp then
            dirtyItems=false
            if A.ScanItems(player,bankOpen) and retries<4 then
                retries=retries+1
                local attempt=retries
                C_Timer.After(.4*2^(attempt-1),function()
                    if player and player.scanPending and retries==attempt then schedule(true,false) end
                end)
            end
        end
        A.Invalidate(player)
    end
    armReset(now)
    if A.db==live and not InCombatLockdown() then A.UI:Draw() end
end
schedule=function(items,refresh)
    dirtyItems,request=items or dirtyItems,refresh or request
    if not queued then
        queued=true
        C_Timer.After(.22,scan)
    end
end
local function debugInfo()
    local version,build,_,interface=GetBuildInfo()
    say(version.."."..build.."   TOC "..interface.."   DB v"..live.version..
        "   arena "..tostring(read(GetCurrentArenaSeason)).."   display "..tostring(live.season))
    if live.unsupported then say("Season mismatch. Historical data only. Update Season.lua and Quests.lua.") end
    local c=A.db.demo and A.db.chars[A.UI.guid or "demo-1"] or player
    if not c then say("No character snapshot available.") return end
    if not A.db.demo then say(A.RatedDebug()) end
    local p=A.GetPlan(c)
    say((A.db.demo and "DEMO " or "")..c.name.."   spec "..tostring(c.spec)..
        "   daily/weekly reset (server epoch) "..tostring(c.dailyReset).." / "..tostring(c.weeklyReset))
    for _,q in ipairs(A.Queues) do
        local v=(c.daily or {})[q.key]
        local r=(c.ratings or {})[q.key]
        say(q.key.."  "..(v and v.status or "?").."  "..(v and v.source or "-")..
            (v and v.observed and " observed" or "")..(r and "   rating "..tostring(r.value) or ""))
    end
    for _,q in ipairs(A.Weeklies) do
        local prior=(c.previousWeekly or {})[q.key]
        if prior then say("Previous "..q.key.." "..(prior.id or "?").."  "..prior.status.."  "..(prior.source or "?")) end
        local v=(c.weekly or {})[q.key]
        if v and v.status~="unknown" then
            say(q.key.." "..(v.id or "?").."  "..v.status.." "..(v.progress or "").."  "..v.source)
        end
    end
    say(#(c.items or {}).." items  /  bank "..A.Age(c.bankAt).."  /  "..(c.scanError or (c.scanPending and "pending" or "ready")))
    local stock=c.stock or {}
    say("Heraldry "..(stock.heraldry or "?").."   weapon tokens "..(stock.token or "?")..
        "   settings "..(stock.setting or "?").."   Heliotrope "..(stock.reagent or "?"))
    for _,k in ipairs(A.Slots) do
        local r=p.rows[k]
        local i=r.equipped
        if i then
            local gems=r.socketCount and ("  "..r.gemCount.."/"..r.socketCount.." gems") or ""
            local levels="  iLvl "..(i.ilvl or "?").."  PvP "..(i.pvpLevel or "-")
            say(A.SlotNames[k].." "..(i.id or "?").."  "..i.kind..levels.."  "..(r.socket or i.weapon or "-")..gems.."  "..(i.source or ""))
        end
    end
    say("CQ "..p.conquest.balance.." held, "..p.conquest.net.." to earn. "..#p.issues.." unresolved.")
end
function A.Command(input)
    local command=input:lower():match("^%s*(%S*)")
    local ui=A.UI
    if command=="debug" then debugInfo() return end
    if InCombatLockdown() then
        if command=="refresh" then schedule(true,true) end
        say("In combat. Data refreshes after combat. Open the window out of combat.")
        return
    end
    if command=="demo" then
        ui:ClosePlan()
        if ui.frame then ui.frame:Hide() end
        A.db=A.db.demo and live or A.Demo(GetServerTime())
        if A.db.demo then
            A.db.prefs.hideMinimap=live.prefs.hideMinimap
            A.db.prefs.minimapAngle=live.prefs.minimapAngle
        end
        A.UpdateMinimap()
        ui:Open()
    elseif command=="plan" then
        ui:OpenPlan(A.current)
    elseif command=="refresh" then
        if A.db.demo then say("Demo is isolated. Use /pvat demo to return to live data.") return end
        retries=0
        schedule(true,true)
        say("Requested a fresh snapshot for this character.")
    elseif command=="" then
        if ui.frame and ui.frame:IsShown() then ui.frame:Hide()
        else
            expire(GetServerTime())
            ui:Open()
        end
    else say("/pvat  |  /pvat plan  |  /pvat refresh  |  /pvat debug  |  /pvat demo") end
end

-- Use the NPC ID first, then the merchant's currencies and inventory. The
-- world PvP vendors can share stock without sharing a name or creature ID.
local function pvpMerchant()
    local guid=read(UnitGUID,"npc")
    local id=type(guid)=="string" and guid:match("^Creature%-%d+%-%d+%-%d+%-%d+%-(%d+)%-")
    local season=A.Season
    if id and season.pvpVendors[tonumber(id)] then return true end
    local currencies=read(C_MerchantFrame and C_MerchantFrame.GetMerchantCurrencies)
    if type(currencies)=="table" then
        for _,currency in ipairs(currencies) do
            if readable(currency) and (currency==1602 or currency==1792 or currency==2123) then return true end
        end
    end
    for index=1,read(GetMerchantNumItems) or 0 do
        local item=read(GetMerchantItemID,index)
        if not item then
            local link=read(GetMerchantItemLink,index)
            if type(link)=="string" then item=tonumber(link:match("item:(%d+)")) end
        end
        local kind=season.catalog[item]
        if kind=="honor" or kind=="conquest" or kind=="bloody"
            or item==season.stock.heraldry or item==season.stock.setting then return true end
    end
end

-- Coalesce inventory updates and let the merchant frame finish positioning.
-- Dismissing Plan or buying an item must never reopen it during this visit.
local visit
local function checkMerchant()
    local current=visit
    if not current or current.handled or current.queued then return end
    current.queued=true
    C_Timer.After(.05,function()
        current.queued=nil
        if visit~=current or InCombatLockdown() then return end
        local popup=A.UI.planPopup
        if A.db~=live or live.unsupported or not live.prefs.vendorPlan or (popup and popup.frame:IsShown()) then
            current.handled=true
            return
        end
        if not player or live.chars[A.current]~=player or not read(pvpMerchant) then return end
        current.handled=true
        A.UI:OpenPlan(A.current,true)
    end)
end

local itemEvents={ITEM_UPGRADE_MASTER_UPDATE=true,SOCKET_INFO_SUCCESS=true,ENCHANT_SPELL_COMPLETED=true,
    ITEM_CHANGED=true,UNIT_INVENTORY_CHANGED=true,BAG_UPDATE_DELAYED=true,PLAYER_EQUIPMENT_CHANGED=true,PLAYERBANKSLOTS_CHANGED=true,
    BANK_TABS_CHANGED=true,BANKFRAME_OPENED=true,BANKFRAME_CLOSED=true}
local activityEvents={}
local function register(event)
    if not pcall(events.RegisterEvent,events,event) then say("Unsupported event: "..event) end
end
events:SetScript("OnEvent",function(_,event,...)
    if event=="ADDON_LOADED" then
        if ...~=name then return end
        events:UnregisterEvent("ADDON_LOADED")
        live=A.Database(PvPAltTrackerDB)
        PvPAltTrackerDB,A.db=live,live
        A.RegisterOptions()
        SLASH_PVPALTTRACKER1="/pvat"
        SlashCmdList.PVPALTTRACKER=A.Command
        register("PLAYER_LOGIN")
        return
    end
    if event=="PLAYER_LOGIN" then
        A.UpdateMinimap()
        expire(GetServerTime())
        for _,e in ipairs({"PLAYER_ENTERING_WORLD","PLAYER_SPECIALIZATION_CHANGED","PLAYER_REGEN_ENABLED",
            "PLAYER_LOGOUT","ITEM_DATA_LOAD_RESULT","PLAYER_AVG_ITEM_LEVEL_UPDATE",
            "MERCHANT_SHOW","MERCHANT_UPDATE","MERCHANT_FILTER_ITEM_UPDATE","MERCHANT_CLOSED"}) do register(e) end
        for e in pairs(itemEvents) do register(e) end
        for _,e in ipairs(A.ActivityEvents) do activityEvents[e]=true register(e) end
        if not InCombatLockdown() then identify() end
        schedule(true,true)
    elseif event=="PLAYER_LOGOUT" then
        if player then player.seen=GetServerTime() end
        if queued and not InCombatLockdown() then scan() end
    elseif event=="PLAYER_REGEN_ENABLED" then
        if waiting then schedule(true,true) end
        checkMerchant()
    elseif event=="MERCHANT_SHOW" then
        visit={}
        checkMerchant()
    elseif event=="MERCHANT_UPDATE" or event=="MERCHANT_FILTER_ITEM_UPDATE" then
        checkMerchant()
    elseif event=="MERCHANT_CLOSED" then
        visit=nil
        A.UI:CloseVendorPlan()
    elseif event=="PLAYER_ENTERING_WORLD" or event=="PLAYER_SPECIALIZATION_CHANGED" then
        local unit=...
        if event=="PLAYER_SPECIALIZATION_CHANGED" and (not readable(unit) or unit~="player") then return end
        if A.db==live then A.UI:CloseMenu() end
        retries=0
        schedule(true,true)
    elseif event=="PLAYER_AVG_ITEM_LEVEL_UPDATE" then
        schedule(false,false)
    elseif itemEvents[event] then
        if event=="UNIT_INVENTORY_CHANGED" then
            local unit=...
            if not readable(unit) or unit~="player" then return end
        end
        if event=="BANKFRAME_OPENED" then bankOpen=true end
        if event=="BANKFRAME_CLOSED" then bankOpen=false end
        retries=0
        schedule(true,false)
    elseif event=="ITEM_DATA_LOAD_RESULT" then
        if player and player.scanPending and retries<4 then schedule(true,false) end
    elseif player and activityEvents[event] then
        A.ActivityEvent(player,event,...)
        schedule(false,false)
    end
end)
register("ADDON_LOADED")
