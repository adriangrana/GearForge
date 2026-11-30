local ns={}
assert(loadfile("addon/GearForge/EventQueue.lua"))("GearForge",ns)
assert(loadfile("addon/GearForge/ResourceModel.lua"))("GearForge",ns)
assert(loadfile("addon/GearForge/APL.lua"))("GearForge",ns)
assert(loadfile("addon/GearForge/CombatKernel.lua"))("GearForge",ns)
assert(loadfile("addon/GearForge/PerformanceCompare.lua"))("GearForge",ns)
local function profile(damage)
 return {source="synthetic",durationMs=10000,resources={},actions={{id="action",kind="damage",castMs=2000,gcdMs=1500,cooldownMs=0,min=damage,max=damage,hit=1,crit=0,critMultiplier=2,costs={},gains={}}}}
end
local job=ns.PerformanceCompare.newJob(profile(100),profile(110),40,12345)
assert(not job:step(15))
assert(not pcall(function() job:result() end))
assert(job:step(25))
local r=job:result()
assert(r.status=="synthetic_only" and r.metrics.dps.baseline==50 and r.metrics.dps.alternative==55)
assert(r.metrics.dps.delta==5 and r.metrics.dps.percent==10 and r.metrics.dps.deltaSE==0)
assert(r.metrics.dps.deltaCI95.low==5 and r.metrics.dps.deltaCI95.high==5)
assert(r.metrics.hps.percent==nil)
local same=ns.PerformanceCompare.newJob(profile(100),profile(100),2,12345)
same:step(2)
assert(same:result().metrics.dps.delta==0 and not same:result().metrics.dps.deltaCI95)
local changed=profile(100);changed.durationMs=20000
assert(not pcall(ns.PerformanceCompare.newJob,profile(100),changed,2,12345))
changed=profile(100);changed.source="game"
assert(not pcall(ns.PerformanceCompare.newJob,profile(100),changed,2,12345))
local first,second=profile(100),profile(110)
local isolated=ns.PerformanceCompare.newJob(first,second,2,12345)
second.actions[1].min=1000;second.actions[1].max=1000
while not isolated:stepEvents(1) do end
assert(isolated:result().metrics.dps.delta==5)
first.apl={{action="action",condition={op="gte",left={kind="timeMs"},right=5000}}}
assert(not pcall(ns.PerformanceCompare.newJob,first,second,2,12345))
local cancelled=ns.PerformanceCompare.newJob(profile(100),profile(100),2,12345)
cancelled:stepEvents(1);cancelled:cancel()
assert(not pcall(function() cancelled:result() end))
assert(not pcall(function() cancelled:stepEvents(1) end))
local stochastic=profile(100)
stochastic.actions[1].hit=.75;stochastic.actions[1].crit=.25
local identical=ns.PerformanceCompare.newJob(stochastic,stochastic,50,12345)
while not identical:stepEvents(7) do end
assert(identical:result().metrics.dps.delta==0 and identical:result().metrics.dps.deltaSE==0)
local physical=profile(100)
physical.actions[1].meleeWhite={front=false,miss=0,dodge=0,parry=0,glance=0,block=0,
	glanceMin=1,glanceMax=1,blockValue=0}
assert(not pcall(ns.PerformanceCompare.newJob,profile(100),physical,2,12345),"outcome models must match")
local fromFront=profile(100)
fromFront.actions[1].meleeWhite={front=true,miss=0,dodge=0,parry=0,glance=0,block=0,
	glanceMin=1,glanceMax=1,blockValue=0}
assert(not pcall(ns.PerformanceCompare.newJob,physical,fromFront,2,12345),"attack position must match")
print("paired performance tests passed")
