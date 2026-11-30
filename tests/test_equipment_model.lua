local ns={}
for _,name in ipairs({"SpellMechanicData","BuffModel","EquipmentModel","MagicOutcome","EventQueue","ResourceModel","APL",
    "TalentData","TalentResolver","TalentEffects","CombatKernel","DirectSpellData","SpellModel","CharacterStats","FrostReference",
    "PerformanceCompare","SimulationRunner","ExperimentalCompare"}) do
    assert(loadfile("addon/GearForge/"..name..".lua"))("GearForge",ns)
end
local function neck(id,level,location,slot,bag)
    return {id=id,itemLevel=level,itemString="item:"..id.."::::::::60::::0",modifierStatus="ok",
        enchantId=0,randomSuffixId=0,location=location,slot=slot,bag=bag,equippable=true,
        stats={ITEM_MOD_SPELL_POWER_SHORT=999}}
end
local snapshot={schemaVersion=2,character={class="MAGE",race="Human",level=60},talentStatus="ok",
    talents={{definitionId=135309,rank=5}},spellbook={status="captured",entries={{id=10181,passive=false}}},equipped={
    neck(22403,61,"equipped",2)},bags={neck(18814,78,"bag",7,0)}}
local model=ns.EquipmentModel
local observation=assert(ns.CharacterStats.observe({character={class="ROGUE",race="Troll",level=1},
    spellbook={attributes={["2"]={base=18,effective=20}},resources={["3"]={maximum=100,current=42}},
        stats={attackPower=12,spellHitPct=math.huge}}}))
assert(observation.class=="ROGUE" and observation.level==1 and observation.attributes[2].effective==20)
assert(observation.resources["3"].current==42 and observation.attackPower==12 and not observation.spellHitPct)
assert(not ns.CharacterStats.observe({character={class="ROGUE",race="Troll",level=61},spellbook={}}))
local before,after=assert(model.resolvePair(snapshot,0,7))
assert(before.stats.stamina==7 and before.stats.intellect==8 and before.stats.spellPower==9 and before.stats.hitRating==10)
assert(after.stats.stamina==7 and after.stats.intellect==7 and after.stats.spellPower==34 and not after.stats.hitRating)
assert(before.slots[2].itemString==snapshot.equipped[1].itemString)
assert(after.slots[2].sourceSlot==7 and after.slots[2].sourceBag==0)
assert(snapshot.equipped[1].id==22403)
local hovered=assert(model.hoverDelta(snapshot,snapshot.bags[1].itemString,78))
assert(hovered.slot==2 and hovered.delta.spellPower==25 and hovered.delta.intellect==-1 and hovered.delta.hitRating==-10)
assert(hovered.replaced==snapshot.equipped[1].itemString and hovered.status=="static_catalog_delta")
local _,hoverReason=model.hoverDelta(snapshot,neck(18820,66).itemString,66)
assert(hoverReason=="unsupported_item_effect")
assert(not model.hoverDelta(snapshot,"item:18814:99:::::::60::::0",78))
snapshot.spellbook.entries[2]={id=10157,passive=false}
local experiment=ns.ExperimentalCompare
local experimental=assert(experiment.build(snapshot,snapshot.bags[1],2))
local oracle=assert(experiment.oracleInterval(experimental))
local runner=ns.SimulationRunner.new({clock=function() return 0 end})
local first=assert(runner:compare(experimental.baseline,experimental.alternative,experiment.iterations,experiment.seed))
while first.active do runner:tick() end
local metric=first.result.metrics.dps
assert(experiment.classify(metric,oracle)=="improvement" and experiment.classify(metric,nil)=="inconclusive")
assert(experiment.classify({baseline=metric.baseline,deltaCI95={low=-1,high=7}},oracle)=="inconclusive")
local cached=assert(runner:compare(experimental.baseline,experimental.alternative,experiment.iterations,experiment.seed))
assert(cached.cacheHit and cached.result.metrics.dps.delta==metric.delta)
assert(not experiment.build(snapshot,snapshot.bags[1],5))
snapshot.spellbook.entries[2]=nil
snapshot.bags[2]=neck(4045,42,"bag",8,0)
local _,wrist=model.resolvePair(snapshot,0,8)
assert(wrist.slots[9].id==4045 and wrist.stats.intellect==16 and wrist.stats.armor==24)
snapshot.bags[2]=neck(18820,66,"bag",8,0)
local special,specialReason=model.resolvePair(snapshot,0,8)
assert(not special and specialReason=="unsupported_item_effect")
snapshot.spellbook.entries[2]={id=10157,passive=false}
local rejected,experimentReason=experiment.build(snapshot,snapshot.bags[2],13)
assert(not rejected and experimentReason=="unsupported_item_effect")
snapshot.spellbook.entries[2]=nil
snapshot.bags[2]=nil
snapshot.bags[1].itemString="item:18814::::::::60::::1:101"
local missing,reason=model.resolvePair(snapshot,0,7)
assert(not missing and reason=="unsupported_item_modifier")
snapshot.bags[1]=neck(18814,78,"bag",7,0)
snapshot.equipped[2]=neck(18814,78,"equipped",2)
assert(not model.resolvePair(snapshot,0,7))
snapshot.equipped[2]=neck(18814,78,"equipped",1)
assert(not model.resolvePair(snapshot,0,7))
snapshot.equipped[2]=nil
local encounter={durationMs=30000,targetLevel=63,distanceYards=28,buffPolicy="none"}
local pair=assert(ns.FrostReference.buildCapturePair(snapshot,0,7,encounter))
assert(pair.baseline.resources.mana.max==2928 and pair.alternative.resources.mana.max==2913)
assert(pair.baseline.resources.mana.idlePerSecond==22.75 and pair.baseline.resources.mana.castingPerSecond==0)
assert(pair.baseline.actions[1].castMs==2500 and pair.alternative.actions[1].castMs==2500)
assert(math.abs(pair.baseline.actions[1].hit-.84)<1e-10 and math.abs(pair.alternative.actions[1].hit-.83)<1e-10)
assert(math.abs(pair.baseline.actions[1].crit-.034344)<1e-10 and math.abs(pair.alternative.actions[1].crit-.034176)<1e-10)
assert(pair.baseline.statLayers.racial.spellCritPct==1)
assert(math.abs(pair.alternative.actions[1].min-pair.baseline.actions[1].min-25*.8140000104904175)<1e-8)
snapshot.spellbook.entries[2]={id=10157,passive=false}
encounter.buffPolicy="self"
local selfPair=assert(ns.FrostReference.buildCapturePair(snapshot,0,7,encounter))
assert(selfPair.baseline.resources.mana.max==3393)
assert(math.abs(selfPair.baseline.actions[1].crit-pair.baseline.actions[1].crit-.005208)<1e-10)
assert(selfPair.baseline.statLayers.selfBuffs.intellect==31)
assert(selfPair.baseline.statLayers.externalBuffs.intellect==nil)
encounter.buffPolicy="self_and_external"
encounter.externalBuffs={23028}
local combined=assert(ns.FrostReference.buildCapturePair(snapshot,0,7,encounter))
assert(combined.baseline.resources.mana.max==3393)
assert(combined.baseline.statLayers.selfBuffs.intellect==31)
assert(combined.baseline.statLayers.externalBuffs.intellect==nil)
encounter.buffPolicy="external"
local external=assert(ns.FrostReference.buildCapturePair(snapshot,0,7,encounter))
assert(external.baseline.resources.mana.max==3393)
assert(external.baseline.statLayers.externalBuffs.intellect==31)
encounter.externalBuffs={999999}
assert(not ns.FrostReference.buildCapturePair(snapshot,0,7,encounter))
encounter.externalBuffs=nil
encounter.buffPolicy="unknown"
assert(not ns.FrostReference.buildCapturePair(snapshot,0,7,encounter))
encounter.buffPolicy="none"
snapshot.talents[2]={definitionId=135294,rank=2}
local unavailable,why=ns.FrostReference.buildCapturePair(snapshot,0,7,encounter)
assert(not unavailable and why=="unresolved_reference_talents")
snapshot.talents[2]={definitionId=135293,rank=5}
snapshot.spellbook.entries[2]={id=10161,passive=false}
encounter.frostPolicy="winter_chill_reference"
encounter.distanceYards=10
encounter.reactionMs=100
for _,duration in ipairs({30000,60000,120000,300000}) do
    encounter.durationMs=duration
    local branch=assert(ns.FrostReference.buildCapturePair(snapshot,0,7,encounter))
    assert(branch.baseline.context.scope=="frostbolt_cone_reference" and branch.baseline.talentCoverage.effectsComplete)
    local result=ns.CombatKernel.simulate(branch.alternative,12345)
    assert(result.actions.frostbolt.hits>=5 and result.actions.wintersChill.casts==result.actions.frostbolt.hits)
    assert(result.actions.cone and result.actions.cone.casts>=1)
end
print("native equipment capture tests passed")
encounter.frostPolicy="winter_chill_fingers_reference"
for rank=1,2 do
    snapshot.talents[3]={definitionId=135294,rank=rank}
    local fingers=assert(ns.FrostReference.buildCapturePair(snapshot,0,7,encounter)).baseline
    assert(fingers.actions[4].aura.maxStacks==rank and fingers.actions[1].procs[2].chance==.15)
    assert(fingers.talentCoverage.effectsComplete and not fingers.talentCoverage.combatComplete)
end
encounter.frostPolicy="ice_lance_oracle_reference"
assert(not ns.FrostReference.buildCapturePair(snapshot,0,7,encounter))
snapshot.spellbook.entries[3]={id=1240047,passive=false}
assert(not ns.FrostReference.buildCapturePair(snapshot,0,7,encounter),"Ice Lance requires its talent unlock")
snapshot.talents[4]={definitionId=135298,rank=3}
snapshot.talents[5]={definitionId=135297,rank=1}
local oracle=assert(ns.FrostReference.buildCapturePair(snapshot,0,7,encounter)).baseline
assert(oracle.actions[5].selfAuraDamage.multiplier==4 and oracle.actions[5].proc.phase=="castResult")
assert(oracle.actions[1].selfAuraDamage.critBonus==.5 and oracle.actions[5].selfAuraDamage.critBonus==.5)
assert(oracle.context.unknownServerEffects[1]==1238153 and not oracle.talentCoverage.combatComplete)
assert(ns.CombatKernel.simulate(oracle,12345).actions.iceLance.casts>0)
snapshot.talents[6]={definitionId=135296,rank=1}
snapshot.spellbook.entries[4]={id=12472,passive=false}
local withSnap=assert(ns.FrostReference.buildCapturePair(snapshot,0,7,encounter)).baseline
assert(withSnap.actions[6].cooldownMs==600000 and ns.CombatKernel.simulate(withSnap,12345).actions.coldSnap.casts==1)
snapshot.spellbook.entries[#snapshot.spellbook.entries+1]={id=1953,passive=false}
snapshot.spellbook.entries[#snapshot.spellbook.entries+1]={id=13033,passive=false}
snapshot.spellbook.entries[#snapshot.spellbook.entries+1]={id=12051,passive=false}
snapshot.talents[7]={definitionId=135292,rank=1}
local previousDuration=encounter.durationMs
encounter.durationMs=30000
encounter.distanceYards=28;encounter.frostPolicy="frost_movement_reference"
local moved=assert(ns.FrostReference.buildCapturePair(snapshot,0,7,encounter)).baseline
assert(moved.prepull[1].action=="iceBarrier" and moved.prepull[3].action=="blink" and moved.prepull[3].atMs==-1000)
local opened=ns.CombatKernel.simulate(moved,12345)
assert(opened.actions.iceBarrier.casts==1 and opened.actions.blink.casts==1 and opened.actions.frostbolt.casts>1)
assert(opened.actions.manaGem8008.casts==1 and not opened.actions.manaGem8007)
local ruby=ns.SpellMechanicData.frost.manaGems[1]
assert(ruby.item==8008 and ruby.min==1000 and ruby.max==1200)
snapshot.talents[8]={definitionId=135340,rank=5}
snapshot.talents[9]={definitionId=135333,rank=3}
snapshot.talents[10]={definitionId=135342,rank=2}
local meditating=assert(ns.FrostReference.buildCapturePair(snapshot,0,7,encounter)).baseline
assert(meditating.resources.mana.castingPerSecond>0 and meditating.actions[1].freeManaAura=="clearcasting")
assert(math.abs(meditating.actions[1].pierceShare-15/514)<1e-10)
assert(meditating.actions[1].procs[3].chance==.1)
meditating.actions[1].procs[3].chance=1
assert(ns.CombatKernel.simulate(meditating,12345).actions.clearcasting.casts>0)
snapshot.talents[7]=nil
snapshot.talents[8]=nil
snapshot.talents[9]=nil
snapshot.talents[10]=nil
encounter.durationMs=previousDuration
encounter.distanceYards=10;encounter.frostPolicy="ice_lance_oracle_reference"
snapshot.bags[1]=neck(10041,50,"bag",7,0)
local helm=assert(ns.FrostReference.buildCapturePair(snapshot,0,7,encounter)).alternative
assert(helm.equipment.slots[1].id==10041 and helm.equipment.slots[2].id==22403)
assert(helm.equipment.stats.armor==58 and helm.equipment.stats.spellPower==30)
assert(math.abs(helm.resources.mana.idlePerSecond-(6.25+132*1.1/8))<1e-10)
snapshot.character.race="Gnome"
local gnome=assert(ns.FrostReference.buildCapturePair(snapshot,0,7,encounter)).baseline
assert(gnome.statLayers.derived.intellect==136 and gnome.statLayers.derived.spirit==120)
assert(math.abs(gnome.resources.mana.max-3121.65)<1e-9)
snapshot.character.race="Dwarf"
assert(not ns.FrostReference.buildCapturePair(snapshot,0,7,encounter))
encounter.mobType="Humanoid"
snapshot.equipped[2]=neck(10021,45,"equipped",5)
snapshot.equipped[3]=neck(10019,45,"equipped",10)
snapshot.equipped[4]=neck(272411,65,"equipped",15)
snapshot.bags[1]=neck(18405,62,"bag",7,0)
local dwarf=assert(ns.FrostReference.buildCapturePair(snapshot,0,7,encounter)).alternative
assert(dwarf.equipment.slots[6].id==18405 and dwarf.equipment.stats.critRating==14)
assert(dwarf.statLayers.derived.intellect==169 and dwarf.statLayers.derived.spirit==140)
assert(dwarf.statLayers.racial.spellHitPct==1 and not dwarf.talentCoverage.combatComplete)
snapshot.character.level=59
assert(not ns.FrostReference.buildCapturePair(snapshot,0,7,encounter),"do not extrapolate level 60 stats")