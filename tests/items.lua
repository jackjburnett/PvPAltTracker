local A = {}
-- Supply a localized global so the fallback cannot rely on English keywords.
PVP_ITEM_LEVEL_TOOLTIP = "Anlegen: Erhoeht die Gegenstandsstufe im PvP auf mindestens %d."
for _, name in ipairs({"Season", "Quests", "Items", "Planner", "Roster", "Purchases"}) do
    assert(loadfile("src/"..name..".lua"))("PvPAltTracker", A)
end
local S = A.Season
assert(S.stock.heraldry == 275385 and S.stock.setting == 276187 and S.stock.token == 270560)
assert(S.stock.reagent == 253307 and S.setting == 5000 and S.perSetting == 3 and S.reagent == 2500)
assert(S.conquest.caster == 1225 and S.craft.caster == 7 and S.token.two == 2)
assert(not S.bloody[11] and not S.bloody[14] and S.bloody[6] == 700)
-- A full Season 2 Honor set with a two-hander, Medallion and Insignia.
local honorSet={items={},stock={token=2,heraldry=9,setting=0},currency={honor={amount=5000}},choices={setup="twohand"}}
for _,slot in ipairs(A.Slots) do honorSet.choices[slot]={mode="honor"} end
local full=A.Plan(honorSet)
assert(full.honor.gross==11025 and full.honor.net==6025 and full.conquest.gross==0)
assert(full.rows[13].price==525 and full.rows[14].price==700 and full.rows[16].price==1750)
assert(full.tokens.used==0 and full.heraldry.used==0 and full.sockets.honor==0)
honorSet.choices.setup="offhand"
full=A.Plan(honorSet)
assert(full.rows[16].price==1225 and full.rows[17].price==525 and full.honor.gross==11025)
local counts = {}
for _, kind in pairs(S.catalog) do counts[kind] = (counts[kind] or 0) + 1 end
assert(counts.conquest == 289 and counts.honor == 106 and counts.competitor == 63 and counts.bloody == 64)
assert(not S.catalog[270389] and not S.catalog[270840] and not S.catalog[270560])
for _, class in ipairs({"WARRIOR","SHAMAN","PRIEST","DRUID"}) do
    for _, slot in ipairs(A.Slots) do
        local recipe = A.CraftMaterials(class, slot, slot == 16 and "caster" or slot == 17 and "off" or nil)
        assert(recipe and not recipe:find("Check"))
    end
end

local equip, bags, data, links, server, requests = {}, {[0]={}, [1]={}, [5]={}, [6]={}, [13]={}}, {}, {}, 100, 0
local function gear(uid, id, loc, bonus, gem, secondGem, enchant, modifiers)
    local link = "|Hitem:"..id..":"..(enchant or "")..":"..(gem or "")..":"..(secondGem or "").."::::"..uid..":90:72::14:"..
        (type(bonus)=="table" and #bonus..":"..table.concat(bonus,":") or bonus and "1:"..bonus or "0")..":"..(modifiers or "1:9:13658").."|h[Localised]|h"
    local item = {id=id, uid="Item-"..uid, link=link, equipLoc=loc}
    data[id], links[link] = item, item
    return item
end
equip[1] = gear(1, 270748, "INVTYPE_HEAD", nil, 1234)
equip[2] = gear(2, 240952, "INVTYPE_NECK", 13658, 5678)
equip[2].sockets, equip[2].added, equip[2].gems = 2, 1, {5678}
equip[6] = gear(6, 270365, "INVTYPE_WAIST")
equip[9] = gear(9, 270468, "INVTYPE_WRIST")
equip[9].added = 1
equip[11] = gear(11, 240951, "INVTYPE_FINGER", 13658)
equip[11].sockets = 1
equip[12] = gear(12, 240951, "INVTYPE_FINGER", 13658, nil, nil, 7981)
equip[12].sockets, equip[12].gem = 1, 1234
equip[15] = gear(15, 270563, "INVTYPE_CLOAK")
equip[15].sockets, equip[15].gems = 2, {[2]=5678}
equip[16] = gear(16, 270822, "INVTYPE_WEAPON", nil, nil, nil, 0)
equip[17] = gear(17, 270848, "INVTYPE_HOLDABLE")
bags[0][1] = gear(20, 271454, "INVTYPE_SHOULDER", 13658)
bags[0][1].set = 2055
bags[0][2] = gear(21, 271454, "INVTYPE_SHOULDER")
bags[0][2].set = 2055
bags[0][3] = gear(22, 240951, "INVTYPE_FINGER", 13658)
bags[0][3].group = 456
bags[0][3].sockets = 1
bags[0][4] = gear(23, 240951, "INVTYPE_FINGER", 13765)
bags[0][5] = gear(24, 240951, "INVTYPE_FINGER", 13448)
bags[0][6] = gear(25, 240951, "INVTYPE_FINGER")
bags[0][7] = gear(26, 270575, "INVTYPE_FINGER")
bags[0][7].unique = true
bags[0][8] = gear(27, 255357, "INVTYPE_CLOAK")
bags[0][9] = gear(28, 270455, "INVTYPE_RANGEDRIGHT")
bags[0][10] = gear(29, 270564, "INVTYPE_CLOAK")
bags[0][10].unusable = true
bags[0][11] = gear(30, 270560, "")
bags[5][1] = gear(31, 271477, "INVTYPE_CHEST", 13658)
bags[6][1] = gear(40, 270821, "INVTYPE_WEAPON")
bags[6][1].sockets, bags[6][1].gems = 2, {5678,5678}
bags[13][1] = gear(50, 270849, "INVTYPE_SHIELD")
equip[11].level, equip[12].level = 312, 319
equip[11].linkLevel = 300
equip[6].level, equip[6].linkLevel = 0, 305
equip[9].level, equip[9].linkLevel, equip[9].preview = -1, 325, true
bags[0][3].linkLevel, bags[6][1].level = 321, 330
local stock = {[275385]=4,[276187]=1,[270560]=2,[253307]=5}
local secret, combat, canUseBank = {}, false, true
function issecretvalue(v) return rawequal(v, secret) end
function GetServerTime() return server end
function InCombatLockdown() return combat end
NUM_TOTAL_EQUIPPED_BAG_SLOTS = 5
Enum = {BankType={Character=0}, TooltipDataLineType={GemSocket=3, GemSocketEnchantment=30}}
ItemLocation = {
    CreateFromBagAndSlot=function(_, bag, pos) return bags[bag][pos] end,
    CreateFromEquipmentSlot=function(_, slot) return equip[slot] end,
}
C_Container = {
    GetContainerItemID=function(bag, slot) return bags[bag][slot].id end,
    GetContainerNumSlots=function(bag) return bags[bag] and #bags[bag] or 0 end,
}
C_Bank = {
    CanUseBank=function(n) assert(n == 0); return canUseBank end,
    FetchPurchasedBankTabIDs=function(n) assert(n == 0); return {6} end,
}
C_Item = {
    DoesItemExist=function(loc) return loc ~= nil end,
    GetItemID=function(loc) return loc.id end,
    GetItemGUID=function(loc) return loc.uid end,
    GetItemLink=function(loc) return loc.link end,
    GetCurrentItemLevel=function(loc) return loc.level end,
    GetDetailedItemLevelInfo=function(link)
        local i = assert(links[link], "Item level fallback must use the full link")
        return i.linkLevel, i.preview or false, 287
    end,
    IsLocked=function(loc) return loc.locked end,
    IsItemDataCached=function(loc) return not loc.loading end,
    RequestLoadItemData=function(loc) requests = requests + 1 end,
    GetItemInfoInstant=function(id) return id,nil,nil,data[id].equipLoc,1234,2,15 end,
    GetItemInfo=function(link)
        return "Localised",link,nil,nil,nil,nil,nil,nil,nil,nil,nil,nil,nil,nil,nil,links[link].set
    end,
    GetItemCount=function(id, bank, uses, reagent, warband)
        assert(not (bank or uses or reagent or warband))
        return stock[id]
    end,
    GetItemUniquenessByID=function(link)
        local item = links[link]
        return item.unique, nil, item.group and 1, item.group
    end,
    GetItemGemID=function(link, index)
        local i = links[link]
        if i.gems then return i.gems[index] end
        if index == 1 then return i.gem end
    end,
    GetItemNumSockets=function(link)
        if links[link].missingCount then return nil end
        return links[link].sockets or 0
    end,
    GetItemNumAddedSockets=function(link) return links[link].added or 0 end,
}
C_TooltipInfo = {GetHyperlink=function(link)
    local i = links[link]
    assert(tonumber(i.uid:match("%d+")) <= 17, "No tooltip scans for bags or bank")
    return {lines=i.lines or {{type=i.line}}}
end}
C_PlayerInfo = {CanUseItem=function(id) return not data[id].unusable end}
local c = {}
local function item(uid)
    for _, i in ipairs(c.items) do if i.uid == "Item-"..uid then return i end end
end
assert(not A.ScanItems(c, false), c.scanError)
assert(not c.bankAt and not item(40) and not item(50))
-- Same item ID in two equipped slots and a bag, distinct actual levels.
assert(item(11).ilvl == 312 and item(12).ilvl == 319 and item(22).ilvl == 321)
assert(item(11).pvpLevel == 344 and item(12).pvpLevel == 344)
assert(item(6).ilvl == 305 and item(9).ilvl == nil and item(1).ilvl == nil)
equip[11].level = 325
assert(not A.ScanItems(c, false) and item(11).ilvl == 325 and item(12).ilvl == 319)
assert(item(1).socket == "gem" and item(6).socket == "none" and item(9).socket == "empty")
local function checkSockets(uid, state, count, filled)
    local i = assert(item(uid))
    assert(i.socket == state and i.socketCount == count and i.gemCount == filled, i.uid)
end
checkSockets(1, "gem", 1, 1) -- Link evidence only.
checkSockets(2, "empty", 2, 1) -- Added included in total, same gem in link and API.
checkSockets(6, "none", 0, 0)
checkSockets(9, "empty", 1, 0) -- Added count only.
checkSockets(11, "empty", 1, 0)
checkSockets(12, "gem", 1, 1) -- Same item ID, distinct equipped instance.
checkSockets(15, "empty", 2, 1) -- Second socket occupied on an unusual slot.
checkSockets(16, nil, 0, 0)
checkSockets(22, "empty", 1, 0)
-- Gear readiness follows the actual equipped instance, independently of purchases.
local rows = A.Plan(c).rows
assert(rows[1].slotStatus == "unfinished") -- A gem ID cannot substitute for an enchant.
assert(rows[2].slotStatus == "unfinished") -- One of two sockets filled.
assert(rows[3].done and rows[3].best.loc == "bag" and rows[3].slotStatus == "wrong")
assert(rows[6].slotStatus == "wrong" and rows[9].slotStatus == "wrong")
assert(A.Plan(c, {[6]={mode="bloody"}}).rows[6].slotStatus == "unfinished") -- Needs a setting.
assert(rows[12].slotStatus == "complete")
assert(rows[16].slotStatus == "unfinished") -- Explicit zero enchant ID.
assert(rows[17].slotStatus == "complete") -- Held off-hand needs no enchant.
assert(item(1).kind == "conquest" and item(6).kind == "bloody" and item(9).kind == "honor")
assert(item(16).weapon == "caster" and item(17).weapon == "off" and item(28).weapon == "caster")
assert(item(20).kind == "tier" and item(20).pvpLevel == 344 and item(21).kind == "other")
assert(item(22).kind == "craft" and item(23).kind == "honor" and item(24).kind == "old")
assert(item(25).kind == "unknown" and item(27).kind == "old" and item(31).kind == "conquest")
assert(item(22).unique == "category:456" and item(26).unique == "item:270575")
assert(not item(29) and not item(30))
assert(c.stock.heraldry == 4 and c.stock.setting == 1 and c.stock.token == 2 and c.stock.reagent == 5)
assert(not A.ScanItems(c, true) and c.bankAt == server and item(40).loc == "bank" and not item(50))
checkSockets(40, "gem", 2, 2)
equip[2].gems[2] = 5678 -- Identical gems at different positions both count.
equip[11].gem = 1234
equip[12].sockets, equip[12].gem = 0, nil
equip[15].sockets, equip[15].gems = 0, nil
equip[15].lines = {{type=3},{type=30},{type=3}}
assert(not A.ScanItems(c, false))
checkSockets(2, "gem", 2, 2)
checkSockets(11, "gem", 1, 1)
checkSockets(12, nil, 0, 0) -- No setting can be purchased for a ring.
checkSockets(15, "empty", 3, 1)
rows = A.Plan(c).rows
assert(rows[2].slotStatus == "complete")
assert(rows[11].slotStatus == "unfinished" and rows[12].slotStatus == "complete")
assert(rows[15].slotStatus == "unfinished")
equip[12].missingCount = true
assert(not A.ScanItems(c, false))
checkSockets(12, "unknown", nil, nil)
assert(A.Plan(c).rows[12].slotStatus == "unknown")
equip[12].missingCount = nil
-- Preserve sparse link positions and merge with API data by socket index.
equip[12] = gear(12, 240951, "INVTYPE_FINGER", 13658, nil, 1234, 7981)
equip[12].sockets = 2
assert(not A.ScanItems(c, false))
checkSockets(12, "empty", 2, 1)
assert(A.Plan(c).rows[12].slotStatus == "unfinished")
assert(item(12).kind == "craft")
equip[12].gem = 1234
assert(not A.ScanItems(c, false))
checkSockets(12, "gem", 2, 2)
assert(A.Plan(c).rows[12].slotStatus == "complete")
server = 200
canUseBank = false
assert(not A.ScanItems(c, true) and c.bankAt == 100 and item(40).loc == "bank")
assert(item(40).ilvl == 330)
bags[1][1] = bags[6][1]
assert(not A.ScanItems(c, false) and item(40).loc == "bag")
local matches = 0
for _, i in ipairs(c.items) do if i.uid == "Item-40" then matches = matches + 1 end end
assert(matches == 1)
equip[6].line = 3
assert(not A.ScanItems(c, false) and item(6).socket == "empty")
equip[6].gem = 1234
assert(not A.ScanItems(c, false) and item(6).socket == "gem")
local previous = c.items
equip[11].level = secret
assert(A.ScanItems(c, false) and c.items == previous and item(11).ilvl == 325)
equip[11].level = 325
equip[6].linkLevel = secret
assert(A.ScanItems(c, false) and c.items == previous and item(6).ilvl == 305)
equip[6].linkLevel = 305
equip[6].loading = true
assert(A.ScanItems(c, false) and c.scanPending and c.items == previous and requests == 1)
equip[6].loading = false
equip[6].gem = secret
assert(A.ScanItems(c, false) and c.items == previous and c.scanError)
equip[6].gem = nil
equip[2].gems[2] = secret
assert(A.ScanItems(c, false) and c.items == previous and c.scanError)
equip[2].gems[2] = 5678
combat = true
assert(A.ScanItems(c, false) and c.items == previous)
combat = false
assert(not A.ScanItems(c, false) and not c.scanPending and not c.scanError)
assert(item(6).socket == "empty")
-- Re-scan the same weapon after enchanting, then switch off-hand types.
equip[16] = gear(16, 270822, "INVTYPE_WEAPON", nil, nil, nil, 8032)
equip[17] = gear(17, 270849, "INVTYPE_SHIELD")
assert(not A.ScanItems(c, false))
rows = A.Plan(c).rows
assert(rows[16].slotStatus == "complete" and rows[17].slotStatus == "complete")
equip[17] = gear(17, 270821, "INVTYPE_WEAPON")
assert(not A.ScanItems(c, false))
assert(A.Plan(c).rows[17].slotStatus == "unfinished")
equip[17] = gear(17, 270821, "INVTYPE_WEAPON", nil, nil, nil, 8032)
assert(not A.ScanItems(c, false))
assert(A.Plan(c).rows[17].slotStatus == "complete")
-- Same Evoker Catalyst boots, different instances. Neither their item ID,
-- PvE level nor a 13658 in the modifier section determines PvP scaling.
do
    local boots = 271503 -- Calamitous Echo's Volcanic Stompers
    local function makeBoots(uid, bonus)
        local i = gear(uid, boots, "INVTYPE_FEET", bonus, nil, nil, 8032)
        i.level = 344
        return i
    end
    equip[8] = makeBoots(8, {13452,12833,13694,13697,1545})
    equip[8].lines = {{leftText="Item Level 344"}, {leftText="331 Versatility"},
        {leftText=string.format(PVP_ITEM_LEVEL_TOOLTIP,298)}}
    bags[0][12] = makeBoots(60, {13452,13659,12833,13694,13697,1545})
    bags[6][2] = makeBoots(61, {13452,12833,13694,13658,13697,1545})
    canUseBank = true
    assert(not A.ScanItems(c, true))
    assert(item(8).kind=="other" and item(8).ilvl==344 and not item(8).pvpLevel)
    assert(item(60).kind=="bloody" and item(60).pvpLevel==331)
    assert(item(61).kind=="conquest" and item(61).pvpLevel==344)
    local alt={items={item(8)},choices={setup="twohand"},currency={},stock={}}
    for _,slot in ipairs(A.Slots) do if slot~=8 then alt.choices[slot]={mode="ignore"} end end
    A.db=A.Database()
    local function current()
        A.Invalidate(alt)
        return A.GetPlan(alt).rows[8],A.Purchases(alt)
    end
    local row, list = current()
    assert(row.target=="honor" and list[1].currency=="honor")
    alt.items[2] = item(60)
    row,list = current()
    assert(row.target=="conquest" and not row.issue and #list==1 and list[1].cost==700)
    alt.items[3] = item(61)
    row,list = current()
    assert(row.done and row.best.loc=="bank" and row.slotStatus=="wrong" and #list==0)
    assert(A.GetPlan(alt).bank==1 and A.GetPlan(alt).conquest.net==0)
    -- Conversion or an applied bonus can leave the original item GUID intact.
    equip[8] = makeBoots(8, {13452,13658,12833,13694,13697,1545})
    assert(not A.ScanItems(c, false))
    alt.items[1] = item(8)
    row,list = current()
    assert(row.done and row.slotStatus=="complete" and #list==0 and row.best==item(8))
    assert(A.GetPlan(alt).equipped==1 and item(8).source:find("13658"))
    equip[8] = makeBoots(8, 13657)
    assert(not A.ScanItems(c, false))
    assert(item(8).kind=="honor" and item(8).pvpLevel==331)
    -- PvE gear upgraded in place keeps its ordinary level and any existing
    -- sockets. Recognize the localized effect when the primary bonus is absent.
    equip[8] = makeBoots(8, nil)
    equip[8].level,equip[8].sockets,equip[8].gem = 312,1,5678
    equip[8].lines={{type=30},{leftText="|cff00ff00"..string.format(PVP_ITEM_LEVEL_TOOLTIP,344).."|r"}}
    assert(not A.ScanItems(c, false))
    assert(item(8).kind=="conquest" and item(8).pvpLevel==344 and item(8).ilvl==312)
    checkSockets(8,"gem",1,1)
    equip[8].lines[2].leftText="|cnGREEN_FONT_COLOR:"..string.format(PVP_ITEM_LEVEL_TOOLTIP,331).."|r"
    assert(not A.ScanItems(c, false))
    assert(item(8).kind=="honor" and item(8).pvpLevel==331)
    local prior = c.items
    equip[8].lines[2].leftText=secret
    assert(A.ScanItems(c, false) and c.items==prior)
    equip[8].lines[2].leftText=nil
    assert(not A.ScanItems(c, false) and item(8).kind=="other")
    -- Varnish grants the same scaling as a converted PvP helm, but it does
    -- not add Jeweler's Setting eligibility. Actual gems still take priority.
    local function helm(bonuses, modifiers)
        equip[1]=gear(1,271502,"INVTYPE_HEAD",bonuses,nil,nil,8032,modifiers)
        equip[1].set=2055
        assert(not A.ScanItems(c,false))
        return item(1)
    end
    local varnished=helm({13452,13658,12833,13691,13696,13697,1545},"2:9:13658:64:268242")
    assert(varnished.kind=="tier" and varnished.pvpLevel==344 and varnished.socket=="pve")
    assert(varnished.originalID==268242)
    assert(helm({13658},"1:64:270748").socket=="none") -- Original PvP vendor helm.
    assert(helm({13658},"1:9:13696:64:270748").socket=="unknown") -- Outside the declared pairs.
    assert(helm({13658,13696,13554}).socket=="unknown") -- Contradictory markers.
    assert(helm({13658,13696},"1:64:270748").socket=="unknown")
    assert(helm({13658,13696,13695}).socket=="unknown") -- Already applied, no second purchase.
    assert(helm({13658}).socket=="unknown") -- Scaling alone is insufficient.
    assert(helm({13696}).socket=="pve") -- Same slot without scaling.
    for _,slot in ipairs({6,9,8}) do
        local loc=({[6]="INVTYPE_WAIST",[9]="INVTYPE_WRIST",[8]="INVTYPE_FEET"})[slot]
        local saved={link=gear(slot,280000+slot,loc,{13658,13696}).link,kind="conquest",
            equipLoc=loc,socketCount=0,loc="bank"}
        A.UpgradeItemScaling({items={saved}})
        if slot==8 then assert(not saved.socket) else assert(saved.socket=="pve") end
    end
    local converted=helm({13554,13658,12833})
    assert(converted.kind=="tier" and converted.socket=="none")
    local head={items={varnished},choices={[1]={mode="conquest"}},stock={setting=0}}
    local h=A.Plan(head)
    assert(h.rows[1].slotStatus=="unfinished" and h.sockets.buy==0 and h.owned==1)
    assert(h.sockets.jewelbinders==1 and h.sockets.honor==0 and h.reagent.need==0)
    head.items[1]=converted
    h=A.Plan(head)
    assert(h.rows[1].slotStatus=="unfinished" and h.sockets.buy==1 and h.owned==1)
    local marker=helm({13554})
    assert(marker.kind=="other" and not marker.pvpLevel)
    local applied=helm({13554,13658,13576})
    assert(applied.socket~="none")
    equip[1].sockets, equip[1].gem=1,5678
    assert(not A.ScanItems(c,false))
    checkSockets(1,"gem",1,1)
    -- A saved bank copy can be reclassified without a trip back to the bank.
    local old=A.Copy(item(61))
    old.kind,old.source="unknown","PvP scaling on unrecognized item"
    local cached={items={old,{kind="unknown",pvpLevel=331,loc="bag"},
        {kind="other",ilvl=344},{kind="unknown",pvpLevel=298}},season="11:2",choices={[8]={pin=old.uid}}}
    local savedHelm=A.Copy(varnished)
    savedHelm.socket="none"
    cached.items[5]=savedHelm
    local db=A.Database({version=2,chars={evoker=cached,previous={season="11:1",items={{kind="unknown",pvpLevel=344}}}}})
    assert(savedHelm.socket=="pve" and savedHelm.originalID==268242)
    local legacy=A.Copy(savedHelm)
    legacy.originalID,legacy.socket=nil,"ineligible"
    A.Database({version=3,chars={alt={items={legacy}}}})
    assert(legacy.socket=="pve" and legacy.originalID==268242)
    assert(db.version==4 and old.kind=="conquest" and old.loc=="bank" and cached.choices[8].pin==old.uid)
    assert(cached.items[2].kind=="honor" and cached.items[3].kind=="other" and cached.items[4].kind=="unknown")
    assert(db.chars.previous.items[1].kind=="unknown" and A.Database(db)==db)
end
function GetAverageItemLevel() return 342, 322.65, 340 end
A.ScanLevel(c)
assert(c.ilvl==322.65 and c.ilvlPvp==340 and c.ilvlAt==server)
function GetAverageItemLevel() return 352, secret, secret end
A.ScanLevel(c)
assert(c.ilvl==322.65 and c.ilvlPvp==340)
function GetAverageItemLevel() return 352, 331, nil end
A.ScanLevel(c)
assert(c.ilvl==331 and c.ilvlPvp==340)
print("Inventory, instance item levels, seasonal scaling, Catalyst conversions, PvE upgrades, saved gear, socket evidence, stock, bank, secret and retry checks passed")
