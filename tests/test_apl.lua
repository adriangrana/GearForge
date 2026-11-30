local ns={}
for _,file in ipairs({"EventQueue","ResourceModel","APL","CombatKernel"}) do
    assert(loadfile("addon/GearForge/"..file..".lua"))("GearForge",ns)
end
local function action(id)
    return {id=id,kind="damage",castMs=0,gcdMs=1000,cooldownMs=0,min=10,max=10,
        hit=1,crit=0,critMultiplier=2,costs={},gains={}}
end
local charge,blast=action("charge"),action("blast")
charge.aura={id="charged",durationMs=3000,stacks=1,maxStacks=2}
local profile={source="synthetic",durationMs=5000,resources={},actions={charge,blast},apl={
    {action="blast",condition={op="gte",left={kind="auraStacks",id="charged"},right=2}},
    {action="charge"},
}}
local result=ns.CombatKernel.simulate(profile,1)
assert(result.actions.charge.casts==3 and result.actions.blast.casts==2)
assert(result.auras.charged.stacks==1)
local timed=action("timed")
local waiting={source="synthetic",durationMs=10000,resources={mana={max=100,initial=0,regenPerSecond=10}},
    actions={timed},apl={{action="timed",condition={op="and",args={
        {op="gt",left={kind="resource",id="mana"},right=50},
        {op="lte",left={kind="remainingMs"},right=7000}},
    }}}}
result=ns.CombatKernel.simulate(waiting,1)
assert(result.actions.timed.casts==5,"resource threshold must wake without periodic polling")
assert(result.events<30)
timed.enabled=false
assert(ns.CombatKernel.simulate(waiting,1).dps==0)
timed.enabled=true
waiting.apl[1].condition={op="gte",left={kind="unknown"},right=1}
assert(not pcall(ns.CombatKernel.newTrial,waiting,1))
local cycle={op="not"};cycle.arg=cycle
waiting.apl[1].condition=cycle
assert(not pcall(ns.CombatKernel.newTrial,waiting,1))
waiting.apl[1].condition={op="not",arg={op="known",id="timed"}}
assert(ns.CombatKernel.simulate(waiting,1).dps==0)
local spender,filler=action("spender"),action("filler")
spender.spellId=100;spender.costs.mana=50;filler.spellId=200
local imported={source="synthetic",durationMs=10000,resources={mana={max=100,initial=0,regenPerSecond=10}},
    actions={spender,filler},upstreamAPL={type="TypeAPL",groups={{name="Spend",actions={
        {action={castSpell={spellId={spellId=100}}}},
    }}},priorityList={
        {action={condition={cmp={op="OpGe",lhs={currentManaPercent={}},rhs={const={val="50%"}}}},groupReference={groupName="Spend"}}},
        {action={castSpell={spellId={spellId=200}}}},
    }}}
local importedResult=ns.CombatKernel.simulate(imported,1)
assert(importedResult.actions.spender.casts==1 and importedResult.actions.filler.casts==9)
local translated=ns.CombatKernel.prepare(imported)
assert(ns.CombatKernel.simulate(translated,1).dps==importedResult.dps)
imported.upstreamAPL.priorityList[1].action.condition={cmp={op="OpGe",lhs={spellTimeToReady={spellId={spellId=100}}},rhs={const={val="7"}}}}
assert(ns.CombatKernel.prepare(imported).apl[1].condition.right==7000,"upstream durations are seconds")
imported.upstreamAPL.priorityList[1].action.condition={auraIsActive={auraId={spellId=123},includeReactionTime=true}}
assert(not pcall(ns.CombatKernel.prepare,imported),"unsupported conditions must never disappear")
imported.upstreamAPL.prepullActions={{action={castSpell={spellId={spellId=100}}}}}
assert(not pcall(ns.CombatKernel.prepare,imported),"prepull without timing must be rejected")
local grant,react=action("grant"),action("react")
grant.kind="utility";grant.min=0;grant.max=0;grant.castMs=0;grant.gcdMs=0;grant.cooldownMs=20000;grant.spellId=9001
grant.aura={id="target:chill",spellId=12579,target=true,durationMs=15000,maxStacks=5,stacks=5}
react.castMs=0;react.spellId=10161
local targetStacks={auraId={spellId=12579},sourceUnit={type="CurrentTarget"},includeReactionTime=true}
local reactive={source="synthetic",durationMs=350,reactionMs=350,resources={},actions={grant,react},
    upstreamAPL={type="TypeAPL",priorityList={
        {action={condition={cmp={op="OpEq",lhs={auraNumStacks=targetStacks},rhs={const={val="5"}}}},
            castSpell={spellId={spellId=10161}}}},
        {action={castSpell={spellId={spellId=9001}}}},
    }}}
assert(not ns.CombatKernel.simulate(reactive,1).actions.react,"target stacks must not be visible before reacting")
reactive.durationMs=351
assert(ns.CombatKernel.simulate(reactive,1).actions.react.casts==1,"reaction threshold must wake the APL")
targetStacks.sourceUnit=nil
assert(not pcall(ns.CombatKernel.prepare,reactive),"target debuff must not resolve as a player aura")
grant.aura.target=nil
grant.aura.durationMs=500
reactive.upstreamAPL.priorityList[1].action.condition={auraIsActive={auraId={spellId=12579},includeReactionTime=true}}
reactive.durationMs=350
assert(not ns.CombatKernel.simulate(reactive,1).actions.react,"active aura must respect reaction time")
reactive.durationMs=351
assert(ns.CombatKernel.simulate(reactive,1).actions.react.casts==1,"active aura must wake at the reaction threshold")
grant.aura.durationMs=250
assert(not ns.CombatKernel.simulate(reactive,1).actions.react,"expired auras must not become visible")
local hardcast,follow=action("hardcast"),action("follow")
hardcast.spellId=9003;hardcast.castMs=2000
follow.spellId=9004;follow.castMs=0
local queued={source="synthetic",durationMs=2100,pickAtHardcastEnd=true,resources={},actions={hardcast,follow},
    upstreamAPL={type="TypeAPL",priorityList={
        {action={condition={spellIsCasting={spellId={spellId=9003}}},castSpell={spellId={spellId=9004}}}},
        {action={castSpell={spellId={spellId=9003}}}},
    }}}
assert(ns.CombatKernel.simulate(queued,1).actions.follow.casts==1)
queued.pickAtHardcastEnd=nil
assert(not pcall(ns.CombatKernel.prepare,queued),"casting conditions require hardcast pick support")
local first,second,probe=action("first"),action("second"),action("probe")
first.cooldownMs=20000;second.cooldownMs=20000;probe.cooldownMs=20000
first.sharedCooldown={id="group",durationMs=6000};second.sharedCooldown={id="group",durationMs=6000}
local shared={source="synthetic",durationMs=5000,resources={},actions={first,second,probe},apl={
    {action="first"},{action="second"},{action="probe",condition={op="gt",left={kind="cooldownMs",id="second"},right=0}},
}}
assert(ns.CombatKernel.simulate(shared,1).actions.probe.casts==1,"APL must observe shared cooldowns")
local channel,replacement=action("channel"),action("replacement")
channel.spellId=300;channel.min=0;channel.max=0;channel.costs.mana=50;channel.cooldownMs=20000
channel.channel={intervalMs=1000,ticks=8,min=10,max=10,hit=1,crit=0,critMultiplier=2}
replacement.spellId=400;replacement.cooldownMs=20000
local interrupted={source="synthetic",durationMs=10000,
    resources={mana={model="mana_five_second",max=100,initial=100,castingPerSecond=2,idlePerSecond=10}},
    actions={channel,replacement},upstreamAPL={type="TypeAPL",priorityList={
        {action={condition={cmp={op="OpGe",lhs={currentTime={}},rhs={const={val="2s"}}}},castSpell={spellId={spellId=400}}}},
        {action={channelSpell={spellId={spellId=300},interruptIf={cmp={op="OpGe",lhs={currentTime={}},rhs={const={val="2s"}}}}}}},
    }}}
local clipped=ns.CombatKernel.simulate(interrupted,1)
assert(clipped.actions.channel.ticks==2 and clipped.actions.replacement.casts==1,"interrupt only after eligible tick")
assert(clipped.resources.mana==100,"clipping must stop channel suppression but retain five-second suppression")
interrupted.resources.mana.castingPerSecond=0;interrupted.resources.mana.idlePerSecond=5
assert(ns.CombatKernel.simulate(interrupted,1).resources.mana==75)
interrupted.upstreamAPL.priorityList[1]=interrupted.upstreamAPL.priorityList[2]
interrupted.upstreamAPL.priorityList[2]=nil;channel.costs={};channel.cooldownMs=0
local unclipped=ns.CombatKernel.simulate(interrupted,1)
assert(unclipped.actions.channel.casts==2 and unclipped.actions.channel.ticks==10,"same channel must not recast by default")
interrupted.upstreamAPL.priorityList[1].action.channelSpell.allowRecast=true
local recast=ns.CombatKernel.simulate(interrupted,1)
assert(recast.actions.channel.casts==9 and recast.actions.channel.ticks==10,"explicit recast must cancel old tick generations")
local dot=action("dot")
dot.spellId=700;dot.min=0;dot.max=0
dot.periodic={intervalMs=1000,ticks=3,min=10,max=10,hit=1,crit=0,critMultiplier=2,refresh="replace"}
local refresh={source="synthetic",durationMs=7500,resources={},actions={dot},upstreamAPL={type="TypeAPL",priorityList={
    {action={castSpell={spellId={spellId=700}}}},
}}}
local dotCast=refresh.upstreamAPL.priorityList[1].action
dotCast.condition={cmp={op="OpLe",lhs={dotRemainingTime={spellId={spellId=700}}},rhs={const={val="1s"}}}}
assert(ns.CombatKernel.simulate(refresh,1).actions.dot.casts==4,"APL wakes at the refresh threshold")
dotCast.condition={ ["not"]={val={dotIsActive={spellId={spellId=700}}}} }
local atExpiry=ns.CombatKernel.simulate(refresh,1).actions.dot
assert(atExpiry.casts==3 and atExpiry.ticks==7,"expiry allows refresh after the final tick")
refresh.targetCount=2
assert(not pcall(ns.CombatKernel.prepare,refresh),"multi-target DOT queries must fail closed")
print("conditional APL and aura tests passed")