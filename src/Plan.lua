local _, A = ...
local UI, C, paint = A.UI, A.Colors, A.Paint
local targets, units = A.GearTargets, A.GearUnits
local small = "GameFontHighlightSmall"
local reorderHint = "Drag to reorder, or click a row and then its destination. Right-click to make it next."

local function title(entry)
    return A.SlotNames[entry.slot].."  /  "..targets[entry.row.target]
end

local function amount(value, currency)
    return value and value..units[currency] or "?"
end

local function credit(entry)
    local r = entry.row
    if r.credit then return r.tokens..(r.tokens==1 and " token" or " tokens") end
    if r.cost=="craft" then return amount(entry.heraldryUsed,"craft") end
    return "-"
end

local function detail(entry)
    local r, k = entry.row, entry.currency
    local lines = {title(entry)}
    if r.weapon then lines[#lines+1] = A.GearWeapons[r.targetID and "dualTwo" or r.weapon] end
    if (r.slot==13 or r.slot==14) and not r.choice.cost then
        lines[#lines+1] = "Price based on the "..(r.slot==13 and "Medallion" or "Insignia").."."
    end
    if r.equipped then lines[#lines+1] = "Equipped   "..A.GearItemName(r.equipped) end
    if r.cost=="craft" then
        lines[#lines+1] = "Recipe   "..amount(r.price,"craft").."   /   Using "..credit(entry)
        lines[#lines+1] = "Only missing Heraldry costs Conquest. Other materials and fees are separate."
    elseif r.credit then
        lines[#lines+1] = "Redeem "..credit(entry).." at the vendor to save "..amount(r.price,k).."."
    elseif r.upgrade then
        lines[#lines+1] = "After Honor, the Conquest upgrade keeps this priority."
    end
    lines[#lines+1] = "Cost   "..amount(entry.cost,k).."   /   Available   "..amount(entry.available,k)
    lines[#lines+1] = "To earn   "..amount(entry.needed,k).."   after earlier purchases"
    if r.issue then lines[#lines+1] = paint(C.warn,r.issue) end
    return table.concat(lines,"\n")
end

local rowHeight = 25

-- Only the resulting slot order is saved. Undo, selection and scrolling
-- belong to one open popup and one character/spec.
local function clearSelection(p)
    p.frame:SetScript("OnUpdate",nil)
    p.guide:Hide()
    p:CloseMenu()
    p.drag,p.selected,p.draft = nil,nil,nil
end

local function change(p, slot, to)
    local changed, previous
    if type(slot)=="table" then changed,previous = A.SetPurchaseOrder(p.c,slot)
    elseif slot then changed,previous = A.MovePurchase(p.c,slot,to)
    else changed,previous = A.ResetPurchases(p.c) end
    if changed then
        p.history[#p.history+1] = {order=previous,offset=p.offset}
        if #p.history>20 then table.remove(p.history,1) end
    end
    clearSelection(p)
    p.offset = to and math.max(0,math.min(p.offset,to-1),to-p.capacity) or 0
    UI:Draw()
end

-- Draft clicks only affect the popup preview. Save commits the whole order
-- as one undoable change. Unpicked slots keep their existing relative order.
local function togglePick(p,slot)
    for i,id in ipairs(p.draft) do
        if id==slot then
            table.remove(p.draft,i)
            UI:DrawPlan()
            return
        end
    end
    p.draft[#p.draft+1]=slot
    UI:DrawPlan()
end

local function undo(p)
    local last = table.remove(p.history)
    if not last then return end
    clearSelection(p)
    p.scope.order,p.offset = last.order,last.offset
    UI:Draw()
end

-- GetCursorPosition uses screen pixels. The frame and row offsets are in UI
-- units. Drop outside the list to cancel without modifying the saved order.
local function dropPosition(p)
    local x,y = GetCursorPosition()
    local scale,left,top = p.frame:GetEffectiveScale(),p.frame:GetLeft(),p.frame:GetTop()
    if not left or not top then return end
    x,y = x/scale-left,top-y/scale-p.inset-p.rowTop
    if x<11 or x>p.w-11 or y<0 or y>=p.visible*rowHeight then return end
    return p.offset+math.floor(y/rowHeight)+1
end

local function dragFeedback(p)
    local to = dropPosition(p)
    if to==p.drag.to then return end
    p.drag.to = to
    p.guide:Hide()
    if not to then
        p.hint.label:SetText("Release outside the list to cancel")
        return
    end
    local line = to-p.offset-(to>p.drag.from and 0 or 1)
    p.guide:ClearAllPoints()
    p.guide:SetPoint("TOPLEFT",11,-(p.inset+p.rowTop+line*rowHeight-1))
    p.guide:Show()
    p.hint.label:SetText(paint(C.gold,A.SlotNames[p.selected]).."   /   Release to place at #"..to)
end

local function dragStart(b)
    local p = UI.planPopup
    if #p.list<2 or p.draft then return end
    GameTooltip:Hide()
    b.dragged = true
    p:CloseMenu()
    p.selected,p.drag = b.slotID,{from=b.position}
    UI:DrawPlan()
    if not p.drag then return end
    p.frame:SetScript("OnUpdate",function() dragFeedback(p) end)
end

local function dragStop()
    local p = UI.planPopup
    if not p.drag then return end
    local to = dropPosition(p)
    if to then change(p,p.selected,to)
    else clearSelection(p) UI:DrawPlan() end
end

local function rowClick(mouse,b)
    if b.dragged then return end
    local p = UI.planPopup
    if p.draft then togglePick(p,b.slotID)
    elseif mouse=="RightButton" then change(p,b.slotID,1)
    elseif p.selected and p.selected~=b.slotID then change(p,p.selected,b.position)
    else
        p:CloseMenu()
        p.selected = not p.selected and b.slotID or nil
        UI:DrawPlan()
    end
end

local function createPopup()
    local f = CreateFrame("Frame","PvPAltTrackerPlan",UIParent)
    f:Hide()
    f:SetFrameStrata("FULLSCREEN_DIALOG")
    f:SetPoint("CENTER",UIParent,"CENTER")
    f:SetMovable(true)
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart",function() f:StartMoving() end)
    f:SetScript("OnDragStop",function() f:StopMovingOrSizing() end)
    table.insert(UISpecialFrames,"PvPAltTrackerPlan")

    -- Reuse the tracker skin without borrowing its character, scroll position
    -- or frame pool. The slash command can run before the tracker ever opens.
    local p = {frame=f,pool={},offset=0,BeginDraw=UI.BeginDraw,EndDraw=UI.EndDraw,
        CloseMenu=UI.CloseMenu,Menu=UI.Menu,Draw=function() UI:Draw() end,
        ApplyTheme=UI.ApplyTheme,Control=UI.Control,
        Cell=UI.Cell,Meter=UI.Meter,Range=UI.Range}
    p.guide = CreateFrame("Frame",nil,f)
    p.guide:SetFrameLevel(f:GetFrameLevel()+20)
    p.guide:EnableMouse(false)
    local line = p.guide:CreateTexture(nil,"OVERLAY")
    line:SetAllPoints()
    line:SetColorTexture(1,.81,.35,1)
    p.guide:Hide()
    f:EnableMouseWheel(true)
    f:SetScript("OnMouseWheel",function(_,delta)
        p:CloseMenu()
        p.offset = math.max(0,math.min(p.maxOffset,p.offset-delta*2))
        UI:DrawPlan()
    end)
    f:SetScript("OnHide",function()
        clearSelection(p)
        if p.restorePoint then
            f:ClearAllPoints()
            f:SetPoint(unpack(p.restorePoint))
        end
        p.restorePoint,p.vendor,p.vendorWidth=nil,nil,nil
        p.c,p.scope,p.history,p.list = nil,nil,nil,nil
        GameTooltip:Hide()
    end)
    return p
end

function UI:ClosePlan()
    if self.planPopup then self.planPopup.frame:Hide() end
end

function UI:CloseVendorPlan()
    local p=self.planPopup
    if not p or not p.vendor then return end
    -- Keep work in progress if the player walks away while building an order.
    if p.draft then p.vendor=nil else self:ClosePlan() end
end

local function placeByVendor(p)
    local m,f=MerchantFrame,p.frame
    if not m or not m:IsShown() or not m:GetLeft() or not m:GetTop() then return end
    local scale=m:GetEffectiveScale()/UIParent:GetEffectiveScale()
    local left,right=m:GetLeft()*scale,(m:GetLeft()+m:GetWidth())*scale
    local screen=UIParent:GetWidth()
    local onRight=screen-right>=left
    p.vendorWidth=math.max(538,math.min(704,math.floor((onRight and screen-right or left)-16)))
    local x=onRight and right+8 or left-p.vendorWidth-8
    p.restorePoint={f:GetPoint()}
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT",UIParent,"TOPLEFT",x,math.min(-6,m:GetTop()*scale-UIParent:GetHeight()))
end

function UI:OpenPlan(guid,vendor)
    local db = A.db
    local c = db.chars[guid or A.current]
    if vendor and (not c or db.demo or db.unsupported or guid~=A.current) then return false end
    if not c then
        local first = A.Roster(db)[1]
        c = db.chars[self.guid] or (first and first.c)
    end
    if not c then return false end
    self:CloseMenu()
    self.planPopup = self.planPopup or createPopup()
    local p = self.planPopup
    p.c = c
    p.vendor=vendor
    if vendor then placeByVendor(p) end
    p.frame:Show()
    self:DrawPlan()
    return true
end

local function toolbar(p)
    local c, native = p.c, p.theme=="Blizzard"
    local right = p.w-(native and 10 or 42)
    if native then p.shell.TitleText:SetText("PvP Alt Tracker  /  Plan")
    else
        p:Cell(p.w-39,8,29,26,"X","edit",function() UI:ClosePlan() end,"Close plan")
    end
    local scope = c.perSpec and (c.specName or "Per spec") or "Character"
    local name = paint(C.gold,A.db.demo and "Demo plan   " or "Plan   ")..A.CharName(c).."   "..paint(C.dim,scope)
    p:Cell(11,8,right-258,26,name,"clear",nil,nil,"LEFT")
    p:Control(right-244,8,64,26,"Gear",false,function()
        UI:ClosePlan()
        if not UI.frame or not UI.frame:IsShown() then UI:Open() end
        UI:Switch("Gear",c.guid)
    end,"Open Gear to edit targets and switch character or spec.")
    local back = p:Control(right-177,8,65,26,"Undo",false,function() undo(p) end,
        "Undo the last move or reset in this plan.")
    local reset = p:Control(right-109,8,109,26,"Reset order",false,function() change(p) end,
        "Restore the default slot order. Your targets stay the same.")
    local canUndo, canReset = not p.draft and #p.history>0, not p.draft and p.scope.order~=nil
    back:SetEnabled(canUndo)
    reset:SetEnabled(canReset)
    if not native then
        back:SetAlpha(canUndo and 1 or .45)
        reset:SetAlpha(canReset and 1 or .45)
    end
end

local function summary(p,first)
    local space = p.w-22
    local middle,right = math.floor(space*.26),math.floor(space*.31)
    local left = space-middle-right
    local tooltip = detail(first)
    p:Cell(11,39,left,29,A.NextPurchaseLabel(first),"current",nil,tooltip,nil,small)
    local held = "Conq held   "..paint(C.gold,first.available or "?")
    if first.currency~="conquest" then held = "To earn   "..amount(first.needed,first.currency) end
    p:Cell(11+left,39,middle,29,held,"bar",nil,tooltip,nil,small)
    local cq = first.conqNeeded
    local deficit = cq and (cq..(first.row.issue and "?" or "")) or "?"
    p:Cell(11+left+middle,39,right,29,"Conq to next item   "..paint(cq==0 and C.good or C.gold,deficit),
        "head",nil,tooltip,nil,small)
    if first.currency=="conquest" and first.cost and first.available then
        p:Meter(first.available,first.cost)
    end
end

-- The shortcuts stay in equipment order even as the list below moves.
local function quickTargets(p,bySlot,columns)
    local space,edge = p.w-22,p.w-11
    if p.draft then
        local progress = #p.draft.."/"..#p.list.." picked"
        p:Cell(11,70,space-207,22,paint(C.gold,"Order preview   ")..progress,"clear",nil,nil,"LEFT",small)
        p:Control(edge-204,69,84,23,"Cancel",false,function()
            clearSelection(p)
            UI:DrawPlan()
        end,"Discard this preview.",false,"cancelOrder")
        p:Control(edge-117,69,117,23,"Save order",true,function()
            change(p,p.draft)
        end,"Save all picks together. Remaining slots keep their relative order.",false,"saveOrder")
    else
        p:Cell(11,70,space-344,22,paint(C.gold,"Quick Target"),"clear",nil,
            "Click a slot to make it next, or build an order for several slots.","LEFT",small)
        p:Control(edge-341,69,121,23,"Weapons first",false,function()
            change(p,{16,17})
        end,"Prioritise main hand and off hand. Remaining slots keep their order.")
        p:Control(edge-217,69,94,23,"Tier first",false,function()
            change(p,{1,3,5,10,7})
        end,"Prioritise head, shoulders, chest, hands and legs. Only pending slots move.")
        p:Control(edge-120,69,120,23,paint(C.gold,"Build order"),false,function()
            clearSelection(p)
            p.draft,p.offset={},0
            UI:DrawPlan()
        end,"Click slots in the order you want to buy them. Preview prices before saving.",false,"buildOrder")
    end
    local width = space/columns
    local index = 0
    for _,slot in ipairs(A.Slots) do
        local entry = bySlot[slot]
        if entry then
            local x = 11+(index%columns)*width
            local y = 93+math.floor(index/columns)*26
            local placed = p.draft and entry.position<=#p.draft
            local active = placed or (not p.draft and entry.position==1)
            local rank = (not p.draft or placed) and entry.position..". " or ""
            local hint = active and "Already next." or "Click to make this your next purchase."
            if p.draft then
                hint = placed and "Click to remove this pick." or "Click to pick #"..(#p.draft+1).."."
            end
            p:Control(x,y,width,25,rank..A.SlotNames[slot],active,function()
                if p.draft then togglePick(p,slot) else change(p,slot,1) end
            end,title(entry).."\n"..hint,false,"quick"..slot)
            index = index+1
        end
    end
end

local function headings(p)
    local cols,x = {},11
    local function add(key,label,w,tip,align)
        cols[key]={x=x,w=w,align=align}
        p:Cell(x,p.rowTop-23,w,23,paint(C.gold,label),"head",nil,tip,align,small)
        x=x+w
    end
    local space=p.w-22
    local creditWidth=space>=656 and 92 or 0
    local moveWidth=#p.list==1 and 0 or space<600 and 78 or 96
    add("order","#",34,"Purchase position")
    add("slot","Slot",94,moveWidth>0 and reorderHint or nil,"LEFT")
    add("target","Target",space-318-moveWidth-creditWidth,"Click a target to change it directly in Plan.")
    if creditWidth>0 then add("credit","Using",creditWidth,"Carried Heraldry or weapon tokens applied here.") end
    add("cost","Cost",94,"After credits, before spending currency.")
    add("earn","To earn",96,"Additional currency needed after earlier purchases.")
    if moveWidth>0 then add("move",p.draft and "Pick" or "Move",moveWidth,
        p.draft and "Click a row to add or remove a pick." or "Move the slot one place. "..reorderHint) end
    return cols
end

local function purchaseRow(p,cols,i)
    local entry = p.list[i]
    local y = p.rowTop+(i-p.offset-1)*rowHeight
    local selected = p.selected==entry.slot or (p.draft and i<=#p.draft)
    local style = selected and "active" or i==1 and "current" or i%2==0 and "even" or "odd"
    local function tooltip()
        if p.drag then return end
        if p.draft then return detail(entry).."\n"..(selected and "Remove this pick." or "Pick this slot next.") end
        if not cols.move then return detail(entry) end
        local hint = reorderHint
        if p.selected then
            hint = selected and "Click to cancel selection." or "Click to move "..A.SlotNames[p.selected].." to #"..i.."."
        end
        return detail(entry).."\n"..hint
    end
    local function cell(key,text)
        local col = cols[key]
        if not cols.move then
            p:Cell(col.x,y,col.w,rowHeight,text,style,nil,tooltip,col.align,small)
            return
        end
        local b = p:Cell(col.x,y,col.w,rowHeight,text,style,rowClick,tooltip,col.align,small,"purchase")
        if not b.slotID then
            b:RegisterForDrag("LeftButton")
            b:SetScript("OnMouseDown",function(self) self.dragged=nil end)
            b:SetScript("OnDragStart",dragStart)
            b:SetScript("OnDragStop",dragStop)
        end
        b.slotID,b.position = entry.slot,i
    end
    cell("order",paint(selected and C.gold or C.text,p.selected==entry.slot and ">" or i))
    cell("slot",paint(selected and C.gold or C.text,A.SlotNames[entry.slot]))
    -- Keep the target column in its own pool in every mode. Otherwise
    -- highlighting a drag reassigns the mouse-down frame to a different row.
    local target=cols.target
    local editing=not p.draft and not p.selected
    local targetButton=p:Cell(target.x,y,target.w,rowHeight,
        paint(C.aqua,targets[entry.row.target]..(editing and "  v" or "")),style,
        function(mouse,b)
            if not editing or mouse=="RightButton" then rowClick(mouse,b)
            else A.EditGearTarget(p,p.c,entry.row,b) end
        end,editing and function() return detail(entry).."\nClick to change the target." end or tooltip,
        nil,small,"planTarget")
    targetButton.slotID,targetButton.position=entry.slot,i
    if cols.credit then cell("credit",paint(C.dim,credit(entry))) end
    local cost = amount(entry.cost,entry.currency)
    cell("cost",entry.currency=="conquest" and paint(C.gold,cost) or cost)
    local earn = entry.needed==0 and "Funded" or amount(entry.needed,entry.currency)
    if entry.row.issue and entry.needed then earn = earn.."?" end
    cell("earn",paint(entry.row.issue and C.warn or entry.needed==0 and C.good or C.gold,earn))
    if not cols.move then return end
    if p.draft then
        cell("move",paint(selected and C.gold or C.aqua,selected and "Remove" or "Pick"))
        return
    end
    local half = cols.move.w/2
    local function step(label,to,x)
        local action
        if p.list[to] then action = function() change(p,entry.slot,to) end end
        p:Cell(x,y,half,rowHeight,paint(action and C.aqua or C.dim,action and label or "-"),
            action and "bar" or style,action,nil,nil,small)
    end
    step("Up",i-1,cols.move.x)
    step("Down",i+1,cols.move.x+half)
end

function UI:DrawPlan()
    local p = self.planPopup
    if not p or not p.frame:IsShown() then return end
    local c = p.c
    if not c or A.db.chars[c.guid]~=c then self:ClosePlan() return end
    local scope = A.Choices(c)
    if p.scope~=scope then
        clearSelection(p)
        p.scope,p.history,p.offset = scope,{},0
    end
    local list,bySlot = A.Purchases(c,p.draft),{}
    for i,entry in ipairs(list) do
        entry.position=i
        bySlot[entry.slot]=entry
    end
    if p.selected and (#list<2 or not bySlot[p.selected]) then clearSelection(p) end
    -- A vendor purchase may remove a row while an order is being built.
    if p.draft then
        for i=#p.draft,1,-1 do
            if not bySlot[p.draft[i]] then table.remove(p.draft,i) end
        end
        if #list<2 then clearSelection(p) end
    end
    if p.drag or (p.menu and p.menu:IsShown()) then
        for i,entry in ipairs(p.list) do
            if not list[i] or list[i].slot~=entry.slot then clearSelection(p) break end
        end
    end
    p.list = list
    p:BeginDraw()
    p.w = math.max(538,math.min(p.vendorWidth or 704,math.floor(UIParent:GetWidth())-20))
    local perLine = math.floor((p.w-22)/110)
    local lines = math.ceil(#list/perLine)
    local columns = math.ceil(#list/math.max(1,lines))
    p.rowTop = #list>1 and 121+lines*26 or 96
    local fixed = p.inset+p.rowTop+38
    p.capacity = math.max(3,math.floor((UIParent:GetHeight()-fixed-20)/rowHeight))
    local first,last = p:Range(#list,p.capacity)
    p.visible = last-first+1
    p.frame:SetSize(p.w,#list==0 and 86+p.inset or fixed+p.visible*rowHeight)
    p.h=math.max(210,p.frame:GetHeight()-p.inset)
    p.guide:SetSize(p.w-22,2)
    toolbar(p)
    if #list==0 then
        local plan = A.GetPlan(c)
        local message = "All gear targets met."
        if not c.items or c.scanPending then message = "Waiting for an inventory scan."
        elseif c.stale then message = "Previous season data. Log in on this character to refresh."
        elseif plan.finished<plan.targets then message = "No purchases planned. Check missing or pinned items in Gear."
        elseif plan.targets==0 then message = "No purchases planned. Choose targets in Gear." end
        p:Cell(11,39,p.w-22,34,message,"bar")
    else
        summary(p,list[1])
        if #list>1 then quickTargets(p,bySlot,columns) end
        local cols = headings(p)
        for i=first,last do purchaseRow(p,cols,i) end
        local hint = "Drag a row or click two rows to move. Right-click to make next."
        if #list==1 then hint = "One purchase remaining. Click Target to change it." end
        if p.draft then hint = "Pick slots in order. Click again to remove. Unpicked slots follow." end
        if p.selected then hint = "Moving "..A.SlotNames[p.selected].."     Click a destination or the same slot to cancel." end
        if p.maxOffset>0 then hint = first.."-"..last.." / "..#list.."   Scroll    "..hint end
        p.hint = p:Cell(11,p.rowTop+p.visible*rowHeight+3,p.w-22,25,paint(p.selected and C.gold or C.dim,hint),
            "clear",nil,nil,"CENTER",small)
        if p.drag then
            p.drag.to=false
            dragFeedback(p)
        end
    end
    p:EndDraw()
end
