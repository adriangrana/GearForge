local ns={}
for _,file in ipairs({"DirectPreview","SwapModel","RatingModel"}) do
    assert(loadfile("addon/GearForge/"..file..".lua"))("GearForge",ns)
end
local m=ns.SwapModel
local equipped={[16]={link="staff",loc="INVTYPE_2HWEAPON"}}
local function bag(link,loc,level)
    return {itemString=link,name=link,equipLoc=loc,minLevel=level,equippable=true,modifierStatus="ok"}
end
local bags={bag("orb","INVTYPE_HOLDABLE",1),bag("dagger","INVTYPE_WEAPONMAINHAND",40),bag("high","INVTYPE_HOLDABLE",60)}
local cases=m.cases({link="dagger",loc="INVTYPE_WEAPONMAINHAND"},equipped,bags,false,46)
assert(#cases==2 and cases[2].partner.link=="orb")
local stats={staff={ITEM_MOD_INTELLECT_SHORT=10},orb={ITEM_MOD_INTELLECT_SHORT=4}}
local new={ITEM_MOD_INTELLECT_SHORT=5}
assert(m.delta(cases[1],equipped,new,function(k) return stats[k] end,m.intellect)==-5)
assert(m.delta(cases[2],equipped,new,function(k) return stats[k] end,m.intellect)==-1)
local reversed=m.cases({link="orb",loc="INVTYPE_HOLDABLE"},equipped,bags,false,46)
assert(#reversed==1 and reversed[1].partner.link=="dagger")
assert(#m.cases({link="orb",loc="INVTYPE_HOLDABLE"},{},bags,false,46)==1)
local oneHand={[16]={loc="INVTYPE_WEAPONMAINHAND",link="old"}}
local dual=m.cases({link="new",loc="INVTYPE_WEAPON"},oneHand,{bag("other","INVTYPE_WEAPON",1)},true,46,true)
assert(#dual==4 and dual[3].partnerSlot==17 and dual[4].partnerSlot==16)
assert(m.delta(cases[2],equipped,new,function() return nil end,m.intellect)==nil)
local function convert(stat,value) assert(stat==4);return value*.0002 end
assert(math.abs(m.intellectCrit(167,10,convert)-.2)<1e-8)
assert(math.abs(m.intellectCrit(167,-10,convert)+.2)<1e-8)
assert(m.intellectCrit(167,0,nil)==0)
assert(m.intellectCrit(167,10,nil)==nil)
assert(m.intellectCrit(167,10,function() error("unavailable") end)==nil)
assert(math.abs(m.intellectCrit(167,4,convert)-.08)<1e-8)
assert(m.intellectCrit(167,10,function() return 3 end)==nil)
print("swap model tests passed")
