local ns={}
for _,file in ipairs({"DirectSpellData","SpellModel","MagicOutcome","TalentData","TalentResolver","CharacterStats",
    "LevelingPolicy","FrostReference","EventQueue","ResourceModel","APL","CombatKernel"}) do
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
print("leveling policy tests passed")