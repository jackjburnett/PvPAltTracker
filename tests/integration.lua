-- Simulate frame scripts, event delivery, short timers and SavedVariables without
-- pretending to reproduce a WoW renderer or the server's actual reward flags.
local now,combat,season=90000,false,2
local timers,frames,chat={},{},{}
local output=print
function print(s) chat[#chat+1]=s end
function GetServerTime() return now end
function InCombatLockdown() return combat end
function GetBuildInfo() return "12.1.7","71586","",120107 end
function GetAverageItemLevel() return 337,331.8,344 end
C_CurrencyInfo={GetCurrencyInfo=function(id) if id==2123 then return {iconFileID=987001} end end}
C_Item={GetItemIconByID=function(id) assert(id==276187) return 987002 end}
function GetCurrentArenaSeason() return 40 end
function UnitGUID() return "Player-1" end
function UnitFullName() return "Livealt","Ravencrest" end
function UnitClass() return "Mage","MAGE" end
C_SpecializationInfo={GetSpecialization=function() return 3 end,GetSpecializationInfo=function() return 64,"Frost","",42 end}
C_SeasonInfo={GetCurrentDisplaySeasonExpansion=function() return 11 end}
C_PvP={GetUIDisplaySeason=function() return season end}
C_DateAndTime={GetSecondsUntilDailyReset=function() return 20 end,GetSecondsUntilWeeklyReset=function() return 70 end}
C_Timer={After=function(seconds,fn) timers[#timers+1]={seconds,fn} end}
function GetPersonalRatedInfo(id) return id*101,0,0,3,2,0,0,0,false end
local function flush()
    for i=1,30 do
        local work=timers
        timers={}
        local ran=false
        for _,t in ipairs(work) do
            if t[1]<10 then t[2]() ran=true else timers[#timers+1]=t end
        end
        if not ran then return end
    end
    error("Unbounded timer loop")
end
SlashCmdList,UISpecialFrames,RAID_CLASS_COLORS={},{},{MAGE={r=.3,g=.8,b=1}}
local methods={}
for k in string.gmatch([[
    SetBackdrop SetBackdropColor SetBackdropBorderColor SetAllPoints
    SetWordWrap SetNonSpaceWrap SetFontObject SetJustifyH RegisterForClicks SetAutoFocus SetNumeric
    SetMaxLetters SetFocus HighlightText ClearFocus SetFrameLevel SetFrameStrata SetMovable SetResizable
    SetResizeBounds SetClampedToScreen RegisterForDrag EnableMouseWheel SetNormalTexture SetHighlightTexture
    SetButtonState SetHitRectInsets SetWidth SetHeight SetMaxLines SetVertexColor SetTexCoord ClearAllPoints StartMoving StopMovingOrSizing StartSizing
]],"%S+") do methods[k]=function() end end
function methods:EnableMouse(v) self.mouse=v end
function methods:SetColorTexture(...) self.color,self.atlas=table.concat({...},","),nil end
function methods:SetVertexColor(...) self.tint=table.concat({...},",") end
function methods:SetAtlas(a) self.atlas,self.color=a,nil end
function methods:SetBlendMode(mode) self.blend=mode end
function methods:SetAlpha(alpha) self.alpha=alpha end
function methods:SetOwner(owner) self.owner=owner end
function methods:GetOwner() return self.owner end
function methods:SetTexture(t) self.texture=t end
function methods:SetMask(t) self.mask=t end
function methods:GetChecked() return self.checked end
function methods:SetChecked(v) self.checked=v end
function methods:GetEffectiveScale() return .75 end
function methods:SetRotation(r) self.rotation=r end
function methods:SetScript(key,fn) self.scripts[key]=fn end
function methods:GetScript(key) return self.scripts[key] end
function methods:RegisterEvent(e) self.events[e]=true end
function methods:UnregisterEvent(e) self.events[e]=nil end
function methods:SetSize(w,h)
    assert(w>0 and h>0)
    self.w,self.h=w,h
    if self.scripts.OnSizeChanged then self.scripts.OnSizeChanged() end
end
function methods:GetWidth() return self.w end
function methods:GetSize() return self.w,self.h end
function methods:GetHeight() return self.h end
function methods:GetCenter() return 600,400 end
function methods:GetFrameLevel() return 2 end
function methods:SetPoint(point,x,y,dx,dy)
    self.anchor={point,x,y,dx,dy}
    if point=="CENTER" and x==Minimap then self.mapX,self.mapY=dx,dy end
    if point=="TOPLEFT" then
        self.leftOffset=type(x)=="number" and x or dx or 0
    end
    if type(x)=="number" then self.x,self.y=x,-y end
end
function methods:GetPoint() return unpack(self.anchor or {}) end
function methods:GetLeft() return self.x or 0 end
function methods:GetTop() return 900-(self.y or 0) end
function methods:GetBottom() return self:GetTop()-self.h end
function methods:SetEnabled(v) self.enabled=v end
function methods:HookScript(key,fn) self.scripts[key]=fn end
function methods:SetShown(v)
    if self.shown==v then return end
    if v then self:Show() else self:Hide() end
end
function methods:Show() self.shown=true if self.scripts.OnShow then self.scripts.OnShow(self) end end
function methods:IsShown() return self.shown end
function methods:Hide() self.shown=false if self.scripts.OnHide then self.scripts.OnHide(self) end end
function methods:SetText(s) self.value=tostring(s) end
function methods:GetText() return self.value end
function methods:AddLine(s) assert(type(s)=="string") end
function CreateFrame(kind,name,parent,template)
    local f=setmetatable({parent=parent,scripts={},events={},shown=true},{__index=methods})
    f.kind,f.template=kind,template
    if name then _G[name]=f end
    if template=="BasicFrameTemplateWithInset" then
        f.TitleText=CreateFrame()
        f.CloseButton=CreateFrame()
    elseif template=="ColumnDisplayButtonNoScriptsTemplate" then
        f.Left,f.Middle,f.Right=CreateFrame(),CreateFrame(),CreateFrame()
    end
    frames[#frames+1]=f
    return f
end
function methods:CreateFontString(name,layer)
    local label=CreateFrame("FontString",name,self)
    label.layer=layer
    return label
end
function methods:CreateTexture(name,layer,template,sublevel)
    local t=CreateFrame("Texture",name,self)
    t.layer,t.sublevel=layer,sublevel or 0
    self.textures=self.textures or {}
    self.textures[#self.textures+1]=t
    return t
end
UIParent=CreateFrame()
UIParent:SetSize(1600,900)
Minimap=CreateFrame()
Minimap:SetSize(198,198)
GameTooltip=CreateFrame()
SettingsPanel=CreateFrame()
local canvas
Settings={
    RegisterCanvasLayoutCategory=function(frame,name)
        assert(name=="PvP Alt Tracker")
        canvas=frame
        return {GetID=function() return 105 end}
    end,
    RegisterAddOnCategory=function(c) assert(c:GetID()==105) end,
    OpenToCategory=function(id) assert(id==105) SettingsPanel:Show() canvas:Show() end
}
local function option(key)
    local b=assert(canvas.controls[key],key)
    assert(b.enabled~=false,key)
    assert(b.parent==canvas or b.parent.shown,"Control is on another settings page: "..key)
    if b.kind=="CheckButton" then b:SetChecked(not b:GetChecked()) end
    b.scripts.OnClick(b)
end
local function canvasLeft(frame)
    local x=0
    while frame~=canvas do
        x=x+(frame.leftOffset or 0)
        frame=frame.parent
    end
    return x
end
local function closeOptions() canvas:Hide() SettingsPanel:Hide() end
local skinCallback
EllesmereUI={RegisterSkin=function(id,cb) assert(id=="PvPAltTracker") skinCallback=cb end}
local A={}
for line in io.lines("PvPAltTracker.toc") do
    if line:match("%.lua$") then assert(loadfile((line:gsub("\\","/"))))("PvPAltTracker",A) end
end
local old=A.Database({prefs={filters={daily=true},showHidden=true,sort="age"}})
assert(old.prefs.sort=="ilvl" and not old.prefs.filters and not old.prefs.showHidden)
assert(old.prefs.theme=="PvPAT" and old.prefs.gearView=="best")
assert(A.Database().prefs.gearView=="best")
assert(old.prefs.honorFirst and A.Database({version=2}).prefs.honorFirst)
assert(A.Database({version=2,prefs={honorFirst=false}}).prefs.honorFirst==false)
assert(A.Database({prefs={gearView="best"}}).prefs.gearView=="best")
assert(A.Database({prefs={gearView="both"}}).prefs.gearView=="best")
assert(A.Database({version=2,prefs={gearView="equipped"}}).prefs.gearView=="equipped")
assert(A.Database({version=2,prefs={theme="Custom"}}).prefs.theme=="PvPAT")
for _,theme in ipairs({"PvPAT","Blizzard","EllesmereUI"}) do
    assert(A.Database({version=2,prefs={theme=theme}}).prefs.theme==theme)
end
local scans,bank,pending=0,false,false
function A.ScanItems(c,open)
    scans,bank=scans+1,open
    c.items,c.stock={},{}
    c.scanPending=pending
    return pending
end
local function event(e,...)
    local delivered=false
    for _,f in ipairs(frames) do
        if f.events[e] then f.scripts.OnEvent(f,e,...) delivered=true end
    end
    assert(delivered,e)
end
event("ADDON_LOADED","PvPAltTracker")
event("PLAYER_LOGIN")
event("PLAYER_ENTERING_WORLD")
event("PVP_RATED_STATS_UPDATE")
for i=1,30 do event("BAG_UPDATE_DELAYED") event("QUEST_LOG_UPDATE") end
flush()
local db=PvPAltTrackerDB
local mapButton=assert(PvPAltTrackerMinimapButton)
do
    assert(mapButton.parent==Minimap and mapButton.shown and not mapButton.scripts.OnUpdate)
    local logo=mapButton.textures[1]
    assert(logo.mask=="Interface\\CharacterFrame\\TempPortraitAlphaMask")
    assert(logo.texture=="Interface\\AddOns\\PvPAltTracker\\Media\\Logo")
    assert(mapButton.textures[2].texture=="Interface\\Minimap\\MiniMap-TrackingBorder")
    mapButton.scripts.OnEnter()
    assert(GameTooltip.shown and GameTooltip.owner==mapButton)
    mapButton.scripts.OnLeave()
    assert(not GameTooltip.shown)
    -- A right-click must work before the main window has ever been created.
    mapButton.scripts.OnClick(mapButton,"RightButton")
    local toggle=canvas.controls.minimap
    assert(canvas.shown and not A.UI.frame and toggle.parent==canvas.controls.Blizzard.parent)
    assert(toggle.template=="UICheckButtonTemplate" and toggle.checked)
    for _,control in ipairs(frames) do
        if control.parent==toggle.parent and control~=toggle then
            assert(toggle.y+toggle.h<=control.y,"Show minimap icon should be first in General")
        end
    end
    option("minimap")
    assert(db.prefs.hideMinimap and not mapButton.shown and not toggle.checked)
    closeOptions()
    A.UI:Settings()
    assert(not toggle.checked)
    option("minimap")
    assert(mapButton.shown and toggle.checked and not db.prefs.hideMinimap)
    closeOptions()
    combat=true
    mapButton.scripts.OnClick(mapButton,"LeftButton")
    mapButton.scripts.OnClick(mapButton,"RightButton")
    SlashCmdList.PVPALTTRACKER("plan")
    assert(not A.UI.frame and not canvas.shown and not A.UI.planPopup)
    combat=false
    SlashCmdList.PVPALTTRACKER(" PLAN ")
    local popup=assert(A.UI.planPopup)
    assert(not A.UI.frame and popup.frame.shown and popup.c.guid==A.current)
    assert(popup.frame.parent==UIParent and popup.frame==PvPAltTrackerPlan)
    A.UI:ClosePlan()
    assert(not popup.frame.shown)
    mapButton.scripts.OnClick(mapButton,"LeftButton")
    assert(A.UI.frame.shown)
    mapButton.scripts.OnClick(mapButton,"LeftButton")
    assert(not A.UI.frame.shown)
    -- At 75% scale this is exactly northeast of the minimap's centre.
    function GetCursorPosition() return 525,375 end
    mapButton.scripts.OnEnter()
    mapButton.scripts.OnDragStart()
    assert(not GameTooltip.shown)
    mapButton.scripts.OnUpdate()
    mapButton.scripts.OnDragStop()
    assert(not mapButton.scripts.OnUpdate and math.abs(db.prefs.minimapAngle-45)<.001)
    assert(math.abs(mapButton.mapX-104/math.sqrt(2))<.001)
    assert(math.abs(mapButton.mapY-mapButton.mapX)<.001)
    function GetMinimapShape() return "SQUARE" end
    Minimap:SetSize(220,220)
    assert(math.abs(mapButton.mapX-115)<.001 and math.abs(mapButton.mapY-115)<.001)
    GetMinimapShape=nil
    Minimap:SetSize(198,198)
    assert(math.abs(mapButton.mapX-104/math.sqrt(2))<.001)
end
local c=db.chars["Player-1"]
assert(c.spec==64 and c.season=="11:2" and scans==1)
assert(c.ratings.two.value==101 and c.ratings.blitz.value==909)
assert(c.ilvl==331.8 and c.ilvlPvp==344)
-- A rewards update alone should resolve the visible Blitz cell when the
-- bracket has no daily flag, without changing ratings or the 10v10 daily.
do
    local saved, rbg = c.daily.blitz, c.daily.rbg
    local column,overview
    for _,col in ipairs(A.Dailies) do
        if col.id=="d_blitz" then column=col end
    end
    for _,col in ipairs(A.Overview) do
        if col.id=="daily" then overview=col end
    end
    -- Recreate a saved Daily Wins row with only the Blitz flag unresolved.
    local cells={}
    for _,queue in ipairs(A.Queues) do cells[queue.key]={status="available"} end
    local function summary()
        cells.blitz=c.daily.blitz
        return overview.read({c={daily=cells},daily=A.Summary(A.Queues,cells)})
    end
    c.daily.blitz={status="unknown",source="No flag"}
    assert(summary():find("1?",1,true))
    local amount=15000
    C_CurrencyInfo.GetBasicCurrencyInfo=function(id,raw)
        if id==1602 then return {displayAmount=raw/100} end
    end
    C_PvP.GetRatedSoloRBGRewards=function() return 0,0,nil,{{id=1602,quantity=amount}} end
    event("PVP_REWARDS_UPDATE") flush()
    local text,tip,_,fill=column.read({c=c})
    assert(text=="Open" and fill=="statusYellow" and tip():find("150 Conquest",1,true))
    assert(summary():find("0/9",1,true) and not summary():find("?",1,true))
    amount=10000
    event("PVP_REWARDS_UPDATE") flush()
    text,tip,_,fill=column.read({c=c})
    assert(text=="Done" and fill=="statusGreen" and tip():find("C_PvP.GetRatedSoloRBGRewards",1,true))
    assert(summary():find("1/9",1,true) and not summary():find("?",1,true))
    local before=c.daily.blitz
    assert(A.RatedDebug():find("Blitz CQ preview=100 (raw 10000)",1,true))
    assert(c.daily.blitz==before and c.daily.rbg==rbg and c.ratings.blitz.value==909)
    c.daily.blitz=saved
    C_PvP.GetRatedSoloRBGRewards=nil
    C_CurrencyInfo.GetBasicCurrencyInfo=nil
end
event("PLAYER_AVG_ITEM_LEVEL_UPDATE") flush()
assert(scans==1)
event("BANKFRAME_OPENED") flush()
assert(bank)
event("BANKFRAME_CLOSED") flush()
assert(not bank)
combat=true
event("BAG_UPDATE_DELAYED") flush()
assert(scans==3)
combat=false
event("PLAYER_REGEN_ENABLED") flush()
assert(scans==4)
pending=true
SlashCmdList.PVPALTTRACKER("refresh") flush()
assert(scans==9 and c.scanPending)
pending=false
event("PLAYER_EQUIPMENT_CHANGED") flush()
assert(not c.scanPending)
local beforeGems=scans
event("UNIT_INVENTORY_CHANGED","party1") flush()
assert(scans==beforeGems)
event("UNIT_INVENTORY_CHANGED","player") flush()
assert(scans==beforeGems+1)
event("SOCKET_INFO_SUCCESS") event("SOCKET_INFO_SUCCESS") flush()
assert(scans==beforeGems+2)
local originalLevel=GetAverageItemLevel
function GetAverageItemLevel() return 337,332.4,344 end
event("PLAYER_AVG_ITEM_LEVEL_UPDATE") flush()
assert(c.ilvl==332.4 and scans==beforeGems+3)
event("ITEM_UPGRADE_MASTER_UPDATE") flush()
assert(scans==beforeGems+4)
event("ENCHANT_SPELL_COMPLETED",true) event("ITEM_CHANGED","old","new") flush()
assert(scans==beforeGems+5,"Changing an enchant must refresh the inventory once")
function GetAverageItemLevel() return 337,332.4,343.2 end
event("PLAYER_AVG_ITEM_LEVEL_UPDATE") flush()
assert(c.ilvlPvp==343.2 and scans==beforeGems+6,"A PvP-only change should rescan the item links")
GetAverageItemLevel=originalLevel
event("PLAYER_AVG_ITEM_LEVEL_UPDATE") flush()
local ui=A.UI
local function check()
    flush()
    for _,b in pairs(ui.controls) do
        if b.shown then
            assert(b.x>=0 and b.x+b.w<=ui.w and b.y+b.h<=ui.h+ui.inset)
            for _,other in pairs(ui.controls) do
                if b~=other and other.shown and other.y==b.y then
                    assert(b.x+b.w<=other.x or other.x+other.w<=b.x,"Control overlap")
                end
            end
        end
    end
    local groupFill
    for i,b in ipairs(ui.pool) do
        if i<=ui.used then
            assert(b.shown and b.x>=0 and b.y>=0 and b.x+b.w<=ui.w+1 and b.y+b.h<=ui.h+ui.inset+1,b.label.value)
            if b.groupTab then
                assert(b.kind=="Frame" and b.mouse==false and not b.action and not b.tip)
                assert(not b.highlight and not b.scripts.OnEnter and not b.scripts.OnLeave and not b.scripts.OnClick)
                assert(b.y+b.h==68+ui.inset and b.label.value:sub(1,10)=="|cff"..A.Colors.gold)
                for _,t in ipairs(b.textures) do assert(t.layer~="HIGHLIGHT") end
                if ui.theme=="Blizzard" then
                    assert(#b.textures==3)
                    for j,suffix in ipairs({"Left","Middle","Right"}) do
                        assert(b.textures[j].atlas=="Options_Tab_"..suffix)
                    end
                else
                    assert(b.fill.color and (not groupFill or groupFill==b.fill.color))
                    groupFill=b.fill.color
                    if ui.theme=="EllesmereUI" then assert(b.skinFont) end
                end
            else
                local text=b.label.value
                b.scripts.OnEnter(b)
                if not b.nativeHeader and not b.skinHover then
                    local hover=assert(b.highlight)
                    assert(hover.shown and hover.layer=="BORDER" and hover.sublevel<0)
                    assert(b.label.shown and b.label.value==text and b.label.layer=="ARTWORK")
                    if ui.theme=="Blizzard" then
                        assert(hover.blend=="ADD" and hover.alpha<=.25)
                    end
                end
                b.scripts.OnLeave(b)
                assert(not b.highlight or not b.highlight.shown)
            end
        else assert(not b.shown) end
    end
end
local function click(button,mouse)
    assert(button and button.action)
    button.scripts.OnClick(button,mouse or "LeftButton")
end
local function find(fragment,menu)
    if not menu then
        for _,b in pairs(ui.controls) do
            if b.shown and (b.value or b.label.value):find(fragment,1,true) then return b end
        end
    end
    for _,b in ipairs(menu and ui.menu.buttons or ui.pool) do
        if b.shown and b.label.value:find(fragment,1,true) then return b end
    end
    error("Missing "..fragment)
end
local function planCell(fragment)
    for _,b in ipairs(ui.planPopup.pool) do
        if b.shown and b.label.value:find(fragment,1,true) then return b end
    end
    error("Missing Plan cell "..fragment)
end
local function gearPlan(slot,price)
    local button=assert(ui.controls[ui.theme.."/gearPlan"])
    assert(button.shown and button.action)
    if slot then
        local text=button.value or button.label.value
        local expected=A.Paint(A.Colors.text,"Next: "..slot.." ")..A.Paint(A.Colors.gold,price.." CQ")
        assert(text:find(expected,1,true),text)
    end
    return button
end
local function planButton(id)
    local p=ui.planPopup
    local b=p.controls[p.theme.."/"..id]
    assert(b and b.shown and b.enabled~=false,id)
    return b
end
local function checkPopup()
    local p=ui.planPopup
    assert(p.frame.shown and p.frame.parent==UIParent and p.frame~=ui.frame)
    assert(p.frame.w<=UIParent.w and p.frame.h<=UIParent.h)
    local function bounds(b)
        assert(b.y>=0 and b.y+b.h<=p.frame.h and b.x>=0 and b.x+b.w<=p.frame.w+.1)
    end
    for i,b in ipairs(p.pool) do
        bounds(b)
        assert(b.shown and b.parent==p.frame)
        for j=1,i-1 do
            local prev=p.pool[j]
            if b.y==prev.y then
                assert(prev.x+prev.w<=b.x+.1 or b.x+b.w<=prev.x+.1,"Plan columns overlap: "..b.label.value)
            end
        end
        if b.tip then b.scripts.OnEnter(b) b.scripts.OnLeave(b) end
    end
    for _,b in pairs(p.controls) do
        if b.shown then
            bounds(b)
            for _,cell in ipairs(p.pool) do
                assert(cell.x+cell.w<=b.x+.1 or b.x+b.w<=cell.x+.1 or cell.y+cell.h<=b.y+.1 or b.y+b.h<=cell.y+.1,
                    "Plan control covers cell "..cell.label.value)
            end
            for _,other in pairs(p.controls) do
                if other~=b and other.shown and other.y==b.y then
                    assert(other.x+other.w<=b.x+.1 or b.x+b.w<=other.x+.1,"Plan controls overlap")
                end
            end
        end
    end
end
local function checkActivityButtons()
    local main=find("Overview")
    local daily,weekly=find("Daily Wins"),find("Weekly Activities")
    assert(daily.y==main.y and weekly.y==main.y,"Activity buttons should share the top row")
    assert(daily.x+daily.w<=weekly.x,"Daily Wins should precede Weekly Activities")
    local midpoint=(daily.x+weekly.x+weekly.w)/2
    assert(math.abs(midpoint-ui.w/2)<=2,"Activity controls should be centred")
end
-- Merchant sessions are independent of opening Gear or the tracker itself.
do
    local p=ui.planPopup
    local oldGUID=UnitGUID
    local npc,stock,prices="Creature-0-1-2-3-12345-FF",{123,456},{}
    function UnitGUID(unit) if unit=="npc" then return npc end return oldGUID(unit) end
    MerchantFrame=CreateFrame()
    MerchantFrame:SetSize(380,480)
    MerchantFrame:SetPoint("TOPLEFT",20,-100)
    function GetMerchantNumItems() return #stock end
    function GetMerchantItemID(index) return stock[index] end
    C_MerchantFrame={GetMerchantCurrencies=function() return prices end}
    local function merchant(show)
        event(show and "MERCHANT_SHOW" or "MERCHANT_CLOSED")
        flush()
    end
    assert(db.prefs.vendorPlan and not ui.frame.shown and not p.frame.shown)
    merchant(true)
    assert(not p.frame.shown,"Ordinary merchants should not open Plan")
    stock[3]=270563
    event("MERCHANT_UPDATE") event("MERCHANT_FILTER_ITEM_UPDATE") flush()
    assert(p.vendor and p.frame.shown and p.c==c and not ui.frame.shown)
    assert(p.frame.anchor[1]=="TOPLEFT" and p.frame.anchor[4]>=400)
    checkPopup()
    ui:ClosePlan()
    event("MERCHANT_UPDATE") flush()
    assert(not p.frame.shown,"Do not reopen after manual dismissal")
    merchant(false)
    stock={}
    local savedSecret,restricted=issecretvalue,{}
    issecretvalue=function(value) return rawequal(value,restricted) end
    npc,stock=restricted,{255262,253307,237901,restricted}
    merchant(true)
    assert(not p.frame.shown,"Old gear and non-exclusive crafting materials are not sufficient")
    GetMerchantItemLink=function(i) if i==4 then return "|Hitem:275385::::::::|h[Heraldry]|h" end end
    event("MERCHANT_FILTER_ITEM_UPDATE") flush()
    assert(p.vendor and p.c==c)
    merchant(false)
    stock,issecretvalue,GetMerchantItemLink={},savedSecret,nil
    npc="Creature-0-1-2-3-243220-FF"
    merchant(true)
    assert(p.vendor and p.frame.shown)
    merchant(false)
    assert(not p.frame.shown and p.frame.anchor[1]=="CENTER")
    -- Do not replace a manually opened plan or close it with the merchant.
    A.Command("plan")
    merchant(true) merchant(false)
    assert(p.frame.shown and not p.vendor)
    ui:ClosePlan()
    event("MERCHANT_SHOW") event("MERCHANT_CLOSED") flush()
    assert(not p.frame.shown,"A queued open outlived the merchant")
    npc=nil
    MerchantFrame:SetPoint("TOPLEFT",1200,-70)
    for _,id in ipairs({1602,1792,2123}) do
        prices={id}
        merchant(true)
        assert(p.frame.shown and p.frame.anchor[4]+p.frame.w<1200)
        merchant(false)
        assert(not p.frame.shown)
    end
    combat=true
    merchant(true)
    assert(not p.frame.shown)
    combat=false
    event("PLAYER_REGEN_ENABLED") flush()
    assert(p.vendor)
    click(planButton("buildOrder"))
    click(planButton("quick1"))
    merchant(false)
    assert(p.frame.shown and p.draft[1]==1 and not p.vendor,"Protect drafts when leaving a merchant")
    ui:ClosePlan()
    ui:Settings()
    option("Gear")
    assert(canvas.controls.vendorPlan.checked)
    option("vendorPlan") closeOptions()
    assert(not db.prefs.vendorPlan and not A.Database({prefs=A.Copy(db.prefs)}).prefs.vendorPlan)
    merchant(true) merchant(false)
    assert(not p.frame.shown)
    ui:Settings()
    option("Gear") option("vendorPlan") option("General") closeOptions()
    assert(db.prefs.vendorPlan)
    UnitGUID=oldGUID
    MerchantFrame,C_MerchantFrame,GetMerchantItemID,GetMerchantNumItems=nil,nil,nil,nil
end
A.Command("") check()
assert(ui.theme=="PvPAT" and db.prefs.theme=="PvPAT" and ui.shell.template=="BackdropTemplate")
click(find("Settings"))
assert(canvas.controls.PvPAT and not canvas.controls.Custom)
option("Blizzard") closeOptions() check()
assert(ui.theme=="Blizzard" and ui.shell.template=="BasicFrameTemplateWithInset")
assert(find("Character").template=="ColumnDisplayButtonNoScriptsTemplate")
assert(find("344|r").fill.atlas=="auctionhouse-ui-row-select")
local liveName=find("Livealt")
liveName.scripts.OnEnter(liveName)
assert(liveName.highlight.shown and GameTooltip.shown and GameTooltip:GetOwner()==liveName)
liveName:Hide()
assert(not liveName.highlight.shown and not GameTooltip.shown)
ui:Draw()
assert(liveName.shown and not liveName.highlight.shown)
assert(find("344|r") and not pcall(find,"Conq Gear") and find("Conq Needed") and not pcall(find,"JS Needed"))
assert(find("Rating") and find("Currency") and find("Activities") and find("Weekly Activities"))
local activityBand=false
for _,b in ipairs(ui.pool) do
    if b.groupTab and b.label.value:find("Activities",1,true) then activityBand=true end
end
assert(activityBand and not pcall(find,"Quests"))
assert(find("Rating").groupTab and find("Currency").groupTab)
assert(find("Conq Needed").mouse and find("Conq Needed").action and find("Conq Needed").tip)
assert(not pcall(find,"Columns"))
assert(find("|T987001:") and not pcall(find,"|T987002:"))
click(find("Settings"))
assert(not canvas.controls.EllesmereUI.enabled and canvas.shown and not ui.frame.shown)
local general,columns=canvas.controls.General,canvas.controls.Overview
assert(not canvas.controls["Shown Columns"])
local prior=general
for _,name in ipairs({"Overview","Activities","Gear"}) do
    local tab=canvas.controls[name]
    assert(tab.x==prior.x and prior.y+prior.h<=tab.y,"Settings navigation should be vertical")
    prior=tab
end
local blizzard,ellesmere,pvpat=canvas.controls.Blizzard,canvas.controls.EllesmereUI,canvas.controls.PvPAT
assert(canvasLeft(blizzard)>=canvasLeft(general)+general.w,"Appearance controls must be right of navigation")
assert(blizzard.x+blizzard.w<=ellesmere.x and ellesmere.x+ellesmere.w<=pvpat.x,
    "Window appearance buttons should be alphabetical from left to right")
assert(canvasLeft(canvas.controls.cqBalance)>=canvasLeft(columns)+columns.w,"Column controls must be right of navigation")
assert(canvas.controls.Blizzard.parent.shown and not canvas.controls.cqBalance.parent.shown)
assert(not canvas.controls.settings,"Removed JS column must not remain configurable")
local credit=false
for _,frame in ipairs(frames) do
    if frame.value and frame.value:find("by Karvel",1,true) then credit=true break end
end
assert(credit,"Missing settings author credit")
option("PvPAT") closeOptions() check()
assert(ui.theme=="PvPAT" and db.prefs.theme=="PvPAT")
assert(not find("Character").nativeHeader and not find("344|r").skinFont)
local looksChanged,accent=nil,.2
local enabled=true
local skinned={}
local function mark(key) return function() skinned[key]=true end end
skinCallback({IsEnabled=function() return enabled end,Shell=mark("shell"),Tab=mark("tab"),
    Font=mark("font"),GetAccentColor=function() return accent,.8,.5 end,
    GetPanelColor=function() return .03,.04,.05,1 end,OnLooksChanged=function(fn) looksChanged=fn end,
    Button=mark("button"),SetTabSelection=mark("selection"),Panel=mark("panel"),EditBox=mark("input")})
click(find("Settings")) option("EllesmereUI") closeOptions() check()
assert(ui.theme=="EllesmereUI" and skinned.shell and skinned.tab and skinned.button and skinned.selection)
assert(find("Character").skinnedHeader and find("344|r").skinFont and skinned.font)
assert(ui.accent[1]==.2 and ui.euiColors.even[2]==.04)
accent=.65
looksChanged()
assert(ui.accent[1]==.65)
click(find("Settings"))
option("Blizzard") closeOptions() check()
assert(ui.theme=="Blizzard" and not ui.shells.EllesmereUI.shown)
assert(find("Character").nativeHeader and not find("344|r").skinFont)
do
    local favourite=A.Copy(c)
    favourite.guid,favourite.name,favourite.pinned="Player-2","Pinnedalt",true
    db.chars[favourite.guid]=favourite
    ui:Draw()
    assert(A.Roster(db)[1].c==favourite and A.current==c.guid)
    click(find("Gear"))
    assert(ui.view=="Gear" and ui.guid==c.guid,"Gear should open on the logged-in character")
    assert(db.prefs.gearView=="best" and find("Best owned") and find("Equipped"))
    click(find("Back"))
    click(find("Pinnedalt"))
    assert(ui.view=="Gear" and ui.guid==favourite.guid,"Clicking a row should inspect that alt")
    click(gearPlan()) check() checkPopup()
    local popup=ui.planPopup
    assert(ui.view=="Gear" and popup.c==favourite and planCell("Conq to next item"))
    popup.shell.CloseButton.scripts.OnClick()
    assert(not popup.frame.shown and ui.view=="Gear" and ui.guid==favourite.guid)
    click(find("Back"))
    assert(not pcall(find,"Plan"),"Plan should not be a main navigation tab")
    click(find("Pinnedalt"),"RightButton") click(find("Open purchase plan",true))
    assert(ui.view=="Overview" and popup.c==favourite)
    SlashCmdList.PVPALTTRACKER("plan")
    assert(ui.frame.shown and popup.frame.shown and ui.view=="Overview" and popup.c==c)
    click(planButton("Gear"))
    assert(ui.view=="Gear" and ui.guid==c.guid and not popup.frame.shown)
    click(find("Back"))
    click(find("Gear"))
    assert(ui.guid==c.guid,"Opening Gear again should return to the logged-in character")
    click(find("Livealt"))
    click(find("Pinnedalt",true))
    assert(ui.guid==favourite.guid,"The Gear character picker should still select an alt")
    click(find("Back"))
    db.chars[favourite.guid]=nil
    ui:Draw()
end
click(find("Livealt")) check()
assert(ui.view=="Gear" and find("|T987002:"))
local levelTip=find("PvP iLvl 344").tip()
assert(levelTip:find("Equipped: 331.80",1,true) and levelTip:find("PvP: 344.00",1,true))
A.Command("debug")
assert(#chat>10)
A.Command("demo")
assert(A.db~=db and #A.Roster(A.db)==24)
local demo=A.db
do
    C_MerchantFrame={GetMerchantCurrencies=function() return {1602} end}
    event("MERCHANT_SHOW") flush()
    assert(not ui.planPopup.frame.shown,"Live vendors must not open a demo plan")
    event("MERCHANT_CLOSED")
    C_MerchantFrame=nil
end
assert(demo.prefs.gearView=="best")
assert(demo.prefs.minimapAngle==db.prefs.minimapAngle)
mapButton.scripts.OnClick(mapButton,"RightButton")
option("minimap") closeOptions()
assert(not mapButton.shown and not db.prefs.hideMinimap)
assert(demo.chars["demo-12"].name=="Zephyr" and A.GetPlan(demo.chars["demo-12"]).sockets.jewelbinders==1)
local example=A.GetPlan(demo.chars["demo-1"])
assert(example.heraldry.buy==6 and example.conquest.cost==1050 and example.conquest.net==625)
assert(example.owned==example.slots and example.finished==example.targets-1)
assert(example.sockets.socketed==2 and example.sockets.empty==2 and example.sockets.buy==0)
assert(example.sockets.gems==3 and example.sockets.gemUnknown==0)
assert(example.rows[2].socket=="gem" and example.rows[11].socket=="gem" and example.rows[12].socket=="empty")
assert(A.SocketTip(example):find("Ring 2   1 gem needed",1,true))
assert(A.RatedDebug():find("2v2=false",1,true))
local function gearRow(y,expectedCount)
    local cells={}
    for _,b in ipairs(ui.pool) do
        if b.y==y+ui.inset then
            local prior=cells[#cells]
            assert(not prior or prior.x+prior.w<=b.x,"Gear column overlap")
            cells[#cells+1]=b
        end
    end
    assert(#cells==(expectedCount or (A.db.prefs.gearView=="best" and 8 or 7)),"Missing Gear column")
    return cells
end
local function plainText(b)
    return (b.label.value:gsub("|cff%x%x%x%x%x%x",""):gsub("|r",""))
end
do
    local function checkPrice(currency,price,row,expected)
        local label=A.NextPurchaseLabel({slot=16,currency=currency,cost=price,row=row})
        assert(plainText({label={value=label}})=="Next: Main hand "..expected)
        assert(not label:find("|cff"..A.Colors.gold,1,true))
    end
    checkPrice("honor",1750,{},"1750 Honor")
    checkPrice("bloody",875,{},"875 BT")
    checkPrice("conquest",0,{credit=875,tokens=1},"1 token")
    checkPrice("conquest",0,{credit=1750,tokens=2},"2 tokens")
end
local function checkStatusColor(cell,expected)
    local color=assert(cell.fill.color)
    local r,g,b=color:match("([^,]+),([^,]+),([^,]+)")
    r,g,b=tonumber(r),tonumber(g),tonumber(b)
    if expected=="green" then assert(g>r and g>b)
    elseif expected=="red" then assert(r>2*g and r>2*b)
    elseif expected=="yellow" then assert(r>=g and g>r*.7 and g>2*b)
    else error("Unexpected status colour") end
    assert(cell.label.value=="|cffffffff"..plainText(cell).."|r","Status cell must have white text")
    if ui.theme=="Blizzard" then assert(cell.fill.tint=="1,1,1,1" and cell.highlight.alpha<=.1) end
    return color
end
local function checkGearLevels(width)
    local compact=width<922
    local headers,head=gearRow(131),gearRow(155)
    local best=demo.prefs.gearView=="best"
    local level=best and 4 or 3
    local labels={}
    for i,b in ipairs(headers) do labels[i]=plainText(b) end
    local itemHeaders=best and "Best owned,Equipped" or "Equipped"
    local levelHeader=compact and "iLvl" or "iLvl / PvP"
    assert(table.concat(labels,",")=="Slot,"..itemHeaders..","..levelHeader..",Target,Cost,Enchant,Socket")
    assert(headers[1].tip:find("Equipped gear",1,true))
    assert(plainText(head[level+1])=="Keep" and plainText(head[level+2])=="Ready")
    assert(head[level+1].tip():find("Conquest target met",1,true))
    assert(plainText(head[level+3])=="Enchanted" and plainText(head[level+4])=="Gemmed")
    assert(head[level+3].tip():find("Permanent enchant applied",1,true))
    if best then assert(plainText(head[3])=="Yes" and head[3].tip():find("Equipped in Head",1,true)) end
    local neck=gearRow(155+23)
    assert(plainText(neck[level+3])=="-" and not neck[level+3].tip)
    assert(find("Weapons").tip:find("Auto (Dual 2H)",1,true))
    local enchant=gearRow(155+4*23)[level+3]
    assert(plainText(enchant)=="Missing")
    local red=checkStatusColor(enchant,"red")
    assert(head[level+3].fill.color~=red and neck[level+3].fill.color~=red)
    local socket=gearRow(155+5*23)[level+4]
    assert(plainText(socket)=="Unsocketed")
    local yellow=checkStatusColor(socket,"yellow")
    assert(head[level+4].fill.color~=yellow and head[level+4].fill.color~=red)
    local green=checkStatusColor(head[1],"green")
    assert(head[1].tip():find("Complete for this target",1,true))
    assert(head[2].fill.color~=green and head[1].action,"Slot status should not tint the item name")
    local chest=gearRow(155+4*23)[1]
    checkStatusColor(chest,"yellow")
    assert(chest.tip():find("Missing enchant",1,true))
    local wrists=gearRow(155+5*23)[1]
    checkStatusColor(wrists,"yellow")
    assert(wrists.tip():find("1 gem",1,true))
    assert(plainText(head[level])==(compact and "321" or "321 / 344"))
    assert(head[level].tip():find("Item level: 321",1,true) and head[level].tip():find("PvP scaling: 344",1,true))
    assert(find("PvP iLvl 344").tip():find("Equipped: 321.00",1,true))
    -- Only seven rows fit at minimum height with Blizzard's title bar.
    local function slotCell(index) return gearRow(155+(index-1-ui.offset)*23)[1] end
    ui:Scroll(-1)
    local waist=slotCell(8)
    checkStatusColor(waist,"yellow")
    assert(waist.tip():find("socket and gem",1,true))
    local missing=gearRow(155+(7-ui.offset)*23)[level+4]
    assert(plainText(missing)=="Missing")
    checkStatusColor(missing,"red")
    ui:Scroll(-10)
    checkStatusColor(slotCell(11),"green")
    checkStatusColor(slotCell(12),"yellow")
    checkStatusColor(slotCell(15),"red")
    local main=gearRow(155+(14-ui.offset)*23)
    assert(plainText(main[level+1])=="Crafted" and plainText(main[level+3])=="Enchanted")
    checkStatusColor(slotCell(16),"green")
    ui:Scroll(10)
end
for _,theme in ipairs({"PvPAT","EllesmereUI","Blizzard"}) do
    demo.prefs.theme=theme
    -- Check the narrow-control and logo transitions on both sides, including odd widths.
    for _,width in ipairs({652,811,812,1090,1091,1092}) do
        ui.frame:SetSize(width,530)
        ui:Switch("Activities")
        check()
        checkActivityButtons()
        if ui.logo and ui.logo.shown then
            assert(ui.logo.x+ui.logo.w<=find("Overview").x)
        end
    end
    for _,size in ipairs({{652,392},{972,530},{1236,600},{1750,1040}}) do
        ui.frame:SetSize(unpack(size))
        for _,view in ipairs({"Overview","Dailies","Weeklies"}) do
            demo.prefs.questTab=view=="Weeklies" and "Weeklies" or "Dailies"
            ui:Switch(view=="Overview" and view or "Activities")
            if view=="Overview" then
                local cell=find("Unranked")
                assert(cell.w>=71 and cell.tip():find("Unranked",1,true))
                assert(not pcall(find,"UR|r"))
            else
                checkActivityButtons()
            end
            if size[1]==1750 then
                local groups={}
                for _,b in ipairs(ui.pool) do
                    if b.groupTab then groups[#groups+1]=b.label.value:sub(11,-3) end
                end
                local expected={Overview="Rating,Currency,Activities",Dailies="Unrated / Random,Rated",Weeklies="Current,Previous"}
                assert(table.concat(groups,",")==expected[view])
                if view~="Overview" then checkStatusColor(find("Done|r"),"green") end
                if view=="Dailies" then
                    checkStatusColor(find("Open|r"),"yellow")
                elseif view=="Weeklies" then
                    checkStatusColor(find("Ready|r"),"yellow")
                    checkStatusColor(find("Offer|r"),"red")
                    checkStatusColor(find("4/10|r"),"red")
                    checkStatusColor(find("8/12|r"),"red")
                    local sparks=demo.chars["demo-1"].weekly.sparks
                    local cell=find("4/10|r")
                    assert(cell.x==A.WeekliesView[1].x and cell.y==95+ui.inset)
                    local color=cell.fill.color
                    for _,state in ipairs({"unavailable","unknown"}) do
                        sparks.status=state
                        ui:Draw()
                        assert(cell.fill.color~=color and (plainText(cell)=="-" or plainText(cell)=="?"))
                    end
                    sparks.status="progress"
                    ui:Draw()
                    checkStatusColor(cell,"red")
                end
            end
            for page=1,ui.pageCount do
                ui.page=page ui:Draw() check()
                ui:Scroll(-20) check()
                ui:Scroll(20)
            end
        end
        for _,row in ipairs(A.Roster(demo)) do
            ui:Switch("Gear",row.c.guid) check()
            if row.c.guid=="demo-1" then
                local target,button=find("Target 15/16"),gearPlan("Main hand",1050)
                assert(not target.action and target.x+target.w<=button.x)
                if size[1]>=922 then assert(button.x+button.w<=find("Conq Needed").x) end
                assert(button.tip:find("To earn   625 CQ",1,true))
                assert(not pcall(find,"Plan 15/16"))
                checkGearLevels(size[1])
                demo.prefs.gearView="equipped"
                ui:Draw() check() checkGearLevels(size[1])
                demo.prefs.gearView="best"
                ui:Draw() check()
            end
            if row.c.guid=="demo-12" then
                local socket=gearRow(155)[8]
                assert(plainText(socket)=="Jewelbinder" and socket.tip():find("Miasmic Jewelbinder",1,true))
                checkStatusColor(socket,"red")
            end
            ui:Scroll(-10) check()
            local offset=ui.offset
            click(gearPlan()) check() checkPopup()
            local p=ui.planPopup
            assert(ui.view=="Gear" and p.c==row.c and p.theme==theme)
            if row.c.guid=="demo-1" then
                local heading=planCell("Next: Main hand ")
                assert(plainText(heading)=="Next: Main hand 1050 CQ")
                assert(heading.label.value:find(A.Paint(A.Colors.gold,"1050 CQ"),1,true))
                assert(planCell("Conq held").label.value:find(A.Paint(A.Colors.gold,425),1,true))
                assert(heading.tip:find("Main hand  /  Crafted",1,true))
                local costCell
                for _,cell in ipairs(p.pool) do
                    if cell.shown and plainText(cell)=="1050 CQ" then costCell=cell end
                end
                assert(costCell and costCell.label.value==A.Paint(A.Colors.gold,"1050 CQ"))
                local nextItem=planCell("Conq to next item")
                assert(plainText(nextItem)=="Conq to next item   625")
                assert(nextItem.tip:find("4 Heraldry",1,true) and planCell("1050 CQ") and planCell("625 CQ"))
                assert(planCell("One purchase remaining") and not pcall(planCell,"Quick Target"))
                assert(not planCell("Main hand|r").action and not pcall(planButton,"buildOrder"))
                click(planCell("Crafted  v"))
                assert(p.menu.shown and p.menu.buttons[5].shown)
                assert(not p.menu.buttons[6] or not p.menu.buttons[6].shown)
                p:CloseMenu()
            elseif #p.list>1 then
                click(planButton("buildOrder"))
                assert(#p.draft==0 and not pcall(planButton,"Undo"))
                checkPopup()
                click(planButton("cancelOrder"))
                assert(not p.draft)
            end
            if theme=="Blizzard" then p.shell.CloseButton.scripts.OnClick()
            else click(planCell("X")) end
            assert(not p.frame.shown and ui.offset==offset and ui.guid==row.c.guid)
        end
    end
    assert(ui.theme==theme)
end
-- Click, move, reserve and complete purchases through the real controls.
do
    local alt=A.Copy(demo.chars["demo-1"])
    alt.guid,alt.name="order-test","Ordertest"
    demo.chars[alt.guid]=alt
    alt.choices={[1]={mode="craft"},[2]={mode="craft"},[16]={mode="craft"}}
    alt.currency.cq.amount=100
    local p=ui.planPopup
    local function nextItem(slot,needed)
        local title=planCell("Next: "..slot.." ")
        assert(title.tip:find(slot.."  /  Crafted",1,true))
        assert(plainText(planCell("Conq to next item"))=="Conq to next item   "..needed)
        assert(A.Purchases(alt)[1].slot==({Head=1,Neck=2,["Main hand"]=16})[slot])
        local cost=A.Purchases(alt)[1].cost
        assert(gearPlan(slot,cost) and plainText(title)=="Next: "..slot.." "..cost.." CQ")
    end
    ui:Switch("Gear",alt.guid) check()
    click(gearPlan("Head",175)) checkPopup()
    nextItem("Head",75)
    assert(planCell("Quick Target"))
    local quick=planButton("quick2")
    local x=quick.x
    click(quick)
    nextItem("Neck",0)
    assert(planCell("Funded") and planCell("3 Heraldry") and quick.x==x)
    click(planButton("Undo"))
    nextItem("Head",75)
    assert(not alt.choices.order)
    click(planButton("Weapons first"))
    nextItem("Main hand",950)
    click(planButton("Tier first"))
    nextItem("Head",75)
    assert(p.list[2].slot==16)
    click(planButton("Undo"))
    nextItem("Main hand",950)
    click(planButton("Undo"))
    nextItem("Head",75)
    click(planButton("buildOrder"))
    click(planButton("quick1"))
    assert(p.draft[1]==1 and #p.history==0 and planButton("quick1"))
    click(planButton("quick2"))
    click(planButton("quick1")) -- Removing an earlier pick renumbers the rest.
    assert(#p.draft==1 and p.draft[1]==2 and p.list[1].slot==2 and not alt.choices.order)
    click(planButton("cancelOrder"))
    assert(not p.draft and planButton("quick1") and #p.history==0)
    nextItem("Head",75)
    click(planButton("buildOrder"))
    click(planButton("quick16"))
    assert(p.draft[1]==16 and planCell("1/3 picked"))
    assert(plainText(planCell("Conq to next item"))=="Conq to next item   950")
    assert(gearPlan("Head",175) and not alt.choices.order,"Draft must not change saved purchases")
    click(planCell("Neck|r"))
    assert(#p.draft==2 and p.list[2].slot==2 and not alt.choices.order)
    click(planButton("saveOrder"))
    assert(not p.draft and p.list[1].slot==16 and p.list[2].slot==2 and p.list[3].slot==1)
    nextItem("Main hand",950)
    click(planButton("Undo"))
    assert(not alt.choices.order and p.list[1].slot==1 and #p.history==0)
    click(planButton("Weapons first"))
    click(planButton("Reset order"))
    nextItem("Head",75)
    click(planCell("Neck|r"))
    assert(p.selected==2 and not (ui.menu and ui.menu.shown))
    click(planCell("Head|r"))
    assert(not p.selected)
    nextItem("Neck",0)
    click(planCell("Down"))
    nextItem("Head",75)
    click(planCell("Up"))
    nextItem("Neck",0)
    click(planCell("Main hand|r"),"RightButton")
    nextItem("Main hand",950)
    click(planButton("Gear"))
    assert(not p.frame.shown and ui.view=="Gear" and ui.guid==alt.guid)
    click(gearPlan("Main hand",1050))
    nextItem("Main hand",950)
    click(find("Character"))
    assert(alt.perSpec)
    click(planButton("Reset order"))
    nextItem("Head",75)
    click(planButton("Undo"))
    nextItem("Main hand",950)
    click(planButton("Reset order"))
    click(find("Per spec"))
    nextItem("Main hand",950)
    assert(#p.history==0 and not demo.chars["demo-1"].choices.order and not c.choices.order)
    click(planButton("Reset order"))
    nextItem("Head",75)
    assert(not alt.choices.order and alt.choices[1].mode=="craft")

    local function drag(slot,to)
        local b=planCell(slot.."|r")
        local cursor=GetCursorPosition
        GetCursorPosition=function()
            local left=p.frame:GetLeft()
            local top=p.frame:GetTop()-p.inset-p.rowTop
            local scale=p.frame:GetEffectiveScale()
            return (left+100)*scale,(top-(to-.5)*25)*scale
        end
        b.scripts.OnMouseDown(b)
        b.scripts.OnDragStart(b)
        assert(p.drag and p.selected==b.slotID)
        b.scripts.OnEnter(b) -- No tooltip while dragging.
        b.scripts.OnLeave(b)
        p.frame.scripts.OnUpdate(p.frame,.05)
        assert(p.guide.shown==(to>0 and to<=p.visible))
        b.scripts.OnDragStop(b)
        assert(not p.drag and not p.selected and not p.guide.shown and not p.frame.scripts.OnUpdate)
        GetCursorPosition=cursor
    end
    drag("Head",0)
    nextItem("Head",75)
    drag("Main hand",1)
    nextItem("Main hand",950)
    drag("Main hand",3)
    nextItem("Head",75)
    click(planButton("quick2"))
    nextItem("Neck",0)
    click(planCell("Head|r"))
    assert(p.selected==1)
    alt.choices={}
    A.Invalidate(alt) ui:Draw() check()
    assert(not p.selected and planCell("All gear targets met") and find("Plan Complete"))
    assert(not pcall(planCell,"Conq to next item") and not quick.shown)
    -- A converted piece on an offline alt updates Gear and an open Plan
    -- together. No additional starter item or currency should be reserved.
    local boots=A.GetPlan(alt).rows[8].equipped
    boots.id,boots.name=271503,"Calamitous Echo's Volcanic Stompers"
    boots.kind,boots.pvpLevel="unknown",331
    A.UpgradeItemScaling(alt)
    A.Invalidate(alt) ui:Draw() check()
    assert(gearPlan("Feet",700) and planCell("Next: Feet ").tip:find("Feet  /  Conquest",1,true))
    ui:Scroll(-20)
    assert(find(boots.name).tip():find("Honor / Bloody Tokens equivalent",1,true))
    boots.kind,boots.pvpLevel="unknown",344
    A.UpgradeItemScaling(alt)
    A.Invalidate(alt) ui:Draw() check()
    assert(find(boots.name).tip():find("Conquest equivalent",1,true))
    assert(planCell("All gear targets met") and find("Plan Complete"))
    alt.items=nil
    A.Invalidate(alt) ui:Draw() check()
    assert(planCell("Waiting for an inventory scan") and find("Plan Pending"))
    alt.items={}
    alt.choices.setup="titan"
    A.Invalidate(alt)
    local width,height=UIParent:GetSize()
    for _,size in ipairs({{652,392},{704,550},{1236,900}}) do
        UIParent:SetSize(unpack(size))
        ui:Draw() checkPopup()
        if size[2]<600 then
            assert(p.maxOffset>0)
            p.frame.scripts.OnMouseWheel(p.frame,-20) checkPopup()
            assert(p.offset==p.maxOffset)
        end
    end
    UIParent:SetSize(width,height)
    ui:Draw()
    click(planCell("Off hand|r"),"RightButton")
    assert(p.offset==0 and A.Purchases(alt)[1].slot==17)
    assert(plainText(planCell("Conq to next item"))=="Conq to next item   0")
    assert(planCell("To earn   0 Honor"))
    assert(plainText(planCell("Next: Off hand ")):match(" Honor$"))
    click(planButton("buildOrder"))
    click(planButton("quick1"))
    click(planButton("quick2"))
    assert(#p.draft==2)
    alt.choices[2]={mode="keep"}
    A.Invalidate(alt) ui:Draw()
    assert(#p.draft==1 and p.draft[1]==1 and not pcall(planButton,"quick2"))
    click(planButton("cancelOrder"))
    local first=p.list[1].slot
    click(planCell("Honor  v"))
    assert(p.menu.shown and p.menu.buttons[2].label.value:find("Conquest",1,true))
    click(p.menu.buttons[2])
    assert(not p.menu.shown and alt.choices[first].mode=="conquest")
    assert(p.list[1].row.target=="conquest" and A.GetPlan(alt).rows[first].target=="conquest")
    ui:ClosePlan()
    ui:Switch("Overview")
    demo.chars[alt.guid]=nil
end
-- Settings are edited through real checkbox handlers. Summary columns and
-- detailed activity columns must remain independent despite similar names.
do
    local g=canvas.controls
    local hidden=demo.prefs.columns
    local function assertPage(tab,keys)
        option(tab)
        local area=g[tab=="Overview" and "overviewAll" or tab=="Activities" and "activitiesAll" or "gearAll"].parent
        assert(area.shown and not g.Blizzard.parent.shown)
        for _,key in ipairs(keys) do
            local box=assert(g[key],key)
            assert(box.parent==area and box.kind=="CheckButton" and box.checked==not hidden[key],key)
        end
    end
    ui.frame:SetSize(1236,630)
    ui:Switch("Overview")
    click(find("PvP iLvl"))
    click(find("Settings"))
    assertPage("Overview",{"o_ilvl","two","solo","three","rbg","blitz","daily","weekly","cq","bt","honor"})
    option("o_ilvl") option("weekly") option("two") option("cq")
    assert(not g.cq.checked and not g.cqBalance.enabled)
    closeOptions() check()
    assert(demo.prefs.sort=="name" and not pcall(find,"PvP iLvl") and not pcall(find,"Conq Needed"))
    assert(not pcall(find,"Weekly Activities") and find("Daily Wins"))
    demo.prefs.questTab="Dailies"
    ui:Switch("Activities")
    assert(find("PvP iLvl") and find("2v2"))
    click(find("Settings"))
    assertPage("Activities",{"a_ilvl","d_bg","d_two","w_rated","w_event"})
    for _,list in ipairs({A.Dailies,A.WeekliesView}) do
        for _,col in ipairs(list) do assert(g[col.id].parent==g.a_ilvl.parent) end
    end
    option("a_ilvl") option("d_two") option("w_rated")
    assertPage("Gear",{"g_item","g_wearing","g_level","g_target","g_cost","g_enchant","g_socket"})
    assert(g.gearBest.value:find("|cff",1,true) and g.g_wearing.enabled)
    option("gearEquipped")
    assert(not g.g_wearing.enabled)
    assert(A.Database({version=2,prefs=A.Copy(demo.prefs)}).prefs.gearView=="equipped")
    option("gearBest") option("g_wearing") option("g_cost") option("g_enchant")
    option("gearEquipped") option("gearBest")
    assert(not g.g_wearing.checked and g.g_wearing.enabled)
    closeOptions() check()
    assert(not pcall(find,"PvP iLvl") and not pcall(find,"2v2") and find("3v3"))
    click(find("Weekly Activities"))
    assert(not pcall(find,"Enshrouded: Rated") and find("Enshrouded: Unrated") and find("Previous|r"))
    local prefs=A.Database({version=2,prefs=A.Copy(demo.prefs)}).prefs
    assert(prefs.columns.w_rated and prefs.columns.cq and prefs.columns.g_wearing and prefs.gearView=="best")

    ui:Switch("Gear","demo-1") check()
    local head,data=gearRow(131,5),gearRow(155,5)
    for j,title in ipairs({"Slot","Best owned","iLvl / PvP","Target","Socket"}) do
        assert(plainText(head[j])==title and head[j].x==data[j].x and head[j].w==data[j].w)
    end
    assert(plainText(data[4])=="Keep" and plainText(data[5])=="Gemmed")
    click(find("Settings"))
    option("g_item") option("g_level") option("g_target") option("g_socket")
    closeOptions() check()
    local only=gearRow(155,1)[1]
    assert(only.w==ui.w-23 and only.action and plainText(only)=="Head")
    click(find("Settings"))
    option("gearAll")
    assert(hidden.cq and hidden.w_rated and hidden.o_ilvl and hidden.a_ilvl)
    for _,col in ipairs(A.GearColumns) do assert(g[col.id].checked and not hidden[col.id]) end
    option("gearEquipped")
    closeOptions() check()
    checkGearLevels(1236)

    click(find("Settings"))
    option("Overview") option("overviewAll")
    assert(hidden.w_rated and hidden.d_two and not hidden.two and demo.prefs.needed.cq)
    option("Activities") option("activitiesAll")
    assert(g.d_two.checked and g.w_rated.checked and not hidden.a_ilvl)
    option("Overview")
    for _,col in ipairs(A.Overview) do option(col.id) end
    option("o_ilvl")
    closeOptions()
    ui:Switch("Overview") check()
    assert(ui.pageCount==1 and find("Character").w==ui.w-23)
    click(find("Settings")) option("overviewAll") closeOptions() check()
    assert(find("Conq Needed") and find("Weekly Activities") and find("PvP iLvl"))
    assert(not db.prefs.columns.g_cost and not db.prefs.columns.w_rated)
end

-- Same item level, separate socket currencies. The check controls the
-- shopping list, while hiding a column only affects the table.
do
    local alt=A.Copy(demo.chars["demo-1"])
    alt.guid,alt.name="pve-check","Sockettest"
    demo.chars[alt.guid]=alt
    local head=A.GetPlan(alt).rows[1].equipped
    head.socket,head.socketCount,head.gemCount,head.originalID="pve",0,0,268242
    alt.stock.setting=0
    A.Invalidate(alt)
    ui:Switch("Gear",alt.guid) check()
    local plan=A.GetPlan(alt)
    assert(plan.checkSockets and plan.sockets.jewelbinders==1 and plan.sockets.honor==5000)
    assert(plan.sockets.buy==1 and plan.reagent.need==3)
    local row=gearRow(155)
    checkStatusColor(row[1],"yellow")
    checkStatusColor(row[7],"red")
    assert(plainText(row[7])=="Jewelbinder" and row[7].tip():find("Miasmic Jewelbinder",1,true))
    assert(row[2].tip():find("Catalyst source   Item 268242",1,true))
    assert(find("1 Miasmic Jewelbinder") and A.SocketTip(plan):find("Head   Miasmic Jewelbinder",1,true))
    assert(gearRow(155+7*23)[7].tip():find("Venomous Jeweler's Setting",1,true))
    click(find("Settings")) option("Gear")
    assert(canvas.controls.checkSockets.checked and canvas.controls.g_socket.checked)
    option("g_socket")
    assert(A.GetPlan(alt)==plan)
    option("checkSockets") option("gearAll") option("gearBest")
    assert(not canvas.controls.checkSockets.checked and canvas.controls.g_socket.checked)
    assert(not A.Database({version=3,prefs=A.Copy(demo.prefs)}).prefs.checkSockets)
    closeOptions() check()
    local disabled=A.GetPlan(alt)
    assert(disabled~=plan and not disabled.checkSockets and disabled.sockets.honor==0)
    assert(plainText(gearRow(155)[8])=="-" and not pcall(find,"Jewelbinder"))
    assert(not gearRow(155)[2].tip():find("Jewelbinder") and find("Unsocketed"))
    checkStatusColor(gearRow(155)[1],"green")
    click(find("Settings")) option("checkSockets") closeOptions() check()
    assert(A.GetPlan(alt).sockets.jewelbinders==1 and plainText(gearRow(155)[8])=="Jewelbinder")
    ui.frame:SetSize(652,392) check()
    assert(find("1 Jewelbinder"))
    ui.frame:SetSize(1236,630)
    click(find("Settings")) option("gearEquipped") closeOptions()
    ui:Switch("Overview")
    demo.chars[alt.guid]=nil
end

-- Follow Votive's old helm through settings, target changes and an inventory
-- refresh. The account-wide preference must reach cached, offline plans too.
do
    local alt,other=demo.chars["demo-3"],demo.chars["demo-1"]
    local original,cached=A.GetPlan(alt),A.GetPlan(other)
    local function head(target,cost)
        local row=gearRow(155)
        assert(plainText(row[4])==target and plainText(row[5])==cost)
        return row
    end
    ui:Switch("Gear",alt.guid) check()
    assert(head("Honor","875 Honor")[4].tip():find("switches to Conquest",1,true))
    assert(find("Conq Needed").tip():find("Head   875 CQ   after Honor",1,true))
    assert(find("Honor Needed").tip():find("Head   875 Honor",1,true))
    click(find("Settings")) option("Gear")
    local g=canvas.controls
    assert(g.honorFirst.checked and g.honorFirst.parent==g.gearBest.parent)
    option("honorFirst") option("gearAll")
    assert(not g.honorFirst.checked and not demo.prefs.honorFirst and db.prefs.honorFirst)
    assert(not A.Database({version=2,prefs=A.Copy(demo.prefs)}).prefs.honorFirst)
    closeOptions() check()
    head("Conquest","875 CQ")
    local direct=A.GetPlan(alt)
    assert(direct.conquest.net==original.conquest.net and direct.honor.gross==original.honor.gross-875)
    assert(A.GetPlan(other)~=cached and not A.GetPlan(other).honorFirst)
    assert(not find("Conq Needed").tip():find("after Honor",1,true))
    click(find("Settings")) option("honorFirst") closeOptions() check()
    local row=head("Honor","875 Honor")
    click(row[4]) click(ui.menu.buttons[3])
    head("Crafted","5 Heraldry")
    assert(alt.choices[1].mode=="craft")
    click(row[4],"RightButton")
    click(head("Honor","875 Honor")[5])
    ui.menu.input:SetText("710") click(ui.menu.save)
    head("Honor","710 Honor")
    assert(alt.choices[1].honorCost==710 and not alt.choices[1].mode)
    assert(A.GetPlan(alt).conquest.net==original.conquest.net)
    local purchased={uid="starter",loc="bag",slot=1,kind="honor",name="Starter helm",socket="none"}
    alt.items[#alt.items+1]=purchased
    A.Invalidate(alt) ui:Draw() check()
    head("Conquest","875 CQ")
    assert(not find("Honor Needed").tip():find("Head   ",1,true))
    assert(A.GetPlan(alt).honor.gross==direct.honor.gross)
    click(row[4]) click(ui.menu.buttons[5])
    head("Honor","710 Honor")
    assert(alt.choices[1].mode=="honor" and alt.choices[1].replace.starter)
    local spare=A.Copy(purchased)
    spare.uid="new-honor-helm"
    alt.items[#alt.items+1]=spare
    A.Invalidate(alt) ui:Draw()
    head("Keep","Ready")
    table.remove(alt.items)
    A.Invalidate(alt) ui:Draw()
    head("Honor","710 Honor")
    click(row[4],"RightButton")
    head("Conquest","875 CQ")
    purchased.kind="conquest"
    A.Invalidate(alt) ui:Draw()
    assert(head("Keep","Ready")[4].tip():find("Conquest target met   /   Bags",1,true))
    assert(A.GetPlan(alt).conquest.gross==original.conquest.gross-875)
    table.remove(alt.items)
    A.Invalidate(alt) ui:Draw()
    assert(not alt.choices[1])
    head("Honor","875 Honor")
end

-- A different best-owned instance must show its own level. An older
-- snapshot without an item level must never inherit the active alt's level.
local cinder=demo.chars["demo-1"]
local stored=cinder.items[#cinder.items]
assert(stored.loc=="bank" and stored.slot==15)
cinder.choices[15]={mode="keep",pin=stored.uid}
A.Invalidate(cinder)
local function gearView(view)
    click(find("Settings"))
    option("Gear")
    local g=canvas.controls
    assert(g.g_target.parent==g.gearBest.parent and g.g_cost.parent==g.gearBest.parent)
    assert(g.gearEquipped.parent.shown and not g.Blizzard.parent.shown and not g.cqBalance.parent.shown)
    assert(g.gearEquipped.x+g.gearEquipped.w<=g.gearBest.x)
    option(view=="best" and "gearBest" or "gearEquipped")
    assert(demo.prefs.gearView==view and db.prefs.gearView=="best")
    assert(g.g_wearing.enabled==(view=="best"))
    assert((view=="best" and g.gearBest or g.gearEquipped).value:find("|cff",1,true))
    closeOptions() check()
end
for _,w in ipairs({921,922,1236}) do
    ui.frame:SetSize(w,630)
    ui:Switch("Gear",cinder.guid) check()
    gearView("equipped")
    checkGearLevels(w)
    local cloak=gearRow(155+3*23)
    checkStatusColor(cloak[1],"red")
    assert(cloak[1].tip():find("in the bank",1,true))
    assert(plainText(cloak[3]):find("318",1,true) and plainText(cloak[2]):find("Gladiator",1,true))
    local plan=A.GetPlan(cinder)
    gearView("best")
    assert(A.GetPlan(cinder)==plan,"Display preference must not change the plan")
    checkGearLevels(w)
    cloak=gearRow(155+3*23)
    checkStatusColor(cloak[1],"red")
    assert(plainText(cloak[2]):find("Infused",1,true) and plainText(cloak[3])=="No")
    assert(plainText(cloak[4]):find("322",1,true) and cloak[4].tip():find("Bank",1,true))
    assert(plainText(cloak[5])=="Keep")
end
local savedLevel=stored.ilvl
stored.ilvl=nil
ui:Draw()
local missingLevel=gearRow(155+3*23)[4]
assert(plainText(missingLevel)=="? / 344" and missingLevel.tip():find("Reopen",1,true))
stored.ilvl=savedLevel
cinder.choices[15]=nil
-- An inferred Crafted target can be priced in Heraldry. It must not inherit
-- a Conquest override, or apply the Heraldry count as CQ later.
local wornCloak=A.GetPlan(cinder).rows[15].equipped
wornCloak.kind="craft"
cinder.choices[15]={cost=525}
A.Invalidate(cinder) ui:Draw()
local craftedRow=gearRow(155+3*23)
assert(plainText(craftedRow[5])=="Keep" and craftedRow[5].tip():find("Crafted target met",1,true))
click(craftedRow[6])
assert(ui.menu.input:GetText()=="")
ui.menu.input:SetText("4") click(ui.menu.save)
wornCloak.kind="conquest" stored.kind="honor"
A.Invalidate(cinder) ui:Draw()
assert(A.GetPlan(cinder).rows[15].cost=="craft" and A.GetPlan(cinder).rows[15].price==4)
click(craftedRow[5])
assert(ui.menu.shown)
click(craftedRow[5],"RightButton")
assert(not ui.menu.shown and cinder.choices[15]==nil)
stored.kind="craft"
-- The alternate ring has its own level, enchant and sockets. The slot and
-- totals must still use the currently equipped copy in both views.
local spare=cinder.items[#cinder.items-1]
assert(spare.loc=="bag" and spare.slot==11)
spare.enchantID,spare.socket,spare.socketCount,spare.gemCount=0,"empty",2,1
cinder.choices[11]={mode="keep",pin=spare.uid}
A.Invalidate(cinder)
ui:Draw() check()
local ring=gearRow(155+10*23)
assert(plainText(ring[3])=="No" and plainText(ring[7])=="Missing" and plainText(ring[8])=="1/2 gemmed")
assert(ring[8].tip():find("1 gem needed",1,true) and A.GetPlan(cinder).sockets.empty==2)
checkStatusColor(ring[1],"red")
checkStatusColor(ring[7],"red")
checkStatusColor(ring[8],"yellow")
spare.gemCount=0
A.Invalidate(cinder) ui:Draw()
ring=gearRow(155+10*23)
assert(plainText(ring[8])=="Unsocketed" and ring[8].tip():find("2 gems needed",1,true))
checkStatusColor(ring[8],"yellow")
spare.gemCount=1
A.Invalidate(cinder)
gearView("equipped")
ring=gearRow(155+10*23)
assert(plainText(ring[6])=="Enchanted" and plainText(ring[7])=="Gemmed")
checkStatusColor(ring[1],"red")
cinder.choices[11]=nil
A.Invalidate(cinder)
ui.frame:SetSize(1750,1040)
demo.prefs.theme="EllesmereUI"
enabled=false
ui:Draw()
assert(ui.theme=="Blizzard")
demo.prefs.theme="Blizzard"
enabled=true
ui:Switch("Overview")
local weeklyHeader=find("Weekly Activities")
local seenCarryover,seenMeter=false,false
for _,b in ipairs(ui.pool) do
    if b.x==weeklyHeader.x and type(b.tip)=="function" and b.tip():find("Previous  /",1,true) then
        seenCarryover=true
    end
    if b.meter and b.meter.shown and b.meter.texture then seenMeter=true end
end
assert(seenCarryover and seenMeter)
click(find("PvP iLvl"))
assert(find("PvP iLvl").arrow.shown)
click(find("PvP iLvl"))
assert(not demo.prefs.desc and find("PvP iLvl").arrow.rotation==math.pi)
click(find("PvP iLvl"))
local sorted=A.Roster(demo)
assert(sorted[1].c.pinned and sorted[3].c.ilvlPvp>=sorted[4].c.ilvlPvp)
click(find("Character"))
click(find("Settings"))
option("Overview")
assert(canvas.controls.cqBalance.parent.shown and not canvas.controls.Blizzard.parent.shown)
option("cqBalance") option("honorNeeded") option("bt")
assert(not canvas.controls.bt.checked and not canvas.controls.btNeeded.enabled)
closeOptions() check()
assert(find("Honor Needed") and not pcall(find,"Conq Needed") and not pcall(find,"|T987001:"))
click(find("Settings"))
option("bt") option("btNeeded") option("honor") option("cqNeeded")
option("two")
closeOptions() check()
assert(find("BT Needed") and find("Conq Needed") and not pcall(find,"Honor Needed"))
assert(demo.prefs.columns.two)
click(find("Cinder"),"RightButton")
assert(not pcall(find,"Unpin",true))
click(find("Remove from favourites",true))
assert(not demo.chars["demo-1"].pinned and A.Roster(demo)[1].c.name=="Icicle")
click(find("Cinder"),"RightButton")
assert(not pcall(find,"Pin to top",true))
click(find("Add to favourites",true))
assert(demo.chars["demo-1"].pinned and A.Roster(demo)[1].c.name=="Cinder")
click(find("Cinder"),"RightButton")
click(find("Hide from",true))
assert(#A.Roster(demo)==23)
click(find("Settings")) option("General") option("restore") closeOptions()
assert(#A.Roster(demo)==24)
click(find("Activities"))
click(find("Weekly Activities"))
assert(demo.prefs.questTab=="Weeklies")
assert(find("Sparks") and #A.WeekliesView==5 and find("Enshrouded: Rated") and not pcall(find,"Bonus Event"))
assert(find("Current|r") and find("Previous|r") and find("8/12").tip():find("Excluded from current week",1,true))
local previousHeader
for _,b in ipairs(ui.pool) do
    if b.label.value:find("Enshrouded: Rated",1,true) and b.tip:find("Previous",1,true) then previousHeader=b end
end
click(previousHeader)
assert(demo.prefs.sort=="p_rated")
local totals=A.Roster(demo)[1].weekly
for _,row in ipairs(A.Roster(demo)) do row.c.previousWeekly=nil end
ui:Draw()
assert(find("Current|r") and not pcall(find,"Previous|r") and demo.prefs.sort=="name")
local refreshed=A.Roster(demo)[1].weekly
assert(totals.done==refreshed.done and totals.total==refreshed.total)
local carrier=demo.chars["demo-1"]
carrier.previousWeekly={event={status="ready",id=93593,pending=true}}
ui:Draw()
assert(find("Previous|r") and find("Bonus Event").tip:find("Previous",1,true))
demo.prefs.columns.w_event=true
ui:Draw()
assert(not pcall(find,"Previous|r") and not pcall(find,"Bonus Event"))
demo.prefs.columns.w_event=nil
carrier.hidden=true
ui:Draw()
assert(not pcall(find,"Previous|r"))
carrier.hidden,carrier.previousWeekly=nil,nil
local sample=carrier.weekly
sample.event={status="offered",id=93593}
ui:Draw()
assert(find("Bonus Event"))
sample.event=nil
ui:Draw()
assert(not pcall(find,"Bonus Event"))
click(find("Daily Wins"))
assert(demo.prefs.questTab=="Dailies")
assert(find("Unrated / Random") and find("Rated") and #A.Dailies==9)
assert(not pcall(find,"Age") and not pcall(find,"Hidden"))
local first=A.Roster(demo)[1].c
local auto=first.daily.bg
for _,b in ipairs(ui.pool) do
    if b.shown and b.y==95+ui.inset and b.x==A.Dailies[1].x then click(b) break end
end
click(find("Mark reward",true))
assert(first.daily.bg.manual and not c.daily.bg.manual)
local manualCell=find("Done*|r")
checkStatusColor(manualCell,"green")
click(manualCell)
click(find("Mark available",true))
assert(plainText(manualCell)=="Open*")
checkStatusColor(manualCell,"yellow")
click(manualCell)
click(find("Use automatic tracking",true))
assert(first.daily.bg==auto)
checkStatusColor(manualCell,"green")
click(find("Cinder")) check()
local alt=demo.chars["demo-1"]
click(find("Weapons"))
assert(plainText(ui.menu.title)=="Weapons")
click(find("Two-hand",true))
assert(find("Weapons").tip=="Weapons\nCurrent setting: Two-hand")
click(find("Weapons"))
click(find("Auto",true))
assert(find("Weapons").tip=="Weapons\nCurrent setting: Auto (Dual 2H)")
local function chooseHead(index)
    click(gearRow(155)[4])
    for n,label in ipairs({"Keep","Conquest","Crafted","Bloody Tokens","Honor"}) do
        local b=ui.menu.buttons[n]
        assert(b.shown and plainText(b):gsub('^%[.-%]%s*','')==label,plainText(b))
    end
    assert(not ui.menu.buttons[6] or not ui.menu.buttons[6].shown)
    click(ui.menu.buttons[index])
end
chooseHead(3)
assert(alt.choices[1].mode=="craft" and plainText(gearRow(155)[4])=="Crafted")
checkStatusColor(find("Head|r"),"red")
click(gearRow(155)[5])
ui.menu.input:SetText("12")
click(ui.menu.save)
assert(A.GetPlan(alt).rows[1].price==12)
chooseHead(4)
assert(plainText(gearRow(155)[4])=="Bloody Tokens" and plainText(gearRow(155)[5])=="875 BT")
chooseHead(5)
assert(plainText(gearRow(155)[4])=="Honor" and plainText(gearRow(155)[5])=="875 Honor")
assert(A.WalletTip("Honor",A.GetPlan(alt),"honor"):find("Head   875 Honor",1,true))
assert(A.SocketTip(A.GetPlan(alt)):find("0 Honor for settings only",1,true))
click(gearRow(155)[4],"RightButton")
assert(plainText(gearRow(155)[4])=="Keep" and not alt.choices[1])
click(gearRow(155)[4])
assert(plainText(ui.menu.buttons[1]):find("[x]",1,true))
assert(ui.menu.buttons[2].tip:find("new piece",1,true))
click(ui.menu.buttons[2])
assert(alt.choices[1].replace[A.GetPlan(alt).rows[1].equipped.uid])
assert(plainText(gearRow(155)[4])=="Conquest" and plainText(gearRow(155)[5])=="875 CQ")
assert(A.Purchases(alt)[1].slot==1)
chooseHead(2)
assert(alt.choices[1].replace and plainText(gearRow(155)[5])=="875 CQ")
do
    local replacement=A.Copy(A.GetPlan(alt).rows[1].equipped)
    replacement.uid,replacement.loc="bought-again","bag"
    alt.items[#alt.items+1]=replacement
    A.Invalidate(alt) ui:Draw()
    assert(plainText(gearRow(155)[4])=="Keep" and plainText(gearRow(155)[5])=="Ready")
    assert(A.Purchases(alt)[1].slot~=1 and A.GetPlan(alt).rows[1].best==replacement)
    chooseHead(1)
    assert(alt.choices[1].mode=="conquest","Keep on an already met goal should preserve it")
    chooseHead(2)
    assert(alt.choices[1].replace[replacement.uid] and plainText(gearRow(155)[5])=="875 CQ")
    table.remove(alt.items)
    A.Invalidate(alt) ui:Draw()
end
chooseHead(1)
assert(plainText(gearRow(155)[4])=="Keep" and not alt.choices[1].replace)
click(gearRow(155)[4],"RightButton")
assert(not alt.choices[1] and plainText(gearRow(155)[4])=="Keep")
local slot=find("Head|r")
local ready=checkStatusColor(slot,"green")
alt.choices[1]={mode="ignore"} -- Preserve a legacy plan until the player changes it.
A.Invalidate(alt) ui:Draw()
assert(slot.fill.color~=ready and slot.tip():find("Ignored",1,true))
click(slot,"RightButton")
checkStatusColor(slot,"green")
click(find("Character"))
assert(alt.perSpec and A.Choices(alt)~=alt.choices)
assert(not find("Gemmed").action and find("3/5 gems") and find("Armour 2/3 socketed"))
assert(find("Unsocketed").tip():find("1 gem needed",1,true))
click(find("Gladiator's Crown"))
assert(not pcall(find,"Type:",true) and not pcall(find,"Socket:",true))
click(find("Pin this piece",true))
assert(A.Choices(alt)[1].pin==A.GetPlan(alt).rows[1].equipped.uid)
click(find("Gladiator's Crown"))
click(find("Unpin and reset target",true))
assert(not A.Choices(alt)[1] and A.GetPlan(alt).rows[1].socket=="gem")
ui:Switch("Gear","demo-2")
checkStatusColor(gearRow(155+23)[1],"yellow")
checkStatusColor(find("1/2 gemmed"),"yellow")
assert(not find("1/2 gemmed").action and find("1/2 gemmed").tip():find("1 gem needed",1,true))
A.Command("debug")
A.Command("demo")
assert(mapButton.shown and math.abs(mapButton.mapX-104/math.sqrt(2))<.001)
assert(A.db==db and next(c.choices)==nil and not db.prefs.columns.two and #A.Roster(db)==1)
A.Manual(c,"bg","done")
now=now+22
for _,t in ipairs(timers) do if t[1]==21 then t[2]() break end end
flush()
assert(not c.daily.bg.manual and c.dailyReset>now)
c.choices[1]={mode="craft"}
season=3
event("PLAYER_ENTERING_WORLD") flush()
assert(c.stale and db.unsupported and c.season=="11:2")
local fresh=A.Visit(db,c.guid,db.season)
assert(fresh.archive.season=="11:2" and fresh.review and fresh.choices[1].mode=="craft")
assert(not fresh.items and not fresh.ratings and not fresh.archive.archive)
-- Boot the minimap module again from a saved profile with the icon hidden.
local saved=A.Copy(db)
saved.prefs.hideMinimap=true
local reload={db=A.Database(saved)}
assert(loadfile("src/Minimap.lua"))("PvPAltTracker",reload)
reload.UpdateMinimap()
local restored=PvPAltTrackerMinimapButton
assert(restored~=mapButton and not restored.shown)
reload.db.prefs.hideMinimap=nil
reload.UpdateMinimap()
assert(restored.shown and math.abs(restored.mapX-mapButton.mapX)<.001)
restored.scripts.OnDragStart()
restored:Hide()
assert(not restored.scripts.OnUpdate)
output("Integration OK: TOC, events, combat, minimap controls and reload, retries, reset, season archive, demo isolation, all views across three themes and four sizes, activity and gear colours, hover layering and cleanup, both gear views, five targets, Keep and repeat purchases, enchants, gear item levels, /pvat plan, vendor sessions, draft orders, presets, target editing and next-item costs, passive group tabs, activity breakpoints, previous columns, per-view column settings, favourites")
