local _,ns=...
local M={}
ns.TalentEffects=M
local handlers={MAGE={improvedFrostbolt=true,iceShards=true,frostChanneling=true,
    improvedFrostNova=true,improvedConeOfCold=true,accelerant=true,incineration=true,
    improvedFireBlast=true,improvedFlamestrike=true,criticalMass=true,arcaneImpact=true,
    arcaneInstability=true,precision=true,arcaneMind=true},
    WARLOCK={improvedCorruption=true,shadowMastery=true},PRIEST={shadowFocus=true}}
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
function M.apply(profile,snapshot)
    local mapping=ns.TalentResolver.inspect(snapshot)
    assert(mapping.mappingComplete,"cannot apply incomplete talent capture")
    local coverage={revision=ns.SpellMechanicData.revision,applied={},unresolved={},excluded={},combatComplete=false,
        specialization=mapping.specialization}
    local classHandlers=handlers[snapshot.character.class] or {}
    for _,action in ipairs(profile.actions) do
        if action.kind~="utility" then
        assert(action.modifierProvenance=="base_without_talents","talent application requires unmodified inputs")
        assert(ns.SpellMechanicData.spells[action.spellId],"unknown action spell metadata")
        if action.periodic or action.channel then
            assert(not action.channel or (profile.clusteredBossTargets and action.tickOnly),
                "talent-modified channels require separate missile metadata")
            assert(ns.SpellMechanicData.spells[(action.periodic or action.channel).spellId],"missing periodic spell metadata")
        end
        end
    end
    for _,talent in ipairs(mapping.unresolved) do
        local effects=classHandlers[talent.field] and ns.SpellMechanicData.talents[talent.spellId]
        if talent.field=="wintersChill" and snapshot.character.class=="MAGE" and profile.context
            and (profile.context.scope=="frostbolt_cone_reference" or profile.context.scope=="frostbolt_cone_fingers_reference") then
            local bolt,cone,chill=profile.actions[1],profile.actions[2],profile.actions[3]
            local proc=bolt.proc or (bolt.procs and bolt.procs[1])
            assert(bolt.id=="frostbolt" and proc and proc.action=="wintersChill"
                and cone and cone.spellId==10161 and cone.targetStackDamage and cone.targetStackDamage.id=="wintersChill"
                and chill and chill.id=="wintersChill" and chill.aura and chill.aura.spellId==12579,
                "incomplete Winter's Chill reference binding")
            coverage.applied[#coverage.applied+1]={definitionId=talent.definitionId,rank=talent.rank,operation="wintersChillReference"}
        elseif talent.field=="fingersOfFrost" and snapshot.character.class=="MAGE" and profile.context
            and profile.context.scope=="frostbolt_cone_fingers_reference" then
            local bolt,cone,fingers=profile.actions[1],profile.actions[2],profile.actions[4]
            assert(bolt.procs and bolt.procs[2] and bolt.procs[2].action=="fingersOfFrost"
                and (cone.proc or (cone.procs and cone.procs[1])).action=="fingersOfFrost" and fingers.aura.spellId==400669
                and bolt.spendAuraAfterCast.id==fingers.aura.id and cone.spendAuraAfterCast.id==fingers.aura.id,
                "incomplete Fingers of Frost reference binding")
            coverage.applied[#coverage.applied+1]={definitionId=talent.definitionId,rank=talent.rank,operation="fingersReference"}
        elseif talent.field=="shatter" and snapshot.character.class=="MAGE" and profile.context
            and profile.context.scope=="frostbolt_cone_fingers_reference" then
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
        elseif talent.field=="iceBarrier" and profile.context and profile.context.scope=="frostbolt_cone_fingers_reference" then
            local bound
            for _,action in ipairs(profile.actions) do
                if action.id=="iceBarrier" and action.spellId==13033 and action.aura and action.aura.spellId==1326891 then bound=true end
            end
            local destination=bound and coverage.applied or coverage.unresolved
            destination[#destination+1]={definitionId=talent.definitionId,rank=talent.rank,
                operation=bound and "iceBarrierReference" or nil,reason=not bound and "handler_missing" or nil}
        elseif talent.field=="arcaneMeditation" and profile.context and profile.context.noIncomingDamage then
            local effect=ns.SpellMechanicData.talents[talent.spellId][1]
            assert(effect.aura=="A_MOD_MANA_REGEN_INTERRUPT","unexpected Meditation effect")
            profile.resources.mana.castingPerSecond=profile.resources.mana.idlePerSecond*effect.values[talent.rank]/100
            coverage.applied[#coverage.applied+1]={definitionId=talent.definitionId,rank=talent.rank,operation="spiritRegenWhileCasting"}
        elseif talent.field=="arcaneConcentration" and profile.context and profile.context.noIncomingDamage
            and profile.actions[1].freeManaAura=="clearcasting" then
            coverage.applied[#coverage.applied+1]={definitionId=talent.definitionId,rank=talent.rank,operation="clearcastingReference"}
        elseif talent.field=="arcaneSubtlety" and profile.context and profile.context.noIncomingDamage then
            local effect=ns.SpellMechanicData.talents[talent.spellId][2]
            assert(effect.aura=="A_MOD_TARGET_RESISTANCE" and effect.misc==126,"unexpected Arcane Subtlety effect")
            local piercing=-effect.values[talent.rank]
            local share=piercing/(piercing+8*snapshot.character.level+19)
            for _,action in ipairs(profile.actions) do
                if action.schoolMask==16 and action.kind=="damage" and share>=.01 then action.pierceShare=share end
            end
            coverage.applied[#coverage.applied+1]={definitionId=talent.definitionId,rank=talent.rank,operation="zeroResistSpellPiercing"}
        elseif profile.context and profile.context.noIncomingDamage and ({wandSpecialization=true,arcaneResilience=true,
            magicAbsorption=true,arcaneGeometry=true,iceBlock=true,improvedBlizzard=true,
            arcticReach=true})[talent.field] then
            coverage.excluded[#coverage.excluded+1]={definitionId=talent.definitionId,rank=talent.rank,reason="outside_fixed_frost_encounter"}
        elseif not effects then coverage.unresolved[#coverage.unresolved+1]={definitionId=talent.definitionId,reason="handler_missing"}
        else
            for _,effect in ipairs(effects) do
                local kind=operation(effect)
                local value=effect.values[talent.rank]
                if not kind or value==nil then
                    coverage.unresolved[#coverage.unresolved+1]={definitionId=talent.definitionId,effectId=effect.id,reason="effect_unimplemented"}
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