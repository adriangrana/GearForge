local ns={}
UnitPowerType=function() return 3,"ENERGY" end
UnitPowerMax=function(_,kind) return kind==3 and 100 or 200 end
UnitPower=function(_,kind) return kind==3 and 42 or 150 end
UnitHealthMax=function() return 1000 end
UnitHealth=function() return 800 end
GetManaRegen=function() return 10,3 end
GetPowerRegen=function() return 20,15 end
UnitStat=function() return 10,14,5,-1 end
Enum={SpellBookSpellBank={Player=0}}
local brokenLine,brokenSlot=false,false
C_SpellBook={
    GetNumSpellBookSkillLines=function() return 1 end,
    GetSpellBookSkillLineInfo=function()
        if brokenLine then return nil end
        return {itemIndexOffset=0,numSpellBookItems=2}
    end,
    GetSpellBookItemType=function(slot)
        if brokenSlot and slot==2 then error("not ready") end
        return 1,slot,slot
    end,
}
assert(loadfile("addon/GearForge/Spellbook.lua"))("GearForge",ns)
local data=ns.Spellbook.capture()
assert(data.status=="captured" and data.count==2)
assert(data.resources["3"].current==42 and data.resources["0"].current==150)
assert(data.manaRegen.whileCastingPerSecond==3 and data.powerRegen.activePerSecond==15)
assert(data.attributes["4"].base==10 and data.attributes["4"].effective==14)
assert(data.attributes["4"].negative==-1 and data.stats.attribute4==14)
assert(data.stats.currentHealth==800)
brokenSlot=true;data=ns.Spellbook.capture()
assert(data.status=="partial" and data.count==1)
brokenLine=true;assert(ns.Spellbook.capture().status=="unavailable")
UnitPower=function() return 0/0 end
assert(ns.Spellbook.capture().resources["3"].current==nil)
print("spellbook resource and attribute provenance tests passed")