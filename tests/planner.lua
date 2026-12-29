-- Synthetic costs deliberately independent of the seasonal data module.
local A = {}
assert(loadfile("src/Planner.lua"))("PvPAltTracker", A)
A.Season = {
    conquest = {[1]=875, [6]=700, [9]=500, [11]=525, [12]=525, [13]=525, [14]=525,
        two=1800, one=900, caster=1250, shield=550, off=600, dualTwo=1800},
    honor = {[6]=650, [11]=500, [12]=500, two=1700},
    bloody = {[6]=700, [8]=700, two=1200},
    craft = {[1]=5, [6]=4, [9]=3, two=10, one=5},
    token = {two=2, one=1, caster=1, shield=1, dualTwo=1}, heraldry=175, dualTwoID=88,
    setting=5000, perSetting=3, reagent=2500,
    settingInventorySlots={[1]=true,[6]=true,[9]=true},
    jewelrySlots={[2]=true,[11]=true,[12]=true},
    enchantSlots={[1]=true,[3]=true,[5]=true,[7]=true,[8]=true,[11]=true,[12]=true,[16]=true,[17]=true},
}
local function character(...)
    local c = {
        items={}, currency={cq={amount=0}, bt={amount=0}, honor={amount=0}},
        stock={heraldry=0, token=0, setting=0, reagent=0}, choices={},
    }
    for _, slot in ipairs(A.Slots) do c.choices[slot] = {mode="ignore"} end
    for _, slot in ipairs({...}) do c.choices[slot] = nil end
    return c
end
local function add(c, uid, equipLoc, kind, slot, socket)
    local item = {uid=uid, loc=slot and "equip" or "bag", slot=slot, equipLoc=equipLoc,
        kind=kind or "conquest", socket=socket}
    c.items[#c.items+1] = item
    return item
end
local checks = 0
local function eq(value, expected, label)
    checks = checks + 1
    assert(value == expected, label.." expected "..tostring(expected)..", got "..tostring(value))
end

local c = character(11,12,16,17)
local ring = add(c, "A", "INVTYPE_FINGER")
eq(A.Plan(c).conquest.partial, true, "no inferred price without any weapons")
c.choices.setup = "dual"
local p = A.Plan(c)
eq(p.owned, 1, "one instance")
eq(p.finished, 1, "one satisfied target")
eq(p.bags, 1, "in bags")
eq(p.slots, 16, "dual denominator")
eq(p.conquest.cost, 525 + 1800, "second ring and both hands")
c.choices.setup = "auto"
add(c, "B", "INVTYPE_2HWEAPON", "conquest", 16)
p = A.Plan(c)
eq(p.setup, "twohand", "equipped two-hander")
eq(p.slots, 15, "single weapon denominator")
eq(p.rows[17].skipped, true, "off-hand disabled")
eq(p.rows[17].slotStatus, "ignored", "two-hand skips second enchant")
eq(p.targets, 3, "no incompatible OH target")
eq(p.finished, 2, "weapon and one ring")
eq(p.conquest.cost, 525, "only second ring left")
eq(p.equipped, 1, "one equipped")
add(c, "A", "INVTYPE_FINGER").loc = "bank"
eq(A.Plan(c).owned, 2, "stale duplicate bank GUID")
local other = add(c, "C", "INVTYPE_FINGER", "tier")
ring.unique, other.unique = "family", "family"
eq(A.Plan(c).owned, 2, "one unique-equipped group")
ring.uniqueLimit, other.uniqueLimit = 2, 2
eq(A.Plan(c).owned, 3, "limit two")
ring.uniqueLimit, other.uniqueLimit = 1, 1
local extra = add(c, "D", "INVTYPE_FINGER", "craft")
extra.loc = "bank"
c.choices[12] = {mode="keep", pin="A"}
p = A.Plan(c)
eq(p.rows[12].best.uid, "A", "pin overrides automatic first match")
eq(p.rows[11].best.uid, "D", "alternative family")
eq(p.rows[12].target, "keep", "pin reports Keep")
eq(p.rows[11].target, "craft", "default follows chosen craft in the bank")
eq(p.bank, 1, "personal bank")
eq(p.finished, 3, "full target set")
c.choices[12].pin = "sold"
p = A.Plan(c)
eq(p.finished, 2, "missing pin unresolved")
eq(p.partial, true, "pin issue surfaced")
eq(p.conquest.cost, 0, "no purchase guessed for a missing pin")

c = character(16)
local weapon = add(c, "equipped", "INVTYPE_2HWEAPON", "conquest", 16)
c.choices[16] = {mode="craft"}
c.stock.heraldry, c.stock.token, c.currency.cq.amount = 4, 2, 425
p = A.Plan(c)
eq(p.owned, 1, "Conquest weapon remains owned")
eq(p.equipped, 1, "equipped ownership")
eq(p.finished, 0, "crafted replacement remains")
eq(p.heraldry.need, 10, "total Heraldry")
eq(p.heraldry.used, 4, "owned Heraldry used")
eq(p.heraldry.buy, 6, "Heraldry shortage")
eq(p.tokens.used, 0, "no token for a craft")
eq(p.conquest.gross, 1750, "gross")
eq(p.conquest.credit, 700, "stock credit")
eq(p.conquest.cost, 1050, "cash cost")
eq(p.conquest.net, 625, "remaining Conquest")
c.choices[6] = {mode="craft"}
p = A.Plan(c)
eq(p.heraldry.buy, 10, "shared Heraldry deducted once")
eq(p.conquest.net, 1325, "shared Conquest deducted once")
local made = add(c, "new", "INVTYPE_2HWEAPON", "craft")
p = A.Plan(c)
eq(p.rows[16].best, made, "new craft found")
eq(p.rows[16].owned, weapon, "separate equipment count")
eq(p.rows[16].slotStatus, "wrong", "craft still in bags")
eq(p.rows[16].target, "craft", "explicit craft target survives an equipped Conquest piece")
eq(c.choices[16].mode, "craft", "target preserved")
eq(p.conquest.net, 0, "surplus clamped")
c.choices[16] = {mode="conquest", replace={equipped=true}}
p = A.Plan(c)
eq(p.finished, 0, "old purchase explicitly excluded")
eq(p.rows[16].target, "conquest", "legacy replacement uses the regular Conquest target")
eq(p.tokens.used, 2, "two-hand redemption")
eq(p.rows[16].credit, 1800, "weapon-only credit")
eq(p.rows[16].slotStatus, "wrong", "explicit replacement overrides equipped match")
c.stock.token = 1
p = A.Plan(c)
eq(p.tokens.used, 0, "no partial redemption")
eq(p.tokens.buy, 1, "one more token required")
eq(p.conquest.cost, 1800, "insufficient tokens give no discount")
add(c, "replacement", "INVTYPE_2HWEAPON", "conquest")
p = A.Plan(c)
eq(p.finished, 1, "new qualifying weapon recognized")
eq(p.rows[16].best.uid, "replacement", "only a fresh Conquest piece qualifies")
eq(p.conquest.cost, 0, "no replacement budget after purchase")

-- Re-selecting a purchase type excludes existing qualifying instances. A
-- second copy of the exact same item ID must still complete the new goal.
do
    for _,mode in ipairs({"conquest","craft","honor","bloody"}) do
        local alt=character(6)
        local equipped=add(alt,"first","INVTYPE_WAIST",mode,6,"gem")
        equipped.id=555
        local spare=add(alt,"spare","INVTYPE_WAIST",mode)
        spare.loc="bank"
        local unrelated=add(alt,"other","INVTYPE_WAIST","other")
        alt.choices[6]={mode=mode,cost=mode=="craft" and 3 or 630}
        local row=A.Plan(alt).rows[6]
        eq(row.done,true,mode.." satisfied")
        local request=A.PurchaseChoice(row,mode)
        eq(request.replace.first,true,mode.." existing item excluded")
        eq(request.replace.spare,true,mode.." stored spare excluded")
        eq(request.replace[unrelated.uid],nil,"unrelated copies stay eligible for conversion")
        eq(request.cost,alt.choices[6].cost,"retain override in the same units")
        alt.choices[6]=request
        row=A.Plan(alt).rows[6]
        eq(row.done,false,mode.." fresh item needed")
        eq(row.target,mode,mode.." retains currency")
        eq(row.price,request.cost,mode.." replacement charged")
        eq(A.PurchaseChoice(row,mode).replace,request.replace,"repeat click preserves pending exclusion")
        local fresh=add(alt,"new","INVTYPE_WAIST",mode)
        fresh.id=equipped.id
        row=A.Plan(alt).rows[6]
        eq(row.done,true,mode.." replacement met in bag")
        eq(row.best,fresh,"new copy assigned")
        eq(A.PurchaseChoice(row,mode).replace.new,true,mode.." supports another replacement")
        eq(alt.choices[6].replace.new,nil,"request preview leaves the saved choice intact")
    end
    local alt=character(11,12)
    add(alt,"ringA","INVTYPE_FINGER","conquest",11)
    add(alt,"ringB","INVTYPE_FINGER","conquest",12)
    add(alt,"extra","INVTYPE_FINGER","conquest").loc="bank"
    alt.choices[11]=A.PurchaseChoice(A.Plan(alt).rows[11],"conquest")
    local plan=A.Plan(alt)
    eq(plan.finished,1,"old spares cannot satisfy the new ring purchase")
    eq(plan.owned,2,"replacement leaves ownership unchanged")
    eq(plan.conquest.cost,525,"one replacement ring")
    eq(plan.rows[12].best.uid,"ringB","other equipped ring unaffected")
    add(alt,"new","INVTYPE_FINGER","conquest")
    eq(A.Plan(alt).finished,2,"new ring keeps both slots complete")
    local helmet=character(1)
    add(helmet,"tier","INVTYPE_HEAD","tier",1,"gem")
    helmet.choices[1]=A.PurchaseChoice(A.Plan(helmet).rows[1],"conquest")
    eq(A.Plan(helmet).conquest.cost,875,"converted tier excluded for a new Conquest purchase")
end

c = character(16,17)
c.choices[16], c.stock.token = {mode="conquest", cost=800}, 2
eq(A.Plan(c).tokens.used, 0, "no automatic token credit for an unknown weapon")
c.choices.setup = "shield"
c.choices[16] = {mode="conquest", weapon="caster"}
c.stock.token = 1
p = A.Plan(c)
eq(p.tokens.used, 1, "single token")
eq(p.conquest.cost, 550, "largest eligible discount")
eq(p.rows[16].credit, 1250, "caster main hand")
eq(p.rows[17].credit, nil, "token cannot be reused")
c.choices.setup = "offhand"
c.stock.token = 2
add(c, "shield", "INVTYPE_SHIELD")
p = A.Plan(c)
eq(p.owned, 0, "shield incompatible")
eq(p.tokens.used, 1, "unlisted OH not eligible")
eq(p.conquest.cost, 600, "holdable cost")
add(c, "book", "INVTYPE_HOLDABLE")
eq(A.Plan(c).finished, 1, "holdable filled")
add(c, "1h", "INVTYPE_WEAPON")
eq(A.Plan(c).finished, 1, "caster target respected")
add(c, "wand", "INVTYPE_WEAPONMAINHAND")
eq(A.Plan(c).finished, 2, "caster found")
c.choices.setup = "dual"
c.choices[16] = nil
p = A.Plan(c)
eq(p.finished, 2, "rotate generic 1h to OH")
eq(p.rows[17].best.uid, "1h", "main-hand-only cannot be OH")
c.choices.setup, c.class, c.spec = "titan", "WARRIOR", 71
add(c, "2h", "INVTYPE_2HWEAPON")
add(c, "2h two", "INVTYPE_2HWEAPON")
p = A.Plan(c)
eq(p.slots, 15, "Arms cannot dual-wield two-handers")
c.choices.spec = 72
p = A.Plan(c)
eq(p.slots, 16, "Fury spec plan")
eq(p.finished, 2, "legal dual two-handers")
c.stock.token, c.choices[16] = 1, {mode="conquest", weapon="dualTwo"}
p = A.Plan(c)
eq(p.finished, 1, "eligible model selected explicitly")
eq(p.tokens.used, 1, "Fury one-token model")
eq(p.conquest.cost, 0, "eligible purchase covered")
add(c, "battleaxe", "INVTYPE_2HWEAPON").id = 88
eq(A.Plan(c).finished, 2, "specific model acquired")

c = character(8)
c.choices[8] = {mode="bloody"}
c.currency.bt.amount = 250
p = A.Plan(c)
eq(p.bloody.net, 450, "Bloody Tokens deficit")
eq(p.rows[8].target, "bloody", "explicit Bloody Tokens target")
eq(p.conquest.gross, 0, "no Conquest charged")
local boots = add(c, "boots", "INVTYPE_FEET", "bloody", 8)
p = A.Plan(c)
eq(p.finished, 1, "deliberate Bloody target")
eq(p.owned, 0, "no Conquest ownership")
eq(p.rows[8].slotStatus, "unknown", "no enchant evidence in old snapshot")
boots.link="|Hitem:123:0::::|h[Boots]|h"
eq(A.Plan(c).rows[8].slotStatus, "unfinished", "Bloody Token target lacks enchant")
boots.link="|Hitem:123:789::::|h[Boots]|h"
eq(A.Plan(c).rows[8].slotStatus, "complete", "explicit Bloody Token target and enchanted")
c.choices[8] = nil
p = A.Plan(c)
eq(p.finished, 0, "temporary in Auto")
eq(p.rows[8].target, "conquest", "temporary gear defaults to Conquest")
eq(p.rows[8].slotStatus, "wrong", "enchanted temporary item in Auto")
eq(p.conquest.partial, true, "missing price flags currency")
eq(p.partial, true, "missing price flags total")
eq(p.rows[8].issue, "Price unknown", "missing price named")
c.choices[8] = {mode="auto", cost=600}
p = A.Plan(c)
eq(p.conquest.cost, 600, "manual price")
eq(p.partial, false, "manual override clears uncertainty")
c.corrections = {boots={kind="tier"}}
p = A.Plan(c)
eq(p.owned, 0, "ignore saved type edits from older versions")
eq(p.conquest.cost, 600, "automatic type preserves target price")
eq(boots.kind, "bloody", "snapshot not mutated")

-- The scanner maps scaling bonuses to the same kinds as vendor pieces.
-- A high ordinary item level alone must never satisfy a PvP target.
do
    local alt = character(8)
    local item = add(alt, "converted", "INVTYPE_FEET", "other", 8)
    item.ilvl, item.enchantID = 344, 123
    eq(A.Plan(alt).rows[8].target, "honor", "344 PvE item level alone is not PvP scaling")
    item.kind, item.pvpLevel = "conquest", 344
    local plan = A.Plan(alt)
    eq(plan.owned, 1, "converted non-tier Conquest ownership")
    eq(plan.rows[8].slotStatus, "complete", "converted enchanted boots")
    eq(plan.conquest.gross, 0, "no redundant purchase after conversion")
    alt.choices[8] = {mode="craft",cost=4}
    eq(A.Plan(alt).heraldry.need, 4, "scaled PvE piece does not satisfy a crafted target")
    alt.choices[8] = {mode="conquest",cost=700,replace={converted=true}}
    eq(A.Plan(alt).conquest.gross, 700, "replacement still excludes original GUID")
    local new = add(alt, "new", "INVTYPE_FEET", "conquest")
    new.pvpLevel = 344
    eq(A.Plan(alt).rows[8].best, new, "a new scaled piece qualifies as a replacement")
end

do
    for _,kind in ipairs({"honor","bloody"}) do
        local alt = character(6)
        local item = add(alt, "scaled", "INVTYPE_WAIST", kind, 6, "gem")
        item.pvpLevel = 331
        local plan = A.Plan(alt)
        eq(plan.owned, 0, "331 excluded from Conquest ownership")
        eq(plan.honor.gross, 0, "331 bypasses starter purchase")
        eq(plan.conquest.gross, 700, "331 still needs a Conquest upgrade")
        local target = kind=="honor" and "bloody" or "honor"
        alt.choices[6] = {mode=target}
        plan = A.Plan(alt)
        eq(plan.rows[6].slotStatus, "complete", "331 "..kind.." satisfies "..target)
        eq(plan.rows[6].target, target, "explicit currency preserved")
        eq(plan[target].gross, 0, "no duplicate "..target.." cost")
        eq(item.kind, kind, "scaling equivalence does not rewrite item source")
        local spare = add(alt, "spare", "INVTYPE_WAIST", target)
        eq(A.Plan(alt).rows[6].best, item, "equivalent equipped piece stays selected")
        item.loc, item.slot = "bag", nil
        eq(A.Plan(alt).rows[6].best, spare, "prefer exact source between equivalent spares")
    end
end

-- Honor gear and Jeweler's Settings share one wallet. Use distinct synthetic
-- prices so a lookup in the Conquest table cannot accidentally pass.
c = character(6,11,16)
c.choices.setup = "twohand"
for _, slot in ipairs({6,11,16}) do c.choices[slot] = {mode="honor"} end
c.stock.token, c.stock.heraldry, c.currency.honor.amount = 2, 10, 1300
add(c, "belt", "INVTYPE_WAIST", "honor", 6, "none")
p = A.Plan(c)
eq(p.rows[6].target, "honor", "owned Honor target")
eq(p.rows[6].done, true, "equipped Honor item satisfies target")
eq(p.rows[11].cost, "honor", "missing ring charged to Honor")
eq(p.rows[16].price, 1700, "Honor weapon price")
eq(p.sockets.honor, 5000, "setting subtotal excludes gear")
eq(p.honor.gross, 5000+500+1700, "Honor gear and setting costs accumulate")
eq(p.honor.net, 5900, "Honor balance applied once")
eq(p.conquest.gross, 0, "Honor gear never charged to Conquest")
eq(p.heraldry.need, 0, "no Heraldry spent on Honor")
eq(p.tokens.need, 0, "no weapon tokens spent on Honor")
c.choices[16].cost, c.stock.setting = 1490, 1
p = A.Plan(c)
eq(p.sockets.honor, 0, "held setting removes only setting spend")
eq(p.honor.gross, 1990, "Honor override and ring cost")
eq(p.honor.net, 690, "balance still applies after override")
add(c, "owned ring", "INVTYPE_FINGER", "honor")
add(c, "owned weapon", "INVTYPE_2HWEAPON", "honor", 16)
p = A.Plan(c)
eq(p.finished, 3, "Honor purchases in bags and equipped are complete")
eq(p.honor.gross, 0, "owned gear cancels even an overridden price")
eq(p.owned, 0, "Honor gear excluded from Conquest ownership")
c.choices[5] = {mode="honor"} -- no chest price in this fixture
p = A.Plan(c)
eq(p.honor.partial, true, "unpriced Honor gear marks its wallet partial")
eq(p.sockets.partial, false, "unpriced Honor gear does not affect known socket count")

-- Automatic Honor purchases are a step towards the same endgame plan.
-- The two seasonal price tables deliberately differ.
do
    local alt = character(6,11,12)
    alt.currency.honor.amount, alt.currency.cq.amount = 125, 400
    local belt = add(alt, "pve", "INVTYPE_WAIST", "other", 6, "ineligible")
    add(alt, "old", "INVTYPE_FINGER", "old", 11)
    local plan = A.Plan(alt)
    eq(plan.honorFirst, true, "Honor first defaults on")
    eq(plan.rows[6].target, "honor", "PvE belt starts at Honor")
    eq(plan.rows[11].target, "honor", "old ring starts at Honor")
    eq(plan.rows[12].target, "honor", "confirmed empty slot starts at Honor")
    eq(plan.rows[6].price, 650, "display the immediate price")
    eq(plan.rows[6].upgrade.price, 700, "remember the final upgrade price")
    eq(plan.honor.net, 650+500+500-125, "shared Honor balance")
    eq(plan.conquest.net, 700+525+525-400, "Conquest includes all later upgrades")
    eq(plan.finished, 0, "starter gear not owned yet")
    eq(alt.choices[6], nil, "no automatic targets saved")
    eq(belt.kind, "other", "no item edits")
    local direct = A.Plan(alt, nil, nil, false)
    eq(direct.rows[6].target, "conquest", "skip starter gear")
    eq(direct.honor.gross, 0, "disabled Honor first")
    eq(direct.conquest.net, plan.conquest.net, "same endgame cost")

    local first = add(alt, "first", "INVTYPE_FINGER", "honor")
    plan = A.Plan(alt)
    eq(plan.honor.gross, 650+500, "one Honor ring in bags only covers one slot")
    eq(plan.conquest.gross, 700+525+525, "first Honor ring still needs upgrading")
    eq(plan.finished, 0, "Honor is temporary")
    first.loc = "bank"
    add(alt, "first", "INVTYPE_FINGER", "honor")
    eq(A.Plan(alt).honor.gross, 650+500, "duplicate bank GUID buys no extra coverage")
    add(alt, "second", "INVTYPE_FINGER", "bloody").loc = "bank"
    plan = A.Plan(alt)
    eq(plan.rows[11].target, "conquest", "current PvP ring advances")
    eq(plan.rows[12].target, "conquest", "banked Bloody Token ring advances")
    eq(plan.honor.gross, 650, "two distinct starter rings")
    local stored = add(alt, "crafted", "INVTYPE_WAIST", "craft")
    stored.loc = "bank"
    plan = A.Plan(alt)
    eq(plan.rows[6].target, "craft", "banked PvP craft goes straight to completion")
    eq(plan.honor.gross, 0, "banked craft saves Honor")
    eq(plan.conquest.gross, 1050, "banked craft saves Conquest")
    eq(plan.rows[6].slotStatus, "wrong", "equipped belt still needs swapping")
    eq(plan.finished, 1, "only the endgame piece counts")
end

do
    local alt = character(6,11,12)
    add(alt, "only", "INVTYPE_FINGER", "honor", 11)
    alt.choices[11] = {mode="conquest"}
    local plan = A.Plan(alt)
    eq(plan.rows[11].cost, "conquest", "explicit Conquest target bypasses Honor")
    eq(plan.rows[12].target, "conquest", "other ring can use the starter piece")
    eq(plan.honor.gross, 650, "no duplicate ring purchase")
    alt.choices[11] = {mode="keep", pin="only"}
    eq(A.Plan(alt).rows[12].target, "honor", "pinned ring reserved for its slot")
    alt.choices[6] = {mode="craft"}
    plan = A.Plan(alt)
    eq(plan.rows[6].target, "craft", "manual craft always wins")
    eq(plan.heraldry.need, 4, "manual craft priced once")
    eq(plan.honor.gross, 500, "no starter belt for a planned craft")
    eq(plan.conquest.gross, 4*175+525, "craft plus eventual ring upgrade")
    alt.choices[6] = {cost=620}
    eq(A.Plan(alt).rows[6].cost, "conquest", "legacy price still in Conquest")
    alt.choices[6] = {honorCost=405}
    plan = A.Plan(alt)
    eq(plan.rows[6].price, 405, "automatic Honor override")
    eq(plan.conquest.gross, 700+525, "starter price cannot change Conquest")
    add(alt, "starter", "INVTYPE_WAIST", "honor", 6, "none")
    plan = A.Plan(alt)
    eq(plan.rows[6].price, 700, "advance after edited starter price")
    eq(plan.sockets.buy, 0, "defer a setting on a temporary piece")
    alt.choices[6] = {mode="honor"}
    plan = A.Plan(alt)
    eq(plan.rows[6].done, true, "fixed Honor stays complete")
    eq(plan.honor.gross, 500+5000, "automatic ring and manual belt setting share Honor")
    eq(plan.conquest.gross, 525, "no later upgrade for a fixed target")
    eq(A.Plan(alt, nil, nil, false).honor.gross, 5000, "settings still count when disabled")
end

do
    local alt = character(16,17)
    alt.choices.setup = "twohand"
    alt.stock.token = 1
    local plan = A.Plan(alt)
    eq(plan.rows[16].price, 1700, "starter weapon price")
    eq(plan.rows[16].cost, "honor", "partial tokens do not buy a weapon")
    eq(plan.conquest.gross, 1800, "two-hand upgrade stays budgeted")
    eq(plan.tokens.buy, 1, "one token still required")
    eq(plan.rows[17].price, nil, "no Honor for disabled off hand")
    alt.stock.token = 2
    plan = A.Plan(alt)
    eq(plan.rows[16].target, "conquest", "skip Honor when the token covers the weapon")
    eq(plan.conquest.net, 0, "full redemption")
    eq(plan.honor.gross, 0, "no redundant weapon")
    alt.stock.token, alt.choices.setup = 1, "dual"
    add(alt, "main", "INVTYPE_WEAPON", "honor", 16)
    plan = A.Plan(alt)
    eq(plan.rows[17].credit, 900, "equal-price token covers the vacant hand")
    eq(plan.conquest.net, 900, "only one Conquest weapon remains")
    eq(plan.honor.partial, false, "no unpriced starter purchase on either hand")
end

do
    local alt = character(6)
    alt.scanPending = true
    eq(A.Plan(alt).honor.gross, 0, "no automatic purchases on a pending scan")
    alt.scanPending = nil
    add(alt, "unverified", "INVTYPE_WAIST", "unknown", 6, "unknown")
    eq(A.Plan(alt).honor.gross, 0, "unverified is not confirmed PvE")
    eq(A.Plan(alt).honor.partial, true, "unverified budget marked partial")
    alt.items = nil
    eq(A.Plan(alt).honor.gross, 0, "first scan required for Honor")
end

c = character(1,9,6)
add(c, "helm", "INVTYPE_HEAD", "tier", 1, "gem")
add(c, "wrist", "INVTYPE_WRIST", "craft", 9, "empty")
local belt = add(c, "belt", "INVTYPE_WAIST", "conquest", 6, "none")
c.stock.setting = 1
p = A.Plan(c)
eq(p.sockets.socketed, 2, "gem and empty count")
eq(p.sockets.empty, 1, "empty needs a gem")
eq(p.sockets.missing, 1, "belt eligible")
eq(p.sockets.owned, 1, "usable settings")
eq(p.sockets.buy, 0, "stock covers")
eq(p.rows[1].target, "conquest", "PvP tier defaults to Conquest")
eq(p.rows[9].target, "craft", "equipped craft defaults to Crafted")
eq(p.rows[6].target, "conquest", "vendor item defaults to Conquest")
c.choices[1] = {mode="conquest"}
eq(A.Plan(c).rows[1].done, true, "PvP tier satisfies explicit Conquest")
c.stock.setting = 0
c.choices[6] = {mode="conquest", replace={belt=true}}
p = A.Plan(c)
eq(p.sockets.deferred, 1, "replacement deferred")
eq(p.rows[6].socket, "none", "current instance still shown")
eq(p.sockets.buy, 0, "no setting wasted")
c.choices[6] = nil
belt.socket = nil
p = A.Plan(c)
eq(p.sockets.unknown, 1, "unknown socket")
eq(p.sockets.buy, 0, "unknown never charged")
eq(p.sockets.partial, true, "unknown flagged")
belt.socket = "ineligible"
eq(A.Plan(c).sockets.ineligible, 1, "ineligible item")
c.corrections, c.stock.reagent, c.currency.honor.amount = {belt={socket="none"}}, 2, 4250
eq(A.Plan(c).sockets.buy, 0, "legacy socket edits cannot override detected state")
belt.socket = "none"
p = A.Plan(c)
eq(p.sockets.buy, 1, "automatic socket eligibility")
eq(p.honor.gross, 5000, "Honor for settings")
eq(p.honor.net, 750, "Honor after balance")
eq(p.reagent.need, 3, "materials needed")
eq(p.reagent.buy, 1, "material credit")
eq(p.sockets.optionalHonor, 2500, "optional expense kept separate")
c.scanPending = true
eq(A.Plan(c).sockets.buy, 0, "pending data")
c.scanPending = nil
local backup = add(c, "backup", "INVTYPE_WAIST", "conquest")
c.choices[6] = {mode="keep", pin=backup.uid}
p = A.Plan(c)
eq(p.sockets.deferred, 1, "pinned bag item replaces current belt")
eq(p.rows[6].slotStatus, "wrong", "equipped piece is not pinned item")
eq(p.sockets.buy, 0, "wait for pinned item")
c.choices[6] = {mode="keep"}
eq(A.Plan(c).sockets.buy, 1, "Keep current instance")
c.choices[6] = {mode="ignore"}
eq(A.Plan(c).sockets.buy, 0, "no purchases for ignored slots")
eq(A.Plan(c).rows[6].slotStatus, "ignored", "do not colour ignored slots")
c = character(1)
eq(A.Plan(c).rows[1].socket, "absent", "empty equipment slot")
eq(A.Plan(c).rows[1].slotStatus, "wrong", "confirmed empty slot")
c.items = nil
eq(A.Plan(c).rows[1].socket, "unknown", "never scanned")
eq(A.Plan(c).rows[1].slotStatus, "unknown", "awaiting first scan")
eq(A.Plan(c).conquest.gross, 0, "no purchases before first inventory scan")

c = character(1,3,7,10,15)
local head = add(c,"head","INVTYPE_HEAD","tier",1,"gem")
head.link = "|cnIQ4|Hitem:123:789:1234:::::|h[Head]|h|r"
add(c,"shoulders","INVTYPE_SHOULDER","unknown",3)
add(c,"legs","INVTYPE_LEGS","craft",7).link = "item:223::1234:"
add(c,"hands","INVTYPE_HAND","conquest",10)
add(c,"cloak","INVTYPE_CLOAK","conquest",15)
p = A.Plan(c)
eq(p.rows[1].slotStatus,"complete","enchanted and gemmed tier helm")
eq(p.rows[3].slotStatus,"unknown","unverified item kind")
eq(p.rows[7].slotStatus,"unfinished","empty leg kit field")
eq(p.rows[10].slotStatus,"complete","gloves need no enchant")
eq(p.rows[15].slotStatus,"complete","cloak needs no enchant")
head.link = "item:123"
eq(A.Plan(c).rows[1].slotStatus,"unknown","truncated link is not evidence of a missing enchant")
c.stale = true
eq(A.Plan(c).rows[10].slotStatus,"unknown","stale season needs a new snapshot")

-- A varnished helm meets its gear target but takes a PvE socket item.
-- Neither that recommendation nor its cost can use a held PvP setting.
do
    local alt=character(1,6,9,11)
    local helm=add(alt,"varnished","INVTYPE_HEAD","tier",1,"pve")
    helm.enchantID=8017
    local waist=add(alt,"waist","INVTYPE_WAIST","conquest",6,"none")
    local wrist=add(alt,"wrist","INVTYPE_WRIST","conquest",9,"none")
    local ring=add(alt,"ring","INVTYPE_FINGER","conquest",11,"empty")
    ring.enchantID=123
    alt.stock.setting=1
    local plan=A.Plan(alt)
    eq(plan.checkSockets,true,"check sockets by default")
    eq(plan.rows[1].done,true,"varnished helm satisfies target")
    eq(plan.rows[1].slotStatus,"unfinished","varnished helm needs a PvE socket")
    eq(plan.sockets.jewelbinders,1,"one missing PvE socket")
    eq(plan.sockets.missing,2,"only PvP sockets count as missing settings")
    eq(plan.sockets.buy,1,"one PvP setting covered by stock")
    eq(plan.reagent.need,3,"PvE socket needs no PvP reagents")
    eq(plan.honor.gross,5000,"only uncovered PvP socket costs Honor")
    eq(plan.sockets.optionalHonor,7500,"no optional Honor for PvE")
    alt.choices[1]={mode="ignore"}
    eq(A.Plan(alt).sockets.jewelbinders,0,"ignored helm excluded")
    alt.choices[1]={pin="bank"}
    local spare=add(alt,"bank","INVTYPE_HEAD","tier",nil,"pve")
    spare.loc="bank"
    plan=A.Plan(alt)
    eq(plan.rows[1].bestDetails.socket,"pve","show the bank item's socket type")
    eq(plan.sockets.deferred,1,"defer PvE socket until replacement equipped")
    eq(plan.sockets.jewelbinders,0,"neither deferred nor banked item counted")
    plan=A.Plan(alt,nil,nil,true,false)
    eq(plan.checkSockets,false,"socket checks disabled")
    eq(plan.rows[1].bestDetails.socket,nil,"hide bank recommendation")
    eq(plan.sockets.deferred,0,"no deferred suggestions when disabled")
    alt.choices[1]=nil
    wrist.socket="unknown"
    alt.stock.setting=nil
    plan=A.Plan(alt,nil,nil,true,false)
    eq(plan.rows[1].socket,nil,"hide missing PvE socket")
    eq(plan.rows[6].socket,nil,"hide missing PvP socket")
    eq(plan.rows[9].socket,nil,"hide unknown socket eligibility")
    for _,slot in ipairs({1,6,9}) do
        eq(plan.rows[slot].slotStatus,"complete","no socket penalty on slot "..slot)
    end
    eq(plan.honor.partial,false,"unknown stock and eligibility do not affect Honor")
    eq(plan.sockets.jewelbinders,0,"no PvE recommendations")
    eq(plan.sockets.missing,0,"no PvP recommendations")
    eq(plan.honor.gross,0,"no Honor cost")
    eq(plan.reagent.need,0,"no reagent cost")
    eq(plan.rows[11].slotStatus,"unfinished","jewelry still needs a gem")
    eq(helm.socket,"pve","toggle leaves saved data intact")
    waist.socket,wrist.socket="gem","empty"
    plan=A.Plan(alt,nil,nil,true,false)
    eq(plan.sockets.socketed,2,"existing sockets stay visible")
    eq(plan.sockets.empty,2,"count both wrist and ring gems needed")
    eq(plan.rows[9].slotStatus,"unfinished","existing wrist socket still needs a gem")
    plan=A.Plan(alt)
    eq(plan.sockets.jewelbinders,1,"re-enable PvE recommendation")
    eq(plan.honor.partial,false,"PvE-only plan needs no PvP stock information")
end

-- Read equipped sockets independently of best-owned matches and purchases.
c = character(1,2,6,9,11,12)
add(c,"helm","INVTYPE_HEAD","conquest",1,"none")
add(c,"bracer","INVTYPE_WRIST","honor",9,"gem")
add(c,"belt","INVTYPE_WAIST","conquest",6,"empty")
local neck=add(c,"neck","INVTYPE_NECK","honor",2,"empty")
neck.socketCount,neck.gemCount=2,1
local ring1=add(c,"ring1","INVTYPE_FINGER","other",11,"gem")
local ring2=add(c,"ring2","INVTYPE_FINGER","craft",12,"empty")
ring2.socketCount,ring2.gemCount=2,0
add(c,"extra","INVTYPE_CHEST","other",5,"empty")
add(c,"bag","INVTYPE_FINGER","conquest",nil,"empty")
c.choices[11]={mode="keep",pin="bag"}
p=A.Plan(c)
eq(p.rows[11].best.uid,"bag","pinned spare")
eq(p.rows[11].socket,"gem","ring 1 follows equipped item")
eq(p.rows[12].empty,2,"ring 2 empty sockets")
eq(p.rows[2].empty,1,"partly gemmed neck")
eq(p.rows[5].socket,"empty","socket outside standard slots")
eq(p.sockets.gems,3,"filled sockets")
eq(p.sockets.empty,5,"all equipped empty sockets, no bag duplicates")
eq(p.sockets.socketed,2,"only setting locations in socketed count")
eq(p.sockets.missing,1,"only the helm needs a setting")
eq(p.honor.gross,5000,"jewellery has no Honor cost")
eq(p.reagent.need,3,"jewellery has no reagent cost")
ring1.socket=nil
ring2.socket,ring2.socketCount=nil,0
p=A.Plan(c)
eq(p.rows[11].socket,"unknown","legacy unscanned jewellery")
eq(p.rows[12].socket,"noSocket","confirmed no socket")
eq(p.sockets.gemUnknown,1,"unknown excluded from known totals")
eq(p.sockets.unknown,0,"unknown jewellery does not affect setting count")
eq(p.honor.partial,false,"unknown jewellery does not affect Honor precision")
eq(p.sockets.buy,1,"same setting purchase after ring changes")
neck.socket,neck.gemCount="gem",2
eq(A.Plan(c).sockets.empty,2,"new gem detected without changing instance")

c = character(2,3,5)
local first = add(c, "neck", "INVTYPE_NECK")
local second = add(c, "shoulder", "INVTYPE_SHOULDER")
local third = add(c, "robe", "INVTYPE_ROBE")
for _, item in ipairs({first,second,third}) do item.unique, item.uniqueLimit = "limit", 2 end
eq(A.Plan(c).finished, 2, "shared limit across armor slots")
add(c, "alternate", "INVTYPE_CHEST")
eq(A.Plan(c).finished, 3, "alternative releases restricted slot")

-- Compare the allocator to exhaustive search on small mixed inventories.
-- Unique groups can span armor, rings and trinkets. This catches a greedy
-- solution that fills the first target but leaves a later one impossible.
local slots = {11,12,13,14,15}
local kinds = {"conquest","tier","craft","bloody","honor"}
local modes = {"conquest","auto","bloody","craft","honor"}
local locations = {"INVTYPE_FINGER","INVTYPE_TRINKET","INVTYPE_CLOAK"}
local function exhaustive(snapshot, ownership)
    local used, count = {}, {}
    local function visit(i)
        if not slots[i] then return 0 end
        local mode = ownership and "auto" or snapshot.choices[slots[i]].mode
        local maximum = visit(i+1)
        for _, item in ipairs(snapshot.items) do
            local eligible = mode == item.kind or (mode == "conquest" and item.kind == "tier")
                or (mode == "bloody" and item.kind == "honor") or (mode == "honor" and item.kind == "bloody")
                or (mode == "auto" and (item.kind == "conquest" or item.kind == "tier" or item.kind == "craft"))
            local group = item.unique
            if eligible and item.equipLoc == locations[math.ceil(i/2)] and not used[item]
                and (not group or (count[group] or 0) < item.uniqueLimit) then
                used[item] = true
                if group then count[group] = (count[group] or 0) + 1 end
                maximum = math.max(maximum, 1 + visit(i+1))
                if group then count[group] = count[group] - 1 end
                used[item] = nil
            end
        end
        return maximum
    end
    return visit(1)
end
math.randomseed(4929)
for trial=1,128 do
    c = character()
    for _, slot in ipairs(slots) do c.choices[slot].mode = modes[math.random(#modes)] end
    for i=1,8 do
        local item = add(c, i, locations[math.random(#locations)], kinds[math.random(#kinds)])
        local group = math.random(4)
        if group ~= 4 then item.unique, item.uniqueLimit = group, group == 1 and 2 or 1 end
    end
    p = A.Plan(c)
    eq(p.owned, exhaustive(c, true), "random ownership "..trial)
    eq(p.finished, exhaustive(c, false), "random targets "..trial)
end
print("Planner OK ("..checks.." assertions)")
