local ns={}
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
assert(r.metrics.hps.percent==nil)
local same=ns.PerformanceCompare.newJob(profile(100),profile(100),2,12345)
same:step(2)
assert(same:result().metrics.dps.delta==0)
local changed=profile(100);changed.durationMs=20000
assert(not pcall(ns.PerformanceCompare.newJob,profile(100),changed,2,12345))
changed=profile(100);changed.source="game"
assert(not pcall(ns.PerformanceCompare.newJob,profile(100),changed,2,12345))
print("paired performance tests passed")
