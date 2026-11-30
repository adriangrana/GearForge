local ns={}
for _,module in ipairs({"TalentData","TalentResolver","SpellMechanicData","TalentEffects","EventQueue",
    "ResourceModel","APL","CombatKernel","PerformanceCompare","DirectSpellData","SpellModel","FrostReference"}) do
    assert(loadfile("addon/GearForge/"..module..".lua"))("GearForge",ns)
end
local function snapshot(level,id,talents)
    return {character={class="MAGE",level=level},talentStatus="ok",talents=talents or {},
        spellbook={status="captured",entries={{id=id,passive=false},{id=25304,passive=true}}}}
end
local encounter={durationMs=10000,targetLevel=63,distanceYards=28}
local stats={provenance="base_without_talents",spellPower=0,hit=1,crit=0,
    castHaste=1,mana=3000,castingRegen=0,idleRegen=0}
local mage=snapshot(60,10181,{{definitionId=135309,rank=5}})
local baseline=assert(ns.FrostReference.build(mage,stats,encounter))
local cast=baseline.actions[1]
assert(cast.spellId==10181 and cast.castMs==2500 and cast.costs.mana==260 and cast.travelMs==1000)
assert(baseline.talentCoverage.effectsComplete and not baseline.talentCoverage.combatComplete)
local result=ns.CombatKernel.simulate(baseline,1)
assert(result.actions.frostbolt.casts==4 and result.actions.frostbolt.hits==3 and result.spent.mana==1040)
local spell={spellId={spellId=10181}}
local rawAction={id="frostbolt",spellId=10181,modifierProvenance="base_without_talents",kind="damage",
    castMs=3000,gcdMs=1500,cooldownMs=0,travelMs=1000,min=100,max=100,hit=1,crit=0,critMultiplier=1.5,
    costs={},gains={}}
local opening=ns.CombatKernel.prepare({source="synthetic",durationMs=1000,resources={},talentSnapshot=mage,
    actions={rawAction},upstreamAPL={type="TypeAPL",priorityList={{action={castSpell=spell}}},
    prepullActions={{action={castSpell=spell},doAtValue={math={op="OpMul",rhs={const={val="-1"}},
        lhs={math={op="OpAdd",lhs={spellCastTime=spell},rhs={spellTravelTime=spell}}}}}}}}})
assert(opening.prepull[1].atMs==-3500 and ns.CombatKernel.simulate(opening,1).dps==100)
assert(rawAction.castMs==3000,"prepull timing must not modify raw inputs")
stats.spellPower=40
local alternative=assert(ns.FrostReference.build(mage,stats,encounter))
local paired=ns.PerformanceCompare.newJob(baseline,alternative,2,12345)
while not paired:stepEvents(1) do end
assert(math.abs(paired:result().metrics.dps.delta-3*40*.8140000104904175/10)<1e-8)
local low=assert(ns.FrostReference.build(snapshot(4,116),stats,{durationMs=5000,targetLevel=4,distanceYards=0}))
assert(low.actions[1].castMs==1500 and low.actions[1].costs.mana==25 and low.actions[1].travelMs==0)
local invalid,reason=ns.FrostReference.build(snapshot(4,10181),stats,encounter)
assert(not invalid and reason=="invalid_level")
stats.provenance="client_effective_observation"
assert(not ns.FrostReference.build(mage,stats,encounter))
print("Frostbolt reference integration tests passed")