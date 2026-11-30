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
assert(not pcall(ns.CombatKernel.prepare,imported),"prepull must block until implemented")
local first,second,probe=action("first"),action("second"),action("probe")
first.cooldownMs=20000;second.cooldownMs=20000;probe.cooldownMs=20000
first.sharedCooldown={id="group",durationMs=6000};second.sharedCooldown={id="group",durationMs=6000}
local shared={source="synthetic",durationMs=5000,resources={},actions={first,second,probe},apl={
    {action="first"},{action="second"},{action="probe",condition={op="gt",left={kind="cooldownMs",id="second"},right=0}},
}}
assert(ns.CombatKernel.simulate(shared,1).actions.probe.casts==1,"APL must observe shared cooldowns")
print("conditional APL and aura tests passed")