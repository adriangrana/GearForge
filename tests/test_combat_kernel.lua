local ns={}
assert(loadfile("addon/GearForge/EventQueue.lua"))("GearForge",ns)
assert(loadfile("addon/GearForge/ResourceModel.lua"))("GearForge",ns)
assert(loadfile("addon/GearForge/APL.lua"))("GearForge",ns)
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
local isolatedAction=action("isolated")
local isolatedProfile=profile(isolatedAction)
local isolatedJob=K.newJob(isolatedProfile,1,12345)
isolatedAction.min=1000;isolatedAction.max=1000
isolatedProfile.resources.mana={max=0,initial=0,regenPerSecond=0}
isolatedJob:step(1)
assert(isolatedJob:result().metrics.dps.mean==50,"queued profiles must be isolated")
local periodicAction=action("periodic")
periodicAction.castMs=0;periodicAction.cooldownMs=20000;periodicAction.min=0;periodicAction.max=0
periodicAction.periodic={intervalMs=2000,ticks=5,min=10,max=10,hit=1,crit=0,critMultiplier=2,refresh="replace"}
local periodicProfile=profile(periodicAction)
local periodic=K.simulate(periodicProfile,17)
assert(periodic.dps==5 and periodic.actions.periodic.ticks==5,"tick at encounter end must count")
periodicAction.cooldownMs=3000
periodic=K.simulate(periodicProfile,17)
assert(periodic.actions.periodic.ticks==3,"refresh must invalidate old ticks")
local trial=K.newTrial(periodicProfile,17)
local complete,used=trial:stepEvents(1)
assert(not complete and used==1 and trial.events==1)
assert(trial:cancel())
assert(not pcall(function() trial:stepEvents(1) end))
assert(not pcall(function() trial:result() end))
local timingAction=action("timing")
timingAction.costs.mana=20;timingAction.costTiming="completion"
local timingProfile=profile(timingAction)
timingProfile.resources.mana={max=20,initial=20,regenPerSecond=10}
local timing=K.simulate(timingProfile,1)
assert(timing.actions.timing.casts==3 and timing.resources.mana==0)
local sliced=K.newJob(periodicProfile,10,17)
while not sliced:stepEvents(3) do end
local batched=K.newJob(periodicProfile,10,17);batched:step(10)
assert(sliced:result().metrics.dps.mean==batched:result().metrics.dps.mean)
local cancelled=K.newJob(periodicProfile,10,17)
cancelled:stepEvents(1);cancelled:cancel()
assert(not pcall(function() cancelled:result() end))
local hitAction=action("hit")
hitAction.castMs=0;hitAction.gcdMs=1000
hitAction.proc={trigger="hit",chance=1,icdMs=3000,action="proc"}
local procAction=action("proc")
procAction.castMs=0;procAction.gcdMs=0;procAction.triggeredOnly=true
local procProfile=profile(hitAction);procProfile.actions[2]=procAction
local procs=K.simulate(procProfile,8)
assert(procs.actions.hit.casts==10 and procs.actions.proc.casts==4)
hitAction.proc.trigger="crit"
assert(K.simulate(procProfile,8).actions.proc==nil)
hitAction.crit=1
assert(K.simulate(procProfile,8).actions.proc.casts==4)
procAction.proc={trigger="hit",chance=1,icdMs=0,action="proc"}
assert(not pcall(K.newTrial,procProfile,8))
for seed=1,50 do
        local testedAction=action("property")
        testedAction.hit=.8;testedAction.crit=.2;testedAction.min=80;testedAction.max=120
        testedAction.costs.mana=17;testedAction.gains.mana=2
        local testedProfile=profile(testedAction)
        testedProfile.resources.mana={max=100,initial=70,regenPerSecond=3}
        local original=K.simulate(testedProfile,seed)
        local repeated=K.simulate(testedProfile,seed)
        assert(original.dps==repeated.dps and original.dps==original.dps)
        assert(original.resources.mana>=0 and original.resources.mana<=100)
        local gained=original.actions.property.casts*2
        assert(math.abs(70+30+gained-original.spent.mana-original.wasted.mana-original.resources.mana)<1e-7)
        testedAction.min=90;testedAction.max=130
        assert(K.simulate(testedProfile,seed).dps>=original.dps)
end
local excessive=profile(action("event-limit"))
excessive.durationMs=600000;excessive.actions[1].castMs=0;excessive.actions[1].gcdMs=1
local ok,reason=pcall(K.simulate,excessive,1)
assert(not ok and reason:find("event limit",1,true))
local invalid=profile(action("invalid"))
invalid.actions[1].crit=0/0
assert(not pcall(K.newTrial,invalid,1))
local channelAction=action("channel")
channelAction.castMs=0;channelAction.min=0;channelAction.max=0
channelAction.channel={intervalMs=1000,ticks=3,min=10,max=10,hit=1,crit=0,critMultiplier=1.5}
local channelProfile=profile(channelAction)
local channelResult=K.simulate(channelProfile,1)
assert(channelResult.actions.channel.casts==4 and channelResult.actions.channel.ticks==10)
assert(channelResult.dps==10,"channel ticks during encounter and at endpoint must count")
channelAction.costTiming="completion"
assert(not pcall(K.newTrial,channelProfile,1))
channelAction.costTiming="start"
local sharedA,sharedB=action("sharedA"),action("sharedB")
sharedA.castMs=0;sharedA.cooldownMs=20000
sharedB.castMs=0;sharedB.cooldownMs=20000
sharedA.sharedCooldown={id="shared",durationMs=6000}
sharedB.sharedCooldown={id="shared",durationMs=6000}
local sharedProfile=profile(sharedA);sharedProfile.actions[2]=sharedB
local sharedResult=K.simulate(sharedProfile,1)
assert(sharedResult.actions.sharedA.casts==1 and sharedResult.actions.sharedB.casts==1)
assert(sharedResult.sharedCooldowns.shared==12000)
sharedProfile.durationMs=5000
assert(K.simulate(sharedProfile,1).actions.sharedB==nil)
local buff,boosted=action("buff"),action("boosted")
buff.kind="utility";buff.castMs=0;buff.gcdMs=0;buff.cooldownMs=120000;buff.min=0;buff.max=0
buff.aura={id="power",durationMs=3000,stacks=1,maxStacks=1,power={damage=175,healing=175,schoolMask=126}}
boosted.castMs=1000;boosted.gcdMs=1000;boosted.spellPowerCoefficient=.5;boosted.schoolMask=16
local boostedProfile=profile(buff);boostedProfile.durationMs=4000;boostedProfile.actions[2]=boosted
local empowered=K.simulate(boostedProfile,1)
assert(empowered.actions.buff.casts==1 and empowered.actions.buff.hits==0,"utility must not roll spell damage outcomes")
assert(empowered.actions.boosted.total==575,"power aura applies through coefficient and expires before the boundary cast")
boosted.kind="heal"
assert(K.simulate(boostedProfile,1).hps==143.75)
boosted.kind="damage";boosted.schoolMask=1
assert(K.simulate(boostedProfile,1).actions.boosted.total==400,"magical power does not buff physical schools")
print("combat kernel tests passed")
