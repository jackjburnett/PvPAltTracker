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
    if point=="CENTER" and x==Minimap then self.mapX,self.mapY=dx,dy end
    if point=="TOPLEFT" then
        self.leftOffset=type(x)=="number" and x or dx or 0
    end
    if type(x)=="number" then self.x,self.y=x,-y end
end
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
    assert(not A.UI.frame and not canvas.shown)
    combat=false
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
local function checkActivityButtons()
    local main=find("Overview")
    local daily,weekly=find("Daily Wins"),find("Weekly Activities")
    assert(daily.y==main.y and weekly.y==main.y,"Activity buttons should share the top row")
    assert(daily.x+daily.w<=weekly.x,"Daily Wins should precede Weekly Activities")
    local midpoint=(daily.x+weekly.x+weekly.w)/2
    assert(math.abs(midpoint-ui.w/2)<=2,"Activity controls should be centred")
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
assert(demo.prefs.gearView=="best")
assert(demo.prefs.minimapAngle==db.prefs.minimapAngle)
mapButton.scripts.OnClick(mapButton,"RightButton")
option("minimap") closeOptions()
assert(not mapButton.shown and not db.prefs.hideMinimap)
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
    assert(plainText(head[level+1])=="Conquest" and plainText(head[level+2])=="Ready")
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
    for _,width in ipairs({811,812,1090,1091,1092}) do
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
                checkGearLevels(size[1])
                demo.prefs.gearView="equipped"
                ui:Draw() check() checkGearLevels(size[1])
                demo.prefs.gearView="best"
                ui:Draw() check()
            end
            ui:Scroll(-10) check()
        end
    end
    assert(ui.theme==theme)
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
    assert(plainText(data[4])=="Conquest" and plainText(data[5])=="Gemmed")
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
    head("Honor","Ready")
    assert(alt.choices[1].mode=="honor")
    click(row[4],"RightButton")
    head("Conquest","875 CQ")
    purchased.kind="conquest"
    A.Invalidate(alt) ui:Draw()
    head("Conquest","Ready")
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
assert(plainText(craftedRow[5])=="Crafted")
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
    for n,label in ipairs({"Keep","Conquest","Crafted","Bloody Tokens","Honor","Conq Replacement"}) do
        local b=ui.menu.buttons[n]
        assert(b.shown and plainText(b):gsub('^%[.-%]%s*','')==label,plainText(b))
    end
    assert(not ui.menu.buttons[7] or not ui.menu.buttons[7].shown)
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
chooseHead(6)
assert(alt.choices[1].replace[A.GetPlan(alt).rows[1].equipped.uid])
assert(plainText(gearRow(155)[4])=="Conq Replacement" and plainText(gearRow(155)[5])=="875 CQ")
chooseHead(2)
assert(not alt.choices[1].replace and plainText(gearRow(155)[5])=="Ready")
chooseHead(1)
assert(plainText(gearRow(155)[4])=="Keep")
click(gearRow(155)[4],"RightButton")
assert(not alt.choices[1] and plainText(gearRow(155)[4])=="Conquest")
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
output("Integration OK: TOC, events, combat, minimap controls and reload, retries, reset, season archive, demo isolation, all views across three themes and four sizes, activity and gear colours, hover layering and cleanup, both gear views, six targets, enchants, gear item levels, passive group tabs, activity breakpoints, previous columns, per-view column settings, favourites")
