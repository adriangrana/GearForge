local _,ns=...
local M={}
ns.FrostReference=M

local frostboltRanks={116,205,837,7322,8406,8407,8408,10179,10180,10181,25304}
local function bounded(value,min,max)
    return type(value)=="number" and value>=min and value<=max
end

local function triggeredAura(id,aura)
    return {id=id,kind="utility",castMs=0,gcdMs=0,cooldownMs=0,min=0,max=0,
        hit=1,crit=0,critMultiplier=1,costs={},gains={},triggeredOnly=true,aura=aura}
end
local function winterBinding(rank)
    local data=ns.SpellMechanicData.frost.chill
    local effects=ns.SpellMechanicData.talents[11180]
    return {trigger="hit",chance=effects[2].values[rank]/100,icdMs=0,action="wintersChill"},
        triggeredAura("wintersChill",{id="wintersChill",spellId=12579,target=true,durationMs=data.durationMs,
            maxStacks=effects[1].values[rank],stacks=1})
end
local function fingersBinding(rank)
    local data=ns.SpellMechanicData.frost.fingers
    local effects=ns.SpellMechanicData.talents[400647]
    local charges=effects[1].values[rank]
    return {trigger="hit",chance=effects[2].values[rank]/100,icdMs=0,action="fingersOfFrost"},
        triggeredAura("fingersOfFrost",{id="fingersOfFrost",spellId=data.auraId,durationMs=data.durationMs,
            maxStacks=charges,stacks=charges})
end
local function attachFingers(action,proc,frostbiteRank)
    if frostbiteRank then
        local freezeChance=ns.SpellMechanicData.talents[11071][1].values[frostbiteRank]/100
        local remaining=(proc.chance-freezeChance)/(1-freezeChance)
        action.procs=action.proc and {action.proc} or {}
        action.proc=nil
        if remaining>1e-9 then
            action.procs[#action.procs+1]={trigger="hit",chance=remaining,icdMs=0,action="fingersOfFrost"}
        end
        action.procs[#action.procs+1]={trigger="hit",chance=freezeChance,icdMs=0,action="fingersOfFrost",phase="castResult"}
    elseif action.proc then action.procs={action.proc,proc};action.proc=nil
    else action.proc=proc end
    action.spendAuraAfterCast={id="fingersOfFrost",delayMs=10}
end

local function bindClearcasting(profile,talent,actions)
    local data=ns.SpellMechanicData.frost.clearcasting
    local chance=ns.SpellMechanicData.talents[talent.spellId][1].values[talent.rank]/100
    profile.actions[#profile.actions+1]=triggeredAura("clearcasting",
        {id="clearcasting",spellId=12536,durationMs=data.durationMs,maxStacks=1,stacks=1})
    for _,action in ipairs(actions) do
        action.freeManaAura="clearcasting"
        action.procs=action.procs or (action.proc and {action.proc} or {})
        action.proc=nil
        table.insert(action.procs,{trigger="hit",chance=chance,icdMs=data.icdMs,action="clearcasting",
            group="mage_clearcast",oncePerTimestamp=true})
    end
    return chance,data.icdMs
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
    local blinkOpener=encounter.frostPolicy=="frost_movement_reference"
    local area=encounter.targetCount and encounter.targetCount~=1
    if area and (not blinkOpener or not encounter.oracleRotation or not bounded(encounter.targetCount,3,20)
        or encounter.targetCount%1~=0) then return nil,"unsupported_frost_target_cluster" end
    if withChill then
        local cone=ns.SpellMechanicData.frost.cone
        if character.level<cone.level or (not blinkOpener and encounter.distanceYards>cone.range)
            or not bounded(encounter.reactionMs,0,5000)
            or encounter.reactionMs%1~=0 then return nil,"unsupported_cone_encounter" end
        local coneId=ns.SpellModel.learnedRank(snapshot,{10161})
        if not coneId then return nil,"cone_not_learned" end
        local chillRank
        for _,talent in ipairs(talents.unresolved) do if talent.field=="wintersChill" then chillRank=talent.rank end end
        if not chillRank then return nil,"winters_chill_not_learned" end
        local chill=ns.SpellMechanicData.frost.chill
        local proc,aura=winterBinding(chillRank)
        local rankStacks=aura.aura.maxStacks
        local coneMechanic=ns.SpellMechanicData.spells[coneId]
        local amount=cone.base+(math.min(cone.cap,character.level)-cone.baseLevel)*cone.perLevel+stats.spellPower*cone.coefficient
        profile.context.scope="frostbolt_cone_reference"
        profile.reactionMs=encounter.reactionMs
        profile.actions[1].proc=proc
        profile.actions[2]={id="cone",spellId=coneId,modifierProvenance=stats.provenance,kind="damage",schoolMask=16,
            castMs=0,gcdMs=cone.gcdMs,cooldownMs=coneMechanic.categoryCooldownMs,min=amount,max=amount,
            hit=stats.hit,crit=stats.crit,critMultiplier=1.5,spellPowerCoefficient=cone.coefficient,
            costTiming="completion",costs={mana=coneMechanic.powers[1].cost},gains={},
            targetStackDamage={id="wintersChill",basePerStack=stats.spellPower*chill.coefficientPctPerStack/100,
                powerCoefficientPerStack=chill.coefficientPctPerStack/100,multiplierPerStack=chill.damagePctPerStack/100}}
        profile.actions[3]=aura
        table.insert(profile.upstreamAPL.priorityList,1,{action={condition={cmp={op="OpEq",
            lhs={auraNumStacks={sourceUnit={type="CurrentTarget"},auraId={spellId=12579},includeReactionTime=true}},
            rhs={const={val=tostring(rankStacks)}}}},castSpell={spellId={spellId=coneId}}}})
    end
    local withLance=withChill and (encounter.frostPolicy=="ice_lance_oracle_reference" or blinkOpener)
    if withChill and (encounter.frostPolicy=="winter_chill_fingers_reference" or withLance) then
        local rank
        for _,talent in ipairs(talents.unresolved) do if talent.field=="fingersOfFrost" then rank=talent.rank end end
        if not rank then return nil,"fingers_of_frost_not_learned" end
        local fingers=ns.SpellMechanicData.frost.fingers
        local proc,aura=fingersBinding(rank)
        local bolt,cone=profile.actions[1],profile.actions[2]
        attachFingers(bolt,proc)
        attachFingers(cone,proc)
        profile.actions[4]=aura
        profile.context.scope="frostbolt_cone_fingers_reference"
        if withLance then
            local unlocked
            for _,talent in ipairs(talents.unresolved) do if talent.field=="iceLance" then unlocked=true end end
            if not unlocked then return nil,"ice_lance_talent_not_learned" end
            local lanceId=ns.SpellModel.learnedRank(snapshot,{1240047})
            if not lanceId then return nil,"ice_lance_not_learned" end
            local lance=ns.SpellMechanicData.frost.iceLance
            local raw=ns.DirectSpellData[lanceId]
            local mechanic=ns.SpellMechanicData.spells[lanceId]
            local damage,why=ns.SpellModel.direct(lanceId,character.level,stats.spellPower,0)
            if not damage then return nil,why end
            local chillProc=bolt.procs[1]
            profile.actions[5]={id="iceLance",spellId=lanceId,modifierProvenance=stats.provenance,kind="damage",
                schoolMask=raw[1],castMs=0,gcdMs=raw[11],cooldownMs=mechanic.categoryCooldownMs,
                min=damage.mean,max=damage.mean,spellPowerCoefficient=damage.spellPowerCoefficient,
                hit=stats.hit,crit=stats.crit,critMultiplier=1.5,travelMs=math.floor(encounter.distanceYards*1000/lance.speed),
                costs={mana=mechanic.powers[1].cost},gains={},costTiming="completion",
                selfAuraDamage={id="fingersOfFrost",multiplier=lance.frozenMultiplier},
                spendAuraAfterCast={id="fingersOfFrost",delayMs=10},
                proc={trigger="hit",chance=chillProc.chance,icdMs=0,action="wintersChill",phase="castResult",
                    requiresSelfAura="fingersOfFrost"}}
            profile.pickAtHardcastEnd=true
            table.insert(profile.upstreamAPL.priorityList,2,{action={condition={['and']={vals={
                {cmp={op="OpEq",lhs={auraNumStacks={auraId={spellId=fingers.auraId}}},rhs={const={val="1"}}}},
                {spellIsCasting={spellId={spellId=id}}},
            }}},castSpell={spellId={spellId=lanceId}}}})
            profile.context.unknownServerEffects={1238153,1238154}
            for _,talent in ipairs(talents.unresolved) do
                if talent.field=="coldSnap" then
                    local snapId=ns.SpellModel.learnedRank(snapshot,{12472})
                    if not snapId then return nil,"cold_snap_not_learned" end
                    profile.actions[6]={id="coldSnap",spellId=snapId,kind="utility",castMs=0,gcdMs=0,
                        cooldownMs=ns.SpellMechanicData.frost.coldSnapCooldownMs,min=0,max=0,
                        hit=1,crit=0,critMultiplier=1,costs={},gains={},resetCooldowns={"cone","iceLance"}}
                    table.insert(profile.upstreamAPL.priorityList,1,{action={condition={cmp={op="OpGe",
                        lhs={spellTimeToReady={spellId={spellId=cone.spellId}}},rhs={const={val="7"}}}},
                        castSpell={spellId={spellId=snapId}}}})
                end
            end
        end
    end
    if blinkOpener then
        local blinkId=ns.SpellModel.learnedRank(snapshot,{1953})
        if not blinkId then return nil,"blink_not_learned" end
        local barrierId=ns.SpellModel.learnedRank(snapshot,{13033})
        local barrierTalent
        for _,talent in ipairs(talents.unresolved) do if talent.field=="iceBarrier" then barrierTalent=true end end
        if not barrierId or not barrierTalent then return nil,"ice_barrier_not_learned" end
        local blink=ns.SpellMechanicData.frost.blink
        if encounter.distanceYards~=28 or id~=10181 then return nil,"unsupported_blink_opener" end
        profile.distanceYards=encounter.distanceYards
        local bolt,cone,lance=profile.actions[1],profile.actions[2],profile.actions[5]
        bolt.travelMs=nil;bolt.projectileYardsPerSecond=28
        lance.travelMs=nil;lance.projectileYardsPerSecond=ns.SpellMechanicData.frost.iceLance.speed
        cone.maxRangeYards=ns.SpellMechanicData.frost.cone.range
        for _,action in ipairs({bolt,cone,lance}) do
            action.directVariance=ns.SpellMechanicData.frost.directVariance[action.spellId]
        end
        profile.actions[#profile.actions+1]={id="blink",spellId=blinkId,kind="utility",castMs=0,gcdMs=blink.gcdMs,
            cooldownMs=blink.cooldownMs,min=0,max=0,hit=1,crit=0,critMultiplier=1,
            costs={mana=math.floor(stats.baseMana*blink.baseManaPct/100+.5)},gains={},
            movement={leapYards=blink.leapYards,durationMs=blink.durationMs},
            aura={id="blink",spellId=blinkId,durationMs=blink.durationMs,maxStacks=1,stacks=1}}
        local barrier=ns.SpellMechanicData.frost.barrier
        local barrierMultiplier=barrier.damageMultiplier
        local shield={id="iceBarrier",spellId=barrierId,kind="utility",castMs=0,gcdMs=barrier.gcdMs,
            cooldownMs=barrier.cooldownMs,min=0,max=0,hit=1,crit=0,critMultiplier=1,costs={mana=barrier.mana},gains={},
            aura={id="iceBarrier",spellId=1326891,aliasSpellId=barrierId,durationMs=barrier.durationMs,maxStacks=1,stacks=1,
                damageMultiplier={[id]=barrierMultiplier,[cone.spellId]=barrierMultiplier,[lance.spellId]=barrierMultiplier}}}
            profile.actions[#profile.actions+1]=shield
        if profile.actions[6].id=="coldSnap" then table.insert(profile.actions[6].resetCooldowns,"iceBarrier") end
        local function beforePull(value) return {math={op="OpMul",lhs=value,rhs={const={val="-1"}}}} end
        local boltRef={spellId={spellId=id}}
        local blinkRef={spellId={spellId=blinkId}}
        local barrierRef={spellId={spellId=barrierId}}
        local boltStart={math={op="OpAdd",lhs={spellCastTime=boltRef},rhs={spellTravelTime=boltRef}}}
        profile.upstreamAPL.prepullActions={
            {action={castSpell=barrierRef},doAtValue=beforePull({math={op="OpAdd",lhs=boltStart,
                rhs={spellGcdHastedDuration=barrierRef}}})},
            {action={castSpell=boltRef},doAtValue=beforePull(boltStart)},
            {action={castSpell=blinkRef},doAtValue=beforePull({auraDuration={auraId={spellId=blinkId}}})}}
        table.insert(profile.upstreamAPL.priorityList,#profile.upstreamAPL.priorityList,{action={castSpell=barrierRef,
            condition={cmp={op="OpLe",lhs={auraRemainingTime={auraId={spellId=1326891}}},rhs={const={val="3"}}}}}})
        local evocationId=ns.SpellModel.learnedRank(snapshot,{12051})
        if not evocationId then return nil,"evocation_not_learned" end
        local evocation=ns.SpellMechanicData.frost.evocation
        profile.actions[#profile.actions+1]={id="evocation",spellId=evocationId,kind="utility",castMs=0,gcdMs=evocation.gcdMs,
            cooldownMs=evocation.cooldownMs,min=0,max=0,hit=1,crit=0,critMultiplier=1,costs={},gains={},
            channel={intervalMs=evocation.intervalMs,ticks=evocation.durationMs/evocation.intervalMs,
                min=0,max=0,hit=1,crit=0,critMultiplier=1,manaRegenPerSecond=stats.idleRegen*evocation.multiplier}}
        table.insert(profile.upstreamAPL.priorityList,1,{action={condition={cmp={op="OpLe",lhs={currentManaPercent={}},
            rhs={const={val="5%"}}}},channelSpell={spellId={spellId=evocationId},
            interruptIf={cmp={op="OpGe",lhs={currentManaPercent={}},rhs={const={val="99%"}}}}}}})
        profile.autocastManaGems=true
        local previous
        for _,gem in ipairs(ns.SpellMechanicData.frost.manaGems) do
            local gemId="manaGem"..gem.item
            profile.actions[#profile.actions+1]={id=gemId,itemId=gem.item,kind="utility",castMs=0,gcdMs=0,
                cooldownMs=120000,min=0,max=0,hit=1,crit=0,critMultiplier=1,costs={},gains={},
                sharedCooldown={id="mana_gem",durationMs=120000},oneUse=true,requiresUsed=previous,
                manaRestore={min=gem.min,max=gem.max}}
            previous=gemId
        end
        table.insert(profile.upstreamAPL.priorityList,2,{action={condition={auraIsActive={
            auraId={spellId=400669},includeReactionTime=true}},autocastOtherCooldowns={}}})
        local blizzard
        if area then
            local blizzardId=ns.SpellModel.learnedRank(snapshot,{10187})
            if not blizzardId or not profile.actions[6].resetCooldowns then return nil,"aoe_spell_not_learned" end
            profile.targetCount=encounter.targetCount
            profile.clusteredBossTargets=true
            profile.context.targetCount=encounter.targetCount
            cone.areaDamage=true
            local spell=ns.SpellMechanicData.frost.blizzard
            local tick=spell.base+stats.spellPower*spell.coefficient
            blizzard={id="blizzard",spellId=blizzardId,modifierProvenance=stats.provenance,kind="damage",schoolMask=16,
                spellPowerCoefficient=0,castMs=0,gcdMs=spell.gcdMs,cooldownMs=0,min=0,max=0,hit=stats.hit,crit=stats.crit,
                critMultiplier=1.5,costs={mana=spell.mana},gains={},maxRangeYards=spell.range,areaDamage=true,tickOnly=true,
                channel={spellId=1279949,schoolMask=16,intervalMs=spell.intervalMs,ticks=spell.durationMs/spell.intervalMs,
                    min=tick,max=tick,hit=stats.hit,crit=stats.crit,critMultiplier=1.5,
                    spellPowerCoefficient=spell.coefficient,powerTiming="dynamic"}}
            shield.aura.damageMultiplier[blizzardId]=barrierMultiplier
            profile.actions[#profile.actions+1]=blizzard
        end
        for _,talent in ipairs(talents.unresolved) do
            if talent.field=="arcaneConcentration" then
                local chance,icdMs=bindClearcasting(profile,talent,{bolt,cone,lance})
                if blizzard then
                    blizzard.freeManaAura="clearcasting"
                    blizzard.procs=blizzard.procs or {}
                    table.insert(blizzard.procs,{trigger="hit",chance=chance,icdMs=icdMs,action="clearcasting",
                        group="mage_clearcast",phase="channelStart",oncePerTimestamp=true})
                end
            elseif talent.field=="improvedBlizzard" and blizzard then
                blizzard.procs=blizzard.procs or {}
                table.insert(blizzard.procs,{trigger="hit",chance=bolt.procs[2].chance,icdMs=0,action="fingersOfFrost"})
            end
        end
        profile.context.noIncomingDamage=true
        if encounter.oracleRotation then
            profile.upstreamAPL=encounter.oracleRotation
            profile.context.oracleFrostMatrix=true
        end
    end
    local prepared=ns.CombatKernel.prepare(profile)
    if not prepared.talentCoverage.effectsComplete then return nil,"unresolved_reference_talents",prepared.talentCoverage end
    return prepared
end

function M.build(snapshot,stats,encounter)
    return buildProfile(snapshot,stats,encounter,false)
end

local fireBlastRanks={2136,2137,2138,8412,8413,10197,10199}
local function fireBlast(snapshot,stats,hit)
    local id,reason=ns.SpellModel.learnedRank(snapshot,fireBlastRanks)
    if not id then return nil,reason end
    local fire=stats.schools[3]
    local raw=ns.DirectSpellData[id]
    local mechanic=ns.SpellMechanicData.spells[id]
    if not fire or not bounded(fire.power,0,1e6) or not bounded(fire.critPct,0,100) then
        return nil,"unsupported_fire_stats"
    end
    local direct=ns.SpellModel.direct(id,stats.level,fire.power,stats.attackPower)
    if not direct or raw[10]~=0 or raw[13]~=1 or not mechanic or mechanic.categoryCooldownMs~=8000 then
        return nil,"unsupported_fire_blast_rank"
    end
    local captured
    for _,entry in pairs(snapshot.spellbook.entries) do
        if entry.id==id and entry.passive==false then
            if captured then return nil,"ambiguous_leveling_spell" end
            captured=entry
        end
    end
    local costs=captured and captured.costs
    if not captured or captured.castTimeMs~=0 or captured.costStatus~="captured" or type(costs)~="table" then
        return nil,"missing_leveling_spell_timing"
    end
    local key,cost=next(costs)
    if type(cost)~="table" or cost.type~=0 or not bounded(cost.cost,0,1e6) or next(costs,key)
        or (cost.minCost~=nil and cost.minCost~=0 and cost.minCost~=cost.cost) then
        return nil,"unsupported_leveling_cost"
    end
    return {id="fireBlast",spellId=id,kind="damage",modifierProvenance=stats.provenance,schoolMask=raw[1],
        spellPowerCoefficient=direct.spellPowerCoefficient,
        castMs=0,gcdMs=raw[11],cooldownMs=mechanic.categoryCooldownMs,min=direct.mean,max=direct.mean,
        directVariance=raw[9],hit=hit,crit=fire.critPct/100,critMultiplier=1.5,
        costTiming="completion",costs={mana=cost.cost},gains={}}
end

local function buildLeveling(snapshot,delta,adaptive,intellectCrit)
    local stats,reason
    if delta then stats,reason=ns.CharacterStats.projectObserved(snapshot,delta,intellectCrit)
    else stats,reason=ns.CharacterStats.observe(snapshot) end
    if not stats then return nil,reason end
    if stats.class~="MAGE" then return nil,"unsupported_class" end
    local talents=ns.TalentResolver.inspect(snapshot)
    if not talents.mappingComplete then return nil,"incomplete_talents" end
    local ranks
    ranks,reason=ns.SpellModel.bindRanks(snapshot,{{id="frostbolt",ranks=frostboltRanks}})
    if not ranks then return nil,reason end
    local id=ranks[1].spellId
    local spell
    for _,entry in pairs(snapshot.spellbook.entries) do
        if entry.id==id and entry.passive==false then
            if spell then return nil,"ambiguous_leveling_spell" end
            spell=entry
        end
    end
    local mana=stats.resources["0"]
    local frost=stats.schools[5]
    if not mana or not bounded(mana.maximum,1,1e6) or not frost or not bounded(frost.power,0,1e6)
        or not bounded(frost.critPct,0,100) or not bounded(stats.spellHitPct,-100,100)
        or not bounded(stats.castingManaPerSecond,0,1e5) or not bounded(stats.idleManaPerSecond,0,1e5)
        or stats.hastePct~=0 then return nil,"unsupported_leveling_stats" end
    if not spell or not bounded(spell.castTimeMs,1,60000) or spell.castTimeMs%1~=0
        or spell.costStatus~="captured" or type(spell.costs)~="table" then return nil,"missing_leveling_spell_timing" end
    local costKey,cost=next(spell.costs)
    if type(cost)~="table" or cost.type~=0 or not bounded(cost.cost,0,1e6)
        or (cost.minCost~=nil and cost.minCost~=0 and cost.minCost~=cost.cost) then
        return nil,"unsupported_leveling_cost"
    end
    if next(spell.costs,costKey) then return nil,"unsupported_leveling_cost" end
    local direct=ns.SpellModel.direct(id,stats.level,frost.power,stats.attackPower)
    if not direct then return nil,"unsupported_direct_effect" end
    local raw=ns.DirectSpellData[id]
    local miss=ns.MagicOutcome.baseMiss(stats.level,stats.level)
    local profile={source="synthetic",durationMs=15000,targetCount=1,
        context={scope="partial_leveling_frostbolt",class=stats.class,race=stats.race,level=stats.level,
            targetLevel=stats.level,distanceYards=20,statsProvenance=stats.provenance,
            noIncomingDamage=true,startsWithoutCombatAuras=true,ignoresThreat=true,rootImmuneTarget=true,
            hasObservedSpellHit=stats.hasObservedSpellHit,fixedCastRangeYards=30,
            singleTargetWithoutRadius=true,stationaryGeometry=true,ignoresChillSlow=true,noInterrupts=true},
        resources={mana={model="mana_five_second",max=mana.maximum,initial=mana.maximum,
            castingPerSecond=stats.castingManaPerSecond,idlePerSecond=stats.idleManaPerSecond}},
        actions={{id="frostbolt",spellId=id,kind="damage",modifierProvenance=stats.provenance,
            schoolMask=raw[1],castMs=spell.castTimeMs,gcdMs=raw[11],cooldownMs=raw[12],
            min=direct.mean,max=direct.mean,directVariance=raw[9],travelMs=math.floor(20000/28),
            hit=math.max(0,math.min(1,1-miss+stats.spellHitPct/100)),crit=frost.critPct/100,critMultiplier=1.5,
            costTiming="completion",costs={mana=cost.cost},gains={}}},apl={{action="frostbolt"}}}
    local ranksByTalent={}
    for _,talent in ipairs(talents.unresolved) do ranksByTalent[talent.field]=talent.rank end
    if ranksByTalent.wintersChill then
        local proc,aura=winterBinding(ranksByTalent.wintersChill)
        profile.actions[1].proc=proc
        profile.actions[#profile.actions+1]=aura
    end
    if ranksByTalent.fingersOfFrost then
        local proc,aura=fingersBinding(ranksByTalent.fingersOfFrost)
        attachFingers(profile.actions[1],proc,ranksByTalent.frostbite)
        profile.actions[#profile.actions+1]=aura
    end
    local damagingActions={profile.actions[1]}
    if adaptive then
        local blast
        blast,reason=fireBlast(snapshot,stats,profile.actions[1].hit)
        if not blast then return nil,reason end
        if blast.costs.mana>mana.maximum then return nil,"fire_blast_exceeds_mana_pool" end
        profile.context.scope="partial_leveling_frostbolt_fire_blast"
        profile.actions[#profile.actions+1]=blast
        damagingActions[#damagingActions+1]=blast
        table.insert(profile.apl,1,{action=blast.id})
    end
    for _,talent in ipairs(talents.unresolved) do
        if talent.field=="arcaneConcentration" then bindClearcasting(profile,talent,damagingActions) end
    end
    ns.TalentEffects.apply(profile,snapshot,true)
    local pending,seen={},{}
    for _,effect in ipairs(profile.talentCoverage.unresolved) do
        local field=effect.field or tostring(effect.definitionId)
        if not seen[field] then pending[#pending+1]=field;seen[field]=true end
    end
    table.sort(pending)
    if #pending>0 then return nil,"unsupported_leveling_talent",table.concat(pending,", "),profile.talentCoverage end
    return profile
end

function M.buildLeveling(snapshot,delta)
    return buildLeveling(snapshot,delta,false)
end

function M.buildLevelingPair(snapshot,delta,intellectCrit)
    local fallbackReason
    for _,adaptive in ipairs({true,false}) do
        local baseline,reason,detail=buildLeveling(snapshot,nil,adaptive)
        if baseline then
            local alternative,reason=buildLeveling(snapshot,delta,adaptive,intellectCrit)
            if not alternative then return nil,reason end
            return baseline,alternative,fallbackReason
        end
        fallbackReason=detail or reason
    end
    return nil,fallbackReason
end

function M.formatLeveling(snapshot)
    local heading="FROSTBOLT | PARTIAL EXPERIMENT"
    local profile,reason,detail=M.buildLeveling(snapshot)
    if not profile then return heading.."\nUnsupported: "..reason..(detail and (" ("..detail..")") or "") end
    local ok,result=pcall(ns.CombatKernel.simulate,profile,12345)
    if not ok then return heading.."\nUnsupported: simulation error" end
    local casts=result.actions.frostbolt and result.actions.frostbolt.casts or 0
    return heading..string.format("\n15 s | same-level stationary, root-immune target | 20 yd\nRank spell %d | %d casts (one trial)\n"
        .."No incoming damage, threat, active combat auras or shield casts.\n"
        .."Only modeled Frostbolt effects; no slow, resistance or other casts. No character DPS.",
        profile.actions[1].spellId,casts)
end

function M.buildCapturePair(snapshot,bag,slot,encounter)
    local character=type(snapshot)=="table" and snapshot.character
    if not ns.CharacterStats.supports(character) then
        return nil,"unsupported_reference_identity"
    end
    if type(encounter)~="table" then return nil,"invalid_reference_encounter" end
    if encounter.oracleRotation and (character.race~="Human" or encounter.frostPolicy~="frost_movement_reference") then
        return nil,"unsupported_oracle_frost_identity"
    end
    if character.race=="Dwarf" and (encounter.mobType~="Humanoid" or encounter.oracleRotation) then
        return nil,"unsupported_dwarf_encounter"
    end
    local buffs,buffError=ns.BuffModel.resolve(snapshot,encounter.buffPolicy,encounter.externalBuffs)
    if not buffs then return nil,buffError end
    if encounter.frostPolicy~=nil and encounter.frostPolicy~="winter_chill_reference"
        and encounter.frostPolicy~="winter_chill_fingers_reference"
        and encounter.frostPolicy~="ice_lance_oracle_reference" and encounter.frostPolicy~="frost_movement_reference" then
        return nil,"unsupported_frost_policy" end
    local miss=ns.MagicOutcome.baseMiss(character.level,encounter.targetLevel)
    if not miss then return nil,"invalid_reference_encounter" end
    local before,after=ns.EquipmentModel.resolvePair(snapshot,bag,slot)
    if not before then return nil,after end
    local function build(equipment)
        local stats,statLayers=ns.CharacterStats.derive(character,equipment,miss,buffs)
        local profile,reason,coverage=buildProfile(snapshot,stats,encounter,encounter.frostPolicy~=nil)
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