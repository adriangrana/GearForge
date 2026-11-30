local ns={}
assert(loadfile("addon/GearForge/GearOptions.lua"))("GearForge",ns)
local function item(id,slot,loc,stats,level)
 return {id=id,slot=slot,name="Item "..id,itemString="item:"..id,modifierStatus="ok",equipLoc=loc,stats=stats,minLevel=level or 1,equippable=true}
end
local sp="ITEM_MOD_SPELL_POWER_SHORT"
local str="ITEM_MOD_STRENGTH_SHORT"
local staff=item(1,16,"INVTYPE_2HWEAPON",{[sp]=54})
local dagger=item(2,1,"INVTYPE_WEAPONMAINHAND",{[sp]=52})
local orb=item(3,2,"INVTYPE_HOLDABLE",{ITEM_MOD_SPIRIT_SHORT=8})
local head=item(4,1,"INVTYPE_HEAD",{[str]=3})
local newhead=item(5,3,"INVTYPE_HEAD",{[str]=7})
local ring=item(6,4,"INVTYPE_FINGER",{[str]=2})
local high=item(7,5,"INVTYPE_HEAD",{[str]=99},60)
local s={character={class="WARRIOR",level=30},equipped={staff,head},bags={dagger,orb,newhead,ring,high}}
local rows=ns.GearOptions.build(s,false)
assert(#rows==5)
local paired,helmet,rings=false,false,0
for _,r in ipairs(rows) do
 if r.slot==16 and #r.candidate==2 then paired=true;assert(r.delta[sp]==-2) end
 if r.slot==1 then helmet=true;assert(r.delta[str]==4) end
 if r.slot==11 or r.slot==12 then rings=rings+1 end
end
assert(paired and helmet and rings==2)
local sword=item(8,6,"INVTYPE_WEAPON",{[str]=5})
local dual={character={class="ROGUE",level=30},equipped={dagger},bags={sword}}
for _,r in ipairs(ns.GearOptions.build(dual,true)) do
 if #r.candidate==2 then assert(r.candidate[1]~=r.candidate[2]) end
end
print("generic gear options tests passed")
