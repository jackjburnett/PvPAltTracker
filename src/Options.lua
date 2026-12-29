local _,A=...
local UI=A.UI
local panel,category
local page="General"
local controls={}
local refreshers={}
local function refresh()
    for _,fn in ipairs(refreshers) do fn() end
end
local function changed()
    local f=A.db.prefs
    if f.columns[f.sort] then f.sort,f.desc="name",false end
    UI.page,UI.offset=1,0
    refresh()
    UI:Draw()
end
local function label(parent,text,x,y,font)
    local l=parent:CreateFontString(nil,"ARTWORK",font or "GameFontNormal")
    l:SetPoint("TOPLEFT",x,-y)
    l:SetText(text)
    return l
end
local function push(parent,id,text,x,y,w,click,isSelected)
    local b=CreateFrame("Button",nil,parent,"UIPanelButtonTemplate")
    controls[id]=b
    b:SetPoint("TOPLEFT",x,-y)
    b:SetSize(w,26)
    b:SetText(text)
    b:SetScript("OnClick",function()
        click()
        changed()
    end)
    if isSelected then
        refreshers[#refreshers+1]=function()
            local active=not not isSelected()
            b:SetButtonState(active and "PUSHED" or "NORMAL",active)
            b:SetText(active and A.Paint("fff3b5",text) or text)
        end
    end
    return b
end
local function navigation(name,index)
    local b=CreateFrame("Button",nil,panel)
    controls[name]=b
    b:SetPoint("TOPLEFT",11,-60-(index-1)*34)
    b:SetSize(139,32)
    local plate=b:CreateTexture(nil,"BACKGROUND")
    plate:SetAllPoints()
    local bar=b:CreateTexture(nil,"BORDER")
    bar:SetPoint("TOPLEFT",0,0)
    bar:SetSize(3,32)
    bar:SetColorTexture(1,.76,.25,1)
    local hover=b:CreateTexture(nil,"HIGHLIGHT")
    hover:SetAllPoints()
    hover:SetColorTexture(1,.82,.45,.12)
    local text=label(b,name,12,9,"GameFontHighlight")
    b:SetScript("OnClick",function()
        page=name
        refresh()
    end)
    refreshers[#refreshers+1]=function()
        if page==name then
            plate:SetColorTexture(.45,.30,.09,.55)
            bar:Show()
            text:SetText(A.Paint(A.Colors.gold,name))
        else
            plate:SetColorTexture(0,0,0,.15)
            bar:Hide()
            text:SetText(name)
        end
    end
end
local function checkbox(parent,id,text,title,x,y,width)
    local b=CreateFrame("CheckButton",nil,parent,"UICheckButtonTemplate")
    controls[id]=b
    b:SetSize(24,24)
    b:SetPoint("TOPLEFT",x,-y)
    b:SetHitRectInsets(0,24-width,0,0)
    local l=label(b,text,27,5,"GameFontHighlight")
    l:SetWordWrap(false)
    l:SetWidth(width-28)
    l:SetJustifyH("LEFT")
    b:SetScript("OnEnter",function()
        GameTooltip:SetOwner(b,"ANCHOR_RIGHT")
        GameTooltip:AddLine(title,1,.82,0,true)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave",function() GameTooltip:Hide() end)
    return b
end
-- Register each checkbox with its own page, so showing all columns never
-- changes another view or resets currency display preferences.
local function shownColumns(parent,id,y)
    label(parent,"Shown columns",16,y+4,"GameFontNormalLarge")
    local keys={}
    push(parent,id.."All","Show all columns",277,y,159,function()
        local hidden=A.db.prefs.columns
        for _,key in ipairs(keys) do hidden[key]=nil end
    end)
    return function(key,text,title,x,top,width)
        keys[#keys+1]=key
        local b=checkbox(parent,key,text,title,x,top,width or 210)
        b:SetScript("OnClick",function(self)
            A.db.prefs.columns[key]=not self:GetChecked() or nil
            changed()
        end)
        refreshers[#refreshers+1]=function() b:SetChecked(not A.db.prefs.columns[key]) end
        return b
    end
end
local function currency(parent,column,col,y)
    local key=col.id
    column(key,col.title,"Show "..col.title.." on the overview.",16,y,157)
    for index,option in ipairs({"Balance","Needed"}) do
        local b=push(parent,key..option,option,176+(index-1)*132,y,128,function()
            A.db.prefs.needed[key]=option=="Needed"
        end,function()
            return option==(A.db.prefs.needed[key] and "Needed" or "Balance")
        end)
        refreshers[#refreshers+1]=function() b:SetEnabled(not A.db.prefs.columns[key]) end
    end
end
local function makeGeneral(general)
    local minimap=checkbox(general,"minimap","Show minimap icon",
        "Left-click the icon to toggle the tracker. Right-click for settings. Drag to move it.",16,13,190)
    minimap:SetScript("OnClick",function(self)
        A.db.prefs.hideMinimap=not self:GetChecked() or nil
        A.UpdateMinimap()
    end)
    refreshers[#refreshers+1]=function() minimap:SetChecked(not A.db.prefs.hideMinimap) end

    label(general,"Window appearance",16,55,"GameFontNormalLarge")
    for i,theme in ipairs({"Blizzard","EllesmereUI","PvPAT"}) do
        local b=push(general,theme,theme,16+143*(i-1),86,139,function()
            A.db.prefs.theme=theme
        end,function() return A.ThemeName()==theme end)
        if theme=="EllesmereUI" then
            refreshers[#refreshers+1]=function() b:SetEnabled(not not A.HasSkin()) end
        end
    end
    label(general,"EllesmereUI requires third-party skins to be enabled.",16,123,"GameFontHighlightSmall")

    label(general,"Hidden characters",16,162,"GameFontNormalLarge")
    local names=label(general,"",16,191,"GameFontHighlight")
    names:SetWidth(420)
    names:SetJustifyH("LEFT")
    names:SetMaxLines(3)
    local restore=push(general,"restore","Restore all",16,248,140,function()
        for _,c in pairs(A.db.chars) do c.hidden=nil end
    end)
    refreshers[#refreshers+1]=function()
        local hidden={}
        for _,c in pairs(A.db.chars) do
            if c.hidden then hidden[#hidden+1]=A.CharName(c) end
        end
        table.sort(hidden)
        names:SetText(#hidden>0 and table.concat(hidden,", ") or "No hidden characters.")
        restore:SetEnabled(#hidden>0)
    end
end
local function makeOverview(parent)
    local column=shownColumns(parent,"overview",12)
    label(parent,"Rating",16,56,"GameFontNormal")
    label(parent,"Character",232,56,"GameFontNormal")
    column("o_ilvl","PvP iLvl","Show PvP item level on the overview.",232,78)
    label(parent,"Activities",232,116,"GameFontNormal")
    label(parent,"Currency",16,232,"GameFontNormal")
    local rating,summary,wallet=78,138,257
    for _,col in ipairs(A.Overview) do
        if A.WalletKeys[col.id] then
            currency(parent,column,col,wallet)
            wallet=wallet+32
        elseif col.group=="Rating" then
            column(col.id,col.title,col.title,16,rating)
            rating=rating+27
        else
            column(col.id,col.label,col.title,232,summary)
            summary=summary+27
        end
    end
    label(parent,"Needed shows the amount left to earn after credits and your balance.",16,364,"GameFontHighlightSmall")
end
local function makeActivities(parent)
    local column=shownColumns(parent,"activities",12)
    column("a_ilvl","PvP iLvl","Show PvP item level on both activity views.",16,50)
    label(parent,"Daily Wins",16,94,"GameFontNormal")
    label(parent,"Weekly Activities",232,94,"GameFontNormal")
    for n,col in ipairs(A.Dailies) do
        column(col.id,col.def.name,col.title,16,117+(n-1)*27)
    end
    for n,col in ipairs(A.WeekliesView) do
        column(col.id,col.label,col.title,232,117+(n-1)*27)
    end
    local note=label(parent,"Weekly choices apply to both Current and Previous. Previous columns appear only for recorded carryovers.",232,269,"GameFontHighlightSmall")
    note:SetWidth(202)
    note:SetJustifyH("LEFT")
end
local function makeGear(parent)
    label(parent,"Gear view",16,15,"GameFontNormalLarge")
    push(parent,"gearEquipped","Equipped",16,46,208,function()
        A.db.prefs.gearView="equipped"
    end,function() return A.db.prefs.gearView=="equipped" end)
    push(parent,"gearBest","Best owned",228,46,208,function()
        A.db.prefs.gearView="best"
    end,function() return A.db.prefs.gearView=="best" end)
    local help=label(parent,
        "Enchant and Socket describe the displayed item. Slot colours always reflect equipped gear. Totals follow your plan.",
        16,86,"GameFontHighlight")
    help:SetWidth(420)
    help:SetJustifyH("LEFT")

    local honorFirst=checkbox(parent,"honorFirst","Target Honor gear before Conquest",
        "Start with Honor in slots where you own no current-season PvP gear. The tracker checks equipped gear, bags and the last bank scan. Manual targets take priority. Conq Needed includes later upgrades.",
        16,132,420)
    honorFirst:SetScript("OnClick",function(self)
        A.db.prefs.honorFirst=not not self:GetChecked()
        changed()
    end)
    refreshers[#refreshers+1]=function() honorFirst:SetChecked(A.db.prefs.honorFirst) end

    local sockets=checkbox(parent,"checkSockets","Check for missing sockets",
        "Suggest a Venomous Jeweler's Setting or Miasmic Jewelbinder for eligible helms, bracers and belts. Only PvP settings cost Honor. Existing gems are always checked.",
        16,161,420)
    sockets:SetScript("OnClick",function(self)
        A.db.prefs.checkSockets=not not self:GetChecked()
        changed()
    end)
    refreshers[#refreshers+1]=function() sockets:SetChecked(A.db.prefs.checkSockets) end

    local vendor=checkbox(parent,"vendorPlan","Open Plan at PvP vendors",
        "Show the current character's purchase plan beside a PvP merchant. Close it to dismiss it for this visit.",
        16,190,420)
    vendor:SetScript("OnClick",function(self)
        A.db.prefs.vendorPlan=not not self:GetChecked()
        changed()
    end)
    refreshers[#refreshers+1]=function() vendor:SetChecked(A.db.prefs.vendorPlan) end

    local column=shownColumns(parent,"gear",230)
    for n,col in ipairs(A.GearColumns) do
        local x=n%2==1 and 16 or 232
        local b=column(col.id,col.label,col.title,x,266+math.floor((n-1)/2)*29)
        if col.id=="g_wearing" then
            refreshers[#refreshers+1]=function() b:SetEnabled(A.db.prefs.gearView=="best") end
        end
    end
    label(parent,"Equipped status is available in the Best owned view.",16,393,"GameFontHighlightSmall")
end
function A.RegisterOptions()
    panel=CreateFrame("Frame",nil,UIParent)
    panel:Hide()
    UI.options=panel
    panel.controls=controls
    label(panel,"PvP Alt Tracker",12,14,"GameFontNormalLarge")
    label(panel,"by Karvel",163,18,"GameFontHighlight")
    local demo=label(panel,"Demo settings",302,18)
    local sidebar=CreateFrame("Frame",nil,panel,"InsetFrameTemplate")
    sidebar:SetPoint("TOPLEFT",4,-51)
    sidebar:SetPoint("BOTTOMRIGHT",panel,"BOTTOMLEFT",157,8)
    local function addPage(name,index,build)
        local area=CreateFrame("Frame",nil,panel)
        area:SetPoint("TOPLEFT",161,-51)
        area:SetPoint("BOTTOMRIGHT",-4,8)
        navigation(name,index)
        refreshers[#refreshers+1]=function() area:SetShown(page==name) end
        build(area)
    end
    addPage("General",1,makeGeneral)
    addPage("Overview",2,makeOverview)
    addPage("Activities",3,makeActivities)
    addPage("Gear",4,makeGear)
    refreshers[#refreshers+1]=function() demo:SetShown(not not A.db.demo) end
    panel.OnRefresh=refresh
    panel:SetScript("OnShow",function()
        UI:ClosePlan()
        refresh()
        if UI.frame and UI.frame:IsShown() then
            UI.resumeAfterOptions=true
            UI.frame:Hide()
        end
    end)
    category=Settings.RegisterCanvasLayoutCategory(panel,"PvP Alt Tracker")
    Settings.RegisterAddOnCategory(category)
    SettingsPanel:HookScript("OnHide",function()
        if UI.resumeAfterOptions then
            UI.resumeAfterOptions=nil
            UI.frame:Show()
            UI:Draw()
        end
    end)
end

function UI:Settings()
    if InCombatLockdown() then return end
    self:CloseMenu()
    Settings.OpenToCategory(category:GetID())
end
