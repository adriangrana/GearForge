local ns={}
for _,name in ipairs({"SpellMechanicData","EquipmentModel","DirectPreview","SwapModel","CharacterStats","RatingModel"}) do
    assert(loadfile("addon/GearForge/"..name..".lua"))("GearForge",ns)
end

local classes={WARRIOR={"Orc",2},PALADIN={"Human",2},HUNTER={"Troll",2},ROGUE={"Gnome",2},
    PRIEST={"Dwarf",1},SHAMAN={"Tauren",2},MAGE={"Gnome",1},WARLOCK={"Scourge",1},DRUID={"NightElf",2}}
for class,row in pairs(classes) do
    for _,level in ipairs({1,20,40,60}) do
        local snapshot={character={class=class,race=row[1],level=level},spellbook={attributes={["4"]={effective=20+level}}}}
        local stats=assert(ns.CharacterStats.observe(snapshot))
        local slope=1/(100+level)
        local derived=assert(ns.CharacterStats.primaryDelta(stats,{strength=5,agility=5,stamina=3,intellect=4,spirit=8},
            function(index,value) assert(index==4);return value*slope end))
        assert(derived.health==30 and derived.armor==10 and derived.attackPower==row[2]*5,class)
        assert(derived.rangedAttackPower==(class=="HUNTER" and 10 or 0))
        if class=="WARRIOR" or class=="ROGUE" then assert(derived.mana==nil)
        else
            assert(math.abs(derived.spellCritPct-400*slope)<1e-8)
            assert(derived.mana==(row[1]=="Gnome" and 63 or 60))
            assert(derived.idleManaPerSecond==(row[1]=="Human" and 1.1 or 1))
        end
    end
end

local function item(id,loc,slot,location)
    local catalog=assert(ns.SpellMechanicData.staticItems[id])
    return {id=id,equipLoc=loc,slot=slot,location=location,itemString="item:"..id.."::::::::48::::0",
        modifierStatus="ok",enchantId=0,randomSuffixId=0,itemLevel=catalog.itemLevel,minLevel=catalog.requiredLevel,
        name=tostring(id),equippable=true,bag=0}
end
local wandSide=item(7685,"INVTYPE_HOLDABLE",1,"bag")
local dagger=item(274998,"INVTYPE_WEAPONMAINHAND",2,"bag")
local staff=item(1664,"INVTYPE_2HWEAPON",16,"equipped")
local snapshot={character={class="MAGE",race="Scourge",level=48},equipped={staff},bags={wandSide,dagger}}
local function proficient(spell) return spell==1180 or spell==227 end
local function swaps(candidate,knows)
    return ns.EquipmentModel.weaponSwaps(snapshot,candidate.itemString,candidate.itemLevel,candidate.equipLoc,false,knows or proficient)
end
local alternatives=assert(swaps(dagger))
assert(#alternatives==2 and alternatives[1].delta.spellPower==32 and alternatives[2].delta.spellPower==46)
assert(alternatives[2].partner.link==wandSide.itemString and alternatives[2].expected[16]==staff.itemString)
assert(assert(swaps(wandSide))[1].partner.link==dagger.itemString)
local blocked,reason=swaps(dagger,function() return false end)
assert(not blocked and reason=="weapon_proficiency_unverified")
snapshot.equipped={item(dagger.id,dagger.equipLoc,16,"equipped"),item(wandSide.id,wandSide.equipLoc,17,"equipped")}
local reverse=assert(swaps(staff))
assert(#reverse==1 and #reverse[1].slots==2 and reverse[1].delta.spellPower==-46)
print("leveling equipment projections and weapon swaps passed")