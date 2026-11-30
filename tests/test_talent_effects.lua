local ns={}
for _,file in ipairs({"TalentData","TalentResolver","SpellMechanicData","TalentEffects","ItemEffects","EventQueue","ResourceModel","APL","CombatKernel","PerformanceCompare"}) do
    assert(loadfile("addon/GearForge/"..file..".lua"))("GearForge",ns)
end
local function snapshot(selected,class)
    class=class or "MAGE"
    local talents={}
    local found={}
    for definitionId,definition in pairs(ns.TalentData.classes[class].definitions) do
        if selected[definition.field] then
            talents[#talents+1]={definitionId=definitionId,rank=selected[definition.field]}
            found[definition.field]=true
        end
    end
    for field in pairs(selected) do assert(found[field],"test selected an unknown talent") end
    table.sort(talents,function(left,right) return left.definitionId<right.definitionId end)
    return {character={class=class,level=60},talentStatus="ok",talents=talents}
end
local function profile(selected,spellId)
    return {source="synthetic",durationMs=10000,resources={mana={max=10000,initial=10000,regenPerSecond=0}},
        talentSnapshot=snapshot(selected),actions={{id="cast",spellId=spellId or 116,modifierProvenance="base_without_talents",
            kind="damage",castMs=3000,gcdMs=1500,cooldownMs=0,min=100,max=100,hit=1,crit=1,critMultiplier=1.5,
            costs={mana=100},gains={}}}}
end
for rank=1,5 do
    local prepared=ns.CombatKernel.prepare(profile({improvedFrostbolt=rank,iceShards=rank}))
    assert(prepared.actions[1].castMs==3000-rank*100)
    assert(math.abs(prepared.actions[1].critMultiplier-(1.5+rank*.1))<1e-9)
    assert(prepared.talentCoverage.effectsComplete and not prepared.talentCoverage.combatComplete)
end
local original=profile({improvedFrostbolt=5,iceShards=5,arcaneInstability=3})
local result=ns.CombatKernel.simulate(original,1)
assert(result.actions.cast.casts==4 and math.abs(result.dps-82.4)<1e-9)
assert(original.actions[1].castMs==3000 and original.actions[1].critMultiplier==1.5)
local fire=ns.CombatKernel.prepare(profile({improvedFrostbolt=5,iceShards=5},133))
assert(fire.actions[1].castMs==3000 and fire.actions[1].critMultiplier==1.5,"masks must not affect Fireball")
local cone=ns.CombatKernel.prepare(profile({frostChanneling=3},120))
assert(cone.actions[1].costs.mana==85 and not cone.talentCoverage.effectsComplete,"unimplemented threat must remain explicit")
local frostbolt=ns.CombatKernel.prepare(profile({frostChanneling=3}))
assert(frostbolt.actions[1].costs.mana==85,"Frostbolt shares the cost modifier mask")
local fireCost=ns.CombatKernel.prepare(profile({frostChanneling=3},133))
assert(fireCost.actions[1].costs.mana==100,"Frost Channeling must not affect Fireball")
local partial=ns.CombatKernel.prepare(profile({ignite=5}))
assert(#partial.talentCoverage.unresolved==1 and not partial.talentCoverage.effectsComplete)
local effective=profile({iceShards=5});effective.actions[1].modifierProvenance="client_effective"
assert(not pcall(ns.CombatKernel.prepare,effective))
local again=ns.CombatKernel.prepare(ns.CombatKernel.prepare(original))
assert(again.actions[1].critMultiplier==2 and again.actions[1].castMs==2500,"prepared profiles must not double apply talents")
local alternative=profile({improvedFrostbolt=5,iceShards=5,arcaneInstability=3})
alternative.actions[1].min=110;alternative.actions[1].max=110
local comparison=ns.PerformanceCompare.newJob(original,alternative,3,1)
while not comparison:stepEvents(1) do end
assert(math.abs(comparison:result().metrics.dps.delta-8.24)<1e-9)
assert(comparison:result().metrics.dps.deltaSE==0)
assert(not pcall(ns.PerformanceCompare.newJob,original,profile({iceShards=4}),1,1),"gear comparison must keep talents fixed")
alternative.actions[1].spellId=205
assert(not pcall(ns.PerformanceCompare.newJob,original,alternative,1,1),"gear comparison must keep learned rank fixed")
for rank,bonus in ipairs({12,23,35}) do
    local combined=ns.CombatKernel.prepare(profile({improvedConeOfCold=rank,arcaneInstability=3},120))
    assert(math.abs(combined.actions[1].min-100*(1+bonus/100)*1.03)<1e-9,"damage percentages multiply using actual rank curves")
end
local accuracy=profile({precision=3,arcaneInstability=3})
accuracy.actions[1].hit=.5;accuracy.actions[1].crit=.1
local accurate=ns.CombatKernel.prepare(accuracy)
assert(math.abs(accurate.actions[1].hit-.56)<1e-9 and math.abs(accurate.actions[1].crit-.13)<1e-9)
local hasteTalent=ns.CombatKernel.prepare(profile({accelerant=5},133))
assert(hasteTalent.actions[1].castMs==2500)
local instants=ns.CombatKernel.prepare(profile({improvedFireBlast=2},2136))
assert(not instants.talentCoverage.effectsComplete,"range effect remains unimplemented")
local item,coverage=ns.ItemEffects.onUse(18820,60,"trinket13")
assert(item and item.cooldownMs==90000 and item.sharedCooldown.durationMs==15000)
assert(coverage.effectComplete and not coverage.combatComplete and not coverage.legalityComplete)
assert(ns.ItemEffects.onUse(18820,59,"trinket13")==nil)
assert(ns.ItemEffects.onUse(1,60,"trinket13")==nil)
assert(ns.ItemEffects.onUse(18820,60,nil)==nil)
local equipped=profile({arcaneInstability=3,iceShards=5})
equipped.actions[1].spellPowerCoefficient=.5;equipped.actions[1].schoolMask=16
table.insert(equipped.actions,1,item)
local withItem=ns.CombatKernel.simulate(equipped,1)
assert(math.abs(withItem.actions.cast.total-3*(100+175*.5)*1.03*2)<1e-9,"item power must receive the same talent multiplier and critical bonus as base damage")
assert(equipped.actions[2].spellPowerCoefficient==.5)
local corruption=profile({},11672)
corruption.talentSnapshot=snapshot({improvedCorruption=5,shadowMastery=5},"WARLOCK")
corruption.actions[1].castMs=2000
corruption.actions[1].min=0;corruption.actions[1].max=0
corruption.actions[1].periodic={spellId=11672,refresh="replace",intervalMs=1000,ticks=3,min=100,max=100,hit=1,crit=0,
    critMultiplier=1.5,spellPowerCoefficient=.5,schoolMask=32,powerTiming="dynamic"}
local afflicted=ns.CombatKernel.prepare(corruption)
assert(afflicted.actions[1].castMs==0)
assert(math.abs(afflicted.actions[1].periodic.min-121)<1e-9)
assert(math.abs(afflicted.actions[1].periodic.spellPowerCoefficient-.605)<1e-9)
assert(afflicted.talentCoverage.effectsComplete and not afflicted.talentCoverage.combatComplete)
local shadow=profile({},8092)
shadow.talentSnapshot=snapshot({shadowFocus=5},"PRIEST")
shadow.actions[1].hit=.8
local smite=profile({},585).actions[1]
smite.id="smite";smite.hit=.8;shadow.actions[2]=smite
local focused=ns.CombatKernel.prepare(shadow)
assert(focused.talentCoverage.effectsComplete and not focused.talentCoverage.combatComplete)
assert(math.abs(focused.actions[1].hit-.85)<1e-9 and focused.actions[2].hit==.8,"masked hit must not affect Smite")
print("pinned talent damage, crit, cast, cost and coverage tests passed")