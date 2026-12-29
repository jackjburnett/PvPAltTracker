local _, A = ...
local UI, C, paint = A.UI, A.Colors, A.Paint
local function line(color,v) return paint(color,v) end
local function age(v) return "Updated: "..A.Age(v and v.at) end
local function val(v) return v==nil and "?" or tostring(v) end
local function pair(a,b) return a.."/"..b end
local function checked(flag) return flag and paint(C.aqua,"[x]  ") or paint(C.dim,"[  ]  ") end
A.Checked=checked
local stateNames={done="Done",available="Available",unknown="Unknown",unavailable="Unavailable",
    offered="Offered",progress="In progress",ready="Ready to turn in"}
local stateColors={done="good",available="gold",offered="gold",unknown="dim",progress="text",ready="aqua"}
local short={done="Done",available="Open",offered="Offer",unknown="?",unavailable="-",progress="Active",ready="Ready"}
-- Ready still needs a hand-in. Only confirmed rewards use the completed colour.
local activityStyle={done="statusGreen",available="statusYellow",ready="statusYellow",
    offered="statusRed",progress="statusRed"}
local function statusText(v)
    local s=v and v.status or "unknown"
    local text=short[s]
    if s=="progress" and v.progress and v.progress~="" then text=v.progress end
    if s=="unknown" and v and v.observed then text="Win?" end
    if v and v.manual then text=text.."*" end
    return text
end
local function status(v)
    local s=v and v.status or "unknown"
    return paint(C[stateColors[s]] or (s=="unavailable" and "758499" or C.dim),statusText(v))
end
local function detail(def,v,daily)
    local state=v and v.status or "unknown"
    local title=def.name.."\n"..(not daily and state=="done" and "Turned in" or stateNames[state])
    if v then
        if v.detail then title=title.."\n"..v.detail end
        title=title.."\nSource: "..(v.source or "No evidence").."\n"..age(v)
    else title=title.."\nNo current observation." end
    if def.hint and not title:find(def.hint,1,true) then title=title.."\n"..def.hint end
    if daily then title=title.."\nClick for daily correction / automatic tracking." end
    return title
end
local function summary(s)
    if s.total==0 then return paint(C.dim,"-") end
    return paint(s.done==s.total and C.good or C.text,pair(s.done,s.total))
        ..(s.unknown>0 and paint(C.dim," "..s.unknown.."?") or "")
end
local function summaryTip(row,k)
    local s=row[k]
    local lines={k=="daily" and "First-win rewards" or "Weekly hand-ins",
        s.done.." done   "..(s.total-s.done-s.unknown).." remaining   "..s.unknown.." unresolved"}
    for _,def in ipairs(k=="daily" and A.Queues or A.Weeklies) do
        local v=(row.c[k] or {})[def.key]
        if A.InRotation(def,v) then
            lines[#lines+1]=def.name.."   "..status(v)
        else
            lines[#lines+1]=def.name.."   unconfirmed (excluded)"
        end
    end
    if k=="weekly" then
        local previous=row.c.previousWeekly or {}
        for _,def in ipairs(A.Weeklies) do
            local v=previous[def.key]
            if v then
                lines[#lines+1]="Previous  /  "..def.name.."   "..status(v)..(v.pending and " ?" or "")
            end
        end
        if next(previous) then lines[#lines+1]="Previous quests are excluded from this week's total." end
    end
    lines[#lines+1]="Unavailable activities are excluded. See Activities for evidence."
    return table.concat(lines,"\n")
end
local function currencyTip(title,v)
    if not v then return title.."\nNo balance recorded." end
    local lines={title,"Spendable: "..val(v.amount),"Earned: "..val(v.earned)}
    local function cap(name,limit,amount)
        local info=val(limit)
        if limit==0 then info="uncapped"
        elseif limit and amount then info=info.."  ("..math.max(0,limit-amount).." left)" end
        lines[#lines+1]=name..": "..info
    end
    if v.totalEarned then cap("Earning cap",v.cap,v.earned)
    else cap("Balance cap",v.cap,v.amount) end
    lines[#lines+1]="This week: "..val(v.weeklyEarned)
    cap("Weekly cap",v.weeklyCap,v.weeklyEarned)
    lines[#lines+1]=age(v)
    return table.concat(lines,"\n")
end
local function ratingTip(title,v,c)
    if not v then return title.."\nRating unknown." end
    local t={title,v.unrated and "Unranked" or "Rating: "..val(v.value),age(v)}
    if v.spec then
        local function name(id)
            return (v.specNames or {})[id] or (id==c.spec and c.specName) or tostring(id)
        end
        t[#t+1]="Displayed: "..name(v.spec)
        for id,value in pairs(v.specs or {}) do
            local result=(v.specUnrated or {})[id] and "Unranked" or val(value)
            t[#t+1]=name(id).."   "..result.."   "..A.Age((v.specAt or {})[id] or v.at)
        end
        t[#t+1]="Only recorded specs are listed."
    end
    return table.concat(t,"\n")
end

function A.CharName(c)
    local rgb=RAID_CLASS_COLORS[c.class]
    local color=rgb and string.format("%02x%02x%02x",rgb.r*255,rgb.g*255,rgb.b*255) or C.text
    local mark=(c.stale or c.review) and paint(C.warn,"! ") or c.hidden and paint(C.dim,"- ")
        or c.pinned and "|A:PetJournal-FavoritesIcon:13:13|a " or ""
    return mark..paint(color,c.name)
end
function A.LevelTip(c)
    local function exact(v) return v and string.format("%.2f",v) or "?" end
    return "Item level  /  "..c.name.."\nEquipped: "..exact(c.ilvl).."   "..A.Age(c.ilvlAt)
        .."\nPvP: "..exact(c.ilvlPvp).."   "..A.Age(c.ilvlPvpAt).."\nLast seen: "..A.Age(c.seen)
end
function A.CharTip(c)
    local t={c.name.." - "..(c.realm or "?"),(c.specName or "?").."  "..(c.class or "?"),
        "Last seen: "..A.Age(c.seen).."   /   Bank: "..A.Age(c.bankAt),
        "Season: "..val(c.season).."   /   "..(c.perSpec and "Spec plan" or "Character plan")}
    if c.stale then t[#t+1]="Previous season snapshot. Log in on this character." end
    if c.review then t[#t+1]="Season changed. Review targets, prices and pins." end
    if c.scanPending then t[#t+1]="Inventory data pending." end
    t[#t+1]="Click for gear. Right-click to manage favourites or hide this character."
    return table.concat(t,"\n")
end
local function character(c,mouse,b)
    if mouse=="RightButton" then
        UI:Menu(c.name,{
            {c.pinned and "Remove from favourites" or "Add to favourites",function() c.pinned=not c.pinned end},
            {c.hidden and "Show in roster" or "Hide from roster",function() c.hidden=not c.hidden end},
            {"Open gear",function() UI:Switch("Gear",c.guid) end},
            {"Open purchase plan",function() UI:OpenPlan(c.guid) end},
        },b)
    else UI:Switch("Gear",c.guid) end
end
local function manual(c,def,b)
    local function change(s) return function() A.Manual(c,def.key,s) end end
    UI:Menu(def.name,{
        {"Use automatic tracking",change(nil)},
        {"Mark reward done until daily reset",change("done")},
        {"Mark available until daily reset",change("available")},
    },b)
end
local overview,dailies,weeklies={},{},{}
local group="Rating"
local function add(id,label,w,title,read,icon)
    overview[#overview+1]={id=id,label=label,w=w,title=title,read=read,icon=icon,group=group}
end
for _,def in ipairs(A.Queues) do
    local k=def.key
    if k=="solo" or k=="two" or k=="three" or k=="rbg" or k=="blitz" then
        add(k,def.short,72,def.name,function(row)
            local c=row.c
            local v=(c.ratings or {})[k]
            local value=v and (v.unrated and paint(C.dim,"Unranked") or val(v.value)) or paint(C.dim,"?")
            return value,function() return ratingTip(def.name,v,c) end
        end,def.icon)
    end
end
group="Currency"
local function currency(k,label,title,icon)
    add(k,label,73,title,function(row)
        local v=(row.c.currency or {})[k]
        if A.db.prefs.needed[k] then
            local wallet=A.WalletKeys[k]
            return A.Net(row.p[wallet]),function()
                return A.WalletTip(title,row.p,wallet).."\n"..currencyTip(title,v)
            end
        end
        return paint(k=="cq" and C.aqua or k=="bt" and "ff988e" or C.text,val(v and v.amount)),
            function() return currencyTip(title,v) end
    end,icon)
end
currency("cq","Conq","Conquest",1523630)
currency("honor","Honor","Honor",1455894)
local function bloodyIcon()
    local data=C_CurrencyInfo and C_CurrencyInfo.GetCurrencyInfo(2123)
    if not (issecretvalue and issecretvalue(data)) and data then
        local icon=data.iconFileID
        if not (issecretvalue and issecretvalue(icon)) and icon and icon~=0 then return icon end
    end
    return A.Season.btIcon
end
function A.SettingIcon()
    local icon=C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(A.Season.stock.setting)
    if not (issecretvalue and issecretvalue(icon)) and icon and icon~=0 then return icon end
    return A.Season.settingIcon
end
currency("bt","BT","Bloody Tokens",bloodyIcon)
group="Activities"
for _,k in ipairs({"daily","weekly"}) do
    add(k,k=="daily" and "Daily Wins" or "Weekly Activities",k=="daily" and 106 or 142,k=="daily" and "Daily first wins" or "Weekly hand-ins",
        function(row) return summary(row[k]),function() return summaryTip(row,k) end end,
            k=="daily" and 132147 or 134400)
end
local function activityColumn(def,period,prefix)
    local daily=period=="daily"
    local previous=period=="previousWeekly"
    local group=daily and (def.bracket and "Rated" or "Unrated / Random") or (previous and "Previous" or "Current")
    local col={
        id=prefix..def.key, label=def.short, def=def, previous=previous,
        w=daily and 51 or (def.legacy and 142 or def.key=="brawlQuest" and 72 or 104),
        group=group, rated=def.bracket~=nil, weekly=not daily,
        title=group.."  /  "..def.name,
    }
    col.read=function(row)
        local c=row.c
        local v=(c[period] or {})[def.key]
        if previous and not v then
            return paint(C.dim,"-"),def.name.."\nNo previous quest recorded for "..c.name.."."
        end
        local fill=v and activityStyle[v.status]
        local text=fill and statusText(v) or status(v)
        if def.labels and v and v.id then
            for i,id in ipairs(def.ids) do
                if id==v.id then text=def.labels[i].."  "..text break end
            end
        end
        if previous and v.pending then text=text.." ?" end
        local function tooltip()
            local message=detail(def,v,daily)
            if previous then
                message="Previous  /  "..message.."\nExcluded from current week totals."
                if v.pending then message=message.."\nLast known before reset. Log in to verify." end
            end
            return message
        end
        return text,tooltip,daily and function(_,b) manual(c,def,b) end or nil,fill
    end
    return col
end
for _,def in ipairs(A.Queues) do dailies[#dailies+1]=activityColumn(def,"daily","d_") end
local previous={}
for _,def in ipairs(A.Weeklies) do
    weeklies[#weeklies+1]=activityColumn(def,"weekly","w_")
    previous[#previous+1]=activityColumn(def,"previousWeekly","p_")
end
A.Overview,A.Dailies,A.WeekliesView=overview,dailies,weeklies

local function sort(id)
    local f=A.db.prefs
    if f.sort==id then f.desc=not f.desc else f.desc=id~="name" end
    f.sort=id
    UI.offset=0
    UI:Draw()
end
local function layoutColumns(cols,list,f)
    local visible={}
    for _,col in ipairs(cols) do
        local include=not f.columns[col.id]
        if col.def and col.def.optional then
            include=false
            if not f.columns[col.id] then
                for _,row in ipairs(list) do
                    if A.InRotation(col.def,(row.c.weekly or {})[col.def.key]) then include=true break end
                end
            end
        end
        if include then
            local needed=f.needed[col.id]
            col.heading=needed and col.label.." Needed" or col.label
            if A.WalletKeys[col.id] then col.w=needed and 117 or 79 end
            visible[#visible+1]=col
        end
    end
    -- Reuse each weekly visibility option for both periods. A prior
    -- bonus quest may be present even if the current bonus event is inactive.
    if cols==weeklies then
        for _,col in ipairs(previous) do
            if not f.columns["w_"..col.def.key] then
                for _,row in ipairs(list) do
                    if (row.c.previousWeekly or {})[col.def.key] then
                        col.heading=col.label
                        visible[#visible+1]=col
                        break
                    end
                end
            end
        end
    end
    return visible
end

-- Group the visible span, including a page which starts midway through a group.
local function bands(ui,page,y)
    local first=1
    while first<=#page do
        local name=page[first].group
        local last=first
        while last<#page and page[last+1].group==name do last=last+1 end
        if name then
            local x=page[first].x
            local width=page[last].x+page[last].width-x
            local label=name=="Unrated / Random" and width<120 and "Unrated" or name
            ui:Cell(x+1,y,width-2,23,paint(C.gold,label),"band",nil,nil,nil,"GameFontHighlightSmall")
        end
        first=last+1
    end
end

function UI:Roster()
    local db,f=A.db,A.db.prefs
    local overviewMode=self.view~="Activities"
    local showLevel=not f.columns[overviewMode and "o_ilvl" or "a_ilvl"]
    if not showLevel and f.sort=="ilvl" then f.sort,f.desc="name",false end
    local list,total=A.Roster(db)
    local daily=not overviewMode and f.questTab=="Dailies"
    local cols=overviewMode and overview or daily and dailies or weeklies
    local space=self.w-22
    local visible=layoutColumns(cols,list,f)
    local fixed=showLevel and (space<850 and 168 or 195) or 136
    if #visible==0 then fixed=space end
    local nameWidth=fixed-(showLevel and 68 or 0)
    local hasPrevious=visible[#visible] and visible[#visible].previous
    local pages=A.Pages(visible,space-fixed,{})
    self.pageCount=#pages
    self.page=math.min(self.page,self.pageCount)
    local page=pages[self.page]
    local pager=11
    local function move(step)
        self.page=(self.page-1+step)%#pages+1
        self:Draw()
    end
    if #pages>1 then
        self:Cell(pager,44,34,25,"<","bar",function() move(-1) end,"Previous columns")
        self:Cell(pager+35,44,62,25,pair(self.page,#pages),nil,nil,"Column page")
        self:Cell(pager+98,44,35,25,">","bar",function() move(1) end,"Next columns")
    else
        self:Cell(11,44,fixed,25,paint(C.dim,#list.." / "..total.." characters"),nil,nil,nil,"RIGHT")
    end

    local h,y=23,68
    local x=11+fixed
    local extra=#page>0 and (space-fixed-page.used)/#page or 0
    for _,col in ipairs(page) do
        col.x,col.width=x,col.w+extra
        x=x+col.width
    end
    bands(self,page,y-22)
    local function heading(x,w,id,label,title,icon,teal)
        if type(icon)=="function" then icon=icon() end
        local active=f.sort==id
        if active and w<78 then icon=nil end
        local b=self:Cell(x,y,w,26,paint(teal and C.aqua or C.gold,A.Icon(icon)..label),"head",
            function() sort(id) end,title.."\nClick to sort. Favourites stay first.",nil,"GameFontHighlightSmall")
        if active then self:SortIndicator(b,f.desc) end
    end
    heading(11,nameWidth,"name","Character","Character")
    if showLevel then heading(11+nameWidth,68,"ilvl","PvP iLvl","PvP item level") end
    for _,col in ipairs(page) do
        heading(col.x,col.width,col.id,col.heading,col.title,col.icon,(col.weekly and not col.previous) or col.rated)
    end
    local first,last=self:Range(#list,math.floor((self.h-y-63)/h))
    if #list==0 then
        self:Cell(11,y+33,space,45,total==0 and "Waiting for login data..." or "Restore hidden characters in Settings.","odd")
    end
    for i=first,last do
        local row=list[i]
        local c=row.c
        local current=c.guid==A.current and not db.demo and not db.unsupported
        local style=current and "current" or c.pinned and "pin" or i%2==1 and "odd" or "even"
        local top=y+27+(i-first)*h
        local function open(mouse,b) character(c,mouse,b) end
        local function tooltip() return A.CharTip(c) end
        self:Cell(11,top,nameWidth,h,A.Icon(c.specIcon)..A.CharName(c),style,open,tooltip,"LEFT")
        if showLevel then
            self:Cell(11+nameWidth,top,68,h,paint(current and C.aqua or C.text,c.ilvlPvp and math.floor(c.ilvlPvp) or "?"),
                style,open,function() return A.LevelTip(c) end,nil,"GameFontHighlightSmall")
        end
        for _,col in ipairs(page) do
            local value,tip,click,fill=col.read(row)
            local rating=overviewMode and c.ratings and c.ratings[col.id]
            local small=not overviewMode or (rating and rating.unrated)
            self:Cell(col.x,top,col.width,h,value,fill or style,click or open,tip,nil,
                small and "GameFontHighlightSmall" or "GameFontHighlight")
            if col.id=="weekly" or col.id=="daily" then
                local s=row[col.id]
                self:Meter(s.done,s.total)
            end
        end
    end
    local legend=overviewMode and "? unresolved   ·   Click for gear, right-click for favourites"
        or hasPrevious and "Previous is excluded from totals   |   ? unverified   |   Ready = turn in"
        or not daily and "Only current hand-ins count   |   ? unknown   |   Ready = turn in"
        or "Click a daily to correct   ·   Ready = turn in   ·   ? unknown   ·   - inactive   ·   * manual"
    if db.unsupported then legend="Season mismatch. Showing historical snapshots only."
    elseif db.demo then legend="DEMO   ·   Synthetic prices and gear   ·   "..legend end
    self:Footer((#list==0 and 0 or first).."-"..last.." of "..#list.."   /   "..legend,
        legend.."\nMouse wheel for more characters. Click column titles to sort.\nClick a daily cell to override until reset. Win? = result observed, reward unknown.")
end
