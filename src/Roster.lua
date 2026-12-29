local _, A = ...
local function copy(value)
    if type(value) ~= "table" then return value end
    local out = {}
    for k, v in pairs(value) do out[k] = copy(v) end
    return out
end
A.Copy = copy

-- Fold the original six independent cells into two rotating objectives.
-- A positive record outranks missing alternatives on an offline alt.
local priority={done=6,ready=5,progress=4,offered=3,unknown=2,unavailable=1}
local function migrateWeeklies(c)
    local w=c.weekly
    if not w then return end
    for _,def in ipairs(A.Weeklies) do
        if def.legacy then
            local best=w[def.key]
            for i,key in ipairs(def.legacy) do
                local old=w[key]
                if old and (not best or priority[old.status]>priority[best.status]) then
                    best=old
                    if priority[old.status]>=3 then best.id=best.id or def.ids[i] end
                end
                w[key]=nil
            end
            w[def.key]=best
        end
    end
end

A.WalletKeys={cq="conquest",honor="honor",bt="bloody"}
function A.Database(db)
    db = db or {}
    local upgrade=(db.version or 1)<2
    db.chars = db.chars or {}
    local f = db.prefs or {}
    db.prefs = f
    if not f.theme or f.theme=="Custom" then f.theme="PvPAT" end
    f.columns = f.columns or {}
    f.filters,f.showHidden = nil,nil
    f.needed=f.needed or {}
    if upgrade then
        for _,c in pairs(db.chars) do migrateWeeklies(c) end
        for _,def in ipairs(A.Weeklies) do
            if def.legacy then
                local hidden=true
                for _,key in ipairs(def.legacy) do
                    if not f.columns["w_"..key] then hidden=false end
                    f.columns["w_"..key]=nil
                    if f.sort=="w_"..key then f.sort="w_"..def.key end
                end
                f.columns["w_"..def.key]=hidden or nil
            end
        end
        f.needed.cq=not f.columns.net
        if f.sort=="owned" then f.sort="name" end
        if f.sort=="net" then f.sort="cq" end
        f.columns.owned,f.columns.net,f.columns.cq=nil,nil,nil
        db.version=2
    end
    if db.version < 4 then
        for _,c in pairs(db.chars) do
            if c.items and not c.stale then A.UpgradeItemScaling(c) end
        end
        db.version=4
    end
    f.columns.settings=nil
    if f.sort=="settings" then f.sort,f.desc="name",false end
    if f.sort=="age" then f.sort="ilvl" end
    f.questTab = f.questTab=="Weeklies" and "Weeklies" or "Dailies"
    f.gearView = f.gearView=="equipped" and "equipped" or "best"
    f.honorFirst = f.honorFirst ~= false
    f.checkSockets = f.checkSockets ~= false
    f.vendorPlan = f.vendorPlan ~= false
    f.sort = f.sort or "name"
    return db
end

function A.SeasonKey(expansion, number)
    if expansion and number and number > 0 then return expansion .. ":" .. number end
end

function A.StartSeason(db, key)
    if not key or db.season == key then return end
    db.season = key
    for _, c in pairs(db.chars) do
        if c.season and c.season ~= key then c.stale = true end
    end
end

function A.Visit(db, guid, key)
    local c = db.chars[guid]
    if not c then
        c = { guid=guid, choices={}, plans={} }
        db.chars[guid] = c
    end
    if key and c.season and c.season ~= key then
        -- Keep one archive. Do not carry a stale bank snapshot forward.
        local archive = { season=c.season, seen=c.seen }
        for k,v in pairs(c) do
            if k ~= "archive" then archive[k] = v end
        end
        c = { guid=guid, choices=copy(c.choices), plans=copy(c.plans), perSpec=c.perSpec,
            archive=archive, review=true, pinned=c.pinned, hidden=c.hidden }
        db.chars[guid] = c
    end
    c.season = key or c.season
    return c
end

function A.Choices(c)
    if not (c.perSpec and c.spec) then return c.choices end
    if not c.plans[c.spec] then
        c.plans[c.spec] = copy(c.choices)
        c.plans[c.spec].spec = c.spec
    end
    return c.plans[c.spec]
end

local plans = setmetatable({}, {__mode="k"})
function A.Invalidate(c) plans[c] = nil end
function A.GetPlan(c)
    local honorFirst = A.db.prefs.honorFirst ~= false
    local checkSockets = A.db.prefs.checkSockets ~= false
    local plan = plans[c]
    if not plan or plan.honorFirst ~= honorFirst or plan.checkSockets ~= checkSockets then
        plan = A.Plan(c, A.Choices(c), A.db.prices or A.Season, honorFirst, checkSockets)
        plans[c] = plan
    end
    return plan
end

function A.InRotation(def,v)
    return not def.optional or (v and (v.active or (v.status~="unknown" and v.status~="unavailable")))
end

function A.Summary(defs, values)
    local s = {done=0, total=0, unknown=0, observed=0}
    for _, def in ipairs(defs) do
        local v = values and values[def.key]
        local state = A.InRotation(def,v) and (v and v.status or "unknown") or "unavailable"
        if state ~= "unavailable" then s.total = s.total + 1 end
        if state == "done" then s.done = s.done + 1 end
        if state == "unknown" then
            s.unknown = s.unknown + 1
            if v and v.observed then s.observed = s.observed + 1 end
        end
    end
    return s
end

local rank = {ready=5, progress=4, offered=3, available=3, done=2, unknown=1, unavailable=0}
local function sortValue(row, k, needed)
    local c,p = row.c,row.p
    if k == "name" then return c.name:lower() end
    if k == "ilvl" then return c.ilvlPvp end
    if k == "daily" or k == "weekly" then return row[k].done end
    if A.WalletKeys[k] and needed[k] then
        local w=p[A.WalletKeys[k]]
        if w.unknown and w.cost>0 then return nil end
        return w.net
    end
    local prefix=k:sub(1,2)
    if prefix=="p_" or prefix=="d_" or prefix=="w_" then
        local period=prefix=="p_" and "previousWeekly" or (prefix=="d_" and "daily" or "weekly")
        local v=(c[period] or {})[k:sub(3)]
        if not v and prefix=="p_" then return nil end
        return rank[v and v.status or "unknown"]
    end
    if c.currency and c.currency[k] then return c.currency[k].amount end
    local v = c.ratings and c.ratings[k]
    if v then return v.unrated and -1 or v.value end
end

function A.Roster(db)
    local f, list, total = db.prefs, {}, 0
    for _, c in pairs(db.chars) do
        total = total + 1
        if not c.hidden then
            local d = A.Summary(A.Queues, c.daily)
            local w = A.Summary(A.Weeklies, c.weekly)
            local p = A.GetPlan(c)
            local row = { c=c, p=p, daily=d, weekly=w }
            row.value = sortValue(row, f.sort, f.needed)
            list[#list+1] = row
        end
    end
    -- A dynamic column can vanish after the last quest leaves the log.
    if f.sort:sub(1,2)=="p_" then
        local active=false
        for _,row in ipairs(list) do
            if row.value~=nil then active=true break end
        end
        if not active or f.columns["w_"..f.sort:sub(3)] then
            f.sort,f.desc="name",false
            for _,row in ipairs(list) do row.value=sortValue(row,f.sort,f.needed) end
        end
    end
    table.sort(list, function(a,b)
        if (not a.c.pinned) ~= (not b.c.pinned) then return not not a.c.pinned end
        if a.value ~= b.value then
            if a.value == nil then return false end
            if b.value == nil then return true end
            if f.desc then return a.value > b.value end
            return a.value < b.value
        end
        if a.c.name ~= b.c.name then return a.c.name < b.c.name end
        return a.c.guid < b.c.guid
    end)
    return list, total
end

-- Split wide tables into pages with a fixed character column. Redistribute
-- spare pixels on each page; no header or data cell crosses the frame edge.
function A.Pages(cols, width, hidden)
    local pages, used = {{}}, 0
    for _, col in ipairs(cols) do
        if not hidden[col.id] then
            if used + col.w > width and used > 0 then
                pages[#pages+1], used = {}, 0
            end
            local page = pages[#pages]
            page[#page+1] = col
            used = used + col.w
            page.used = used
        end
    end
    return pages
end
