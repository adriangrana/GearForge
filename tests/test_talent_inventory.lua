local ns={}
for _,name in ipairs({"TalentData","TalentResolver","SpellMechanicData","TalentEffects","CharacterStats"}) do
    assert(loadfile("addon/GearForge/"..name..".lua"))("GearForge",ns)
end
local races={
    WARRIOR={"Human","Dwarf","NightElf","Gnome","HighOrderSkyborne","Orc","Scourge","Tauren","Troll","WindshaperSkyborne"},
    PALADIN={"Human","Dwarf","Scourge"},
    HUNTER={"Human","Dwarf","NightElf","HighOrderSkyborne","Orc","Tauren","Troll","WindshaperSkyborne"},
    ROGUE={"Human","Dwarf","NightElf","Gnome","HighOrderSkyborne","Orc","Scourge","Troll","WindshaperSkyborne"},
    PRIEST={"Human","Dwarf","NightElf","Gnome","Scourge","Troll"},
    SHAMAN={"Dwarf","Orc","Tauren","Troll","WindshaperSkyborne"},
    MAGE={"Human","Gnome","HighOrderSkyborne","Orc","Scourge","Troll"},
    WARLOCK={"Human","Gnome","Orc","Scourge","Troll"},
    DRUID={"NightElf","HighOrderSkyborne","Tauren","WindshaperSkyborne"},
}
local inventory=ns.TalentEffects.inventory()
local counts={effects=0,classified=0,static=0,missing=0,profiles=0}
local byClass={}
assert(#inventory==467)
for _,row in ipairs(inventory) do
    assert(races[row.class] and not (byClass[row.class] and byClass[row.class][row.definitionId]))
    byClass[row.class]=byClass[row.class] or {}
    byClass[row.class][row.definitionId]=true
    if row.sourceStatus=="missing" then counts.missing=counts.missing+1 end
    for _,effect in ipairs(row.effects) do
        counts.effects=counts.effects+1
        if effect.category~="specific_logic" then counts.classified=counts.classified+1 end
        if effect.dispatch=="static_handler" then counts.static=counts.static+1 end
    end
    local snapshot={character={class=row.class,level=60},talentStatus="ok",talents={{definitionId=row.definitionId,rank=1}}}
    assert(ns.TalentResolver.inspect(snapshot).mappingComplete)
end
for class,compatible in pairs(races) do
    local trees={}
    for id,definition in pairs(ns.TalentData.classes[class].definitions) do
        assert(byClass[class][id])
        if not trees[definition.tree] or id<trees[definition.tree] then trees[definition.tree]=id end
    end
    assert(#trees==3)
    for _,race in ipairs(compatible) do
        for level=1,60 do
            local snapshot={character={class=class,race=race,level=level},talentStatus="ok",
                spellbook={stats={attackPower=level}},talents={}}
            for config=0,(level>=10 and 3 or 0) do
                if config>0 then snapshot.talents={{definitionId=trees[config],rank=1}} end
                local stats=assert(ns.CharacterStats.observe(snapshot))
                local talent=ns.TalentResolver.inspect(snapshot)
                assert(stats.level==level and stats.race==race and stats.attackPower==level)
                assert(talent.mappingComplete and (config==0 and talent.points==0 or talent.specialization.treeIndex==config))
                counts.profiles=counts.profiles+1
            end
        end
    end
end
assert(counts.profiles==11928)
local warlock={character={class="WARLOCK",level=60},talentStatus="ok",talents={{definitionId=135419,rank=1}}}
local shadowBolt={id="shadowbolt",spellId=686,kind="damage",modifierProvenance="client_effective_observation",
    hit=1,crit=0,critMultiplier=1.5,castMs=1600}
local coverage=ns.TalentEffects.apply({actions={shadowBolt}},warlock,true)
assert(#coverage.excluded==1 and coverage.excluded[1].reason=="no_matching_action")
assert(#coverage.observed==1 and coverage.effectsComplete and shadowBolt.castMs==1600)
shadowBolt.modifierProvenance="base_without_talents"
shadowBolt.castMs=1700
assert(ns.TalentEffects.apply({actions={shadowBolt}},warlock).effectsComplete and shadowBolt.castMs==1600)
for _,row in ipairs({{"PRIEST",135393,585,1400,100},{"DRUID",134384,5176,1400,90},
    {"SHAMAN",134234,403,1500,98},{"HUNTER",134474,3044,1500,97},{"PALADIN",135236,879,1500,98}}) do
    local snapshot={character={class=row[1],level=60},talentStatus="ok",talents={{definitionId=row[2],rank=1}}}
    local action={id="tested",spellId=row[3],kind="damage",modifierProvenance="base_without_talents",
        hit=1,crit=0,critMultiplier=1.5,castMs=1500,costs={mana=100}}
    local result=ns.TalentEffects.apply({actions={action}},snapshot)
    assert(result.effectsComplete and action.castMs==row[4] and math.abs(action.costs.mana-row[5])<1e-8,row[1])
end
print(string.format("467 definitions, %d effects, %d classified, %d static, %d missing source; %d synthetic inputs",
    counts.effects,counts.classified,counts.static,counts.missing,counts.profiles))