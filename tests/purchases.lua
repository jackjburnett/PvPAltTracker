local A = {db={prefs={honorFirst=true}}}
for _, module in ipairs({"Season","Planner","Roster","Purchases"}) do
    assert(loadfile("src/"..module..".lua"))("PvPAltTracker", A)
end

local function character(targets)
    local c = {items={}, choices={setup="twohand"}, plans={},
        currency={cq={amount=400}, honor={amount=500}, bt={amount=100}},
        stock={heraldry=0, token=0, setting=0, reagent=0}}
    for _, slot in ipairs(A.Slots) do
        c.choices[slot] = targets[slot] or {mode="ignore"}
    end
    return c
end

local function checkSlots(list, ...)
    assert(#list == select("#", ...), "unexpected purchase count")
    for i, slot in ipairs({...}) do
        assert(list[i].slot == slot and list[i].row.slot == slot, "wrong slot at position "..i)
    end
    return list
end
local function order(c, ...)
    return checkSlots(A.Purchases(c), ...)
end

-- The visible order excludes owned pieces, ignored slots, unavailable pins,
-- Keep targets and the unused weapon hand. Slot 15 precedes slot 5 by default.
local c = character({
    [1]={mode="conquest"}, [2]={mode="keep"}, [3]={pin="sold"},
    [15]={mode="conquest"}, [5]={mode="conquest"}, [9]={mode="craft"},
    [10]={mode="conquest"}, [17]={mode="conquest"},
})
c.items = {{uid="head",slot=1,loc="equip",kind="tier"}, {uid="wrist",slot=9,loc="bank",kind="craft"}}
order(c,15,5,10)
local other = A.Copy(c)
assert(A.ResetPurchases(c)==false)
assert(A.MovePurchase(c,15,1)==false and A.MovePurchase(c,10,4)==false)
assert(A.MovePurchase(c,9,1)==false and A.Choices(c).order==nil)
local changed,previous=A.MovePurchase(c,10,1)
assert(changed and previous==nil)
order(c,10,15,5)
A.Choices(c).order=previous
order(c,15,5,10)
assert(A.MovePurchase(c,10,1))
order(c,10,15,5)
order(other,15,5,10)
order(A.Copy(c),10,15,5)
-- Wrists are hidden between Chest and Hands. Moving Hands to the front
-- must leave the wrist position untouched when a new craft is needed.
local refreshed=A.Copy(c)
table.remove(refreshed.items,2)
order(refreshed,10,15,9,5)
local saved=A.Choices(c).order
assert(A.MovePurchase(c,10,1)==false and A.Choices(c).order==saved)
changed,previous=A.MovePurchase(c,10,3)
assert(changed and previous==saved and A.Choices(c).order~=saved)
order(c,15,5,10)
A.Choices(c).order=previous
order(c,10,15,5)
assert(A.MovePurchase(c,10,2))
order(c,15,10,5)
c.perSpec,c.spec = true,71
A.Invalidate(c)
A.MovePurchase(c,5,1)
order(c,5,15,10)
c.spec = 72
A.Invalidate(c)
order(c,15,10,5)
changed,previous=A.ResetPurchases(c)
assert(changed and previous and A.Choices(c).order==nil)
order(c,15,5,10)
A.Choices(c).order=previous
order(c,15,10,5)
c.spec = 71
A.Invalidate(c)
order(c,5,15,10)
c.perSpec = false
A.Invalidate(c)
order(c,15,10,5)
c.items = nil
A.Invalidate(c)
order(c)

-- Batch picks accept only pending slots, and leave hidden slots in place.
do
    local alt = A.Copy(other)
    local picks = {9,1,2,17,3,10,10,99}
    checkSlots(A.Purchases(alt,picks),10,15,5)
    assert(not alt.choices.order and table.concat(picks,",")=="9,1,2,17,3,10,10,99")
    order(alt,15,5,10)
    local applied,prior = A.SetPurchaseOrder(alt,picks)
    assert(applied and prior==nil)
    order(alt,10,15,5)
    local savedOrder = alt.choices.order
    assert(not A.SetPurchaseOrder(alt,{}) and not A.SetPurchaseOrder(alt,{9,99,10,10}))
    assert(alt.choices.order==savedOrder)
    table.remove(alt.items,2)
    A.Invalidate(alt)
    order(alt,10,15,9,5)
end

-- A partial order keeps the untouched tail in the user's previous order.
-- Saving several picks is one undo operation scoped to this spec.
do
    local alt = character({})
    alt.choices.setup = "shield"
    for _,slot in ipairs({1,3,5,7,10,16,17}) do alt.choices[slot]={mode="conquest"} end
    assert(A.SetPurchaseOrder(alt,{16,17}))
    order(alt,16,17,1,3,5,10,7)
    alt.perSpec,alt.spec = true,71
    A.Invalidate(alt)
    local spec = A.Choices(alt)
    local prior = spec.order
    checkSlots(A.Purchases(alt,{10,5}),10,5,16,17,1,3,7)
    local picks = {1,3,5,10,7}
    checkSlots(A.Purchases(alt,picks),1,3,5,10,7,16,17)
    assert(spec.order==prior)
    order(alt,16,17,1,3,5,10,7)
    local applied,undo = A.SetPurchaseOrder(alt,picks)
    assert(applied and undo==prior and spec.order~=prior)
    order(alt,1,3,5,10,7,16,17)
    alt.spec=72
    A.Invalidate(alt)
    order(alt,16,17,1,3,5,10,7)
    alt.spec=71
    A.Invalidate(alt)
    order(alt,1,3,5,10,7,16,17)
    spec.order=undo
    order(alt,16,17,1,3,5,10,7)
end

-- Honor is an intermediate target. Its future upgrade does not reserve CQ.
c = character({[1]={mode="auto"}, [3]={mode="conquest",cost=650}, [5]={mode="bloody"}})
local list = order(c,1,3,5)
assert(list[1].currency=="honor" and list[1].needed==375 and list[1].conqNeeded==0)
assert(list[2].currency=="conquest" and list[2].cost==650 and list[2].conqNeeded==250)
assert(list[3].currency=="bloody" and list[3].needed==775 and list[3].conqNeeded==0)
c.items[1] = {uid="helm",loc="bag",slot=1,kind="honor"}
A.Invalidate(c)
list = order(c,1,3,5)
assert(list[1].conqNeeded==475 and list[2].conqNeeded==650)
c.items[1].kind = "conquest"
A.Invalidate(c)
assert(order(c,3,5)[1].conqNeeded==250)

-- Reallocate both shared Heraldry and the current CQ balance in purchase order.
c = character({[1]={mode="craft"}, [2]={mode="craft"}, [3]={mode="conquest",cost=650}})
c.stock.heraldry = 4
list = order(c,1,2,3)
assert(list[1].currency=="conquest" and list[1].cost==175 and list[1].needed==0)
assert(list[2].cost==525 and list[2].needed==300 and list[3].needed==650)
local preview = checkSlots(A.Purchases(c,{3,2}),3,2,1)
assert(preview[1].available==400 and preview[1].conqNeeded==250)
assert(preview[2].heraldryUsed==3 and preview[2].cost==0)
assert(preview[3].heraldryUsed==1 and preview[3].available==0 and preview[3].conqNeeded==700)
assert(not c.choices.order and c.stock.heraldry==4 and c.currency.cq.amount==400)
assert(order(c,1,2,3)[1].cost==175)
A.MovePurchase(c,2,1)
list = order(c,2,1,3)
assert(list[1].cost==0 and list[1].conqNeeded==0)
assert(list[2].cost==700 and list[2].conqNeeded==300)
A.MovePurchase(c,3,1)
list = order(c,3,2,1)
assert(list[1].conqNeeded==250 and list[2].conqNeeded==0 and list[3].conqNeeded==700)
assert(A.GetPlan(c).conquest.net==950 and c.stock.heraldry==4 and c.currency.cq.amount==400)

-- A token-funded weapon still needs collecting, but consumes no CQ balance.
c = character({[16]={mode="conquest",weapon="caster"}, [17]={mode="conquest"}})
c.choices.setup,c.stock.token = "shield",1
list = order(c,16,17)
assert(list[1].row.credit and list[1].cost==0 and list[1].conqNeeded==0)
assert(list[2].cost==525 and list[2].conqNeeded==125)

c = character({[1]={mode="conquest"}, [2]={mode="bloody"}})
c.currency.cq = nil
list = order(c,1,2)
assert(list[1].needed==nil and list[1].conqNeeded==nil, "missing CQ balance")
assert(list[2].cost==nil and list[2].needed==nil, "no Bloody Token necklace price")

-- Missing stock makes subsequent allocations from the same wallet uncertain.
-- It must not turn a purchase green or interfere with unrelated currencies.
c = character({[1]={mode="craft"}, [2]={mode="conquest"}, [3]={mode="honor"}})
c.stock.heraldry = nil
list = order(c,1,2,3)
assert(list[1].conqNeeded==nil and list[2].conqNeeded==nil)
assert(list[3].needed==200)
A.MovePurchase(c,2,1)
assert(order(c,2,1,3)[1].conqNeeded==125)

c = character({[16]={mode="conquest"}})
c.stock.token = nil
assert(order(c,16)[1].conqNeeded==nil)
c.stock.token,c.currency.cq = 2,nil
A.Invalidate(c)
assert(order(c,16)[1].conqNeeded==0, "a funded redemption needs no CQ balance")
print("Purchases OK: draft and saved orders, undo, hidden slots, scope, target progression, balances, Heraldry, weapon credits and unknowns")
