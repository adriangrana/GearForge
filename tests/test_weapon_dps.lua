local ns={}
assert(loadfile("addon/GearForge/GearOptions.lua"))("GearForge",ns)
local dps="ITEM_MOD_DAMAGE_PER_SECOND_SHORT"
local sp="ITEM_MOD_SPELL_POWER_SHORT"
local function item(id,slot,loc,d,s)
 return {id=id,slot=slot,itemString="item:"..id,modifierStatus="ok",equipLoc=loc,stats={[dps]=d,[sp]=s},minLevel=1,equippable=true}
end
local staff=item(1,16,"INVTYPE_2HWEAPON",31.11,54)
local dagger=item(2,1,"INVTYPE_WEAPON",20.28,52)
local off=item(3,2,"INVTYPE_WEAPONOFFHAND",12,0)
local s={character={class="ROGUE",level=46},equipped={staff},bags={dagger,off}}
local paired=false
for _,r in ipairs(ns.GearOptions.build(s,true)) do
 assert(r.delta[dps]==nil)
 if r.candidate[1]==dagger and r.candidate[2]==off then
  paired=true
  assert(r.weaponBefore[1]==31.11 and r.weaponBefore[2]==nil)
  assert(r.weaponAfter[1]==20.28 and r.weaponAfter[2]==12)
  assert(r.delta[sp]==-2)
 end
end
assert(paired)
print("weapon DPS separation tests passed")
