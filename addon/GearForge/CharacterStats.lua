local _,ns=...
local M={}
ns.CharacterStats=M

local mageRace60={Human={spiritMultiplier=1.1,spellCritPct=1},Gnome={intellectOffset=3,manaMultiplier=1.05},
    Dwarf={intellectOffset=-1,spiritOffset=-1,spellHitPct=1}}
local profiles={MAGE={[60]={races=mageRace60,intellect=125,spirit=120,mana=1213,critPct=.2,
    critPctPerIntellect=.0168,hitRatingPerPct=10,critRatingPerPct=14}}}

local function lookup(character)
    if type(character)~="table" then return nil end
    local class=profiles[character.class]
    local level=class and class[character.level]
    if level and level.races[character.race] then return level,level.races[character.race] end
end

function M.supports(character)
    return lookup(character)~=nil
end

local function number(value)
    if type(value)=="number" and value==value and math.abs(value)<math.huge then return value end
end
function M.observe(snapshot)
    local character=type(snapshot)=="table" and snapshot.character
    local book=type(snapshot)=="table" and snapshot.spellbook
    if type(character)~="table" or not number(character.level) or character.level%1~=0
        or character.level<1 or character.level>60 or type(character.class)~="string"
        or type(character.race)~="string" then return nil,"invalid_observed_identity" end
    if type(book)~="table" then return nil,"missing_client_stats" end
    local observed={class=character.class,race=character.race,level=character.level,
        provenance="client_effective_observation",attributes={},resources={},schools={}}
    for index=1,5 do
        local row=type(book.attributes)=="table" and book.attributes[tostring(index)]
        if type(row)=="table" then
            observed.attributes[index]={base=number(row.base),effective=number(row.effective),
                positive=number(row.positive),negative=number(row.negative)}
        end
    end
    if type(book.resources)=="table" then
        for token,row in pairs(book.resources) do
            if type(token)=="string" and type(row)=="table" then
                observed.resources[token]={maximum=number(row.maximum),current=number(row.current)}
            end
        end
    end
    for school=2,7 do
        local row=type(book.schools)=="table" and book.schools[tostring(school)]
        if type(row)=="table" then observed.schools[school]={power=number(row.power),critPct=number(row.critPct)} end
    end
    local stats=type(book.stats)=="table" and book.stats or {}
    local regen=type(book.manaRegen)=="table" and book.manaRegen or {}
    observed.spellHitPct=number(stats.spellHitPct)
    local modifier,rating=number(stats.spellHitModifier),number(stats.spellHitRatingPct)
    observed.hasObservedSpellHit=modifier~=nil and rating~=nil and observed.spellHitPct~=nil
        and math.abs(modifier+rating-observed.spellHitPct)<1e-8
    observed.hastePct=number(stats.hastePct)
    observed.attackPower=number(stats.attackPower)
    observed.health=number(stats.health)
    observed.idleManaPerSecond=number(regen.outOfCastingPerSecond)
    observed.castingManaPerSecond=number(regen.whileCastingPerSecond)
    return observed
end

function M.projectObserved(snapshot,delta)
    local stats,reason=M.observe(snapshot)
    if not stats then return nil,reason end
    local supported={spellPower=true,hitRating=true,critRating=true,armor=true,stamina=true,healingPower=true}
    for key,value in pairs(delta) do
        if not number(value) or (value~=0 and not supported[key]) then return nil,"unsupported_stat_projection" end
    end
    local hit=ns.RatingModel.delta("hit",{},{ITEM_MOD_HIT_RATING_SHORT=delta.hitRating},stats.level)
    local crit=ns.RatingModel.delta("crit",{},{ITEM_MOD_CRIT_RATING_SHORT=delta.critRating},stats.level)
    if not stats.hasObservedSpellHit or not hit or not crit then return nil,"missing_projection_inputs" end
    stats.spellHitPct=stats.spellHitPct+hit
    for _,school in pairs(stats.schools) do
        if school.power then school.power=school.power+(delta.spellPower or 0) end
        if school.critPct then school.critPct=school.critPct+crit end
    end
    return stats
end

function M.derive(character,equipment,miss,buffs)
    local values,racial=lookup(character)
    if not values then return nil,"unsupported_reference_identity" end
    local gear=equipment.stats
    local base={intellect=values.intellect,spirit=values.spirit,mana=values.mana,critPct=values.critPct,
        critPctPerIntellect=values.critPctPerIntellect}
    local intellect=base.intellect+(racial.intellectOffset or 0)+(gear.intellect or 0)
        +(buffs.selfBuffs.intellect or 0)+(buffs.externalBuffs.intellect or 0)
    local spirit=(base.spirit+(racial.spiritOffset or 0)+(gear.spirit or 0))*(racial.spiritMultiplier or 1)
    return {provenance="base_without_talents",spellPower=gear.spellPower or 0,
        hit=math.min(1,1-miss+((gear.hitRating or 0)/values.hitRatingPerPct+(racial.spellHitPct or 0))/100),
        crit=(base.critPct+(racial.spellCritPct or 0)+intellect*base.critPctPerIntellect+(gear.critRating or 0)/values.critRatingPerPct)/100,
        castHaste=1,baseMana=base.mana,mana=(base.mana-280+15*intellect)*(racial.manaMultiplier or 1),
        castingRegen=0,idleRegen=6.25+spirit/8},
        {base=base,racial={spiritMultiplier=racial.spiritMultiplier,spellCritPct=racial.spellCritPct,
            intellectOffset=racial.intellectOffset,manaMultiplier=racial.manaMultiplier,
            spiritOffset=racial.spiritOffset,spellHitPct=racial.spellHitPct},
            equipment=gear,selfBuffs=buffs.selfBuffs,externalBuffs=buffs.externalBuffs,
            activeBuffs=buffs.active,derived={intellect=intellect,spirit=spirit}}
end