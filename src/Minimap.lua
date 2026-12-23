local name,A=...
local button

local function position()
    local angle=math.rad(A.db.prefs.minimapAngle or 155)
    local x,y=math.cos(angle),math.sin(angle)
    if GetMinimapShape and GetMinimapShape()=="SQUARE" then
        local edge=math.max(math.abs(x),math.abs(y))
        x,y=x/edge,y/edge
    end
    local w,h=Minimap:GetSize()
    button:ClearAllPoints()
    button:SetPoint("CENTER",Minimap,"CENTER",x*(w/2+5),y*(h/2+5))
end

local function drag()
    local cx,cy=Minimap:GetCenter()
    if not cx then return end
    local x,y=GetCursorPosition()
    local scale=Minimap:GetEffectiveScale()
    A.db.prefs.minimapAngle=math.deg(math.atan2(y/scale-cy,x/scale-cx))%360
    position()
end

local function hideTooltip()
    if GameTooltip:GetOwner()==button then GameTooltip:Hide() end
end

local function stopDrag()
    button:SetScript("OnUpdate",nil)
    hideTooltip()
end

local function create()
    button=CreateFrame("Button","PvPAltTrackerMinimapButton",Minimap)
    button:SetSize(31,31)
    button:SetFrameStrata("MEDIUM")
    button:SetFrameLevel(Minimap:GetFrameLevel()+8)
    button:RegisterForClicks("LeftButtonUp","RightButtonUp")
    button:RegisterForDrag("LeftButton")
    button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

    local icon=button:CreateTexture(nil,"ARTWORK")
    icon:SetSize(24,24)
    icon:SetPoint("CENTER")
    icon:SetTexture("Interface\\AddOns\\"..name.."\\Media\\Logo")
    icon:SetMask("Interface\\CharacterFrame\\TempPortraitAlphaMask")
    -- Blizzard's tracking border has transparent padding to the right and bottom.
    local border=button:CreateTexture(nil,"OVERLAY")
    border:SetSize(50,50)
    border:SetPoint("TOPLEFT",0,0)
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")

    button:SetScript("OnClick",function(_,mouse)
        hideTooltip()
        if mouse=="RightButton" then A.UI:Settings() else A.Command("") end
    end)
    button:SetScript("OnEnter",function()
        if button:GetScript("OnUpdate") then return end
        GameTooltip:SetOwner(button,"ANCHOR_LEFT")
        GameTooltip:AddLine("PvP Alt Tracker",1,.82,0)
        GameTooltip:AddLine("Left-click to toggle the tracker.",1,1,1)
        GameTooltip:AddLine("Right-click for settings.",1,1,1)
        GameTooltip:AddLine("Drag to move around the minimap.",1,1,1)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave",hideTooltip)
    button:SetScript("OnDragStart",function()
        hideTooltip()
        button:SetScript("OnUpdate",drag)
    end)
    button:SetScript("OnDragStop",stopDrag)
    button:SetScript("OnHide",stopDrag)
    Minimap:HookScript("OnSizeChanged",position)
end

function A.UpdateMinimap()
    if not button then create() end
    position()
    button:SetShown(not A.db.prefs.hideMinimap)
end
