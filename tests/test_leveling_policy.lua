local ns={}
for _,file in ipairs({"DirectSpellData","SpellModel","MagicOutcome","TalentData","TalentResolver","SpellMechanicData","TalentEffects","CharacterStats",
    "LevelingPolicy","FrostReference","EventQueue","ResourceModel","APL","CombatKernel","RatingModel","PerformanceCompare"}) do
    assert(loadfile("addon/GearForge/"..file..".lua"))("GearForge",ns)
end
local function capture(class,race,level,...)
    local entries={}
    for index,id in ipairs({...}) do entries[index]={id=id,passive=false} end
    return {character={class=class,race=race,level=level},spellbook={status="captured",entries=entries}}
end
for _,fixture in ipairs({{"MAGE","Gnome",133},{"DRUID","Tauren",5176},{"PRIEST","Dwarf",585},
    {"SHAMAN","Orc",403},{"WARLOCK","Undead",686}}) do
    local snapshot=capture(fixture[1],fixture[2],1,fixture[3])
    local plan=assert(ns.LevelingPolicy.resolve(snapshot))
    assert(plan.stats.race==fixture[2] and #plan.ranks==1 and plan.ranks[1].spellId==fixture[3])
    local compiled,reason=ns.LevelingPolicy.compile(snapshot,{})
    assert(not compiled and reason=="unsupported_leveling_action")
end
local priest=capture("PRIEST","Dwarf",6,585)
assert(ns.LevelingPolicy.resolve(priest).ranks[1].spellId==585)
priest.spellbook.entries[2]={id=591,passive=false}
assert(ns.LevelingPolicy.resolve(priest).ranks[1].spellId==591)
assert(ns.LevelingPolicy.format(priest):find("smite (spell 591)",1,true))
priest.character.level=5
local unavailable,invalidLevel=ns.LevelingPolicy.resolve(priest)
assert(not unavailable and invalidLevel=="invalid_level")
local mage=capture("MAGE","Gnome",8,133,116,205)
local plan=assert(ns.LevelingPolicy.resolve(mage))
assert(plan.ranks[1].spellId==205 and plan.ranks[2].spellId==133)
mage.spellbook.entries[3].passive=nil
local rejected,reason=ns.LevelingPolicy.resolve(mage)
assert(not rejected and reason=="uncertain_spell_rank")
mage.spellbook.entries[3].passive=false
local function synthetic(action)
    return function(spellId)
        return {id=action,spellId=spellId,kind="damage",castMs=0,gcdMs=1000,cooldownMs=0,
            min=1,max=1,hit=1,crit=0,critMultiplier=1.5,costs={},gains={}}
    end
end
local compiled=assert(ns.LevelingPolicy.compile(mage,{frostbolt=synthetic("frostbolt"),fireball=synthetic("fireball")}))
compiled.source="synthetic"
compiled.durationMs=1500
compiled.resources={}
local result=ns.CombatKernel.simulate(compiled,1)
assert(result.actions.frostbolt.casts==2 and not result.actions.fireball)
assert(not ns.LevelingPolicy.compile(mage,{frostbolt=synthetic("frostbolt")}))
assert(not ns.LevelingPolicy.resolve(capture("ROGUE","Troll",1,1752)))
local frost=capture("MAGE","Skyborne",4,116)
frost.talents={}
frost.spellbook.schools={["5"]={power=0,critPct=1}}
frost.spellbook.resources={["0"]={maximum=200}}
frost.spellbook.stats={spellHitPct=0,hastePct=0}
frost.spellbook.manaRegen={outOfCastingPerSecond=6,whileCastingPerSecond=0}
local bolt=frost.spellbook.entries[1]
bolt.castTimeMs=1500
bolt.costStatus="captured"
bolt.costs={["1"]={type=0,cost=25}}
local frostProfile=assert(ns.FrostReference.buildLeveling(frost))
assert(frostProfile.context.scope=="partial_leveling_frostbolt" and frostProfile.context.race=="Skyborne")
assert(frostProfile.actions[1].spellId==116 and frostProfile.actions[1].costs.mana==25)
assert(ns.CombatKernel.simulate(frostProfile,1).actions.frostbolt.casts>0)
assert(ns.FrostReference.formatLeveling(frost):find("No character DPS",1,true))
frost.spellbook.stats.hastePct=10
local unsupported,why=ns.FrostReference.buildLeveling(frost)
assert(not unsupported and why=="unsupported_leveling_stats")
frost.character={class="MAGE",race="Scourge",level=48}
frost.talentStatus="ok"
frost.talents={{definitionId=135292,rank=1}}
frost.spellbook.stats.hastePct=0
bolt.id=10179
bolt.castTimeMs=3000
frost.spellbook.entries[2]={id=10149,passive=false}
local liveRanks=assert(ns.LevelingPolicy.resolve(frost)).ranks
assert(liveRanks[1].spellId==10179 and liveRanks[2].spellId==10149)
local scoped=assert(ns.FrostReference.buildLeveling(frost))
assert(scoped.talentCoverage.excluded[1].definitionId==135292)
assert(scoped.talentCoverage.effectsComplete and not scoped.talentCoverage.combatComplete)
assert(#scoped.actions==1 and ns.CombatKernel.simulate(scoped,1).actions.frostbolt.casts>0)
frost.talents[2]={definitionId=135309,rank=5}
frost.talents[3]={definitionId=135307,rank=5}
frost.talents[4]={definitionId=135326,rank=1}
frost.talents[5]={definitionId=135302,rank=3}
bolt.castTimeMs=2500
bolt.costs["1"].cost=170
local modified=assert(ns.FrostReference.buildLeveling(frost))
assert(modified.actions[1].castMs==2500 and modified.actions[1].costs.mana==170)
assert(modified.actions[1].critMultiplier==2 and #modified.talentCoverage.applied==1)
local given,excluded={},{}
for _,row in ipairs(modified.talentCoverage.observed) do given[row.operation]=true end
for _,row in ipairs(modified.talentCoverage.excluded) do excluded[row.reason]=true end
assert(given.castMs and given.cost and excluded.no_matching_action and excluded.no_threat_model)
frost.talents[2]={definitionId=135294,rank=1}
local fingers=assert(ns.FrostReference.buildLeveling(frost))
assert(fingers.actions[1].proc.action=="fingersOfFrost" and fingers.actions[2].triggeredOnly)
frost.talents[#frost.talents+1]={definitionId=135293,rank=5}
local chill=assert(ns.FrostReference.buildLeveling(frost))
assert(chill.actions[1].procs[1].action=="wintersChill")
local chillResult=ns.CombatKernel.simulate(chill,1)
assert(chillResult.actions.wintersChill.casts>0)
frost.talents[#frost.talents+1]={definitionId=135304,rank=1}
local withFreeze=assert(ns.FrostReference.buildLeveling(frost))
local rolls=withFreeze.actions[1].procs
assert(math.abs(rolls[2].chance-(.15-.05)/.95)<1e-8 and rolls[3].chance==.05 and rolls[3].phase=="castResult")
frost.talents[#frost.talents]={definitionId=135329,rank=1}
frost.talents[#frost.talents+1]={definitionId=135324,rank=1}
frost.talents[#frost.talents+1]={definitionId=135308,rank=1}
local blocked,reason,detail,coverage=ns.FrostReference.buildLeveling(frost)
assert(not blocked and reason=="unsupported_leveling_talent" and detail=="arcaneInstability, precision")
assert(#coverage.unresolved==2 and ns.FrostReference.formatLeveling(frost):find(detail,1,true))
local fireOnly
for _,item in ipairs(coverage.excluded) do if item.reason=="no_fire_damage" then fireOnly=true end end
assert(fireOnly)
frost.talents[#frost.talents-2]=frost.talents[#frost.talents]
frost.talents[#frost.talents]=nil
frost.talents[#frost.talents]=nil
frost.spellbook.stats.spellHitModifier=2
frost.spellbook.stats.spellHitRatingPct=1
frost.spellbook.stats.spellHitPct=3
local measured=assert(ns.FrostReference.buildLeveling(frost))
assert(math.abs(measured.actions[1].hit-.99)<1e-8)
local projected=assert(ns.FrostReference.buildLeveling(frost,{spellPower=25,hitRating=-10,critRating=14}))
assert(math.abs(projected.actions[1].hit-.98)<1e-8)
assert(math.abs(projected.actions[1].crit-measured.actions[1].crit-.01)<1e-8)
local powerOnly=assert(ns.FrostReference.buildLeveling(frost,{spellPower=25}))
local paired=ns.PerformanceCompare.newJob(measured,powerOnly,31,12345)
while not paired:step(25) do end
assert(paired:result().metrics.dps.deltaCI95.low>0)
assert(ns.FrostReference.buildLeveling(frost).actions[1].min==measured.actions[1].min)
local noProjection,why=ns.FrostReference.buildLeveling(frost,{intellect=1})
assert(not noProjection and why=="intellect_mana_curve_unverified")
frost.spellbook.schools["3"]={power=0,critPct=1}
frost.spellbook.entries[3]={id=10197,passive=false,castTimeMs=0,costStatus="captured",costs={{type=0,cost=310}}}
local oldMana=frost.spellbook.resources["0"].maximum
frost.spellbook.resources["0"].maximum=5000
local fallbackProfile,_,fallbackReason=ns.FrostReference.buildLevelingPair(frost,{spellPower=25})
assert(fallbackProfile.apl[1].action=="frostbolt" and fallbackReason=="incineration")
local fireTalent=table.remove(frost.talents,4)
local adaptive,adaptiveSwap,fallback=ns.FrostReference.buildLevelingPair(frost,{spellPower=25})
assert(adaptive and adaptiveSwap and adaptive.apl[1].action=="fireBlast",fallback or adaptiveSwap)
local adaptiveResult=ns.CombatKernel.simulate(adaptive,42)
assert(adaptiveResult.actions.fireBlast.casts==2 and adaptiveResult.actions.frostbolt.casts>0)
assert(adaptiveSwap.actions[#adaptiveSwap.actions].min>adaptive.actions[#adaptive.actions].min)
frost.spellbook.resources["0"].maximum=oldMana
local manaLimited=ns.CombatKernel.simulate(assert(ns.FrostReference.buildLevelingPair(frost,{spellPower=25})),42)
assert(not manaLimited.actions.fireBlast and manaLimited.actions.frostbolt.casts>0)
frost.spellbook.entries[3]=nil
table.insert(frost.talents,4,fireTalent)
frost.talents[#frost.talents+1]={definitionId=135300,rank=2}
frost.talents[#frost.talents+1]={definitionId=135306,rank=3}
local geometry=assert(ns.FrostReference.buildLeveling(frost))
local exclusions={}
for _,row in ipairs(geometry.talentCoverage.excluded) do exclusions[row.reason]=(exclusions[row.reason] or 0)+1 end
assert(exclusions.already_in_fixed_cast_range==1 and exclusions.no_radius_dependent_action==1)
assert(exclusions.chill_slow_not_used_by_encounter==2)
assert(ns.CombatKernel.simulate(geometry,42).dps==ns.CombatKernel.simulate(measured,42).dps)
geometry.context.distanceYards=35
geometry.context.ignoresChillSlow=false
geometry.actions[1].modifierProvenance="client_effective_observation"
ns.TalentEffects.apply(geometry,frost,true)
local relevant={}
for _,effect in ipairs(geometry.talentCoverage.unresolved) do relevant[effect.field]=true end
assert(relevant.arcticReach and relevant.permafrost)

local matrix={
    {4,116,{}}, {10,205,{{135309,1}}}, {20,7322,{{135309,5},{135307,5}}},
    {30,8406,{{135340,5},{135333,1},{135342,2},{135304,1}}}, {40,8408,{{135294,1},{135298,1}}},
    {50,10180,{{135293,3},{135294,2},{135292,1},{135296,1}}},
    {60,10181,{{135293,5},{135294,2},{135298,3},{135340,5},{135292,1}}},
}
local function latest(level,ladder)
    local rank
    for _,id in ipairs(ladder) do if ns.DirectSpellData[id][2]<=level then rank=id end end
    return rank
end
local function entry(id)
    return {id=id,passive=false,castTimeMs=ns.DirectSpellData[id][10],costStatus="captured",
        costs={{type=0,cost=ns.SpellMechanicData.spells[id].powers[1].cost}}}
end
local frostRanks={116,205,837,7322,8406,8407,8408,10179,10180,10181,25304}
local blastRanks={2136,2137,2138,8412,8413,10197,10199}
for level=1,60 do
    local snapshot=capture("MAGE","Human",level)
    snapshot.talentStatus="ok";snapshot.talents={}
    local book=snapshot.spellbook
    book.schools={["5"]={power=level,critPct=4},["3"]={power=level,critPct=4}}
    book.resources={["0"]={maximum=5000}}
    book.stats={spellHitPct=0,spellHitModifier=0,spellHitRatingPct=0,hastePct=0}
    book.manaRegen={outOfCastingPerSecond=10,whileCastingPerSecond=0}
    local frostRank,blastRank=latest(level,frostRanks),latest(level,blastRanks)
    if frostRank then book.entries[1]=entry(frostRank) end
    if blastRank then book.entries[2]=entry(blastRank) end
    local before,after=ns.FrostReference.buildLevelingPair(snapshot,{spellPower=10})
    if not frostRank then assert(not before and after=="rank_not_learned")
    else
        assert(before and before.actions[1].spellId==frostRank and before.talentCoverage.effectsComplete)
        local simulated=ns.CombatKernel.simulate(after,42)
        assert(simulated.actions.frostbolt.casts>0 and (simulated.actions.fireBlast~=nil)==(blastRank~=nil))
    end
end
for _,race in ipairs({"Scourge","Gnome","Skyborne","Human"}) do
    local starter=capture("MAGE",race,1,133)
    starter.talents={}
    assert(ns.LevelingPolicy.resolve(starter).ranks[1].spellId==133)
    local profile,unavailable=ns.FrostReference.buildLeveling(starter)
    assert(not profile and unavailable=="rank_not_learned")
    for _,fixture in ipairs(matrix) do
        local level,id,talents=fixture[1],fixture[2],fixture[3]
        local snapshot=capture("MAGE",race,level,id)
        snapshot.talentStatus="ok"
        snapshot.talents={}
        for _,entry in ipairs(talents) do
            snapshot.talents[#snapshot.talents+1]={definitionId=entry[1],rank=entry[2]}
        end
        snapshot.spellbook.schools={["5"]={power=level,critPct=4}}
        snapshot.spellbook.resources={["0"]={maximum=3000}}
        snapshot.spellbook.stats={spellHitPct=0,hastePct=0}
        snapshot.spellbook.manaRegen={outOfCastingPerSecond=10,whileCastingPerSecond=2}
        local spell=snapshot.spellbook.entries[1]
        spell.castTimeMs=ns.DirectSpellData[id][10]
        spell.costStatus="captured"
        spell.costs={mana={type=0,cost=ns.SpellMechanicData.spells[id].powers[1].cost}}
        local ready=assert(ns.FrostReference.buildLeveling(snapshot))
        assert(ready.context.level==level and ready.context.race==race and ready.actions[1].spellId==id)
        assert(ready.talentCoverage.effectsComplete and not ready.talentCoverage.combatComplete)
        assert(ns.CombatKernel.simulate(ready,42).actions.frostbolt.casts>0)
        if level==30 then
            assert(ready.actions[1].freeManaAura=="clearcasting" and ready.resources.mana.castingPerSecond==2)
        elseif level==40 then
            assert(ready.actions[1].selfAuraDamage.critBonus==.17)
        end
    end
end
print("leveling policy tests passed")