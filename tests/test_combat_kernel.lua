local ns={}
assert(loadfile("addon/GearForge/EventQueue.lua"))("GearForge",ns)
assert(loadfile("addon/GearForge/ResourceModel.lua"))("GearForge",ns)
assert(loadfile("addon/GearForge/APL.lua"))("GearForge",ns)
assert(loadfile("addon/GearForge/CombatKernel.lua"))("GearForge",ns)
local K=ns.CombatKernel
assert(K.nextTrialSeed(12345)==595905495 and K.nextTrialSeed(595905495)==1558181227,
        "trial seeds must not advance by the same step as combat rolls")
local function action(id)
 return {id=id,kind="damage",castMs=2000,gcdMs=1500,cooldownMs=0,min=100,max=100,
         hit=1,crit=0,critMultiplier=2,costs={},gains={}}
end
local function profile(a)
 return {source="synthetic",durationMs=10000,resources={},actions={a}}
end
local a=action("test")
local missile=action("missile")
missile.castMs=0;missile.maxRangeYards=10;missile.projectileYardsPerSecond=20
local blink={id="blink",kind="utility",castMs=0,gcdMs=0,cooldownMs=15000,min=0,max=0,
        hit=1,crit=0,critMultiplier=1,costs={},gains={},movement={leapYards=20,durationMs=500}}
local approach=profile(missile)
approach.distanceYards=28;approach.durationMs=400
assert(K.simulate(approach,1).dps==0)
approach.actions[2]=blink;approach.prepull={{action="blink",atMs=-500}}
local approached=K.simulate(approach,1)
assert(approached.dps==250 and approached.actions.missile.casts==1)
approach.durationMs=399
assert(K.simulate(approach,1).dps==0)
local p=profile(a)
local areaBolt,areaCone,areaChill=action("areaBolt"),action("areaCone"),action("areaChill")
areaBolt.cooldownMs=20000
areaBolt.proc={trigger="hit",chance=1,icdMs=0,action="areaChill"}
areaCone.castMs=0;areaCone.cooldownMs=20000;areaCone.areaDamage=true
areaCone.targetStackDamage={id="areaChill",basePerStack=0,powerCoefficientPerStack=0,multiplierPerStack=1}
areaChill.kind="utility";areaChill.min=0;areaChill.max=0;areaChill.castMs=0;areaChill.gcdMs=0;areaChill.triggeredOnly=true
areaChill.aura={id="areaChill",durationMs=10000,stacks=1,maxStacks=1,target=true}
local cluster=profile(areaBolt)
cluster.targetCount=3;cluster.clusteredBossTargets=true;cluster.actions={areaBolt,areaCone,areaChill}
local areaResult=K.simulate(cluster,1).actions.areaCone
assert(areaResult.casts==1 and areaResult.hits==3 and areaResult.total==400)
areaBolt.enabled=false
areaCone.proc={trigger="hit",chance=.5,icdMs=1000,action="areaChill"}
assert(K.simulate(cluster,2).actions.areaChill.casts==1)
areaCone.proc.oncePerTimestamp=true
assert(not K.simulate(cluster,2).actions.areaChill,"a failed area proc roll must not retry on another target")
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
assert(sliced:result().actionStandardErrors.periodic.total==0)
local coin=action("coin")
coin.hit=.5
local coinProfile=profile(coin);coinProfile.durationMs=2000
local sample=K.newJob(coinProfile,25,17);sample:step(25)
local observed=sample:result()
local rate=observed.actions.coin.hits
assert(rate>0 and rate<1)
assert(math.abs(observed.actionStandardErrors.coin.hits-math.sqrt(rate*(1-rate)/24))<1e-12)
local cancelled=K.newJob(periodicProfile,10,17)
cancelled:stepEvents(1);cancelled:cancel()
assert(not pcall(function() cancelled:result() end))
local hitAction=action("hit")
local cooldownSpell,reset=action("cooldownSpell"),action("reset")
cooldownSpell.castMs=0;cooldownSpell.gcdMs=0;cooldownSpell.cooldownMs=20000
reset.kind="utility";reset.castMs=0;reset.gcdMs=0;reset.min=0;reset.max=0;reset.cooldownMs=30000
reset.resetCooldowns={"cooldownSpell"}
local resetProfile=profile(cooldownSpell);resetProfile.actions[2]=reset
local resetResult=K.simulate(resetProfile,1).actions
assert(resetResult.cooldownSpell.casts==2 and resetResult.reset.casts==1)
reset.resetCooldowns={"reset"}
assert(not pcall(K.prepare,resetProfile),"a cooldown reset cannot reset itself")
local grantCharge,spendCharge=action("grantCharge"),action("spendCharge")
grantCharge.castMs=0;grantCharge.gcdMs=0;grantCharge.cooldownMs=20000
grantCharge.aura={id="charge",durationMs=1000,maxStacks=2,stacks=2}
spendCharge.castMs=0;spendCharge.cooldownMs=20000;spendCharge.hit=0
spendCharge.spendAuraAfterCast={id="charge",delayMs=10}
local chargeProfile=profile(grantCharge);chargeProfile.actions[2]=spendCharge
chargeProfile.durationMs=9
assert(K.simulate(chargeProfile,1).auras.charge.stacks==2)
chargeProfile.durationMs=11
assert(K.simulate(chargeProfile,1).auras.charge.stacks==1,"an eligible miss still spends a charge after the batch")
local refreshCharge=action("refreshCharge")
refreshCharge.kind="utility";refreshCharge.castMs=0;refreshCharge.gcdMs=0;refreshCharge.min=0;refreshCharge.max=0
refreshCharge.triggeredOnly=true;refreshCharge.aura=grantCharge.aura
chargeProfile.actions[3]=refreshCharge
spendCharge.hit=1;spendCharge.travelMs=5
spendCharge.proc={action="refreshCharge",trigger="hit",chance=1,icdMs=0}
assert(K.simulate(chargeProfile,1).auras.charge.stacks==2,"an impact inside the batch protects the refreshed charges")
grantCharge.aura.durationMs=2
spendCharge.selfAuraDamage={id="charge",multiplier=4,critBonus=1}
spendCharge.proc=nil
local frozen=K.simulate(chargeProfile,1).actions.spendCharge
assert(frozen.total==800 and frozen.crits==1,"the projectile carries its frozen outcome past aura expiry")
grantCharge.enabled=false
local unfrozen=K.simulate(chargeProfile,1).actions.spendCharge
assert(unfrozen.total==100 and unfrozen.crits==0,"an inactive aura grants neither damage nor crit")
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
local secondProc=action("secondProc")
secondProc.castMs=0;secondProc.gcdMs=0;secondProc.triggeredOnly=true
procProfile.actions[3]=secondProc
hitAction.procs={hitAction.proc,{trigger="hit",chance=1,icdMs=0,action="secondProc",phase="castResult"}}
assert(not pcall(K.newTrial,procProfile,8),"single and multiple proc declarations are exclusive")
hitAction.proc=nil
local independent=K.simulate(procProfile,8)
assert(independent.actions.proc.casts==4 and independent.actions.secondProc.casts==10,"procs have independent cooldowns")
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
boosted.schoolMask=16;boosted.castMs=0;boosted.cooldownMs=20000;boosted.min=0;boosted.max=0
boosted.spellPowerCoefficient=0
boosted.periodic={intervalMs=1000,ticks=4,min=10,max=10,hit=1,crit=0,critMultiplier=2,
        refresh="replace",powerTiming="dynamic",spellPowerCoefficient=.5,schoolMask=16}
assert(K.simulate(boostedProfile,1).actions.boosted.total==215,"dynamic ticks must lose expired power")
boosted.periodic.powerTiming="application"
assert(K.simulate(boostedProfile,1).actions.boosted.total==390,"application snapshot must survive aura expiry")
boosted.periodic.powerTiming=nil
assert(not pcall(K.simulate,boostedProfile,1),"power ticks require an explicit sampling policy")
boosted.periodic.powerTiming="dynamic"
boosted.channel=boosted.periodic;boosted.periodic=nil
assert(K.simulate(boostedProfile,1).actions.boosted.total==215,"channel missiles must read current power")
local charged=action("charged")
charged.castMs=0;charged.gcdMs=1000;charged.charges={max=2,rechargeMs=5000}
local chargesProfile=profile(charged);chargesProfile.durationMs=11000
local recharged=K.simulate(chargesProfile,1)
assert(recharged.actions.charged.casts==4,"charges must recharge serially at 5000 and 10000")
assert(recharged.charges.charged.count==0 and recharged.charges.charged.nextAt==15000)
charged.charges.initial=0
assert(K.simulate(chargesProfile,1).actions.charged.casts==2,"initially empty charges must recharge")
charged.charges.initial=3
assert(not pcall(K.newTrial,chargesProfile,1))
local trigger,consumer=action("trigger"),action("consumer")
trigger.castMs=0;trigger.cooldownMs=20000
trigger.aura={id="charges",durationMs=10000,stacks=2,maxStacks=2}
consumer.castMs=0;consumer.consumeAura={id="charges",stacks=1,timing="completion"}
local consumedProfile=profile(trigger);consumedProfile.actions[2]=consumer
local consumed=K.simulate(consumedProfile,1)
assert(consumed.actions.consumer.casts==2 and consumed.auras.charges==nil,"aura charges must gate consumers")
local swing=action("swing")
swing.castMs=0;swing.cooldownMs=20000;swing.hit=1;swing.crit=1;swing.critMultiplier=2
swing.min=100;swing.max=100
swing.meleeWhite={front=true,miss=0,dodge=0,parry=0,glance=0,block=1,glanceMin=.7,glanceMax=.7,blockValue=30}
local meleeProfile=profile(swing)
local blocked=K.simulate(meleeProfile,1).actions.swing
assert(blocked.total==70 and blocked.hits==1 and blocked.crits==0,"block consumes the critical hit's table space")
swing.meleeWhite.front=false;swing.meleeWhite.parry=1
assert(K.simulate(meleeProfile,1).actions.swing.total==200,"rear attacks skip parry and block")
swing.meleeWhite.glance=1
assert(K.simulate(meleeProfile,1).actions.swing.total==70,"glancing precedes critical hits")
swing.meleeWhite.dodge=1
assert(K.simulate(meleeProfile,1).actions.swing.hits==0,"dodge precedes glancing")
swing.meleeWhite.dodge=0;swing.meleeWhite.glance=0;swing.crit=0
swing.triggeredOnly=true;swing.cooldownMs=0;swing.gcdMs=0
swing.autoSwing={firstMs=500,intervalMs=1500}
local hardcast=action("hardcast")
hardcast.castMs=5000
local concurrent=profile(hardcast)
concurrent.actions[2]=swing
local swings=K.simulate(concurrent,1)
assert(swings.actions.swing and swings.actions.swing.casts==7 and swings.actions.hardcast.casts==2,
        "fixed swings must continue during casts")
concurrent.durationMs=500
assert(K.simulate(concurrent,1).actions.swing.total==100,"a swing at the encounter boundary must land")
swing.enabled=false
assert(not K.simulate(concurrent,1).actions.swing,"disabled swings must not be scheduled")
swing.enabled=true
swing.weapon={hand="main",baseSpeedMs=2000,attackPower=140}
assert(K.simulate(concurrent,1).actions.swing.total==120,"weapon AP uses base speed, not swing interval")
swing.weapon.hand="off"
assert(K.simulate(concurrent,1).actions.swing.total==60,"off-hand penalty applies to base and AP damage")
concurrent.resources.rage={model="none",max=100,initial=0}
swing.weapon.rage={multiplier=1,offHandMultiplier=1,twoHand=false}
assert(math.abs(K.simulate(concurrent,1).resources.rage-3.46)<1e-9)
swing.crit=1
assert(math.abs(K.simulate(concurrent,1).resources.rage-6.92)<1e-9)
swing.meleeWhite.miss=1
assert(K.simulate(concurrent,1).generated.rage==0,"missed swings must not generate rage")
swing.meleeWhite.miss=0;swing.crit=0;swing.weapon.hand="main";swing.weapon.rage.twoHand=true
assert(K.simulate(concurrent,1).resources.rage==9,"two-hand swings use the sourced two-hand factor")
local offhand=action("offhand")
offhand.castMs=0;offhand.gcdMs=0;offhand.triggeredOnly=true
offhand.meleeWhite=swing.meleeWhite
offhand.autoSwing={firstMs=2400,intervalMs=1000}
swing.autoSwing.firstMs=2000
hardcast.castMs=2000;hardcast.cooldownMs=20000;hardcast.resetsSwing=true
concurrent.actions[3]=offhand;concurrent.durationMs=2999
local reset=K.simulate(concurrent,1)
assert(not reset.actions.swing and not reset.actions.offhand,"reset must cancel both original swings")
concurrent.durationMs=3500
reset=K.simulate(concurrent,1)
assert(reset.actions.swing.casts==1 and reset.actions.offhand.casts==1,"both clocks restart from cast completion")
local incoming=profile(action("spender"))
incoming.resources.rage={model="none",max=100,initial=0}
incoming.actions[1].costs.rage=5;incoming.actions[1].cooldownMs=20000
incoming.incomingRage={
        {atMs=100,level=40,kind="white",outcome="landed",preArmor=500},
        {atMs=200,level=40,kind="periodic_or_magic",outcome="landed",preArmor=500},
        {atMs=300,level=40,kind="physical_special",outcome="landed",postOutcome=250},
        {atMs=400,level=40,kind="white",outcome="full_block",preArmor=500},
        {atMs=500,level=40,kind="white",outcome="miss",preArmor=500},
}
local underAttack=K.simulate(incoming,1)
local unitRage=2.5*(1-.2285)*500/(.0091107836*1600+3.225598133*40+4.2652911)
assert(math.abs(underAttack.generated.rage-4*unitRage)<1e-8,"incoming rage must distinguish the upstream damage stages")
assert(underAttack.spent.rage==5 and underAttack.actions.spender.casts==1,"incoming rage wakes the APL")
local builder,finisher=action("builder"),action("finisher")
builder.castMs=0;builder.gcdMs=1000;builder.spellId=101
builder.combo={generate=1}
finisher.castMs=0;finisher.gcdMs=1000;finisher.spellId=102
finisher.combo={spend=true};finisher.hit=0
local combos=profile(builder)
combos.durationMs=3000;combos.actions[2]=finisher
combos.resources.combo={model="none",max=5,initial=0}
combos.resources.energy={model="none",max=100,initial=25}
finisher.costs.energy=10;finisher.refundOnMiss={energy=.8}
combos.upstreamAPL={type="TypeAPL",priorityList={
        {action={condition={cmp={op="OpGe",lhs={currentComboPoints={}},rhs={const={val="2"}}}},castSpell={spellId={spellId=102}}}},
        {action={castSpell={spellId={spellId=101}}}},
}}
local missedFinisher=K.simulate(combos,1)
assert(missedFinisher.actions.finisher.casts==1 and missedFinisher.resources.combo==2 and missedFinisher.spent.combo==0)
assert(missedFinisher.resources.energy==23 and missedFinisher.refunded.energy==8)
finisher.hit=1
local landedFinisher=K.simulate(combos,1)
assert(landedFinisher.resources.combo==0 and landedFinisher.spent.combo==2)
assert(landedFinisher.resources.energy==15 and landedFinisher.refunded.energy==0)
local special=action("special")
special.castMs=0;special.cooldownMs=20000;special.crit=1
special.meleeSpecial={front=true,miss=0,dodge=0,parry=0,block=1,blockValue=30}
local specialProfile=profile(special)
local specialResult=K.simulate(specialProfile,1).actions.special
assert(specialResult.total==170 and specialResult.crits==1,"special critical damage is blocked after multiplying")
special.meleeSpecial.parry=1
assert(K.simulate(specialProfile,1).actions.special.hits==0)
special.meleeSpecial.front=false
assert(K.simulate(specialProfile,1).actions.special.total==200)
local missile=action("missile")
missile.travelMs=500;missile.cooldownMs=20000
local inFlight=profile(missile)
inFlight.durationMs=2499
local beforeImpact=K.simulate(inFlight,1).actions.missile
assert(beforeImpact.casts==1 and beforeImpact.hits==0 and beforeImpact.total==0,"completed projectiles must not deal damage in flight")
inFlight.durationMs=2500
local impact=K.simulate(inFlight,1).actions.missile
assert(impact.casts==1 and impact.hits==1 and impact.total==100,"impact at encounter end still counts")

local missileProc=action("missileProc")
missileProc.castMs=0;missileProc.gcdMs=0;missileProc.triggeredOnly=true
inFlight.actions[2]=missileProc
inFlight.durationMs=2499
missile.proc={trigger="hit",chance=1,icdMs=0,action="missileProc"}
assert(not K.simulate(inFlight,1).actions.missileProc,"hit proc must wait for impact by default")
missile.proc.phase="castResult"
local beforeLanding=K.simulate(inFlight,1).actions
assert(beforeLanding.missile.hits==0 and beforeLanding.missileProc and beforeLanding.missileProc.casts==1,
        "cast-result proc must see a landed roll before impact")
assert(beforeLanding.missile.resolvedHits==1 and beforeLanding.missile.hits==0,"rolling and landing are separate counters")
inFlight.durationMs=2500
assert(K.simulate(inFlight,1).actions.missileProc.casts==1,"impact must not repeat a cast-result proc")
missile.hit=0
assert(not K.simulate(inFlight,1).actions.missileProc,"a missed roll must not trigger a landed cast-result proc")

local opener=action("opener")
opener.travelMs=500
opener.costTiming="completion"
opener.costs.mana=15
local opening=profile(opener)
opening.durationMs=1000
opening.resources.mana={max=50,initial=50,model="mana_five_second",castingPerSecond=0,idlePerSecond=0}
opening.prepull={{action="opener",atMs=-2500}}
local opened=K.simulate(opening,1)
assert(opened.actions.opener and opened.actions.opener.casts==1 and opened.actions.opener.hits==1,
        "an opener can complete before pull and land exactly at zero")
assert(opened.spent.mana==opener.costs.mana and opened.dps==100)
opening.prepull=nil
opener.spellId=10181
local identifier={spellId={spellId=10181}}
opening.upstreamAPL={type="TypeAPL",priorityList={{action={castSpell=identifier}}},
        prepullActions={{action={castSpell=identifier},doAtValue={math={op="OpMul",rhs={const={val="-1"}},
                lhs={math={op="OpAdd",lhs={spellCastTime=identifier},rhs={spellTravelTime=identifier}}}}}}}}
local translated=K.prepare(opening)
assert(translated.prepull[1].atMs==-2500 and K.simulate(translated,1).dps==100)
opening.actions[2]=secondProc
opener.proc={trigger="hit",chance=1,icdMs=0,action="secondProc"}
assert(K.simulate(opening,1).actions.secondProc.casts==1,"the opening impact may trigger a proc at combat start")
opener.proc.phase="castResult"
assert(not pcall(K.prepare,opening),"prepull cast-result procs remain unsupported")
local bolt,cone,chill=action("bolt"),action("cone"),action("chill")
bolt.travelMs=500;bolt.cooldownMs=20000
bolt.proc={trigger="hit",chance=1,icdMs=0,action="chill"}
chill.kind="utility";chill.triggeredOnly=true;chill.castMs=0;chill.gcdMs=0;chill.min=0;chill.max=0
chill.aura={id="chill",target=true,durationMs=15000,maxStacks=5,stacks=5}
cone.castMs=0;cone.gcdMs=0;cone.cooldownMs=100
cone.targetStackDamage={id="chill",basePerStack=7,powerCoefficientPerStack=.07,multiplierPerStack=.2}
local chilled=profile(bolt)
chilled.durationMs=2800;chilled.actions={bolt,cone,chill};chilled.reactionMs=50
chilled.apl={{action="cone",condition={op="eq",left={kind="auraStacks",id="chill",reaction=true},right=5}},
        {action="bolt"}}
local cold=K.simulate(chilled,1).actions.cone
assert(cold.casts==1 and cold.hits==1 and cold.total==270,"Cone uses and consumes all five stacks on hit")
cone.hit=0
cold=K.simulate(chilled,1).actions.cone
assert(cold.casts==3 and cold.hits==0,"a missed Cone leaves the stacks available")
print("combat kernel tests passed")
