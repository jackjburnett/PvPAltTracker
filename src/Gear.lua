local _, A = ...
local UI,C,paint=A.UI,A.Colors,A.Paint
local kindName={conquest="Conquest",tier="PvP tier",craft="Crafted PvP",honor="Honor",bloody="Bloody Token",
    old="Older season",other="Other",unknown="Unverified"}
local modes={auto="Auto",keep="Keep",conquest="Buy CQ",craft="Craft PvP",bloody="Buy BT",ignore="Ignore"}
local modeHelp={auto="Conquest, PvP tier or equivalent PvP craft. Budget a Conquest purchase if missing.",
    keep="Keep the equipped item. To lock an exact instance, choose a candidate below.",
    conquest="Require a vendor Conquest item.", craft="Require crafted PvP gear. Costs are Heraldry units.",
    bloody="Plan a Bloody Token purchase. No Conquest is charged.",
    ignore="Exclude from purchases and setting needs. Ownership remains visible."}
local setupNames={auto="Auto",dual="Dual wield",twohand="Two-hand",shield="Shield",offhand="Held off-hand",titan="Dual 2H"}
local weaponNames={one="One-hand",caster="Caster main hand",two="Two-hand",off="Held off-hand",shield="Shield",dualTwo="Fury Battleaxe"}
local socketNames={none="Missing",noSocket="No socket",empty="Empty",gem="Gemmed",ineligible="Ineligible",absent="No item",unknown="Unknown"}
local unit={conquest=" CQ",bloody=" BT",craft=" Heraldry"}
local zone={equip="Equipped",bag="Bags",bank="Bank"}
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
        "\nCounts unique Conquest, PvP tier and equivalent crafted pieces, including ignored slots."..
        "\n"..setupNames[p.setup].." / "..p.slots.." usable slots."..
        "\n"..p.finished.."/"..p.targets.." targets finished, excluding Ignore."..
        "\nInventory: "..A.Age(c.itemsAt or (c.items and c.seen)).."  /  Bank: "..A.Age(c.bankAt)..issues(p)
end
local function stock(name,r)
    return name..": "..r.need.." needed, "..r.used.." of "..r.owned.." used, "..r.buy.." short"
end
function A.WalletTip(title,p,k)
    local w=p[k]
    local t={title.."  /  shopping list"}
    if k=="honor" then
        t[#t+1]=p.sockets.buy.." settings at "..((A.db.prices or A.Season).setting or "?").." Honor each"
        t[#t+1]=stock("Infused Heliotrope",p.reagent)
        t[#t+1]="Optional reagent purchase: +"..p.sockets.optionalHonor.." Honor (excluded)"
    else
        for _,slot in ipairs(A.Slots) do
            local r=p.rows[slot]
            if r.cost==k or (k=="conquest" and r.cost=="craft") then
                t[#t+1]=A.SlotNames[slot].."   "..(r.price or "?")..unit[r.cost]..(r.credit and "   covered by token" or "")
            end
        end
        if k=="conquest" then
            t[#t+1]=stock("Heraldry",p.heraldry)
            t[#t+1]="Heraldry shortage: "..p.heraldry.buy.." x "..((A.db.prices or A.Season).heraldry or "?").." CQ"
            t[#t+1]="Weapon tokens: "..p.tokens.used.." of "..p.tokens.owned.." applied"
        end
    end
    t[#t+1]="Gross "..w.gross.."   -   Credits "..w.credit.."   =   Cost "..w.cost
    t[#t+1]="Balance "..(w.unknown and "?" or w.balance).."   /   Earn "..A.Net(w)
    return table.concat(t,"\n")..issues(p)
end
local function gemSummary(s)
    if s.gems+s.empty==0 then return s.gemUnknown>0 and "Gems unknown" or "No sockets" end
    local text=s.gems.."/"..(s.gems+s.empty).." gems"
    if s.gemUnknown>0 then text=text.."  ("..s.gemUnknown.." unknown)" end
    return text
end
function A.SocketTip(p)
    local s=p.sockets
    local lines={"Equipped gear  /  "..gemSummary(s),s.empty.." empty sockets"}
    for _,slot in ipairs(A.Slots) do
        local r=p.rows[slot]
        if r.empty and r.empty>0 then
            lines[#lines+1]=A.SlotNames[slot].."   "..r.empty.." empty"
        elseif r.socket=="unknown" then
            lines[#lines+1]=A.SlotNames[slot].."   Unknown"
        end
    end
    if s.gemUnknown>0 then lines[#lines+1]="Log in on this character to refresh unknown items." end
    return table.concat(lines,"\n").."\n \nVenomous Jeweler's Settings\nHead, wrists and waist  /  "..s.socketed.."/"..s.settingSlots.." socketed"..
        "\n"..s.missing.." eligible missing   -   "..s.owned.." held   =   "..s.buy.." to buy"..
        "\n"..s.deferred.." deferred   "..s.unknown.." unknown   "..s.ignored.." ignored"..
        "\n"..s.ineligible.." ineligible   "..s.absent.." absent"..
        "\n"..stock("Infused Heliotrope",p.reagent).."\nOptional Honor for shortage: "..s.optionalHonor..
        "\n"..p.honor.cost.." Honor for settings only. No settings for replacements."..issues(p)
end
local function socketLabel(i)
    if i.socketCount and i.socketCount>1 and i.gemCount then
        return i.gemCount.."/"..i.socketCount.." gemmed"
    end
    return socketNames[i.socket] or "-"
end
local function socketText(r)
    local color=r.socket=="gem" and C.good or r.socket=="empty" and C.gold or r.socket=="none" and C.warn or C.dim
    return paint(color,socketLabel(r))..(r.deferred and paint(C.dim," *") or "")
end
local function socketTip(r)
    local lines={A.SlotNames[r.slot].."  /  "..socketLabel(r)}
    if r.equipped then lines[#lines+1]=r.equipped.name or "Equipped item" end
    if r.socket=="unknown" then
        lines[#lines+1]="Socket data unavailable. Log in on this character to refresh."
    elseif r.socketCount then
        lines[#lines+1]=r.gemCount.." filled   /   "..r.empty.." empty"
    elseif r.socket=="none" then
        lines[#lines+1]="No socket on the equipped piece."
    elseif r.socket=="ineligible" then
        lines[#lines+1]="This item cannot use the current PvP setting."
    end
    if not r.settingSlot then
        lines[#lines+1]="Jeweler's Settings apply only to head, wrists and waist."
    elseif r.mode=="ignore" then
        lines[#lines+1]="Excluded from the settings plan."
    elseif r.deferred then
        lines[#lines+1]="Setting deferred until the replacement is equipped."
    elseif r.socket=="none" then
        lines[#lines+1]="One setting included before subtracting stock."
    end
    return table.concat(lines,"\n")
end
local function itemName(i)
    if not i then return paint(C.dim,"-") end
    local color=({conquest="c7afff",tier="c7afff",craft=C.aqua,bloody="ff988e",honor="7dbfff",unknown=C.warn})[i.kind] or C.dim
    return A.Icon(i.icon)..paint(color,i.name or ("Item "..(i.id or "?")))
end
local function itemLevels(i,narrow,same)
    if not i then return paint(C.dim,"-") end
    local actual=paint((same or not i.ilvl) and C.dim or C.text,i.ilvl or "?")
    if narrow then return actual end
    return actual..paint(C.dim," / ")..paint((same or not i.pvpLevel) and C.dim or C.aqua,i.pvpLevel or "-")
end
local function itemTip(c,i)
    if not i then return "No piece recorded" end
    local t={i.link or i.name or "Item",kindName[i.kind] or "Unknown",zone[i.loc].."  /  "..A.Age(i.loc=="bank" and c.bankAt or c.itemsAt or c.seen)}
    t[#t+1]="Item level: "..(i.ilvl or "?").."   /   PvP scaling: "..(i.pvpLevel or "Unconfirmed")
    if not i.ilvl then
        t[#t+1]=i.loc=="bank" and "Reopen this character's bank to refresh." or "Log in on this character to refresh."
    end
    if i.id then t[#t+1]="Item "..i.id end
    if i.weapon then t[#t+1]=weaponNames[i.weapon] end
    if i.source then t[#t+1]=i.source end
    if i.unique then t[#t+1]="Unique group "..i.unique.."   limit "..(i.uniqueLimit or 1) end
    if i.socket then t[#t+1]="Socket: "..socketLabel(i) end
    if i.kind=="honor" or i.kind=="bloody" or i.kind=="old" then t[#t+1]="Temporary for Auto targets." end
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
    if r.socket=="none" then missing[#missing+1]="socket and gem"
    elseif (r.empty or 0)>0 then missing[#missing+1]=r.empty==1 and "1 gem" or r.empty.." gems" end
    return paint("ffda65","Missing "..table.concat(missing,", ")..".")
end
local function rowTip(c,r)
    local t={A.SlotNames[r.slot].."  /  "..modes[r.mode],slotTip(r),modeHelp[r.mode]}
    if r.choice.pin then t[#t+1]="Pinned: "..r.choice.pin end
    if r.choice.replace then t[#t+1]="Require a replacement for existing candidates." end
    if r.weapon then t[#t+1]=weaponNames[r.targetID and "dualTwo" or r.weapon] end
    if r.slot==13 or r.slot==14 then
        t[#t+1]="Default price: "..(r.slot==13 and "Medallion" or "Insignia")..". Override for a different trinket."
    end
    if r.price then t[#t+1]="Gross: "..r.price..unit[r.cost]..(r.choice.cost and " (manual)" or "") end
    if r.credit then t[#t+1]=r.tokens.." weapon token(s) cover "..r.credit.." CQ" end
    if r.mode=="craft" then
        t[#t+1]="Extra materials (representative recipe):"
        t[#t+1]=A.CraftMaterials(c.class,r.slot,r.weapon)
        t[#t+1]="Check recipe, optional reagents and commission separately."
    end
    if r.deferred then t[#t+1]="Setting deferred until replacement is equipped." end
    if r.issue then t[#t+1]=paint(C.warn,r.issue) end
    if r.owned then t[#t+1]="Counted in ownership: "..itemName(r.owned) end
    t[#t+1]="Click to edit target, replacement rule or cost."
    return table.concat(t,"\n")
end

local function commit(c,slot,choice)
    A.Choices(c)[slot]=choice
    A.Invalidate(c)
end
local function pinOption(c,r,i,label)
    if r.choice.pin==i.uid then
        return {"Unpin and return to Auto",function() commit(c,r.slot,nil) end,
            "Resume automatic planning for "..A.SlotNames[r.slot]..".","active"}
    end
    return {label,function() commit(c,r.slot,{mode="keep",pin=i.uid}) end,
        itemTip(c,i).."\nKeep this exact piece for "..A.SlotNames[r.slot].."."}
end
local function pinMenu(c,r,i,b)
    UI:Menu(i.name or A.SlotNames[r.slot],{pinOption(c,r,i,"Pin this piece and keep it")},b)
end
local function edit(c,r,b)
    local slot=r.slot
    local entries={}
    local function change(field,value)
        return function()
            local choice=A.Copy(r.choice)
            choice[field]=value
            commit(c,slot,choice)
        end
    end
    for _,mode in ipairs({"auto","keep","conquest","craft","bloody","ignore"}) do
        entries[#entries+1]={A.Checked(r.mode==mode and not r.choice.pin)..modes[mode]..(mode=="auto" and "  /  reset slot" or ""),
            function()
                local choice
                if mode~="auto" then
                    choice={mode=mode}
                    if mode~="ignore" and mode~="keep" then
                        choice.weapon,choice.replace=r.choice.weapon,r.choice.replace
                        if mode==r.mode then choice.cost=r.choice.cost end
                    end
                end
                commit(c,slot,choice)
            end,modeHelp[mode]}
    end
    if r.mode~="ignore" and r.mode~="keep" then
        local excluded={}
        for _,i in ipairs(r.candidates) do excluded[i.uid]=true end
        if r.choice.replace or next(excluded) then
            local replace
            if not r.choice.replace then replace=excluded end
            entries[#entries+1]={A.Checked(r.choice.replace).."Require a new piece",change("replace",replace),
                "Exclude current candidates\nOnly a different item instance can satisfy this target. Toggle again to undo.","edit"}
        end
        local label=r.mode=="craft" and "Heraldry units" or r.mode=="bloody" and "Bloody Tokens" or "Conquest"
        entries[#entries+1]={"Override cost  /  "..label,function()
            UI:Menu(A.SlotNames[slot].."  /  "..label,{},nil,{value=r.choice.cost,save=function(n) change("cost",n)() end})
        end,"Enter units per piece. Leave blank for the seasonal price.","edit"}
        if slot==16 and r.weapon~="two" then
            for _,weapon in ipairs({"one","caster"}) do
                entries[#entries+1]={A.Checked(r.weapon==weapon)..weaponNames[weapon],change("weapon",weapon)}
            end
        elseif slot>=16 and A.GetPlan(c).setup=="titan" and r.mode~="craft" and r.mode~="bloody" then
            entries[#entries+1]={A.Checked(r.choice.weapon=="dualTwo").."Fury Battleaxe",change("weapon",
                r.choice.weapon~="dualTwo" and "dualTwo" or nil),
                "Fury Battleaxe\nUse one token for this specific Conquest model. Other two-handers use the standard cost."}
        end
    end
    for _,i in ipairs(r.candidates) do
        entries[#entries+1]=pinOption(c,r,i,"Pin   "..zone[i.loc].."   "..itemName(i))
    end
    UI:Menu(A.SlotNames[slot].."  /  Target",entries,b)
end
local function setup(c,b)
    local choices=A.Choices(c)
    local entries={}
    for _,k in ipairs({"auto","twohand","dual","shield","offhand","titan"}) do
        if k~="titan" or (c.class=="WARRIOR" and c.spec==72) then
            entries[#entries+1]={A.Checked((choices.setup or "auto")==k)..setupNames[k],function()
                choices.setup=k
                A.Invalidate(c)
            end,"Weapon layout\nReserves the chosen slots. Check weapon proficiency for this spec."}
        end
    end
    UI:Menu("Weapon layout",entries,b)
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

function UI:Gear(c)
    local p=A.GetPlan(c)
    local s,space=p.sockets,self.w-22
    local narrow=space<900
    self:Control(11,44,56,25,"Back",false,function() self:Switch(self.lastView or "Overview") end)
    self:Control(70,44,space-413,25,A.CharName(c).."   "..(c.specName or "?").."   v",false,
        function(_,b) chooseCharacter(c,b) end,A.CharTip(c),false,"gearAlt")
    self:Control(self.w-361,44,114,25,c.perSpec and "Per spec" or "Character",not not c.perSpec,
        function() if c.spec then c.perSpec=not c.perSpec A.Invalidate(c) end end,
        "Plan scope\nToggle between a shared character plan and a separate plan for the last recorded spec. New spec plans copy the character plan.")
    self:Control(self.w-244,44,134,25,setupNames[p.setup].."   v",false,function(_,b) setup(c,b) end,
        "Weapon layout\nCurrent setting: "..setupNames[A.Choices(c).setup or "auto"])
    local warn=c.stale or c.review or p.partial
    self:Cell(self.w-107,44,96,25,paint(warn and C.warn or C.good,c.stale and "Stale" or c.review and "Review" or p.partial and "Partial" or "Priced"),
        warn and "edit" or "bar",function()
            if c.review then UI:Menu("Season review",{{"I have checked this plan for the new season",function() c.review=nil end}}) end
        end,A.CharTip(c)..issues(p))

    local w=space/6
    local pvp=c.ilvlPvp and math.floor(c.ilvlPvp) or "?"
    self:Cell(11,75,w,28,paint(C.aqua,"PvP iLvl "..pvp),"head",nil,function() return A.LevelTip(c) end)
    self:Cell(11+w,75,w,28,c.items and (narrow and "CQ " or "Conq Gear ")..p.owned.."/"..p.slots or "CQ ?","head",nil,A.OwnershipTip(c,p))
    self:Meter(p.owned,p.slots)
    self:Cell(11+2*w,75,w,28,"Plan "..p.finished.."/"..p.targets,"head",nil,A.OwnershipTip(c,p))
    self:Meter(p.finished,p.targets)
    for i,key in ipairs({"conquest","bloody","honor"}) do
        local title=({"Conquest","Bloody Tokens","Honor"})[i]
        local label=narrow and ({"CQ","BT","Honor"})[i] or ({"Conq Needed","BT Needed","Honor Needed"})[i]
        self:Cell(11+(i+2)*w,75,w,28,label.." "..A.Net(p[key]),"head",nil,
            function() return A.WalletTip(title,p,key) end)
    end
    local summary="Armour "..s.socketed.."/"..s.settingSlots.." socketed   ·   "..s.missing.." missing   ·   "..s.owned.." held   ·   "..
        paint(C.gold,s.buy.." to buy"..(s.partial and "?" or ""))..
        (narrow and "" or "   ·   "..s.deferred.." deferred").."     |     "..gemSummary(s).."   ·   "..
        paint(s.empty>0 and C.gold or C.dim,s.empty.." empty")
    self:Cell(11,104,space,24,A.Icon(A.SettingIcon())..summary,"odd",nil,function() return A.SocketTip(p) end,nil,"GameFontHighlightSmall")
    -- Reserve numeric columns even when a long item name is clipped.
    local levelWidth=narrow and 41 or 84
    local slotWidth,targetWidth,costWidth,socketWidth=86,94,107,96
    if narrow then slotWidth,targetWidth,costWidth,socketWidth=73,78,90,85 end
    local itemWidth=(space-slotWidth-targetWidth-costWidth-socketWidth)/2-levelWidth
    local levelHead=narrow and "iLvl" or "iLvl / PvP"
    local widths={slotWidth,itemWidth,levelWidth,itemWidth,levelWidth,targetWidth,costWidth,socketWidth}
    local x=11
    for i,label in ipairs({"Slot","Equipped",levelHead,"Best owned",levelHead,"Target","Missing","Socket"}) do
        local level=i==3 or i==5
        local tip=i==1 and slotLegend or level and "Item level\nCurrent level of this piece. PvP shows its verified seasonal scaling level when known.\nHover over an item for both values." or nil
        self:Cell(x,131,widths[i],23,paint(C.gold,label),"head",nil,tip,
            (i==1 or i==2 or i==4) and "LEFT" or "CENTER","GameFontHighlightSmall")
        x=x+widths[i]
    end
    local first,last=self:Range(p.slots,math.floor((self.h-191)/23))
    for index=first,last do
        local slot=A.Slots[index]
        local r=p.rows[slot]
        local y=155+(index-first)*23
        local style=index%2==1 and "odd" or "even"
        local function open(_,b) edit(c,r,b) end
        local function tooltip() return rowTip(c,r) end
        x=11
        self:Cell(x,y,slotWidth,23,A.SlotNames[slot],slotStyle[r.slotStatus] or style,open,tooltip,"LEFT","GameFontHighlightSmall")
        x=x+slotWidth
        for j=2,3 do
            local i
            if j==2 then i=r.equipped else i=r.best end
            local name=itemName(i)
            if j==3 and i then
                if i==r.equipped then name=paint(C.dim,"Equipped")
                else name=zone[i.loc].."  "..name end
            end
            local function details() return itemTip(c,i) end
            self:Cell(x,y,itemWidth,23,name,style,i and function(_,b) pinMenu(c,r,i,b) end or nil,
                i and function() return details().."\nClick to manage this pin." end or nil,"LEFT",
                narrow and "GameFontHighlightSmall" or "GameFontHighlight")
            self:Cell(x+itemWidth,y,levelWidth,23,itemLevels(i,narrow,j==3 and i==r.equipped),style,
                nil,i and details or nil,nil,"GameFontHighlightSmall")
            x=x+itemWidth+levelWidth
        end
        local target=r.choice.pin and "Pinned" or modes[r.mode]..(r.choice.replace and " *" or "")
        self:Cell(x,y,targetWidth,23,paint(C.aqua,target),style,open,tooltip)
        self:Cell(x+targetWidth,y,costWidth,23,rowCost(r),style,open,tooltip,nil,"GameFontHighlightSmall")
        self:Cell(x+targetWidth+costWidth,y,socketWidth,23,socketText(r),style,
            nil,r.socket and function() return socketTip(r) end or nil,nil,"GameFontHighlightSmall")
    end
    self:Footer(first.."-"..last.." / "..p.slots.."   ·   Click target to edit   ·   Click item to pin   ·   Hover totals for shopping lists",
        "Gear plan\n* Target requires a new piece. * Socket deferred.\nReady means owned, including pieces in bags or cached bank.\nGross slot costs precede shared credits and balances.")
end
