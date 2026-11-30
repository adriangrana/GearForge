local ns={}
assert(loadfile("addon/GearForge/CombatKernel.lua"))("GearForge",ns)
local K=ns.CombatKernel
local function action(id)
 return {id=id,kind="damage",castMs=2000,gcdMs=1500,cooldownMs=0,min=100,max=100,
         hit=1,crit=0,critMultiplier=2,costs={},gains={}}
end
local function profile(a)
 return {source="synthetic",durationMs=10000,resources={},actions={a}}
end
local a=action("test")
local p=profile(a)
local r=K.simulate(p,12345)
assert(r.dps==50 and r.actions.test.casts==5)
a.castMs=0
assert(K.simulate(p,12345).actions.test.casts==7)
a.castMs=2000;a.cooldownMs=5000
assert(K.simulate(p,12345).actions.test.casts==2)
a.cooldownMs=0
p.resources.mana={max=50,initial=50,regenPerSecond=0};a.costs.mana=20
r=K.simulate(p,12345)
assert(r.actions.test.casts==2 and r.resources.mana==10)
p.resources.mana.regenPerSecond=5
assert(K.simulate(p,12345).actions.test.casts==4)
a.costs={};a.hit=0
assert(K.simulate(p,12345).dps==0)
a.hit=1;a.crit=1
assert(K.simulate(p,12345).dps==100)
a.kind="heal"
assert(K.simulate(p,12345).hps==100)
a.kind="damage";a.crit=.3;a.min=80;a.max=120
local job=K.newJob(p,40,12345)
assert(not job:step(10));assert(job.done==10)
assert(not pcall(function() job:result() end))
assert(not job:step(25));assert(job:step(5))
local result=job:result()
assert(result.iterations==40 and result.metrics.dps.stdev>0)
local again=K.newJob(p,40,12345)
again:step(20);again:step(20)
assert(again:result().metrics.dps.mean==result.metrics.dps.mean)
p.source="game"
assert(not pcall(K.simulate,p,12345))
p.source="synthetic";a.castMs=0;a.gcdMs=0;a.cooldownMs=0
assert(not pcall(K.simulate,p,12345))
print("combat kernel tests passed")
