local ns={}
for _,name in ipairs({"SpellMechanicData","BuffModel","EquipmentModel","MagicOutcome","EventQueue","ResourceModel","APL",
    "TalentData","TalentResolver","TalentEffects","CombatKernel","DirectSpellData","SpellModel","FrostReference"}) do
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
local before,after=assert(model.resolvePair(snapshot,0,7))
assert(before.stats.stamina==7 and before.stats.intellect==8 and before.stats.spellPower==9 and before.stats.hitRating==10)
assert(after.stats.stamina==7 and after.stats.intellect==7 and after.stats.spellPower==34 and not after.stats.hitRating)
assert(before.slots[2].itemString==snapshot.equipped[1].itemString)
assert(after.slots[2].sourceSlot==7 and after.slots[2].sourceBag==0)
assert(snapshot.equipped[1].id==22403)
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
assert(math.abs(pair.baseline.actions[1].crit-.024344)<1e-10 and math.abs(pair.alternative.actions[1].crit-.024176)<1e-10)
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