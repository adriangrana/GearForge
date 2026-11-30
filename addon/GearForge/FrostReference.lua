local _,ns=...
local M={}
ns.FrostReference=M

local frostboltRanks={116,205,837,7322,8406,8407,8408,10179,10180,10181,25304}
local function bounded(value,min,max)
    return type(value)=="number" and value>=min and value<=max
end

function M.build(snapshot,stats,encounter)
    local character=type(snapshot)=="table" and snapshot.character
    if type(character)~="table" or character.class~="MAGE" then return nil,"unsupported_class" end
    local talents=ns.TalentResolver.inspect(snapshot)
    if not talents.mappingComplete then return nil,"incomplete_talents" end
    if talents.specialization.status~="unspent" and
        (talents.specialization.status~="dominant_tree" or talents.specialization.treeIndex~=3) then
        return nil,"not_frost_build"
    end
    if type(stats)~="table" or stats.provenance~="base_without_talents" or
        not bounded(stats.spellPower,0,1e6) or not bounded(stats.hit,0,1) or not bounded(stats.crit,0,1) or
        stats.castHaste~=1 or not bounded(stats.mana,1,1e6) or not bounded(stats.castingRegen,0,1e5) or
        not bounded(stats.idleRegen,0,1e5) then return nil,"unsupported_reference_stats" end
    if type(encounter)~="table" or not bounded(encounter.durationMs,1,600000) or encounter.durationMs%1~=0 or
        not bounded(encounter.targetLevel,1,63) or encounter.targetLevel%1~=0 or
        not bounded(encounter.distanceYards,0,30) then return nil,"invalid_reference_encounter" end
    local id,reason=ns.SpellModel.learnedRank(snapshot,frostboltRanks)
    if not id then return nil,reason end
    local direct
    direct,reason=ns.SpellModel.direct(id,character.level,stats.spellPower,0)
    if not direct then return nil,reason end
    local raw=ns.DirectSpellData[id]
    local mechanic=ns.SpellMechanicData.spells[id]
    local power=mechanic and mechanic.powers[1]
    if not power or #mechanic.powers~=1 or power.type~=0 or power.costPerLevel~=0 or
        power.costPct~=0 or power.perSecond~=0 or mechanic.categoryCooldownMs~=0 then return nil,"unsupported_reference_cost" end
    local profile={source="synthetic",durationMs=encounter.durationMs,targetCount=1,talentSnapshot=snapshot,
        context={scope="frostbolt_reference",class=character.class,level=character.level,
            targetLevel=encounter.targetLevel,distanceYards=encounter.distanceYards},
        resources={mana={model="mana_five_second",max=stats.mana,initial=stats.mana,
            castingPerSecond=stats.castingRegen,idlePerSecond=stats.idleRegen}},
        actions={{id="frostbolt",spellId=id,modifierProvenance=stats.provenance,kind="damage",
            schoolMask=raw[1],spellPowerCoefficient=direct.spellPowerCoefficient,
            castMs=raw[10],gcdMs=raw[11],cooldownMs=raw[12],min=direct.mean,max=direct.mean,
            travelMs=math.floor(encounter.distanceYards*1000/28),hit=stats.hit,crit=stats.crit,critMultiplier=1.5,
            costTiming="completion",costs={mana=power.cost},gains={}}},
        upstreamAPL={type="TypeAPL",priorityList={{action={castSpell={spellId={spellId=id}}}}}}}
    local prepared=ns.CombatKernel.prepare(profile)
    if not prepared.talentCoverage.effectsComplete then return nil,"unresolved_reference_talents",prepared.talentCoverage end
    return prepared
end