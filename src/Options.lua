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
local function column(parent,col,x,y,width)
    local b=checkbox(parent,col.id,col.label,col.title,x,y,width)
    b:SetScript("OnClick",function()
        local hidden=A.db.prefs.columns
        hidden[col.id]=not hidden[col.id] or nil
        changed()
    end)
    refreshers[#refreshers+1]=function() b:SetChecked(not A.db.prefs.columns[col.id]) end
end
local function currency(parent,key,title,y)
    label(parent,title,16,y+6,"GameFontHighlight")
    for index,option in ipairs({"Balance","Needed","Hidden"}) do
        if key~="cq" or option~="Hidden" then
            push(parent,key..option,option,137+(index-1)*104,y,100,function()
                local f=A.db.prefs
                f.columns[key]=option=="Hidden" or nil
                if option~="Hidden" then f.needed[key]=option=="Needed" end
            end,function()
                local f=A.db.prefs
                return option==(f.columns[key] and "Hidden" or f.needed[key] and "Needed" or "Balance")
            end)
        end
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
local function makeColumns(parent)
    label(parent,"Overview currencies",16,15,"GameFontNormalLarge")
    currency(parent,"cq","Conquest",46)
    currency(parent,"honor","Honor",78)
    currency(parent,"bt","Bloody Tokens",110)
    label(parent,"Needed shows the amount left to earn after credits and your balance.",16,147,"GameFontHighlightSmall")
    for i,list in ipairs({A.Overview,A.Dailies,A.WeekliesView}) do
        local x=({16,153,283})[i]
        local width=({134,127,182})[i]
        label(parent,({"Overview","Daily Wins","Weekly Activities"})[i],x,188,"GameFontNormalLarge")
        local y=217
        for _,col in ipairs(list) do
            if not A.WalletKeys[col.id] then
                column(parent,col,x,y,width)
                y=y+25
            end
        end
    end
    push(parent,"all","Show all columns",283,365,157,function() A.db.prefs.columns={} end)
    label(parent,"Weekly choices apply to Current and Previous columns.",16,460,"GameFontHighlightSmall")
    label(parent,"A Previous column appears only for recorded carryovers.",16,480,"GameFontHighlightSmall")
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
        "Equipped shows what each character is wearing. Best owned shows the item chosen for each target and whether it is equipped.\n\n"..
        "Enchant and Socket describe the item shown. Slot colours always reflect equipped gear. Totals follow your plan.",
        16,86,"GameFontHighlight")
    help:SetWidth(420)
    help:SetJustifyH("LEFT")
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
    local general=CreateFrame("Frame",nil,panel)
    local columns=CreateFrame("Frame",nil,panel)
    local gear=CreateFrame("Frame",nil,panel)
    for _,area in ipairs({general,columns,gear}) do
        area:SetPoint("TOPLEFT",161,-51)
        area:SetPoint("BOTTOMRIGHT",-4,8)
    end
    navigation("General",1)
    navigation("Shown Columns",2)
    navigation("Gear",3)
    refreshers[#refreshers+1]=function()
        general:SetShown(page=="General")
        columns:SetShown(page=="Shown Columns")
        gear:SetShown(page=="Gear")
        demo:SetShown(not not A.db.demo)
    end
    makeGeneral(general)
    makeColumns(columns)
    makeGear(gear)
    panel.OnRefresh=refresh
    panel:SetScript("OnShow",function()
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
