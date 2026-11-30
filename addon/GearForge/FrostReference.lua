local _,ns=...
local M={}
ns.FrostReference=M

local frostboltRanks={116,205,837,7322,8406,8407,8408,10179,10180,10181,25304}
local function bounded(value,min,max)
    return type(value)=="number" and value>=min and value<=max
end

local function buildProfile(snapshot,stats,encounter,withChill)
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
    if withChill then
        local cone=ns.SpellMechanicData.frost.cone
        if character.level<cone.level or encounter.distanceYards>cone.range or not bounded(encounter.reactionMs,0,5000)
            or encounter.reactionMs%1~=0 then return nil,"unsupported_cone_encounter" end
        local coneId=ns.SpellModel.learnedRank(snapshot,{10161})
        if not coneId then return nil,"cone_not_learned" end
        local chillRank
        for _,talent in ipairs(talents.unresolved) do if talent.field=="wintersChill" then chillRank=talent.rank end end
        if not chillRank then return nil,"winters_chill_not_learned" end
        local chill=ns.SpellMechanicData.frost.chill
        local effects=ns.SpellMechanicData.talents[11180]
        local rankStacks=effects[1].values[chillRank]
        local coneMechanic=ns.SpellMechanicData.spells[coneId]
        local amount=cone.base+(math.min(cone.cap,character.level)-cone.baseLevel)*cone.perLevel+stats.spellPower*cone.coefficient
        profile.context.scope="frostbolt_cone_reference"
        profile.reactionMs=encounter.reactionMs
        profile.actions[1].proc={trigger="hit",chance=effects[2].values[chillRank]/100,icdMs=0,action="wintersChill"}
        profile.actions[2]={id="cone",spellId=coneId,modifierProvenance=stats.provenance,kind="damage",schoolMask=16,
            castMs=0,gcdMs=cone.gcdMs,cooldownMs=coneMechanic.categoryCooldownMs,min=amount,max=amount,
            hit=stats.hit,crit=stats.crit,critMultiplier=1.5,spellPowerCoefficient=cone.coefficient,
            costTiming="completion",costs={mana=coneMechanic.powers[1].cost},gains={},
            targetStackDamage={id="wintersChill",basePerStack=stats.spellPower*chill.coefficientPctPerStack/100,
                powerCoefficientPerStack=chill.coefficientPctPerStack/100,multiplierPerStack=chill.damagePctPerStack/100}}
        profile.actions[3]={id="wintersChill",kind="utility",castMs=0,gcdMs=0,cooldownMs=0,min=0,max=0,
            hit=1,crit=0,critMultiplier=1,costs={},gains={},triggeredOnly=true,
            aura={id="wintersChill",spellId=12579,target=true,durationMs=chill.durationMs,maxStacks=rankStacks,stacks=1}}
        table.insert(profile.upstreamAPL.priorityList,1,{action={condition={cmp={op="OpEq",
            lhs={auraNumStacks={sourceUnit={type="CurrentTarget"},auraId={spellId=12579},includeReactionTime=true}},
            rhs={const={val=tostring(rankStacks)}}}},castSpell={spellId={spellId=coneId}}}})
    end
    local prepared=ns.CombatKernel.prepare(profile)
    if not prepared.talentCoverage.effectsComplete then return nil,"unresolved_reference_talents",prepared.talentCoverage end
    return prepared
end

function M.build(snapshot,stats,encounter)
    return buildProfile(snapshot,stats,encounter,false)
end

local function deriveHumanMage60(equipment,miss,buffs)
    local gear=equipment.stats
    local intellect=125+(gear.intellect or 0)+(buffs.selfBuffs.intellect or 0)+(buffs.externalBuffs.intellect or 0)
    local spirit=120*1.1
    local base={intellect=125,spirit=120,mana=1213,critPct=.2,critPctPerIntellect=.0168}
    return {provenance="base_without_talents",spellPower=gear.spellPower or 0,
        hit=math.min(1,1-miss+(gear.hitRating or 0)/1000),crit=(base.critPct+intellect*base.critPctPerIntellect)/100,
        castHaste=1,mana=base.mana-280+15*intellect,castingRegen=0,idleRegen=6.25+spirit/8},
        {base=base,equipment=gear,selfBuffs=buffs.selfBuffs,externalBuffs=buffs.externalBuffs,
            activeBuffs=buffs.active,derived={intellect=intellect,spirit=spirit}}
end

function M.buildCapturePair(snapshot,bag,slot,encounter)
    local character=type(snapshot)=="table" and snapshot.character
    if type(character)~="table" or character.class~="MAGE" or character.race~="Human" or character.level~=60 then
        return nil,"unsupported_reference_identity"
    end
    if type(encounter)~="table" then return nil,"invalid_reference_encounter" end
    local buffs,buffError=ns.BuffModel.resolve(snapshot,encounter.buffPolicy,encounter.externalBuffs)
    if not buffs then return nil,buffError end
    if encounter.frostPolicy~=nil and encounter.frostPolicy~="winter_chill_reference" then return nil,"unsupported_frost_policy" end
    local miss=ns.MagicOutcome.baseMiss(character.level,encounter.targetLevel)
    if not miss then return nil,"invalid_reference_encounter" end
    local before,after=ns.EquipmentModel.resolvePair(snapshot,bag,slot)
    if not before then return nil,after end
    local function build(equipment)
        local stats,statLayers=deriveHumanMage60(equipment,miss,buffs)
        local profile,reason,coverage=buildProfile(snapshot,stats,encounter,encounter.frostPolicy=="winter_chill_reference")
        if not profile then return nil,reason,coverage end
        profile.context.race=character.race
        profile.context.buffPolicy=encounter.buffPolicy
        profile.context.activeBuffs=buffs.active
        profile.equipment=equipment
        statLayers.talents=profile.talentCoverage.applied
        profile.statLayers=statLayers
        return profile
    end
    local baseline,reason,coverage=build(before)
    if not baseline then return nil,reason,coverage end
    local alternative
    alternative,reason,coverage=build(after)
    if not alternative then return nil,reason,coverage end
    return {baseline=baseline,alternative=alternative}
end