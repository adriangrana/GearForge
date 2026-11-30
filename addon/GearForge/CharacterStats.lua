local _,ns=...
local M={}
ns.CharacterStats=M

local mageRace60={Human={spiritMultiplier=1.1,spellCritPct=1},Gnome={intellectOffset=3,manaMultiplier=1.05},
    Dwarf={intellectOffset=-1,spiritOffset=-1,spellHitPct=1}}

function M.supports(character)
    return type(character)=="table" and character.class=="MAGE" and character.level==60
        and mageRace60[character.race]~=nil
end

function M.derive(character,equipment,miss,buffs)
    if not M.supports(character) then return nil,"unsupported_reference_identity" end
    local racial=mageRace60[character.race]
    local gear=equipment.stats
    local base={intellect=125,spirit=120,mana=1213,critPct=.2,critPctPerIntellect=.0168}
    local intellect=base.intellect+(racial.intellectOffset or 0)+(gear.intellect or 0)
        +(buffs.selfBuffs.intellect or 0)+(buffs.externalBuffs.intellect or 0)
    local spirit=(base.spirit+(racial.spiritOffset or 0)+(gear.spirit or 0))*(racial.spiritMultiplier or 1)
    return {provenance="base_without_talents",spellPower=gear.spellPower or 0,
        hit=math.min(1,1-miss+(gear.hitRating or 0)/1000+(racial.spellHitPct or 0)/100),
        crit=(base.critPct+(racial.spellCritPct or 0)+intellect*base.critPctPerIntellect+(gear.critRating or 0)/14)/100,
        castHaste=1,baseMana=base.mana,mana=(base.mana-280+15*intellect)*(racial.manaMultiplier or 1),
        castingRegen=0,idleRegen=6.25+spirit/8},
        {base=base,racial={spiritMultiplier=racial.spiritMultiplier,spellCritPct=racial.spellCritPct,
            intellectOffset=racial.intellectOffset,manaMultiplier=racial.manaMultiplier,
            spiritOffset=racial.spiritOffset,spellHitPct=racial.spellHitPct},
            equipment=gear,selfBuffs=buffs.selfBuffs,externalBuffs=buffs.externalBuffs,
            activeBuffs=buffs.active,derived={intellect=intellect,spirit=spirit}}
end