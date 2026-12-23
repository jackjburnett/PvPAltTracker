-- Run from the repo root with Lua 5.1 or python tests/run.py activity.
local now, daily, weekly = 1000, 1500, 8000
local SECRET, combat = {}, false
function issecretvalue(v) return rawequal(v, SECRET) end
function InCombatLockdown() return combat end
function GetServerTime() return now end
C_DateAndTime = {
    GetSecondsUntilDailyReset=function() return daily-now end,
    GetSecondsUntilWeeklyReset=function() return weekly-now end,
}
local arenaSize, solo, blitz, rbg = 2, false, false, false
local flag, brawlInfo, rated, skirm, epic
function GetBattlefieldArenaFaction() return 1 end
function GetMaxBattlefieldID() return 2 end
function GetBattlefieldStatus(i)
    if i==2 then return "active", "Arena", arenaSize, true end
    return "queued", "Other", 3, true
end
function GetPersonalRatedInfo(i)
    local r = rated[i]
    if not r then return end
    return r.value,0,0,r.played,0,0,0,0,r.won,0,nil,r.rounds
end
function GetSpecializationInfoByID(id) return id,"Spec "..id end
C_PvP = {
    IsRatedArena=function() return not (rbg or blitz) end,
    IsRatedSoloShuffle=function() return solo end,
    IsRatedBattleground=function() return rbg or blitz end,
    IsRatedSoloRBG=function() return blitz end,
    GetPVPActiveMatchPersonalRatedInfo=function() return {hasWonBracketToday=flag} end,
    GetRandomBGInfo=function() return {hasRandomWinToday=true,canQueue=true} end,
    GetRandomEpicBGInfo=function() return epic end,
    GetAvailableBrawlInfo=function() return brawlInfo end,
    GetBrawlRewards=function(kind)
        assert(kind==3)
        return 0,0,nil,nil,nil,true
    end,
    HasArenaSkirmishWinToday=function() return skirm end,
}
local balance, earned = 425, 1050
C_CurrencyInfo = {GetCurrencyInfo=function(id)
    if id==1602 then return {quantity=balance,totalEarned=earned,maxQuantity=1750,quantityEarnedThisWeek=700,
        maxWeeklyQuantity=900,useTotalEarnedForMaxQty=true,iconFileID=22} end
    if id==1792 then return {quantity=1220,maxQuantity=15000,useTotalEarnedForMaxQty=false} end
    if id==2123 then return {quantity=250,maxQuantity=0} end
end}
local log, handed, offers, npc = {}, {}, {}
C_QuestLog = {
    IsOnQuest=function(id) return log[id] ~= nil end,
    IsComplete=function(id) return log[id].ready or false end,
    IsQuestFlaggedCompleted=function(id) return handed[id] or false end,
    GetQuestObjectives=function(id) return log[id].objectives end,
}
function GetQuestProgressBarPercent(id) return log[id].percent end
function GetNumAvailableQuests() return #offers end
function GetAvailableQuestInfo(i) return false,0,false,false,offers[i] end
function UnitGUID(unit) if unit=="npc" then return npc end end
C_GossipInfo = {GetAvailableQuests=function()
    local list = {}
    for i,id in ipairs(offers) do list[i] = {questID=id} end
    return list
end}

local function loadAddon()
    local addon = {}
    for _,file in ipairs({"Quests","Activity","Roster"}) do
        assert(loadfile("src/"..file..".lua"))("PvPAltTracker", addon)
    end
    return addon
end

local A, a, b = loadAddon(), {spec=71,choices={[16]={mode="craft"}}}, {spec=73}
assert(#A.Queues==9 and #A.Weeklies==5)
A.ScanActivity(a)
A.ScanActivity(b)
assert(a.dailyReset==1500 and a.weeklyReset==8000)
assert(a.daily.two.status=="unknown" and a.daily.bg.status=="done")
assert(a.daily.epic.status=="unknown" and a.daily.brawl.status=="unknown" and a.daily.skirm.status=="unknown")
assert(a.currency.bt.amount==250 and a.currency.honor.amount==1220 and a.currency.honor.totalEarned==false)
assert(a.currency.cq.amount==425 and a.currency.cq.earned==1050 and a.currency.cq.cap==1750)
balance=25
A.ScanActivity(a)
assert(a.currency.cq.amount==25 and a.currency.cq.earned==1050 and a.currency.cq.weeklyEarned==700)
balance, epic, skirm = SECRET, {canQueue=true, hasRandomWinToday=false}, true
A.ScanActivity(a)
assert(a.currency.cq.amount==25 and a.daily.skirm.status=="done" and a.daily.epic.status=="available")

-- A result, a repeated event and a complete reload. No daily payout invented from the result.
combat = true
A.ActivityEvent(a, "PVP_MATCH_COMPLETE", 1, 35)
local observed = a.daily.two
assert(observed.observed and observed.status=="unknown" and observed.matchID)
now = now+2
A.ActivityEvent(a, "PVP_MATCH_COMPLETE", 1, 35)
assert(a.daily.two==observed and not b.daily.two.observed)
for _,key in ipairs({"three","rbg","solo","blitz"}) do assert(not a.daily[key].observed) end
combat = false
a, b, A = A.Copy(a), A.Copy(b), loadAddon()
A.ScanActivity(a)
assert(a.daily.two.matchID==observed.matchID and a.daily.two.at==observed.at and not b.daily.two.observed)
assert(A.Summary(A.Queues,a.daily).observed==1)
A.ActivityEvent(a, "PVP_MATCH_COMPLETE", 0, 50)
arenaSize=3
A.ActivityEvent(a, "PVP_MATCH_COMPLETE", SECRET, 40)
assert(not a.daily.three.observed)
A.ActivityEvent(a, "PVP_MATCH_COMPLETE", 1, 40)
assert(a.daily.three.observed)
solo=true
A.ActivityEvent(a, "PVP_MATCH_COMPLETE", 1, 222)
assert(a.daily.solo.status=="unknown" and not a.daily.solo.observed)
solo, blitz, rbg = false,true,true
A.ActivityEvent(a, "PVP_MATCH_COMPLETE", 1, 700)
assert(a.daily.blitz.observed and not a.daily.rbg.observed)
blitz, flag = false, true
A.ActivityEvent(a, "PVP_MATCH_COMPLETE", 1, 900)
assert(a.daily.rbg.status=="done")

-- Fresh rated stats. #9 is independent of rounds, rating, and weekly wins.
rated = {
    [1]={value=1480,played=70,won=true}, [2]={value=0,played=1,won=false},
    [4]={value=0,played=0}, [7]={value=0,played=0,rounds=6,won=false}, [9]={value=1680,played=1},
}
A.ActivityEvent(a, "PVP_RATED_STATS_UPDATE")
A.ScanActivity(a)
assert(a.daily.two.status=="done" and a.daily.two.matchID==observed.matchID)
assert(a.daily.solo.status=="available" and not a.ratings.solo.unrated)
assert(a.ratings.two.value==1480 and a.ratings.three.value==0 and not a.ratings.three.unrated)
assert(a.ratings.rbg.unrated and a.ratings.blitz.value==1680)
assert(a.ratings.blitz.specs[71]==1680 and a.ratings.blitz.specNames[71]=="Spec 71")
a.spec=72
rated[9].value=1800
rated[1].value=SECRET
A.ActivityEvent(a,"PVP_RATED_STATS_UPDATE")
A.ScanActivity(a)
assert(a.ratings.two.value==1480 and a.ratings.blitz.specs[72]==1800 and a.ratings.blitz.specs[71]==1680)
A.Manual(a,"epic","done")
epic.hasRandomWinToday=true
A.ScanActivity(a)
A.Manual(a,"epic","available")
assert(a.daily.epic.manual and a.daily.epic.status=="available")
A.Manual(a,"epic",nil)
assert(not a.daily.epic.manual and a.daily.epic.status=="done")
A.Manual(a,"solo","done")
brawlInfo={canQueue=false}
A.ScanActivity(a)
assert(a.daily.brawl.status=="unavailable" and a.weekly.brawlQuest.status=="unavailable")
assert(A.Summary(A.Queues,a.daily).total==8)
brawlInfo={canQueue=true,brawlType=3,name="Example"}
A.ScanActivity(a)
assert(a.daily.brawl.status=="done" and a.weekly.brawlQuest.status=="unknown")
A.ActivityEvent(b,"PVP_TYPES_ENABLED",false,true,false,true,false)
A.ScanActivity(b)
assert(b.daily.two.status=="unavailable" and b.daily.blitz.status=="unavailable")

-- Explicit offers, rotating lists, alternate IDs and completion versus hand-in.
offers={1,2,3}
A.ActivityEvent(a,"GOSSIP_SHOW")
assert(a.weekly.sparks.status=="unknown")
offers={96808,93502,93506}
A.ActivityEvent(a,"QUEST_GREETING")
assert(a.weekly.sparks.status=="offered" and a.weekly.sparks.id==96808 and a.weekly.rated.id==93502)
assert(a.weekly.rated.status=="offered" and a.weekly.event.status=="unknown")
offers={93503}
A.ActivityEvent(a,"GOSSIP_SHOW")
assert(a.weekly.rated.status=="offered" and a.weekly.rated.id==93503 and b.weekly.rated.status=="unknown")
A.ActivityEvent(a,"QUEST_ACCEPTED",93502)
log[93502]={objectives={{text="Shuffle rounds",numFulfilled=4,numRequired=12}}}
log[93506]={objectives={{type="progressbar",text="Honor"}},percent=62.9}
A.ScanActivity(a)
assert(a.weekly.rated.status=="progress" and a.weekly.rated.progress=="4/12" and a.weekly.unrated.progress=="62%")
A.ActivityEvent(a,"QUEST_REMOVED",93506)
log[93506]=nil
log[93502].ready=true
A.ScanActivity(a)
assert(a.weekly.unrated.status=="unknown" and a.weekly.rated.status=="ready")
assert(A.Summary(A.Weeklies,a.weekly).done==0)
A.ActivityEvent(a,"QUEST_TURNED_IN",93502)
A.ActivityEvent(a,"QUEST_REMOVED",93502)
log[93502]=nil
assert(A.Summary(A.Weeklies,a.weekly).done==1)
handed[93423], handed[96808]=true,true
A.ScanActivity(a)
assert(A.Summary(A.Weeklies,a.weekly).done==2 and a.weekly.sparks.status=="done")

-- Missed boundaries are checked against server timestamps saved per character.
A.Expire(a,1499)
assert(a.daily.solo.manual)
A.Expire(a,1500)
assert(not next(a.daily) and a.weekly.rated.status=="done")
A.Expire(a,8001)
assert(not next(a.weekly) and a.currency.cq.amount==25 and a.currency.cq.earned==1050)
assert(a.choices[16].mode=="craft" and not a.currency.cq.weeklyEarned)
now,daily,weekly,handed=18000,19000,30000,{}
A.ScanActivity(a)
assert(a.dailyReset==19000 and a.weeklyReset==30000 and a.weekly.rated.status=="unknown")
assert(not a.daily.solo.manual and not a.daily.two.observed)
local low = {}
function UnitLevel() return 89 end
A.ScanActivity(low)
assert(A.Summary(A.Weeklies,low.weekly).total==0)
function UnitLevel() return 90 end
A.ScanActivity(low)
assert(low.weekly.sparks.status=="unknown")
npc,offers="Creature-0-1-2-3-254971-0000123456",{}
A.ActivityEvent(low,"GOSSIP_SHOW")
assert(low.weekly.sparks.status=="unavailable")
log[93506]={objectives={{text="Honor earned",numFulfilled=1250,numRequired=2500}}}
A.ScanActivity(low)
assert(low.weekly.unrated.progress=="50%" and low.weekly.unrated.detail:find("1250/2500",1,true))
-- A specialization change in the delay between event and scan mustn't write into the new spec.
PlayerUtil={GetCurrentSpecID=function() return 71 end}
A.ActivityEvent(low,"PVP_RATED_STATS_UPDATE")
low.spec=72
A.ScanActivity(low)
assert(not low.ratings.blitz)
Enum={PvPMatchState={Complete=5}}
C_PvP.GetActiveMatchState=function() return 5 end
solo,rbg,flag=true,false,true
A.ScanActivity(low)
assert(low.daily.solo.status=="done" and low.daily.solo.source=="C_PvP.GetPVPActiveMatchPersonalRatedInfo")
-- The same reset can include a rated AND an unrated Enshrouded turn-in.
local old={weekly={battle={status="done",id=93506},arena={status="done",id=93499},
    war={status="unknown"},skirmish={status="unknown"},team={status="unknown"},shuffle={status="unknown"},
    brawlQuest={status="done",id=47148},sparks={status="done",id=93424},event={status="unknown"}}}
A.Database({chars={old=old}})
local summary=A.Summary(A.Weeklies,old.weekly)
assert(summary.total==4 and summary.done==4 and summary.unknown==0)
assert(old.weekly.unrated.id==93506 and old.weekly.rated.id==93499)
local sign=186403
C_UnitAuras={GetPlayerAuraBySpellID=function(id) if id==sign then return {} end end}
local weekly={}
A.ScanActivity(weekly)
assert(weekly.weekly.event.id==93593 and weekly.weekly.event.active)
assert(weekly.weekly.event.status=="unknown" and A.Summary(A.Weeklies,weekly.weekly).total==5)
sign=nil
A.Expire(weekly,weekly.weeklyReset)
assert(A.Summary(A.Weeklies,weekly.weekly).total==4)
A.ActivityEvent(weekly,"QUEST_ACCEPTED",93600)
assert(weekly.weekly.event.status=="progress" and A.Summary(A.Weeklies,weekly.weekly).total==5)
-- Accepted quests that span a reset keep their exact IDs and objective counts.
-- Offers and completed records must disappear, including on an offline alt.
local boundary=31000
C_DateAndTime.GetSecondsUntilWeeklyReset=function() return boundary-now end
log,handed,offers,npc={}, {}, {}, nil
local carry={}
log[93499]={objectives={{text="Arena",numFulfilled=100,numRequired=1000}}}
log[93423]={ready=true,objectives={}}
log[93593]={objectives={{text="Battles",numFulfilled=2,numRequired=4}}}
handed[47148]=true
offers={93506}
A.ActivityEvent(carry,"GOSSIP_SHOW")
A.ScanActivity(carry)
assert(carry.weekly.unrated.status=="offered" and carry.weekly.brawlQuest.status=="done")
assert(carry.weekly.rated.progress=="10%" and carry.weekly.sparks.status=="ready")
now,boundary=31001,41000
A.Expire(carry,now)
assert(not next(carry.weekly) and carry.previousWeekly.rated.pending)
assert(carry.previousWeekly.rated.progress=="10%" and carry.previousWeekly.sparks.status=="ready")
assert(not carry.previousWeekly.unrated and not carry.previousWeekly.brawlQuest)
local other={}
A.Expire(other,now)
assert(not other.previousWeekly)
carry,A=A.Copy(carry),loadAddon()
handed={}
log[93499].objectives[1].numFulfilled=900
log[93502]={objectives={{text="Rounds",numFulfilled=4,numRequired=12}}}
log[93424]={objectives={{text="Sparks",numFulfilled=55,numRequired=100}}}
A.ScanActivity(carry)
assert(not carry.previousWeekly.rated.pending and carry.previousWeekly.rated.progress=="90%")
assert(carry.weekly.rated.id==93502 and carry.weekly.rated.progress=="4/12")
assert(carry.previousWeekly.sparks.id==93423 and carry.weekly.sparks.id==93424)
assert(carry.previousWeekly.event.id==93593 and not A.InRotation(A.Weeklies[5],carry.weekly.event))
assert(A.Summary(A.Weeklies,carry.weekly).done==0)

-- Old hand-ins, either event order, duplicate events, persistent completion
-- flags, reloads and abandoned old quests do not complete the current variant.
log[93499],handed[93499]=nil,true
A.ActivityEvent(carry,"QUEST_REMOVED",93499)
A.ActivityEvent(carry,"QUEST_TURNED_IN",93499)
log[93423],handed[93423]=nil,true
A.ActivityEvent(carry,"QUEST_TURNED_IN",93423)
A.ActivityEvent(carry,"QUEST_REMOVED",93423)
log[93593]=nil
A.ActivityEvent(carry,"QUEST_REMOVED",93593)
carry,A=A.Copy(carry),loadAddon()
assert(not next(carry.previousWeekly))
log[93502]=nil
A.ActivityEvent(carry,"QUEST_REMOVED",93502)
A.ScanActivity(carry)
assert(carry.weekly.rated.status=="unknown" and carry.weekly.sparks.id==93424)
assert(A.Summary(A.Weeklies,carry.weekly).done==0)
handed={}
A.ActivityEvent(carry,"QUEST_ACCEPTED",93499)
assert(carry.weekly.rated.id==93499)
A.ActivityEvent(carry,"QUEST_TURNED_IN",93499)
assert(A.Summary(A.Weeklies,carry.weekly).done==1)

-- Do not use ID order to date two variants on an addon installation with
-- no history. A positive current offer resolves which variant is older.
local fresh={}
log={[93506]={objectives={}},[93505]={ready=true,objectives={}}}
A.ScanActivity(fresh)
assert(fresh.weekly.unrated.status=="unknown" and not fresh.previousWeekly)
assert(fresh.weekly.unrated.detail:find("93505") and fresh.weekly.unrated.detail:find("93506"))
offers={93506}
A.ActivityEvent(fresh,"GOSSIP_SHOW")
A.ScanActivity(fresh)
assert(fresh.previousWeekly.unrated.id==93505 and fresh.previousWeekly.unrated.inferred)
assert(fresh.weekly.unrated.id==93506)
now,boundary=41001,52000
log[93504]={objectives={}}
A.ScanActivity(fresh)
assert(fresh.weekly.unrated.id==93504)
assert(fresh.previousWeekly.unrated.detail:find("93505") and fresh.previousWeekly.unrated.detail:find("93506"))
log[93505]=nil
A.ScanActivity(fresh)
assert(not fresh.previousWeekly.unrated.detail:find("93505"))
log[93505]={ready=true,objectives={}}
A.ScanActivity(fresh)
assert(fresh.previousWeekly.unrated.detail:find("93505"))
A.ActivityEvent(fresh,"QUEST_TURNED_IN",93504)
log[93504]=nil
log[93506].ready=true
A.ScanActivity(fresh)
assert(fresh.weekly.unrated.status=="done" and fresh.previousWeekly.unrated.status=="ready")
-- Contrasting evidence on first observation. A completed rotation can
-- identify an older active variant, but a witnessed acceptance is stronger.
log,handed={[93503]={objectives={}}},{[93502]=true}
local flagged={}
A.ScanActivity(flagged)
assert(flagged.weekly.rated.id==93502 and flagged.weekly.rated.status=="done")
assert(flagged.previousWeekly.rated.id==93503 and flagged.previousWeekly.rated.inferred)
local accepted={}
A.ActivityEvent(accepted,"QUEST_ACCEPTED",93503)
A.ScanActivity(accepted)
assert(accepted.weekly.rated.id==93503 and accepted.weekly.rated.status=="progress")
print("Activity OK · daily flags, observed wins, ratings, currencies, offers, resets, carryovers, duplicate hand-ins")
