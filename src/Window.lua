local _, A = ...
local UI = { page=1, offset=0, view="Overview", pool={}, used=0 }
A.UI = UI
local gold, white, dim, aqua = "ffcf75","f4f3ee","abbacd","67e6da"
A.Colors = { gold=gold, text=white, dim=dim, aqua=aqua, good="78e3a1", warn="ffac74", bad="ff8078" }
function A.Paint(color, value) return "|cff"..color..tostring(value).."|r" end
function A.Icon(icon)
    return icon and ("|T"..icon..":13:13:0:0:64:64:5:59:5:59|t ") or ""
end
function A.Age(at)
    if not at then return "?" end
    local t = math.max(0, GetServerTime()-at)
    if t < 60 then return "now" end
    if t < 3600 then return math.floor(t/60).."m" end
    if t < 86400 then return math.floor(t/3600).."h" end
    return math.floor(t/86400).."d"
end
local function tip(b)
    if not b.tip then return end
    local message = b.tip
    if type(message)=="function" then message=message() end
    if not message then return end
    local g = GameTooltip
    g:SetOwner(b, "ANCHOR_RIGHT")
    local first = true
    for line in (message.."\n"):gmatch("([^\n]+)\n") do
        if first then g:AddLine(line,1,.81,.46,true)
        else g:AddLine(line,.9,.93,.98,true) end
        first = false
    end
    g:Show()
end
local function region(parent,layer,color)
    local t=parent:CreateTexture(nil,layer)
    t:SetAllPoints()
    t:SetColorTexture(unpack(color))
    return t
end
local function panel(name,parent)
    local f = CreateFrame("Frame", name, parent, "BackdropTemplate")
    f:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8", edgeFile="Interface\\Tooltips\\UI-Tooltip-Border",
        edgeSize=13, insets={left=3,right=3,top=3,bottom=3}})
    f:SetBackdropColor(.031,.047,.071,.987)
    f:SetBackdropBorderColor(.71,.58,.36,1)
    f:EnableMouse(true)
    f:Hide()
    return f
end
local function enterCell(b)
    if b.highlight and not b.skinHover then b.highlight:Show() end
    tip(b)
end
local function leaveCell(b)
    if b.highlight then b.highlight:Hide() end
    if GameTooltip:GetOwner()==b then GameTooltip:Hide() end
end
local function button(parent,template)
    local b=CreateFrame("Button",nil,parent,template)
    b.fill=region(b,"BACKGROUND",{0,0,0,0})
    if template then
        -- The native column template supplies its own hover.
        b.nativeHeader=true
        b.fill:Hide()
    else
        -- WoW draws HIGHLIGHT above font strings. Keep this wash between
        -- the background and the meter, below all text and inline icons.
        b.highlight=b:CreateTexture(nil,"BORDER",nil,-1)
        b.highlight:SetAllPoints()
        b.highlight:SetColorTexture(.63,.83,1,.13)
        b.highlight:Hide()
    end
    b.label=b:CreateFontString(nil,"ARTWORK","GameFontHighlight")
    b.label:SetPoint("LEFT",4,0)
    b.label:SetPoint("RIGHT",-4,0)
    b.label:SetWordWrap(false)
    b.label:SetNonSpaceWrap(false)
    b:RegisterForClicks("LeftButtonUp","RightButtonUp")
    b:SetScript("OnEnter",enterCell)
    b:SetScript("OnLeave",leaveCell)
    b:SetScript("OnHide",leaveCell)
    b:SetScript("OnClick",function(self,mouse)
        GameTooltip:Hide()
        if self.action then self.action(mouse,self) end
    end)
    return b
end

local bg = {
    bar={.099,.146,.193,1}, active={.105,.275,.294,1}, head={.105,.14,.18,1},
    odd={.067,.088,.118,1}, even={.043,.062,.091,1}, pin={.135,.117,.083,1},
    clear={0,0,0,0}, edit={.153,.123,.08,1}, current={.055,.15,.165,1},
    band={.132,.176,.221,1},
}

-- EUI permanently skins its widgets. Keep its cells in their own pools.
local skin
if EllesmereUI and EllesmereUI.RegisterSkin then
    EllesmereUI.RegisterSkin("PvPAltTracker",function(api)
        skin=api
        if api.OnLooksChanged then
            api.OnLooksChanged(function()
                if (UI.theme=="EllesmereUI" or (UI.planPopup and UI.planPopup.theme=="EllesmereUI")) and not InCombatLockdown() then UI:Draw() end
            end)
        end
    end)
end
local function hasSkin()
    return skin and skin.Shell and skin.Button and skin.Tab
        and (not skin.IsEnabled or skin.IsEnabled())
end
local function themeName()
    local pref=A.db.prefs.theme
    if pref=="PvPAT" or (pref=="EllesmereUI" and hasSkin()) then return pref end
    return "Blizzard"
end
A.HasSkin=hasSkin
A.ThemeName=themeName

function UI:SortIndicator(b,descending)
    if not b.arrow then
        b.arrow=b:CreateTexture(nil,"OVERLAY")
        b.arrow:SetAtlas("auctionhouse-ui-sortarrow")
        b.arrow:SetSize(10,8)
        b.arrow:SetPoint("RIGHT",b,"RIGHT",-4,0)
    end
    b.arrow:SetRotation(descending and 0 or math.pi)
    b.arrow:Show()
    b.label:SetPoint("RIGHT",-16,0)
end

local function rgbHex(r,g,b)
    return string.format("%02x%02x%02x",r*255,g*255,b*255)
end

local function skinColor(getter,defaultR,defaultG,defaultB)
    if getter then
        local r,g,b=getter()
        if type(r)=="number" and type(g)=="number" and type(b)=="number" then return r,g,b end
    end
    return defaultR,defaultG,defaultB
end

-- Derive table colours from the live EUI panel and accent, once per repaint.
local activeTheme
local function palette(theme)
    activeTheme=theme
    A.Colors.gold,A.Colors.aqua=gold,aqua
    if theme=="Blizzard" then
        A.Colors.gold,A.Colors.aqua="ffd100","ffecac"
    elseif theme=="EllesmereUI" then
        local r,g,b=skinColor(skin.GetPanelColor,.07,.07,.08)
        local ar,ag,ab=skinColor(skin.GetAccentColor,.05,.82,.62)
        local function blend(x,y,z,k)
            return {r+(x-r)*k,g+(y-g)*k,b+(z-b)*k,1}
        end
        UI.accent={ar,ag,ab}
        A.Colors.gold=white
        A.Colors.aqua=rgbHex(ar,ag,ab)
        UI.euiColors={
            clear=bg.clear, odd=blend(1,1,1,.045),even={r,g,b,1},
            pin=blend(ar,ag,ab,.10),current=blend(ar,ag,ab,.23),
            bar=blend(1,1,1,.08),active=blend(ar,ag,ab,.25),edit=blend(1,1,1,.09),
            band=blend(1,1,1,.10),head=blend(1,1,1,.075),
        }
    end
end

-- Group labels have their own pool of passive frames. They never acquire
-- a button's hover layer, selection state, click handlers or tooltip.
local function groupTab(parent,theme)
    local tab=CreateFrame("Frame",nil,parent)
    tab.groupTab=true
    if theme=="Blizzard" then
        -- The normal (up) art from Blizzard's MinimalTabTemplate.
        local function slice(name)
            local t=tab:CreateTexture(nil,"BACKGROUND")
            t:SetAtlas("Options_Tab_"..name)
            return t
        end
        local left,middle,right=slice("Left"),slice("Middle"),slice("Right")
        left:SetWidth(12)
        left:SetPoint("TOPLEFT")
        left:SetPoint("BOTTOMLEFT")
        right:SetWidth(12)
        right:SetPoint("TOPRIGHT")
        right:SetPoint("BOTTOMRIGHT")
        middle:SetPoint("TOPLEFT",left,"TOPRIGHT")
        middle:SetPoint("BOTTOMRIGHT",right,"BOTTOMLEFT")
    else
        -- Flat tab with a quiet top edge. Leave the accent for real selections.
        tab.fill=region(tab,"BACKGROUND",bg.band)
        local edge=tab:CreateTexture(nil,"BORDER")
        edge:SetHeight(1)
        edge:SetPoint("TOPLEFT",1,0)
        edge:SetPoint("TOPRIGHT",-1,0)
        edge:SetColorTexture(1,1,1,.2)
    end
    tab.label=tab:CreateFontString(nil,"ARTWORK","GameFontHighlightSmall")
    tab.label:SetPoint("LEFT",2,-1)
    tab.label:SetPoint("RIGHT",-2,-1)
    tab.label:SetWordWrap(false)
    tab.label:SetNonSpaceWrap(false)
    if theme=="EllesmereUI" and skin.Font then
        skin.Font(tab.label)
        tab.skinFont=true
    end
    return tab
end

-- Keep the same meaning and white-text contrast across all three themes.
local statusFill={
    statusGreen={.065,.355,.20,1},
    statusYellow={.46,.35,.025,1},
    statusRed={.50,.135,.15,1},
}
local nativeArt={
    odd="auctionhouse-rowstripe-1",even="auctionhouse-rowstripe-2",
    current="auctionhouse-ui-row-select",pin="auctionhouse-ui-row-select",
    active="auctionhouse-ui-row-select",edit="auctionhouse-rowstripe-1",
    bar="auctionhouse-rowstripe-2",
}
local function cellArt(b,style,font)
    if b.groupTab then
        if activeTheme=="EllesmereUI" then b.fill:SetColorTexture(unpack(UI.euiColors.band)) end
        return
    end
    if b.nativeHeader then return end
    style=style or "clear"
    local fill=statusFill[style]
    if activeTheme=="Blizzard" then
        -- Pooled cells may still have a favourite or current-character tint.
        b.fill:SetVertexColor(1,1,1,1)
        if fill then
            b.fill:SetColorTexture(unpack(fill))
        elseif nativeArt[style] then
            b.fill:SetAtlas(nativeArt[style])
            if style=="pin" then b.fill:SetVertexColor(1,.74,.32,.8)
            elseif style=="current" then b.fill:SetVertexColor(.62,.88,1,1) end
        else
            b.fill:SetColorTexture(0,0,0,0)
        end
        b.highlight:SetAtlas("auctionhouse-ui-row-highlight")
        b.highlight:SetBlendMode("ADD")
        b.highlight:SetAlpha(fill and .08 or .22)
    elseif activeTheme=="EllesmereUI" then
        if not b.skinnedHeader then
            b.fill:SetColorTexture(unpack(fill or UI.euiColors[style]))
            local a=UI.accent
            b.highlight:SetColorTexture(a[1],a[2],a[3],fill and .08 or .17)
        end
        if not b.skinFont and skin.Font then
            b.label:SetFontObject(font or "GameFontHighlight")
            skin.Font(b.label)
            b.skinFont=true
        end
    else
        b.fill:SetColorTexture(unpack(fill or bg[style]))
        b.highlight:SetAlpha(fill and .5 or 1)
    end
end

function UI:ApplyTheme()
    local theme=themeName()
    palette(theme)
    if theme==self.theme then return end
    self:CloseMenu()
    self.shells=self.shells or {}
    self.menus=self.menus or {}
    if self.shell then self.shell:Hide() end
    if self.menu then self.menus[self.theme]=self.menu end
    self.menu=self.menus[theme]
    self.theme=theme
    self.inset=theme=="Blizzard" and 22 or 0
    local f=self.frame
    local shell=self.shells[theme]
    if not shell then
        if theme=="Blizzard" then
            shell=CreateFrame("Frame",nil,f,"BasicFrameTemplateWithInset")
            shell.CloseButton:SetScript("OnClick",function() f:Hide() end)
        elseif theme=="PvPAT" then
            shell=panel(nil,f)
            shell:EnableMouse(false)
        else
            shell=CreateFrame("Frame",nil,f)
        end
        shell:SetFrameLevel(f:GetFrameLevel())
        shell:SetAllPoints(f)
        if theme=="EllesmereUI" then skin.Shell(shell,{bottomBar=36}) end
        self.shells[theme]=shell
    end
    self.shell=shell
    shell:Show()
end

local function place(b,x,y,w,h,label,style,click,tooltip,align,font)
    b:ClearAllPoints()
    b:SetPoint("TOPLEFT",x,-y)
    b:SetSize(math.max(w-1,1),h-1)
    if b.nativeHeader then
        -- The Friends frame template anchors its two end caps to opposite corners.
        b.Left:SetHeight(h-1)
        b.Middle:SetHeight(h-1)
        b.Right:SetHeight(h-1)
    end
    cellArt(b,style,font)
    if statusFill[style] then label=A.Paint("ffffff",label) end
    if not b.skinFont then b.label:SetFontObject(font or "GameFontHighlight") end
    b.label:SetJustifyH(align or "CENTER")
    if b.highlight and b.highlight:IsShown() and (not (click or tooltip) or b.label:GetText()~=label) then
        leaveCell(b)
    end
    b.label:SetText(label or "")
    b.action,b.tip=click,tooltip
    b:EnableMouse(click~=nil or tooltip~=nil)
    b:Show()
    return b
end
function UI:Control(x,y,w,h,text,selected,action,tooltip,tab,id)
    local key=self.theme.."/"..(id or text)
    local b=self.controls[key]
    if not b then
        if self.theme=="Blizzard" then
            b=CreateFrame("Button",nil,self.frame,"UIPanelButtonTemplate")
            b:SetScript("OnEnter",tip)
            b:SetScript("OnLeave",function() GameTooltip:Hide() end)
            b:SetScript("OnClick",function(self,mouse)
                GameTooltip:Hide()
                self.action(mouse,self)
            end)
        else
            b=button(self.frame)
            if self.theme=="EllesmereUI" then
                b.skinHover=true
                if tab then skin.Tab(b) else skin.Button(b) end
            end
        end
        self.controls[key]=b
    end
    if self.theme=="Blizzard" then
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT",x,-y-self.inset)
        b:SetSize(w-2,h)
        b:SetText(selected and A.Paint("fff5be",text) or text)
        b:SetButtonState(selected and "PUSHED" or "NORMAL",selected)
        b.action,b.tip=action,tooltip
        b:Show()
    else
        place(b,x,y,w,h,A.Paint(selected and A.Colors.aqua or white,text),selected and "active" or "bar",action,tooltip)
        if self.theme=="EllesmereUI" then
            if tab and skin.SetTabSelection then skin.SetTabSelection(b,selected) end
        end
    end
    b.drawPass=self.drawPass
    return b
end

function UI:Cell(x,y,w,h,label,style,click,tooltip,align,font,poolRole)
    -- A header must never be recycled as a data row. EUI also keeps a
    -- persistent font binding, so its small and normal text pools differ.
    local header=style=="head"
    local role=header and "header" or style=="band" and "groupTab" or poolRole or "body"
    if self.theme=="EllesmereUI" then role=role..(font or "GameFontHighlight") end
    local key=self.theme..role
    local bucket=self.buckets[key]
    if not bucket then
        bucket={used=0}
        self.buckets[key]=bucket
    end
    bucket.used=bucket.used+1
    local b=bucket[bucket.used]
    if not b then
        local native=header and self.theme=="Blizzard"
        if style=="band" then
            b=groupTab(self.frame,self.theme)
        else
            b=button(self.frame,native and "ColumnDisplayButtonNoScriptsTemplate" or nil)
        end
        if header and self.theme=="EllesmereUI" then
            b.skinHover=true
            skin.Button(b)
            b.skinnedHeader=true
        end
        bucket[bucket.used]=b
    end
    self.used=self.used+1
    self.pool[self.used]=b
    if b.meter then b.meter:Hide() end
    if b.arrow then
        b.arrow:Hide()
        b.label:SetPoint("RIGHT",-4,0)
    end
    return place(b,x,y+self.inset,w,h,label,style,click,tooltip,align,font)
end
function UI:Meter(done,total)
    if total==0 or done==0 then return end
    local b=self.pool[self.used]
    if not b.meter then
        b.meter=b:CreateTexture(nil,"BORDER")
        b.meter:SetPoint("BOTTOMLEFT",3,0)
    end
    b.meter:SetSize((b:GetWidth()-6)*math.min(1,done/total),2)
    if self.theme=="Blizzard" then
        b.meter:SetTexture("Interface\\TargetingFrame\\UI-StatusBar")
        if done==total then b.meter:SetVertexColor(.27,1,.35,1)
        else b.meter:SetVertexColor(1,.79,.19,1) end
    elseif self.theme=="EllesmereUI" then
        local a=UI.accent
        b.meter:SetColorTexture(a[1],a[2],a[3],done==total and 1 or .68)
    elseif done==total then b.meter:SetColorTexture(.32,.87,.55,.82)
    else b.meter:SetColorTexture(.19,.65,.70,.68) end
    b.meter:Show()
end

-- A single reusable scrollable menu for character, column, goal and item actions.
-- It is separate from the row pool, so a background refresh cannot retarget it.
function UI:CloseMenu()
    if self.menu then self.menu:Hide() end
    if self.frame and self.frame:IsShown() then GameTooltip:Hide() end
end
function UI:Menu(title,entries,anchor,input)
    local m=self.menu
    if not m then
        m=panel(nil,self.frame)
        self.menu=m
        m:SetFrameLevel(self.frame:GetFrameLevel()+30)
        m.buttons={}
        m.title=button(m)
        m.close=button(m)
        m.input=CreateFrame("EditBox",nil,m,"InputBoxTemplate")
        m.input:SetAutoFocus(false)
        m.input:SetNumeric(true)
        m.input:SetMaxLetters(7)
        m.input:SetSize(128,25)
        m.input:SetPoint("TOPLEFT",19,-38)
        if self.theme=="EllesmereUI" then
            if skin.Panel then skin.Panel(m) end
            if skin.EditBox then skin.EditBox(m.input) end
        elseif self.theme=="Blizzard" then
            m:SetBackdrop({bgFile="Interface\\DialogFrame\\UI-DialogBox-Background",
                edgeFile="Interface\\DialogFrame\\UI-DialogBox-Border",edgeSize=17,
                insets={left=4,top=4,right=4,bottom=4}})
            m:SetBackdropColor(1,1,1,1)
            m:SetBackdropBorderColor(1,1,1,1)
        end
        m.save=button(m)
        m.input:SetScript("OnEscapePressed",function() self:CloseMenu() end)
        m:SetScript("OnHide",function() m.input:ClearFocus() end)
        m:EnableMouseWheel(true)
    end
    local top=input and 70 or 37
    local count=math.min(#entries,math.floor((self.h-top-22)/24))
    local height=top+count*24+10
    local width=364
    m:SetSize(width,height)
    local x=anchor and (anchor:GetLeft() or 0)-self.frame:GetLeft() or (self.w-width)/2
    local y=anchor and self.frame:GetTop()-(anchor:GetBottom() or 0) or 60
    m:ClearAllPoints()
    m:SetPoint("TOPLEFT",self.frame,"TOPLEFT",math.max(8,math.min(x,self.w-width-8)),math.max(8,math.min(y,self.h-height-8))*-1)
    m:Show()
    m.input:Hide()
    m.save:Hide()
    if input then
        local function submit()
            local v=m.input:GetText()
            self:CloseMenu()
            input.save(tonumber(v))
            self:Draw()
        end
        m.input:SetScript("OnEnterPressed",submit)
        m.input:SetText(input.value or "")
        m.input:Show()
        m.input:SetFocus()
        m.input:HighlightText()
        place(m.save,158,38,195,25,"Apply  /  blank to reset","active",submit)
    end
    place(m.close,width-35,8,26,24,A.Paint(A.Colors.gold,"X"),"bar",function() self:CloseMenu() end)
    local start=0
    local function paint()
        local more=#entries>count and ("  "..(start+1).."-"..(start+count).."/"..#entries.."  wheel") or ""
        place(m.title,9,8,width-46,24,A.Paint(A.Colors.gold,title)..more,"head",nil,nil,"LEFT")
        for i,b in ipairs(m.buttons) do b:Hide() end
        for i=1,count do
            local e=entries[start+i]
            local b=m.buttons[i] or button(m)
            m.buttons[i]=b
            local function choose(mouse)
                self:CloseMenu()
                e[2](mouse)
                self:Draw()
            end
            place(b,10,top+(i-1)*24,width-20,24,e[1],e[4] or (i%2==0 and "even" or "odd"),
                e[2] and choose or nil,e[3], "LEFT")
        end
    end
    m:SetScript("OnMouseWheel",function(_,d)
        start=math.max(0,math.min(#entries-count,start-d*3))
        paint()
    end)
    paint()
end

function UI:Switch(view,guid)
    self:CloseMenu()
    if view~="Gear" then
        self.lastView=view
    elseif guid then
        self.guid=guid
    elseif not A.db.demo and A.db.chars[A.current] then
        self.guid=A.current
    elseif not A.db.chars[self.guid] then
        local row=A.Roster(A.db)[1]
        self.guid=row and row.c.guid
    end
    self.view,self.offset,self.page=view,0,1
    self:Draw()
end
function UI:Scroll(d)
    self:CloseMenu()
    self.offset=math.min(self.maxOffset or 0, math.max(0,self.offset-d*3))
    self:Draw()
end
function UI:Range(n,capacity)
    self.maxOffset=math.max(0,n-capacity)
    self.offset=math.min(self.maxOffset,self.offset)
    local first,last=self.offset+1, math.min(n,self.offset+capacity)
    return first,last
end
function UI:Footer(label,hint)
    local y=self.h-34
    self:Cell(11,y,34,23,"<","bar",function() self:Scroll(1) end,"Previous rows\nMouse wheel to scroll")
    self:Cell(46,y,34,23,">","bar",function() self:Scroll(-1) end,"Next rows\nMouse wheel to scroll")
    self:Cell(84,y,self.w-121,23,A.Paint(dim,label),nil,nil,hint or label,"LEFT","GameFontHighlightSmall")
end
-- The tracker and purchase popup share styling, but own their rows and controls.
function UI:BeginDraw()
    self.used=0
    self.buckets=self.buckets or {}
    for _,bucket in pairs(self.buckets) do
        bucket.last,bucket.used=bucket.used,0
    end
    self:ApplyTheme()
    self.controls=self.controls or {}
    self.drawPass=(self.drawPass or 0)+1
end
function UI:Draw()
    if self.planPopup and self.planPopup.frame:IsShown() then self:DrawPlan() end
    local f=self.frame
    if not f or not f:IsShown() then return end
    self:BeginDraw()
    self.w,self.h=math.floor(f:GetWidth()+.5),math.floor(f:GetHeight()+.5)-self.inset
    local w=self.w
    local db=A.db
    local banner = db.demo and "DEMO" or db.unsupported and "REVIEW" or "PvP Alt Tracker"
    local native=self.theme=="Blizzard"
    local activities=self.view=="Activities"
    local compact=activities and w<812
    local dailyWidth,weeklyWidth=compact and 92 or 122,compact and 126 or 144
    local middle=math.floor((w-dailyWidth-weeklyWidth-4)/2+.5)
    -- On narrow windows free the logo space before shrinking any controls.
    local showLogo=not native and (not activities or middle>=416)
    if native then
        self.shell.TitleText:SetText(banner=="PvP Alt Tracker" and banner or "PvP Alt Tracker  /  "..banner)
    end
    if showLogo then
        self.logos=self.logos or {}
        local logo=self.logos[self.theme]
        if not logo then
            logo=button(f)
            self.logos[self.theme]=logo
            logo:RegisterForDrag("LeftButton")
            logo:SetScript("OnDragStart",f:GetScript("OnDragStart"))
            logo:SetScript("OnDragStop",f:GetScript("OnDragStop"))
        end
        if self.logo and self.logo~=logo then self.logo:Hide() end
        self.logo=logo
        place(self.logo,11,9,139,29,A.Icon(132147)..A.Paint(A.Colors.gold,banner),"clear",nil,
            "PvP Alt Tracker\nDrag to move. Resize at the lower right.\n/pvat debug for diagnostics.", "LEFT")
    elseif self.logo then
        self.logo:Hide()
    end
    local start=showLogo and 151 or 11
    for i,v in ipairs({"Overview","Activities","Gear"}) do
        local width=compact and ({74,74,48})[i] or 85
        self:Control(start,9,width,29,v,self.view==v,function() self:Switch(v) end,nil,true)
        start=start+width+1
    end
    if activities then
        local function selectQuest(tab)
            db.prefs.questTab=tab
            self:Switch("Activities")
        end
        self:Control(middle,9,dailyWidth,29,"Daily Wins",db.prefs.questTab=="Dailies",
            function() selectQuest("Dailies") end,"Show daily first wins",true)
        self:Control(middle+dailyWidth+4,9,weeklyWidth,29,"Weekly Activities",db.prefs.questTab=="Weeklies",
            function() selectQuest("Weeklies") end,"Show weekly quest progress",true)
    end
    local edge=w-(native and 11 or 46)
    local settingsWidth,refreshWidth=compact and 79 or 92,compact and 85 or 94
    self:Control(edge-refreshWidth-settingsWidth-3,9,settingsWidth,29,"Settings",false,function() self:Settings() end,"Open settings for General, Overview, Activities and Gear")
    self:Control(edge-refreshWidth,9,refreshWidth,29,db.demo and "Exit demo" or "Refresh",false,
        function() A.Command(db.demo and "demo" or "refresh") end,
        db.demo and "Discard demo edits" or "Refresh logged-in character\nOffline data is unchanged.")
    if not native then self:Cell(w-42,9,31,29,A.Paint(A.Colors.gold,"X"),"edit",function() f:Hide() end,"Close") end
    if self.view=="Gear" and db.chars[self.guid] then self:Gear(db.chars[self.guid])
    else self:Roster() end
    self:EndDraw()
end
function UI:EndDraw()
    for _,b in pairs(self.controls) do
        if b.drawPass~=self.drawPass then b:Hide() end
    end
    for _,bucket in pairs(self.buckets) do
        for i=bucket.used+1,bucket.last or 0 do
            local b=bucket[i]
            b:Hide()
            b.tip,b.action=nil,nil
        end
    end
    for i=#self.pool,self.used+1,-1 do self.pool[i]=nil end
end

local function save(f)
    local x,y=f:GetCenter()
    if not x then return end
    local cx,cy=UIParent:GetCenter()
    local prefs=A.db.prefs
    prefs.x,prefs.y,prefs.w,prefs.h=x-cx,y-cy,f:GetSize()
end
function UI:Open()
    if not self.frame then
        local f=CreateFrame("Frame","PvPAltTrackerWindow",UIParent)
        f:Hide()
        f:EnableMouse(true)
        self.frame=f
        f:SetFrameStrata("DIALOG")
        f:SetMovable(true)
        f:SetResizable(true)
        f:SetResizeBounds(652,392,1750,1040)
        f:SetClampedToScreen(true)
        f:RegisterForDrag("LeftButton")
        f:SetScript("OnDragStart",function() self:CloseMenu() f:StartMoving() end)
        f:SetScript("OnDragStop",function() f:StopMovingOrSizing() save(f) end)
        f:EnableMouseWheel(true)
        f:SetScript("OnMouseWheel",function(_,delta) self:Scroll(delta) end)
        f:SetScript("OnMouseDown",function() self:CloseMenu() end)
        f:SetScript("OnHide",function() self:CloseMenu() end)
        f:SetScript("OnSizeChanged",function()
            if not self.resizeQueued and f:IsShown() then
                self.resizeQueued=true
                C_Timer.After(.04,function() self.resizeQueued=nil self:Draw() end)
            end
        end)
        local grip=CreateFrame("Button",nil,f)
        grip:SetSize(22,22)
        grip:SetPoint("BOTTOMRIGHT",-5,5)
        grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
        grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
        grip:SetScript("OnMouseDown",function() self:CloseMenu() f:StartSizing("BOTTOMRIGHT") end)
        grip:SetScript("OnMouseUp",function() f:StopMovingOrSizing() save(f) self:Draw() end)
        table.insert(UISpecialFrames,"PvPAltTrackerWindow")
    end
    local f,p=self.frame,A.db.prefs
    f:ClearAllPoints()
    f:SetPoint("CENTER",UIParent,"CENTER",p.x or 0,p.y or 0)
    f:SetSize(math.max(652,math.min(UIParent:GetWidth()-20,p.w or 1236)),
        math.max(392,math.min(UIParent:GetHeight()-28,p.h or 624)))
    self.lastView,self.guid="Overview",nil
    f:Show()
    self:Switch("Overview")
end
