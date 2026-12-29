local _, A = ...
local UI,C,paint=A.UI,A.Colors,A.Paint
local kindName={conquest="Conquest",tier="PvP tier",craft="Crafted PvP",honor="Honor",bloody="Bloody Token",
    old="Older season",other="Other",unknown="Unverified"}
local targets={"keep","conquest","craft","bloody","honor"}
local modes={keep="Keep",conquest="Conquest",craft="Crafted",bloody="Bloody Tokens",honor="Honor",ignore="-"}
local modeHelp={
    keep="Keep the equipped item.",
    conquest="Conquest gear, converted pieces and PvE gear with 344 PvP scaling count.",
    craft="Plan for crafted PvP gear. Costs are shown in Heraldry units.",
    bloody="Gear with 331 PvP scaling meets this target. Some slots have no Bloody Token vendor item.",
    honor="Gear with 331 PvP scaling meets this target. The Honor total also includes Jeweler's Settings.",
    ignore="This slot was excluded in an earlier plan. Choose a target to include it.",
}
local setupNames={auto="Auto",dual="Dual wield",twohand="Two-hand",shield="Shield",offhand="Held off-hand",titan="Dual 2H"}
local weaponNames={one="One-hand",caster="Caster main hand",two="Two-hand",off="Held off-hand",shield="Shield",dualTwo="Fury Battleaxe"}
local socketNames={none="Missing",pve="Jewelbinder",noSocket="No socket",empty="Unsocketed",gem="Gemmed",ineligible="Ineligible",absent="No item",unknown="Unknown"}
local unit={conquest=" CQ",bloody=" BT",craft=" Heraldry",honor=" Honor"}
A.GearTargets,A.GearUnits,A.GearWeapons=modes,unit,weaponNames
local zone={equip="Equipped",bag="Bags",bank="Bank"}
-- Display completion without changing the saved goal or its pricing units.
local function shownTarget(r) return r.done and "keep" or r.target end
local function issues(p)
    if not p.partial then return "" end
    return "\n"..paint(C.warn,"Partial estimate").."\n"..table.concat(p.issues,"\n")
end
function A.Net(w)
    if w.unknown and w.cost>0 then return paint(C.dim,"?") end
    return paint(w.net>0 and C.gold or w.partial and C.warn or C.good,w.net..(w.partial and "?" or ""))
end
function A.OwnershipTip(c,p)
    return "Conquest slots  "..p.owned.."/"..p.slots..
        "\n"..p.equipped.." equipped   "..p.bags.." bags   "..p.bank.." bank"..
        "\nCounts unique pieces with 344 PvP scaling, including crafted and converted gear."..
        "\n"..setupNames[p.setup].." / "..p.slots.." usable slots."..
        "\n"..p.finished.."/"..p.targets.." targets finished, excluding skipped slots."..
        "\nInventory: "..A.Age(c.itemsAt or (c.items and c.seen)).."  /  Bank: "..A.Age(c.bankAt)..issues(p)
end
local function targetTip(p)
    return "Target  "..p.finished.."/"..p.targets..
        "\nSlots where you own the piece your target calls for, including bags and bank."..
        "\n331 PvP scaling covers Honor or Bloody Tokens. Automatic targets then advance to Conquest."..
        "\nClick the next purchase to change your plan."..issues(p)
end
-- Keep the Gear shortcut and the Plan window in sync as priorities change.
function A.NextPurchaseLabel(entry)
    local row=entry.row
    local cost=(entry.cost or "?")..unit[entry.currency]
    if row.credit then cost=row.tokens..(row.tokens==1 and " token" or " tokens") end
    local color=entry.currency=="conquest" and not row.credit and C.gold or C.text
    local label=paint(C.text,"Next: "..A.SlotNames[entry.slot].." ")..paint(color,cost)
    return label,cost
end
local function planButton(c,p)
    local entry=A.Purchases(c)[1]
    if not entry then
        if not c.items or c.scanPending then return "Plan Pending","Waiting for an inventory scan." end
        if c.stale then return "Plan Stale","Log in on this character to refresh the inventory." end
        if p.targets>0 and p.finished==p.targets then return "Plan Complete","All gear targets met." end
        return "Plan No purchases","Check your gear targets and pinned items."
    end
    local row,slot=entry.row,A.SlotNames[entry.slot]
    local currency=unit[entry.currency]
    local label,cost=A.NextPurchaseLabel(entry)
    local tip="Next purchase   /   "..slot.."   /   "..modes[row.target]..
        "\nCost   "..cost.."   /   To earn   "..(entry.needed or "?")..currency..
        (row.issue and "\n"..paint(C.warn,row.issue) or "")..
        "\nClick to open Plan and change the purchase order."
    return label,tip
end
local function stock(name,r)
    return name..": "..r.need.." needed, "..r.used.." of "..r.owned.." used, "..r.buy.." short"
end
function A.WalletTip(title,p,k)
    local w=p[k]
    local t={title.."  /  shopping list"}
    for _,slot in ipairs(A.Slots) do
        local r=p.rows[slot]
        if r.upgrade and k==r.upgrade.cost then
            t[#t+1]=A.SlotNames[slot].."   "..(r.upgrade.price or "?")..unit[k].."   after Honor"
        elseif r.cost==k or (k=="conquest" and r.cost=="craft") then
            t[#t+1]=A.SlotNames[slot].."   "..(r.price or "?")..unit[r.cost]..(r.credit and "   covered by token" or "")
        end
    end
    if k=="honor" and p.checkSockets then
        t[#t+1]=p.sockets.buy.." settings at "..((A.db.prices or A.Season).setting or "?").." Honor each"
        t[#t+1]=stock("Infused Heliotrope",p.reagent)
        t[#t+1]="Optional reagent purchase: +"..p.sockets.optionalHonor.." Honor (excluded)"
    elseif k=="conquest" then
        t[#t+1]=stock("Heraldry",p.heraldry)
        t[#t+1]="Heraldry shortage: "..p.heraldry.buy.." x "..((A.db.prices or A.Season).heraldry or "?").." CQ"
        t[#t+1]="Weapon tokens: "..p.tokens.used.." of "..p.tokens.owned.." applied"
    end
    t[#t+1]="Gross "..w.gross.."   -   Credits "..w.credit.."   =   Cost "..w.cost
    t[#t+1]="Balance "..(w.unknown and "?" or w.balance).."   /   Earn "..A.Net(w)
    return table.concat(t,"\n")..issues(p)
end
local function gemsNeeded(n)
    return n..(n==1 and " gem needed" or " gems needed")
end
local function gemSummary(s)
    if s.gems+s.empty==0 then return s.gemUnknown>0 and "Gems unknown" or "No sockets" end
    local text=s.gems.."/"..(s.gems+s.empty).." gems"
    if s.gemUnknown>0 then text=text.."  ("..s.gemUnknown.." unknown)" end
    return text
end
function A.SocketTip(p)
    local s=p.sockets
    local lines={"Equipped gear  /  "..gemSummary(s),gemsNeeded(s.empty)}
    for _,slot in ipairs(A.Slots) do
        local r=p.rows[slot]
        if r.empty and r.empty>0 then
            lines[#lines+1]=A.SlotNames[slot].."   "..gemsNeeded(r.empty)
        elseif r.socket=="pve" and not r.deferred and r.mode~="ignore" then
            lines[#lines+1]=A.SlotNames[slot].."   Miasmic Jewelbinder"
        elseif r.socket=="unknown" then
            lines[#lines+1]=A.SlotNames[slot].."   Unknown"
        end
    end
    if s.gemUnknown>0 then lines[#lines+1]="Log in on this character to refresh unknown items." end
    if not p.checkSockets then
        lines[#lines+1]="Missing socket checks are off in Gear settings."
        return table.concat(lines,"\n")
    end
    if s.jewelbinders>0 then
        lines[#lines+1]="PvE sockets   "..s.jewelbinders.." needed. No Honor cost."
    end
    return table.concat(lines,"\n").."\n \nVenomous Jeweler's Settings\nHead, wrists and waist  /  "..s.socketed.."/"..s.settingSlots.." socketed"..
        "\n"..s.missing.." eligible missing   -   "..s.owned.." held   =   "..s.buy.." to buy"..
        "\n"..s.deferred.." deferred   "..s.unknown.." unknown   "..s.ignored.." ignored"..
        "\n"..s.ineligible.." ineligible   "..s.absent.." absent"..
        "\n"..stock("Infused Heliotrope",p.reagent).."\nOptional Honor for shortage: "..s.optionalHonor..
        "\n"..s.honor.." Honor for settings only. No settings for replacements."..issues(p)
end
local function socketLabel(i)
    if i.socketCount and i.socketCount>1 and (i.gemCount or 0)>0 then
        return i.gemCount.."/"..i.socketCount.." gemmed"
    end
    return socketNames[i.socket] or "-"
end
-- Status fills supply white text. Keep unverified and ineligible items neutral.
local socketStyle={none="statusRed",pve="statusRed",empty="statusYellow"}
local function socketText(r)
    local label=socketLabel(r)..(r.deferred and " *" or "")
    if socketStyle[r.socket] then return label end
    return paint(r.socket=="gem" and C.good or C.dim,label)
end
local function socketTip(r,i,details)
    local lines={A.SlotNames[r.slot].."  /  "..socketLabel(details)}
    if i then lines[#lines+1]=i.name or "Item" end
    if details.socket=="unknown" then
        lines[#lines+1]="Socket eligibility unconfirmed. No purchase included."
    elseif details.socket=="pve" then
        lines[#lines+1]="Use a Miasmic Jewelbinder for this PvE socket. No Honor cost."
    elseif details.socketCount then
        lines[#lines+1]=details.gemCount.." filled   /   "..gemsNeeded(details.empty)
    elseif details.socket=="none" then
        lines[#lines+1]="Use a Venomous Jeweler's Setting for this PvP socket."
    elseif details.socket=="ineligible" then
        lines[#lines+1]="No eligible socket item detected for this piece."
    end
    if not r.settingSlot then
        lines[#lines+1]="Extra armour sockets are limited to helms, bracers and belts."
    elseif r.mode=="ignore" then
        lines[#lines+1]="Excluded from the settings plan."
    elseif (details.socket=="none" or details.socket=="pve") and (i~=r.equipped or r.deferred) then
        lines[#lines+1]="Excluded from totals until the target piece is equipped."
    elseif details.socket=="none" then
        lines[#lines+1]="One setting included before subtracting stock."
    end
    return table.concat(lines,"\n")
end
local function enchantText(state)
    if state=="applied" then return paint(C.good,"Enchanted") end
    if state=="missing" then return "Missing" end
    return paint(C.dim,state=="unknown" and "Unknown" or "-")
end
local function enchantTip(slot,i,state)
    local text=A.SlotNames[slot].."  /  Enchant\n"..(i.name or "Item").."\n"
    if state=="unknown" then
        return text..(i.loc=="bank" and "Reopen this character's bank to refresh." or "Log in on this character to refresh.")
    end
    local kind=slot==7 and "Leg enhancement" or "Permanent enchant"
    return text..kind..(state=="applied" and " applied." or " missing.")
end
local function itemName(i)
    if not i then return paint(C.dim,"-") end
    local color=({conquest="c7afff",tier="c7afff",craft=C.aqua,bloody="ff988e",honor="7dbfff",unknown=C.warn})[i.kind] or C.dim
    return A.Icon(i.icon)..paint(color,i.name or ("Item "..(i.id or "?")))
end
A.GearItemName=itemName
local function itemLevels(i,narrow)
    if not i then return paint(C.dim,"-") end
    local actual=paint(i.ilvl and C.text or C.dim,i.ilvl or "?")
    if narrow then return actual end
    return actual..paint(C.dim," / ")..paint(i.pvpLevel and C.aqua or C.dim,i.pvpLevel or "-")
end
local function itemTip(c,i)
    if not i then return "No piece recorded" end
    local label=kindName[i.kind] or "Unknown"
    if i.id and i.pvpLevel and not A.Season.catalog[i.id] then
        if i.kind=="conquest" then label="Conquest equivalent"
        elseif i.kind=="honor" or i.kind=="bloody" then label="Honor / Bloody Tokens equivalent" end
    end
    local t={i.link or i.name or "Item",label,zone[i.loc].."  /  "..A.Age(i.loc=="bank" and c.bankAt or c.itemsAt or c.seen)}
    t[#t+1]="Item level: "..(i.ilvl or "?").."   /   PvP scaling: "..(i.pvpLevel or "Unconfirmed")
    if not i.ilvl then
        t[#t+1]=i.loc=="bank" and "Reopen this character's bank to refresh." or "Log in on this character to refresh."
    end
    if i.id then t[#t+1]="Item "..i.id end
    if i.originalID then
        local origin=kindName[A.Season.catalog[i.originalID]]
        t[#t+1]="Catalyst source   Item "..i.originalID..(origin and " ("..origin..")" or "")
    end
    if i.weapon then t[#t+1]=weaponNames[i.weapon] end
    if i.source then t[#t+1]=i.source end
    if i.unique then t[#t+1]="Unique group "..i.unique.."   limit "..(i.uniqueLimit or 1) end
    if i.socket=="pve" or i.socket=="none" then
        if A.db.prefs.checkSockets then
            t[#t+1]=i.socket=="pve" and "Missing socket   Miasmic Jewelbinder" or "Missing socket   Venomous Jeweler's Setting"
        end
    elseif i.socket then t[#t+1]="Socket: "..socketLabel(i) end
    if i.kind=="unknown" then t[#t+1]="Automatic detection could not confirm the item type." end
    return table.concat(t,"\n")
end
local function rowCost(r)
    if r.done then return paint(C.good,"Ready") end
    if r.mode=="ignore" or r.skipped then return paint(C.dim,"-") end
    if r.credit then return paint(C.aqua,"Token") end
    if not r.price then return paint(C.warn,"?") end
    return paint(C.gold,r.price..unit[r.cost]..(r.issue and "?" or ""))
end
local slotStyle={complete="statusGreen",unfinished="statusYellow",wrong="statusRed"}
local slotLegend="Equipped gear\nGreen   Complete for this target\nYellow   Needs an enchant, socket or gem\nRed   Missing or incorrect piece\nUncoloured   Ignored or unverified"
local function slotTip(r)
    if r.slotStatus=="complete" then return paint(C.good,"Complete for this target.") end
    if r.slotStatus=="wrong" then
        local reason=r.equipped and "Equipped item does not match the plan." or "Nothing equipped."
        if r.done then
            local where=r.best.loc=="equip" and "in another slot" or r.best.loc=="bank" and "in the bank" or "in your bags"
            reason=reason.."\nTarget piece "..where.."."
        end
        return paint(C.bad,reason)
    end
    if r.slotStatus=="ignored" then return paint(C.dim,"Ignored in this plan.") end
    if r.slotStatus=="unknown" then
        return paint(C.dim,"Unverified. Log in on this character to refresh.")
    end
    local missing={}
    if r.enchant=="missing" then missing[#missing+1]=r.slot==7 and "leg enhancement" or "enchant" end
    if r.socket=="none" then missing[#missing+1]="socket and gem (Venomous Jeweler's Setting)"
    elseif r.socket=="pve" then missing[#missing+1]="socket and gem (Miasmic Jewelbinder)"
    elseif (r.empty or 0)>0 then missing[#missing+1]=r.empty==1 and "1 gem" or r.empty.." gems" end
    return paint("ffda65","Missing "..table.concat(missing,", ")..".")
end
local function rowTip(c,r,columns)
    local t={A.SlotNames[r.slot].."  /  "..modes[shownTarget(r)],slotTip(r)}
    if r.done then
        t[#t+1]=modes[r.target].." target met   /   "..zone[r.best.loc].."   "..itemName(r.best)
        t[#t+1]="Choose a purchase target to plan a new piece."
    else
        t[#t+1]=modeHelp[r.target]
        if r.choice.replace then t[#t+1]="Waiting for a new piece. Existing copies are excluded." end
    end
    if r.upgrade then
        t[#t+1]="Once you own Honor gear, this slot switches to Conquest."
        t[#t+1]="Conq Needed already includes the upgrade ("..(r.upgrade.price or "?").." CQ)."
    end
    if r.choice.pin then t[#t+1]="Pinned: "..(r.done and itemName(r.best) or "Item unavailable") end
    if r.weapon then t[#t+1]=weaponNames[r.targetID and "dualTwo" or r.weapon] end
    if r.slot==13 or r.slot==14 then
        t[#t+1]="Default price: "..(r.slot==13 and "Medallion" or "Insignia")..". Override for a different trinket."
    end
    local manual=r.upgrade and r.choice.honorCost or r.choice.cost
    if r.price then t[#t+1]="Gross: "..r.price..unit[r.cost]..(manual and " (manual)" or "") end
    if r.credit then t[#t+1]=r.tokens.." weapon token(s) cover "..r.credit.." CQ" end
    if r.target=="craft" then
        t[#t+1]="Extra materials (representative recipe):"
        t[#t+1]=A.CraftMaterials(c.class,r.slot,r.weapon)
        t[#t+1]="Check recipe, optional reagents and commission separately."
    end
    if r.deferred and r.socket=="none" then t[#t+1]="Setting deferred until replacement is equipped." end
    if r.issue then t[#t+1]=paint(C.warn,r.issue) end
    if r.owned then t[#t+1]="Counted in ownership: "..itemName(r.owned) end
    t[#t+1]="Click the slot to set a fixed target. Right-click to restore automatic targeting."
    if columns.cost and r.mode~="keep" and r.mode~="ignore" then t[#t+1]="Click Cost to adjust the price." end
    return table.concat(t,"\n")
end

local function commit(c,slot,choice)
    A.Choices(c)[slot]=choice
    A.Invalidate(c)
end
local function pinMenu(c,r,shown,b)
    local entries={}
    local function add(i,label)
        if r.choice.pin==i.uid then
            entries[#entries+1]={"Unpin and reset target",function() commit(c,r.slot,nil) end,
                "Restore the default target for "..A.SlotNames[r.slot]..".","active"}
        else
            entries[#entries+1]={label,function() commit(c,r.slot,{mode="keep",pin=i.uid}) end,
                itemTip(c,i).."\nKeep this exact piece for "..A.SlotNames[r.slot].."."}
        end
    end
    if shown then add(shown,"Pin this piece and keep it") end
    for _,i in ipairs(r.candidates) do
        if i~=shown then add(i,"Pin   "..zone[i.loc].."   "..itemName(i)) end
    end
    UI:Menu(A.SlotNames[r.slot].."  /  Items",entries,b)
end

function A.EditGearTarget(owner,c,r,b)
    local entries={}
    local current=shownTarget(r)
    for _,target in ipairs(targets) do
        local help=modeHelp[target]
        if target=="keep" and r.done then
            help="Your target is met. Keep the current plan."
        elseif target~="keep" and A.PurchaseChoice(r,target).replace then
            help=help.."\nPlan a new piece. Matching items you already own will not count."
        end
        local function selectTarget()
            local row=A.GetPlan(c).rows[r.slot]
            if target=="keep" and row.done then return end
            commit(c,r.slot,A.PurchaseChoice(row,target))
        end
        entries[#entries+1]={A.Checked(current==target)..modes[target],selectTarget,help}
    end
    owner:Menu(A.SlotNames[r.slot].."  /  Target",entries,b)
    owner.menu:SetClampedToScreen(true)
end

local function editCost(c,r,b)
    local slot=r.slot
    local function change(field,value)
        local choice=A.Copy(r.choice)
        -- A price entered in Heraldry must stay in Heraldry if the craft
        -- leaves the inventory. Legacy implicit overrides were priced in CQ.
        if field=="cost" and value and r.mode=="auto" then choice.mode=r.target end
        choice[field]=value
        commit(c,slot,choice)
    end
    local label=r.target=="craft" and "Heraldry units" or modes[r.target]
    local function override()
        -- Adjusting the starter price must not freeze the slot on Honor or
        -- carry the override into its future Conquest cost.
        local field=r.upgrade and "honorCost" or "cost"
        local value=r.choice[field]
        if r.mode=="auto" and r.target=="craft" then value=nil end
        UI:Menu(A.SlotNames[slot].."  /  "..label,{},b,{value=value,save=function(n) change(field,n) end})
    end
    local entries={{"Override cost  /  "..label,override,"Enter units per piece. Leave blank for the seasonal price.","edit"}}
    if slot==16 and r.weapon~="two" then
        for _,weapon in ipairs({"one","caster"}) do
            entries[#entries+1]={A.Checked(r.weapon==weapon)..weaponNames[weapon],function() change("weapon",weapon) end}
        end
    elseif slot>=16 and A.GetPlan(c).setup=="titan" and r.target=="conquest" then
        entries[#entries+1]={A.Checked(r.choice.weapon=="dualTwo").."Fury Battleaxe",function()
            change("weapon",r.choice.weapon~="dualTwo" and "dualTwo" or nil)
        end,"Fury Battleaxe\nUse one token for this specific Conquest model. Other two-handers use the standard cost."}
    end
    if #entries==1 then override() else UI:Menu(A.SlotNames[slot].."  /  Cost",entries,b) end
end
local function setup(c,b)
    local choices=A.Choices(c)
    local entries={}
    for _,k in ipairs({"auto","twohand","dual","shield","offhand","titan"}) do
        if k~="titan" or (c.class=="WARRIOR" and c.spec==72) then
            entries[#entries+1]={A.Checked((choices.setup or "auto")==k)..setupNames[k],function()
                choices.setup=k
                A.Invalidate(c)
            end,"Weapons\nReserves the chosen slots. Check weapon proficiency for this spec."}
        end
    end
    UI:Menu("Weapons",entries,b)
end
local function chooseCharacter(c,b)
    local entries={}
    for _,row in ipairs(A.Roster(A.db)) do
        local other=row.c
        entries[#entries+1]={A.Checked(other==c)..A.CharName(other).."   "..(other.realm or ""),
            function() UI:Switch("Gear",other.guid) end,A.CharTip(other)}
    end
    UI:Menu("Characters",entries,b)
end

-- The settings checkboxes and the table share a single column order.
local function gearColumn(key,label,title,width,compact)
    return {id="g_"..key,key=key,label=label,title=title,width=width,compact=compact}
end
A.GearColumns={
    gearColumn("item","Item name","The equipped or best owned item, based on the selected gear view.",0,0),
    gearColumn("wearing","Equipped status","Whether the best owned item is currently worn. Only available in Best owned.",86,68),
    gearColumn("level","Item level","Item level and verified PvP scaling when space permits.",84,41),
    gearColumn("target","Target","Keep means no purchase is needed. Choose a target to plan a new piece. Right-click to restore the default.",130,108),
    gearColumn("cost","Cost","Price before shared credits and balances. Click a cost in Gear to override it.",107,85),
    gearColumn("enchant","Enchant","Permanent enhancements, including leg kits, spellthread and runeforges.",94,74),
    gearColumn("socket","Socket","Gems and sockets on the selected item. Totals always use equipped gear.",102,85),
}

local function gearLayout(ui,space,narrow,best)
    local hidden=A.db.prefs.columns
    local slot={width=narrow and 73 or 86,heading="Slot",tip=slotLegend,align="LEFT"}
    local visible,columns={slot},{slot=slot}
    local spare=space-slot.width
    for _,def in ipairs(A.GearColumns) do
        local key=def.key
        if not hidden[def.id] and (key~="wearing" or best) then
            local col={width=narrow and def.compact or def.width,heading=def.label}
            if key=="item" then
                col.align="LEFT"
                col.heading=best and "Best owned" or "Equipped"
                col.tip=best and "Best owned\nBest match across equipment, bags and the last bank scan."
                    or "Equipped\nThe item worn in this slot at the last scan."
            elseif key=="wearing" then
                col.heading="Equipped"
            elseif key=="level" then
                col.heading=narrow and "iLvl" or "iLvl / PvP"
            end
            col.tip=col.tip or def.label.."\n"..def.title
            columns[key]=col
            visible[#visible+1]=col
            spare=spare-col.width
        end
    end

    -- Let long item names use the spare space. Without item names, share
    -- it across visible columns, including the always-present Slot column.
    if columns.item then columns.item.width,spare=spare,0 end
    local x=11
    for i,col in ipairs(visible) do
        local extra=math.floor(spare/(#visible-i+1))
        spare=spare-extra
        col.x,col.width=x,col.width+extra
        ui:Cell(x,131,col.width,23,paint(C.gold,col.heading),"head",nil,col.tip,col.align,"GameFontHighlightSmall")
        x=x+col.width
    end
    return columns
end

function UI:GearToolbar(c,p)
    self:Control(11,44,56,25,"Back",false,function() self:Switch(self.lastView or "Overview") end)
    self:Control(70,44,self.w-435,25,A.CharName(c).."   "..(c.specName or "?").."   v",false,
        function(_,b) chooseCharacter(c,b) end,A.CharTip(c),false,"gearAlt")
    self:Control(self.w-361,44,114,25,c.perSpec and "Per spec" or "Character",not not c.perSpec,
        function()
            if not c.spec then return end
            self:CloseMenu()
            c.perSpec=not c.perSpec
            A.Invalidate(c)
            self.offset=0
            self:Draw()
        end,
        "Plan scope\nToggle between a shared character plan and a separate plan for the last recorded spec. New spec plans copy the character plan.")
    local weapons=setupNames[p.setup] or "Unknown"
    if (A.Choices(c).setup or "auto")=="auto" then weapons="Auto ("..weapons..")" end
    self:Control(self.w-244,44,134,25,"Weapons   v",false,function(_,b) setup(c,b) end,
        "Weapons\nCurrent setting: "..weapons)
    local warn=c.stale or c.review or p.partial
    self:Cell(self.w-107,44,96,25,paint(warn and C.warn or C.good,c.stale and "Stale" or c.review and "Review" or p.partial and "Partial" or "Priced"),
        warn and "edit" or "bar",function()
            if c.review then UI:Menu("Season review",{{"I have checked this plan for the new season",function() c.review=nil end}}) end
        end,A.CharTip(c)..issues(p))
end

function UI:Gear(c)
    local p=A.GetPlan(c)
    local s,space=p.sockets,self.w-22
    local narrow=space<900
    self:GearToolbar(c,p)
    local planWidth=math.max(188,math.floor(space/6))
    local w=(space-planWidth)/6
    local font=w<130 and "GameFontHighlightSmall" or nil
    local pvp=c.ilvlPvp and math.floor(c.ilvlPvp) or "?"
    self:Cell(11,75,w,28,paint(C.aqua,"PvP iLvl "..pvp),"head",nil,function() return A.LevelTip(c) end,nil,font)
    self:Cell(11+w,75,w,28,c.items and (narrow and "CQ " or "Conq Gear ")..p.owned.."/"..p.slots or "CQ ?","head",nil,A.OwnershipTip(c,p),nil,font)
    self:Meter(p.owned,p.slots)
    self:Cell(11+2*w,75,w,28,"Target "..p.finished.."/"..p.targets,"head",nil,targetTip(p),nil,font)
    self:Meter(p.finished,p.targets)
    local planLabel,planTip=planButton(c,p)
    self:Control(11+3*w,75,planWidth,28,planLabel,false,function() self:OpenPlan(c.guid) end,planTip,false,"gearPlan")
    for i,key in ipairs({"conquest","bloody","honor"}) do
        local title=({"Conquest","Bloody Tokens","Honor"})[i]
        local label=narrow and ({"CQ","BT","Honor"})[i] or ({"Conq Needed","BT Needed","Honor Needed"})[i]
        self:Cell(11+planWidth+(i+2)*w,75,w,28,label.." "..A.Net(p[key]),"head",nil,
            function() return A.WalletTip(title,p,key) end,nil,font)
    end
    local best=A.db.prefs.gearView=="best"
    local summary=(best and "Equipped    " or "").."Armour "..s.socketed.."/"..s.settingSlots.." socketed"
    if p.checkSockets then
        if not narrow then
            summary=summary.."   ·   PvP Settings   "..s.missing.." missing   ·   "..s.owned.." held"
        end
        local cost=narrow and (s.buy==1 and " Setting to buy" or " Settings to buy") or " to buy"
        summary=A.Icon(A.SettingIcon())..summary.."   ·   "..paint(C.gold,s.buy..cost..(s.partial and "?" or ""))
        if s.jewelbinders>0 then
            local name=narrow and "Jewelbinder" or "Miasmic Jewelbinder"
            summary=summary.."   ·   "..paint(C.gold,s.jewelbinders.." "..name..(s.jewelbinders==1 and "" or "s"))
        end
        if not narrow and s.deferred>0 then summary=summary.."   ·   "..s.deferred.." deferred" end
    end
    summary=summary.."     |     "..gemSummary(s).."   ·   "..paint(s.empty>0 and C.gold or C.dim,s.empty.." unsocketed")
    self:Cell(11,104,space,24,summary,"odd",nil,function() return A.SocketTip(p) end,nil,"GameFontHighlightSmall")
    local columns=gearLayout(self,space,narrow,best)

    local first,last=self:Range(p.slots,math.floor((self.h-191)/23))
    for index=first,last do
        local slot=A.Slots[index]
        local r=p.rows[slot]
        local y=155+(index-first)*23
        local style=index%2==1 and "odd" or "even"
        local function cell(key,text,click,tip,fill,font)
            local col=columns[key]
            if not col then return end
            self:Cell(col.x,y,col.width,23,text,fill or style,click,tip,col.align,font or "GameFontHighlightSmall")
        end
        local function open(mouse,b)
            if mouse=="RightButton" then
                self:CloseMenu()
                commit(c,slot,nil)
                self:Draw()
            else
                A.EditGearTarget(self,c,r,b)
            end
        end
        local function tooltip() return rowTip(c,r,columns) end
        local i,details=r.equipped,r
        if best then i,details=r.best,r.bestDetails or r end
        local function info() return itemTip(c,i) end
        local function items() return info().."\nClick to manage pins for this slot." end
        local function pins(_,b) pinMenu(c,r,i,b) end
        local canPin=i or #r.candidates>0
        cell("slot",A.SlotNames[slot],open,tooltip,slotStyle[r.slotStatus])
        cell("item",itemName(i),canPin and pins or nil,canPin and items or nil,nil,
            not narrow and "GameFontHighlight" or nil)
        if columns.wearing then
            local worn=i and i.loc=="equip"
            local status=worn and paint(C.good,"Yes") or i and paint(C.warn,"No") or paint(C.dim,"-")
            local function location()
                if worn then return "Equipped in "..A.SlotNames[i.slot].."\n"..info() end
                return info()
            end
            cell("wearing",status,nil,i and location or nil)
        end
        cell("level",itemLevels(i,narrow),nil,i and info or nil)
        cell("target",paint(C.aqua,modes[shownTarget(r)]),open,tooltip,nil,not narrow and "GameFontHighlight" or nil)
        local function cost(_,b) editCost(c,r,b) end
        cell("cost",rowCost(r),r.mode~="keep" and r.mode~="ignore" and cost or nil,tooltip)
        cell("enchant",enchantText(details.enchant),nil,
            details.enchant and function() return enchantTip(slot,i,details.enchant) end or nil,
            details.enchant=="missing" and "statusRed" or nil)
        cell("socket",socketText(details),nil,
            details.socket and function() return socketTip(r,i,details) end or nil,socketStyle[details.socket])
    end
    local hints={first.."-"..last.." / "..p.slots,"Click slot to edit","Right-click to reset"}
    if columns.item then hints[#hints+1]="Click item to pin" end
    if columns.cost then hints[#hints+1]="Click cost to adjust" end
    local help="Gear plan\nSlot colours reflect equipped gear. Totals follow your plan."
    if columns.cost then help=help.."\nReady means owned, including bags and cached bank." end
    if columns.socket then help=help.."\n* Socket deferred until the replacement is equipped." end
    self:Footer(table.concat(hints,"   ·   "),help)
end
