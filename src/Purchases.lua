local _, A = ...

-- Save slot IDs only. Prices, balances and eligibility come from the latest
-- snapshot. A slot keeps its place while hidden or waiting for a new target.
local function orderedSlots(choices)
    local order, seen = {}, {}
    if type(choices.order) == "table" then
        for _, slot in ipairs(choices.order) do
            if A.SlotNames[slot] and not seen[slot] then
                order[#order+1], seen[slot] = slot, true
            end
        end
    end
    for _, slot in ipairs(A.Slots) do
        if not seen[slot] then order[#order+1] = slot end
    end
    return order
end

local function outstanding(row)
    return row.cost and not row.done and not row.skipped and row.mode ~= "ignore" and row.mode ~= "keep"
end

-- Map a partial priority list onto just the outstanding slots. A draft can
-- therefore use the normal price calculation without writing to the profile.
local function purchaseOrder(c, priority)
    local order = orderedSlots(A.Choices(c))
    if not priority or #priority==0 then return order, false end
    local plan = A.GetPlan(c)
    local visible, pending, selected = {}, {}, {}
    for index, id in ipairs(order) do
        if outstanding(plan.rows[id]) then
            visible[#visible+1] = index
            pending[id] = true
        end
    end
    local function append(id)
        if pending[id] then
            selected[#selected+1] = id
            pending[id] = nil
        end
    end
    for _, id in ipairs(priority) do append(id) end
    for _, index in ipairs(visible) do append(order[index]) end
    local changed = false
    for i, index in ipairs(visible) do
        if order[index]~=selected[i] then changed=true end
        order[index] = selected[i]
    end
    return order, changed
end

function A.SetPurchaseOrder(c, priority)
    local order, changed = purchaseOrder(c, priority)
    if not changed then return false end
    local choices = A.Choices(c)
    local previous = choices.order
    choices.order = order
    return true, previous
end

function A.MovePurchase(c, slot, position)
    local plan, visible, from = A.GetPlan(c), {}
    for _,id in ipairs(orderedSlots(A.Choices(c))) do
        if outstanding(plan.rows[id]) then
            visible[#visible+1]=id
            if id==slot then from=#visible end
        end
    end
    if not from or not visible[position] or from==position then return false end
    table.remove(visible,from)
    table.insert(visible,position,slot)
    return A.SetPurchaseOrder(c,visible)
end

function A.ResetPurchases(c)
    local choices = A.Choices(c)
    local previous = choices.order
    if previous == nil then return false end
    choices.order = nil
    return true, previous
end

-- Allocate stock and each currency once, in purchase order. Keep the
-- planner's weapon token assignments and full-season shopping totals intact.
function A.Purchases(c, priority)
    local plan, season = A.GetPlan(c), A.db.prices or A.Season
    local stock = c.stock or {}
    local heraldry = stock.heraldry
    local list, balance = {}, {}
    for _, key in ipairs({"conquest", "honor", "bloody"}) do
        local w = plan[key]
        if not w.unknown then balance[key] = w.balance end
    end
    for _, slot in ipairs(purchaseOrder(c, priority)) do
        local row = plan.rows[slot]
        if outstanding(row) then
            local entry = {slot=slot, row=row}
            local currency, cost = row.cost, row.price
            if currency == "craft" then
                currency = "conquest"
                if not cost then
                    heraldry = nil
                elseif cost == 0 then
                    entry.heraldryUsed = 0
                elseif heraldry then
                    entry.heraldryUsed = math.min(heraldry, cost)
                    heraldry = heraldry - entry.heraldryUsed
                    local missing = cost - entry.heraldryUsed
                    cost = missing == 0 and 0 or (season.heraldry and missing * season.heraldry)
                else
                    cost = nil
                end
            elseif row.credit then
                cost = 0
            elseif row.tokens and currency == "conquest" and not stock.token then
                cost = nil
            end
            local available = balance[currency]
            entry.currency, entry.cost, entry.available = currency, cost, available
            if cost == 0 then
                entry.needed = 0
            elseif cost and available then
                entry.needed = math.max(0, cost - available)
                balance[currency] = math.max(0, available - cost)
            else
                -- Unknown prices must not leave money available to spend twice.
                balance[currency] = nil
            end
            if currency == "conquest" then entry.conqNeeded = entry.needed
            else entry.conqNeeded = 0 end
            list[#list+1] = entry
        end
    end
    return list
end
