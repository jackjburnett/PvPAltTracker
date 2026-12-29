local _, A = ...

local classes = {
    {"WARRIOR",72,"Fury"}, {"MAGE",64,"Frost"}, {"PRIEST",256,"Discipline"},
    {"ROGUE",261,"Subtlety"}, {"PALADIN",65,"Holy"}, {"DRUID",103,"Feral"},
    {"MONK",269,"Windwalker"}, {"HUNTER",254,"Marksmanship"}, {"WARLOCK",267,"Destruction"},
    {"SHAMAN",262,"Elemental"}, {"DEATHKNIGHT",252,"Unholy"}, {"EVOKER",1467,"Devastation"},
    {"DEMONHUNTER",577,"Havoc"},
}
local names = {"Cinder", "Icicle", "Votive", "Glint", "Aurel", "Thorn", "Jasmine", "Quiver",
    "Umbra", "Surge", "Barrow", "Zephyr", "Riven", "Banner", "Shiver", "Serene", "Vanish",
    "Lucent", "Bloom", "Typhoon", "Osprey", "Wisp", "Static", "Morrow"}
local gear = {
    [1]="Crown",[2]="Amulet",[3]="Mantle",[5]="Tunic",[6]="Cord",[7]="Legguards",
    [8]="Boots",[9]="Bracers",[10]="Gloves",[11]="Signet",[12]="Band",[13]="Medallion",
    [14]="Badge",[15]="Cloak",[16]="Greatstaff",[17]="Blade",
}
local function item(c,slot,kind,loc,weapon,socket)
    local prefix = ({conquest="Gladiator's ",craft="Infused ",honor="Aspirant's ",
        bloody="Warmonger's ",tier="Reforged ",old="Faded "})[kind]
    local name = weapon and ({one="Blade",two="Greatsword",shield="Bulwark",caster="Gavel"})[weapon]
    local i = {uid=c.guid..":"..#c.items, name=prefix..(name or gear[slot]), loc=loc, slot=slot,
        kind=kind, socket=socket, weapon=weapon, equipLoc=weapon=="two" and "INVTYPE_2HWEAPON" or nil}
    if A.Season.enchantSlots[slot] and weapon~="shield" then
        i.enchantID=(slot==5 and kind=="conquest") and 0 or 1
    end
    i.ilvl=c.ilvl+(slot%3-1)*3+(loc=="equip" and 0 or 4)
    if kind~="old" then i.pvpLevel=(kind=="honor" or kind=="bloody") and 331 or 344 end
    if socket=="gem" or socket=="empty" then
        i.socketCount=1
        i.gemCount=socket=="gem" and 1 or 0
        if slot==2 and c.guid=="demo-2" then
            i.socket,i.socketCount,i.gemCount="empty",2,1
        end
    else
        i.socketCount,i.gemCount=0,0
    end
    c.items[#c.items+1] = i
    return i
end

function A.Demo(now)
    local db = A.Database()
    db.demo, db.prices = true, A.Copy(A.Season)
    -- Fill missing prices only in the disposable example catalog.
    local s = db.prices
    s.setting, s.perSetting, s.reagent, s.heraldry = 5000, 3, 2500, 175
    s.token = {two=2, one=1, caster=1, shield=1, off=1, dualTwo=1}
    s.craft, s.conquest, s.bloody = s.craft or {}, s.conquest or {}, s.bloody or {}
    for _,k in ipairs(A.Slots) do
        s.conquest[k], s.bloody[k], s.craft[k] = s.conquest[k] or 525, s.bloody[k] or 700, s.craft[k] or 3
    end
    for key,price in pairs({one=875, caster=1225, shield=525, off=525, two=1750}) do
        s.conquest[key], s.bloody[key], s.craft[key] = price, 700, price/175
    end
    db.season = A.SeasonKey(11,2)
    for n,name in ipairs(names) do
        local class = classes[(n-1)%#classes+1]
        local c = A.Visit(db,"demo-"..n,db.season)
        c.name,c.realm,c.class,c.spec,c.specName = name,n%3==0 and "Argent Dawn" or "Ravencrest",unpack(class)
        c.seen = now - n*n*297
        c.ilvl,c.ilvlPvp,c.ilvlAt,c.ilvlPvpAt = 322-n%12,n==1 and 344 or 344-n%8,c.seen,c.seen
        c.bankAt, c.pinned = c.seen-44000, n<=2
        c.stock = {heraldry= n==1 and 4 or n%7, token=n%3, setting=n%2, reagent=n%4}
        c.currency = {}
        for key,amount in pairs({cq=n==1 and 425 or n*397%2400,bt=n*250%1750,honor=n*1790%15000}) do
            c.currency[key] = {amount=amount,earned=amount+2250,cap=key=="honor" and 15000 or 0,at=c.seen}
        end
        c.daily,c.weekly,c.ratings,c.items = {},{},{},{}
        for i,q in ipairs(A.Queues) do
            local status = (n+i)%7==0 and "unknown" or (n*i)%5<2 and "done" or "available"
            c.daily[q.key] = {status=status,source="Example reward flag",at=c.seen}
            if i>=5 then
                local v = {value=1280+(n*139+i*317)%1200,at=c.seen,unrated=(n+i)%9==0}
                if v.unrated then v.value=0 end
                if q.key=="solo" or q.key=="blitz" then
                    v.specUnrated={[c.spec]=v.unrated}
                    v.spec,v.specs,v.specNames = c.spec,{[c.spec]=v.value},{[c.spec]=c.specName}
                    if c.class=="WARRIOR" then v.specs[71],v.specNames[71]=1902,"Arms" end
                end
                c.ratings[q.key]=v
            end
        end
        for i,q in ipairs(A.Weeklies) do
            local status = (q.key=="event") and "unavailable" or ({"done","ready","progress","offered","unknown"})[(n+i)%5+1]
            c.weekly[q.key] = {status=status,id=q.labels and q.ids[1] or nil,progress=status=="progress" and "4/10" or nil,
                source="Example quest log", detail=status=="progress" and "4/10 objectives" or nil,at=c.seen}
        end
        if n==1 or n==5 then
            c.previousWeekly={rated={id=93502,status="progress",progress="8/12",at=c.seen,
                source="Example quest log",detail="Enshrouded Solo (#93502) - 8/12 rounds"}}
        elseif n==2 then
            c.previousWeekly={unrated={id=93505,status="ready",at=c.seen,
                source="Example quest log",detail="Enshrouded in War (#93505) - ready to turn in"}}
        end
        for _,k in ipairs(A.Slots) do
            local dual = c.spec==261 or c.spec==577 or c.spec==269
            local shield = c.spec==65 or c.spec==262
            local weapon = k==16 and (shield and "caster" or dual and "one" or "two")
                or k==17 and (shield and "shield" or dual and "one" or c.spec==72 and "two") or nil
            if k~=17 or weapon then
                -- Cinder isolates the 10-Heraldry replacement example.
                local kind = n~=1 and (n+k)%9<n%8 and "honor" or k==3 and "tier" or "conquest"
                -- Votive still needs a starter helm. Toggle Honor first in
                -- Gear settings to compare the two shopping lists.
                if n==3 and k==1 then kind="old" end
                local socket = k==1 and "gem" or k==9 and (n%3==0 and "none" or "empty") or k==6 and "none"
                if k==2 or k==11 then socket="gem" end
                if k==12 then socket=n%2==1 and "empty" or "gem" end
                -- Zephyr wears a PvE helm with Varnish alongside PvP armour.
                if n==12 and k==1 then
                    local helm=item(c,k,"tier","equip",nil,"pve")
                    helm.id,helm.name=271502,"Calamitous Echo's Ebon Greathorns"
                else
                    item(c,k,kind,"equip",weapon,socket or nil)
                end
            end
        end
        item(c,11,"conquest","bag")
        item(c,15,"craft","bank")
        if n%4==1 then c.choices[16]={mode="craft"} end
        if n%3==2 then c.choices[8]={mode="bloody"} end
    end
    return db
end
