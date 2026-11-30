local _,ns=...
local M={}
ns.TalentEffects=M
local handlers={MAGE={improvedFrostbolt=true,iceShards=true,frostChanneling=true,
    improvedFrostNova=true,improvedConeOfCold=true,accelerant=true,incineration=true,
    improvedFireBlast=true,improvedFlamestrike=true,criticalMass=true,arcaneImpact=true,
    arcaneInstability=true,precision=true,arcaneMind=true},
    WARLOCK={improvedCorruption=true,shadowMastery=true,bane=true},PRIEST={shadowFocus=true,divineFury=true},
    DRUID={starlightWrath=true},SHAMAN={convection=true},HUNTER={efficiency=true},PALADIN={benediction=true}}
local flat={[7]="crit",[10]="castMs",[11]="cooldownMs",[16]="hit"}
local percent={[0]="direct",[14]="cost",[15]="critBonus",[22]="periodic"}
local function intersects(left,right)
    while left>0 and right>0 do
        if left%2==1 and right%2==1 then return true end
        left=math.floor(left/2);right=math.floor(right/2)
    end
    return false
end
local function matches(effect,spellId)
    local spell=ns.SpellMechanicData.spells[spellId]
    if not spell or effect.flags.family~=spell.flags.family then return false end
    for index=1,4 do
        if intersects(effect.flags.mask[index],spell.flags.mask[index]) then return true end
    end
    return false
end
local function operation(effect)
    if effect.type~="E_APPLY_AURA" then return nil end
    if effect.aura=="A_ADD_FLAT_MODIFIER" then return flat[effect.misc] end
    if effect.aura=="A_ADD_PCT_MODIFIER" then return percent[effect.misc] end
    if effect.aura=="A_MOD_CRIT_PCT" then return "globalCrit" end
    if effect.aura=="A_MOD_SPELL_HIT_CHANCE" then return "globalHit" end
end
    local categories={direct="direct_damage",periodic="periodic_damage",crit="critical_chance",globalCrit="critical_chance",
        critBonus="critical_multiplier",hit="hit_chance",globalHit="hit_chance",castMs="cast_or_channel_time",
        cooldownMs="ability_interaction",cost="resources_and_costs"}
    local auraCategories={A_MOD_INCREASE_SPEED="movement",A_MOD_DECREASE_SPEED="control",A_MOD_ROOT="control",
        A_MOD_STUN="control",A_MOD_FEAR="control",A_MOD_CONFUSE="control",A_MOD_SILENCE="control",
        A_SCHOOL_ABSORB="survival",A_SCHOOL_IMMUNITY="survival",A_MOD_DAMAGE_PERCENT_TAKEN="survival",
        A_MOD_MANA_REGEN_INTERRUPT="resources_and_costs",A_PERIODIC_ENERGIZE="resources_and_costs",
        A_PROC_TRIGGER_SPELL="conditional_proc",A_PROC_TRIGGER_DAMAGE="conditional_proc",
        A_PERIODIC_DAMAGE="periodic_damage",A_MOD_DAMAGE_PERCENT_DONE="direct_and_periodic_damage",
        A_MOD_SPELL_HASTE="cast_or_channel_time",A_MOD_THREAT="threat"}

    function M.classify(effect)
        local kind=operation(effect)
        if kind then return categories[kind],kind end
        if effect.id==688063 or effect.id==688064 then return "control" end
        if effect.type=="E_APPLY_AURA" then
            if effect.aura=="A_ADD_PCT_MODIFIER" or effect.aura=="A_ADD_FLAT_MODIFIER" then
                if effect.misc==5 or effect.misc==6 then return "range_or_radius" end
                if effect.misc==2 then return "threat" end
                if effect.misc==9 then return "cast_pushback" end
                if effect.misc==1 or effect.misc==3 or effect.misc==4 or effect.misc==8 or effect.misc==12
                    or effect.misc==17 then return "ability_interaction" end
            end
            return auraCategories[effect.aura] or "specific_logic"
        end
        if effect.type=="E_SCHOOL_DAMAGE" then return "direct_damage" end
        if effect.type=="E_ENERGIZE" or effect.type=="E_POWER_DRAIN" then return "resources_and_costs" end
        if effect.type=="E_LEAP" or effect.type=="E_CHARGE" or effect.type=="E_KNOCK_BACK" then return "movement" end
        if effect.type=="E_TRIGGER_SPELL" or effect.type=="E_LEARN_SPELL" then return "ability_interaction" end
        return "specific_logic"
    end

    function M.inventory()
        local rows={}
        for class,data in pairs(ns.TalentData.classes) do
            for id,definition in pairs(data.definitions) do
                local effects={}
                for _,source in ipairs(ns.SpellMechanicData.talents[definition.spellId] or {}) do
                    local category,kind=M.classify(source)
                    effects[#effects+1]={id=source.id,category=category,operation=kind,
                        dispatch=(kind and handlers[class] and handlers[class][definition.field]) and "static_handler" or "specific_logic"}
                end
                rows[#rows+1]={class=class,definitionId=id,field=definition.field,spellId=definition.spellId,
                    effects=effects,sourceStatus=#effects>0 and "present" or "missing"}
            end
        end
        table.sort(rows,function(left,right)
            if left.class==right.class then return left.definitionId<right.definitionId end
            return left.class<right.class
        end)
        return rows
    end

    local function effectExclusion(effect,category,profile,rank)
        local context=profile.context
        if not context then return end
        if category=="threat" and context.ignoresThreat then return "no_threat_model" end
        if category=="cast_pushback" and context.noIncomingDamage and context.noInterrupts then return "no_cast_pushback" end
        if category=="range_or_radius" and effect.misc==5 and context.fixedCastRangeYards
            and context.distanceYards and context.distanceYards<=context.fixedCastRangeYards and context.stationaryGeometry
            and effect.values[rank] and effect.values[rank]>=0 then return "already_in_fixed_cast_range" end
        if category=="range_or_radius" and effect.misc==6 and context.singleTargetWithoutRadius
            and profile.targetCount==1 then
            for _,action in ipairs(profile.actions) do
                if action.areaDamage or action.movement then return end
            end
            return "no_radius_dependent_action"
        end
        if context.ignoresChillSlow and (effect.id==688063 or effect.id==688064) then
            return "chill_slow_not_used_by_encounter"
        end
    end
    local function noMatchingSpell(effect,profile)
        local flags=effect.flags
        if not flags or flags.family==0 or not (flags.mask[1]>0 or flags.mask[2]>0 or flags.mask[3]>0 or flags.mask[4]>0) then
            return false
        end
        for _,action in ipairs(profile.actions) do
            if not (action.kind=="utility" and action.triggeredOnly and not action.spellId) then
                if not ns.SpellMechanicData.spells[action.spellId] or matches(effect,action.spellId) then return false end
                local periodic=action.periodic or action.channel
                if periodic and (not ns.SpellMechanicData.spells[periodic.spellId] or matches(effect,periodic.spellId)) then return false end
            end
        end
        return true
    end
    local function levelingExclusion(profile,talent)
    local context=profile.context
    if not context or (context.scope~="partial_leveling_frostbolt" and context.scope~="partial_leveling_frostbolt_fire_blast")
        or not context.noIncomingDamage
        or not context.startsWithoutCombatAuras then return end
    if talent.field=="iceBarrier" then
        for _,action in ipairs(profile.actions) do
            if action.id~="frostbolt" and action.id~="fireBlast" and not action.triggeredOnly then return end
        end
        return "barrier_not_cast_and_no_incoming_damage"
    end
    if context.scope~="partial_leveling_frostbolt" then return end
    for _,action in ipairs(profile.actions) do
        if action.id~="frostbolt" and not action.triggeredOnly then return end
    end
    if talent.field=="ignite" then
        for _,action in ipairs(profile.actions) do
            if action.kind~="utility" and (not action.schoolMask or intersects(action.schoolMask,4)) then return end
        end
        return "no_fire_damage"
    end
    if context.rootImmuneTarget and (talent.field=="frostbite" or talent.field=="shatter") then
        for _,action in ipairs(profile.actions) do
            if action.id=="fingersOfFrost" then return end
        end
        return "no_freeze_or_fingers_of_frost"
    end
    if ({iceBlock=true,coldSnap=true,iceLance=true,improvedBlizzard=true,wandSpecialization=true,
        arcaneResilience=true,magicAbsorption=true})[talent.field] then return "outside_fixed_frostbolt_encounter" end
end
local function boundProc(actions,actionId,auraSpellId,phase)
    local bolt,aura
    for _,action in ipairs(actions) do
        if action.id=="frostbolt" then bolt=action end
        if action.id==actionId then aura=action.triggeredOnly and action.aura end
    end
    if not bolt or not aura or aura.spellId~=auraSpellId then return false end
    for _,proc in ipairs(bolt.procs or {bolt.proc}) do
        if proc.action==actionId and (not phase or proc.phase==phase) and (aura.target or bolt.freeManaAura==aura.id
            or (bolt.spendAuraAfterCast and bolt.spendAuraAfterCast.id==aura.id)) then return true end
    end
    return false
end
function M.apply(profile,snapshot,observed)
    local mapping=ns.TalentResolver.inspect(snapshot)
    assert(mapping.mappingComplete,"cannot apply incomplete talent capture")
    local coverage={revision=ns.SpellMechanicData.revision,applied={},observed={},unresolved={},excluded={},combatComplete=false,
        specialization=mapping.specialization}
    local classHandlers=handlers[snapshot.character.class] or {}
    for _,action in ipairs(profile.actions) do
        if action.kind~="utility" then
            local provenance=observed and "client_effective_observation" or "base_without_talents"
            assert(action.modifierProvenance==provenance,"talent input provenance mismatch")
        assert(ns.SpellMechanicData.spells[action.spellId],"unknown action spell metadata")
        if action.periodic or action.channel then
            assert(not action.channel or (profile.clusteredBossTargets and action.tickOnly),
                "talent-modified channels require separate missile metadata")
            assert(ns.SpellMechanicData.spells[(action.periodic or action.channel).spellId],"missing periodic spell metadata")
        end
        end
    end
    for _,talent in ipairs(mapping.unresolved) do
        local context=not observed and profile.context
        local effects=ns.SpellMechanicData.talents[talent.spellId]
        local exclusion=observed and levelingExclusion(profile,talent)
        if exclusion then
            coverage.excluded[#coverage.excluded+1]={definitionId=talent.definitionId,rank=talent.rank,reason=exclusion}
        elseif observed and talent.field=="wintersChill" and boundProc(profile.actions,"wintersChill",12579) then
            coverage.applied[#coverage.applied+1]={definitionId=talent.definitionId,rank=talent.rank,operation="wintersChillReference"}
        elseif observed and talent.field=="fingersOfFrost" and boundProc(profile.actions,"fingersOfFrost",400669) then
            coverage.applied[#coverage.applied+1]={definitionId=talent.definitionId,rank=talent.rank,operation="fingersReference"}
        elseif observed and talent.field=="frostbite" and profile.context and profile.context.rootImmuneTarget
            and boundProc(profile.actions,"fingersOfFrost",400669,"castResult") then
            coverage.applied[#coverage.applied+1]={definitionId=talent.definitionId,rank=talent.rank,operation="frostbiteFingersGrant"}
        elseif observed and talent.field=="arcaneConcentration" and boundProc(profile.actions,"clearcasting",12536) then
            coverage.applied[#coverage.applied+1]={definitionId=talent.definitionId,rank=talent.rank,operation="clearcastingReference"}
        elseif observed and talent.field=="arcaneMeditation" and profile.resources.mana.model=="mana_five_second" then
            coverage.observed[#coverage.observed+1]={definitionId=talent.definitionId,rank=talent.rank,operation="castingManaRegen"}
        elseif talent.field=="wintersChill" and snapshot.character.class=="MAGE" and context
            and (context.scope=="frostbolt_cone_reference" or context.scope=="frostbolt_cone_fingers_reference") then
            local bolt,cone,chill=profile.actions[1],profile.actions[2],profile.actions[3]
            local proc=bolt.proc or (bolt.procs and bolt.procs[1])
            assert(bolt.id=="frostbolt" and proc and proc.action=="wintersChill"
                and cone and cone.spellId==10161 and cone.targetStackDamage and cone.targetStackDamage.id=="wintersChill"
                and chill and chill.id=="wintersChill" and chill.aura and chill.aura.spellId==12579,
                "incomplete Winter's Chill reference binding")
            coverage.applied[#coverage.applied+1]={definitionId=talent.definitionId,rank=talent.rank,operation="wintersChillReference"}
        elseif talent.field=="fingersOfFrost" and snapshot.character.class=="MAGE" and context
            and profile.context.scope=="frostbolt_cone_fingers_reference" then
            local bolt,cone,fingers=profile.actions[1],profile.actions[2],profile.actions[4]
            assert(bolt.procs and bolt.procs[2] and bolt.procs[2].action=="fingersOfFrost"
                and (cone.proc or (cone.procs and cone.procs[1])).action=="fingersOfFrost" and fingers.aura.spellId==400669
                and bolt.spendAuraAfterCast.id==fingers.aura.id and cone.spendAuraAfterCast.id==fingers.aura.id,
                "incomplete Fingers of Frost reference binding")
            coverage.applied[#coverage.applied+1]={definitionId=talent.definitionId,rank=talent.rank,operation="fingersReference"}
        elseif talent.field=="shatter" and snapshot.character.class=="MAGE" and
            ((context and context.scope=="frostbolt_cone_fingers_reference") or
            (observed and boundProc(profile.actions,"fingersOfFrost",400669))) then
            local bonus=ns.SpellMechanicData.talents[talent.spellId][1].values[talent.rank]/100
            for _,action in ipairs(profile.actions) do
                if action.spendAuraAfterCast and action.spendAuraAfterCast.id=="fingersOfFrost" then
                    action.selfAuraDamage=action.selfAuraDamage or {id="fingersOfFrost",multiplier=1}
                    action.selfAuraDamage.critBonus=bonus
                end
            end
            coverage.applied[#coverage.applied+1]={definitionId=talent.definitionId,rank=talent.rank,operation="shatterReference"}
        elseif talent.field=="iceLance" and snapshot.character.class=="MAGE" and profile.context
            and profile.context.scope=="frostbolt_cone_fingers_reference" and profile.actions[5]
            and profile.actions[5].spellId==1240047 then
            coverage.applied[#coverage.applied+1]={definitionId=talent.definitionId,rank=talent.rank,operation="iceLanceUnlock"}
        elseif talent.field=="coldSnap" and snapshot.character.class=="MAGE" and profile.context
            and profile.context.scope=="frostbolt_cone_fingers_reference" and profile.actions[6]
            and profile.actions[6].spellId==12472 and profile.actions[6].resetCooldowns then
            coverage.applied[#coverage.applied+1]={definitionId=talent.definitionId,rank=talent.rank,operation="coldSnapReference"}
        elseif talent.field=="iceBarrier" and context and context.scope=="frostbolt_cone_fingers_reference" then
            local bound
            for _,action in ipairs(profile.actions) do
                if action.id=="iceBarrier" and action.spellId==13033 and action.aura and action.aura.spellId==1326891 then bound=true end
            end
            local destination=bound and coverage.applied or coverage.unresolved
            destination[#destination+1]={definitionId=talent.definitionId,rank=talent.rank,
                operation=bound and "iceBarrierReference" or nil,reason=not bound and "handler_missing" or nil}
        elseif talent.field=="arcaneMeditation" and context and context.noIncomingDamage then
            local effect=ns.SpellMechanicData.talents[talent.spellId][1]
            assert(effect.aura=="A_MOD_MANA_REGEN_INTERRUPT","unexpected Meditation effect")
            profile.resources.mana.castingPerSecond=profile.resources.mana.idlePerSecond*effect.values[talent.rank]/100
            coverage.applied[#coverage.applied+1]={definitionId=talent.definitionId,rank=talent.rank,operation="spiritRegenWhileCasting"}
        elseif talent.field=="arcaneConcentration" and context and context.noIncomingDamage
            and profile.actions[1].freeManaAura=="clearcasting" then
            coverage.applied[#coverage.applied+1]={definitionId=talent.definitionId,rank=talent.rank,operation="clearcastingReference"}
        elseif talent.field=="arcaneSubtlety" and ((context and context.noIncomingDamage) or
            (observed and profile.context and profile.context.ignoresThreat)) then
            local effect=ns.SpellMechanicData.talents[talent.spellId][2]
            assert(effect.aura=="A_MOD_TARGET_RESISTANCE" and effect.misc==126,"unexpected Arcane Subtlety effect")
            local piercing=-effect.values[talent.rank]
            local share=piercing/(piercing+8*snapshot.character.level+19)
            for _,action in ipairs(profile.actions) do
                if action.schoolMask==16 and action.kind=="damage" and share>=.01 then action.pierceShare=share end
            end
            coverage.applied[#coverage.applied+1]={definitionId=talent.definitionId,rank=talent.rank,operation="zeroResistSpellPiercing"}
        elseif not observed and profile.context and profile.context.noIncomingDamage and ({wandSpecialization=true,arcaneResilience=true,
            magicAbsorption=true,arcaneGeometry=true,iceBlock=true,improvedBlizzard=true,
            arcticReach=true})[talent.field] then
            coverage.excluded[#coverage.excluded+1]={definitionId=talent.definitionId,rank=talent.rank,reason="outside_fixed_frost_encounter"}
        elseif not effects then coverage.unresolved[#coverage.unresolved+1]={definitionId=talent.definitionId,field=talent.field,reason="handler_missing"}
        else
            for _,effect in ipairs(effects) do
                local category,classified=M.classify(effect)
                local kind=classHandlers[talent.field] and classified
                local excluded=observed and effectExclusion(effect,category,profile,talent.rank)
                local value=effect.values[talent.rank]
                local scoped=observed and kind and effect.flags.family>0 and (effect.flags.mask[1]>0 or effect.flags.mask[2]>0
                    or effect.flags.mask[3]>0 or effect.flags.mask[4]>0) and kind~="globalCrit" and kind~="globalHit"
                if observed and not excluded and classified and classified~="globalCrit" and classified~="globalHit"
                    and noMatchingSpell(effect,profile) then excluded="no_matching_action" end
                if excluded then
                    coverage.excluded[#coverage.excluded+1]={definitionId=talent.definitionId,effectId=effect.id,category=category,reason=excluded}
                elseif observed and kind=="globalHit" and value~=nil and profile.context and profile.context.hasObservedSpellHit then
                    coverage.observed[#coverage.observed+1]={definitionId=talent.definitionId,effectId=effect.id,operation=kind}
                elseif not kind or value==nil or (observed and not scoped) then
                    coverage.unresolved[#coverage.unresolved+1]={definitionId=talent.definitionId,field=talent.field,effectId=effect.id,category=category,reason="effect_unimplemented"}
                elseif observed and (kind=="castMs" or kind=="cost") then
                    coverage.observed[#coverage.observed+1]={definitionId=talent.definitionId,effectId=effect.id,operation=kind}
                elseif observed and kind~="direct" and kind~="critBonus" then
                    coverage.unresolved[#coverage.unresolved+1]={definitionId=talent.definitionId,field=talent.field,effectId=effect.id,reason="effect_not_resolved_from_observation"}
                else
                    coverage.applied[#coverage.applied+1]={definitionId=talent.definitionId,effectId=effect.id,rank=talent.rank,operation=kind,value=value}
                    for _,action in ipairs(profile.actions) do
                        local matched=matches(effect,action.spellId)
                        if matched or kind=="globalCrit" or kind=="globalHit" then
                            if kind=="castMs" or kind=="cooldownMs" then action[kind]=math.max(0,action[kind]+value)
                            elseif kind=="crit" or kind=="globalCrit" then action.crit=action.crit+value/100
                            elseif kind=="hit" or kind=="globalHit" then action.hit=action.hit+value/100
                            elseif kind=="direct" then
                                local multiplier=1+value/100
                                action.min=action.min*multiplier;action.max=action.max*multiplier
                                if action.spellPowerCoefficient then action.spellPowerCoefficient=action.spellPowerCoefficient*multiplier end
                                local target=action.targetStackDamage
                                if target then
                                    target.basePerStack=target.basePerStack*multiplier
                                    target.powerCoefficientPerStack=target.powerCoefficientPerStack*multiplier
                                end
                            elseif kind=="cost" then
                                for key,cost in pairs(action.costs) do action.costs[key]=cost*math.max(0,1+value/100) end
                            elseif kind=="critBonus" then
                                action.talentCritBonus=(action.talentCritBonus or 0)+value/100
                            end
                        end
                        local periodic=action.periodic or action.channel
                        if periodic and (matches(effect,periodic.spellId) or kind=="globalCrit" or kind=="globalHit") then
                            if kind=="periodic" then
                                local multiplier=1+value/100
                                periodic.min=periodic.min*multiplier;periodic.max=periodic.max*multiplier
                                if periodic.spellPowerCoefficient then periodic.spellPowerCoefficient=periodic.spellPowerCoefficient*multiplier end
                            elseif kind=="crit" or kind=="globalCrit" then periodic.crit=periodic.crit+value/100
                            elseif kind=="globalHit" then periodic.hit=periodic.hit+value/100
                            elseif kind=="critBonus" then periodic.talentCritBonus=(periodic.talentCritBonus or 0)+value/100 end
                        end
                    end
                end
            end
        end
    end
    for _,action in ipairs(profile.actions) do
        for _,effect in ipairs({action,action.periodic or action.channel}) do
            effect.crit=math.min(1,math.max(0,effect.crit))
            effect.hit=math.min(1,math.max(0,effect.hit))
            effect.critMultiplier=1+(effect.critMultiplier-1)*(1+(effect.talentCritBonus or 0))
            effect.talentCritBonus=nil
        end
        action.modifierProvenance="pinned_talents_applied"
    end
    coverage.effectsComplete=#coverage.unresolved==0
    profile.talentCoverage=coverage
    table.sort(mapping.unresolved,function(left,right) return left.definitionId<right.definitionId end)
    profile.talentContext={class=snapshot.character.class,level=snapshot.character.level,talents=mapping.unresolved}
    profile.talentSnapshot=nil
    return coverage
end