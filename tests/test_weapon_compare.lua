local ns = {}
assert(loadfile("addon/GearForge/Compare.lua"))("GearForge",ns)
local function item(id,loc,class,sub,stats,level)
    return {id=id,name="Item "..id,itemString="item:"..id,modifierStatus="ok",equipLoc=loc,classId=class,subclassId=sub,stats=stats,minLevel=level or 1,equippable=true}
end
local sp="ITEM_MOD_SPELL_POWER_SHORT"
local int="ITEM_MOD_INTELLECT_SHORT"
local spirit="ITEM_MOD_SPIRIT_SHORT"
local staff=item(1,"INVTYPE_2HWEAPON",2,10,{[sp]=54,[int]=10})
staff.slot=16
local dagger=item(2,"INVTYPE_WEAPONMAINHAND",2,15,{[sp]=52,[int]=5})
local orb=item(3,"INVTYPE_HOLDABLE",4,0,{[int]=4,[spirit]=8})
local fishing=item(4,"INVTYPE_2HWEAPON",2,20,{})
local high=item(5,"INVTYPE_WEAPON",2,15,{[sp]=999},60)
local s={character={class="MAGE",level=46},equipped={staff},bags={dagger,orb,fishing,high}}
local rows=assert(ns.Compare.build(s))
assert(#rows==3)
assert(rows[1].baseline)
assert(rows[3].delta[sp]==-2 and rows[3].delta[int]==-1 and rows[3].delta[spirit]==8)
assert(ns.Compare.format(s):find("No simulated DPS",1,true))
print("weapon compare tests passed")
