local ns={}
for _,file in ipairs({"DirectSpellData","SpellModel","DirectPreview"}) do
    assert(loadfile("addon/GearForge/"..file..".lua"))("GearForge",ns)
end
local m=ns.DirectPreview
local r=assert(m.compare(10179,46,134,0,8,2500))
assert(math.abs(r.baseline-143.0704)<.001)
assert(math.abs(r.delta-2.6048)<.001)
assert(math.abs(r.damageDelta-6.512)<.001)
assert(r.percent>1.8 and r.percent<1.9)
assert(r.status=="direct_only")
assert(m.compare(10179,46,134,0,0,2500).delta==0)
assert(m.compare(10179,46,134,0,-8,2500).delta<0)
assert(not m.compare(10179,46,134,0,8,1000))
assert(not m.compare(10179,30,134,0,8,2500))
assert(not m.compare(1240045,46,134,0,8,2500))
assert(m.powerDelta({}, {ITEM_MOD_SPELL_POWER_SHORT=8})==8)
assert(m.powerDelta({ITEM_MOD_SPELL_POWER_SHORT=7}, {})==-7)
assert(m.slots.INVTYPE_FEET==8 and not m.slots.INVTYPE_2HWEAPON)
print("direct preview tests passed")

local equipped={[16]={link="main",loc="INVTYPE_WEAPONMAINHAND"},[17]={link="off",loc="INVTYPE_HOLDABLE"},[11]={link="ring",loc="INVTYPE_FINGER"}}
local stats={main={ITEM_MOD_SPELL_POWER_SHORT=20},off={ITEM_MOD_SPELL_POWER_SHORT=10},ring={ITEM_MOD_SPELL_POWER_SHORT=5}}
local function read(link) return stats[link] end
local cases=m.replacements("INVTYPE_2HWEAPON",equipped,false)
assert(#cases==1 and #cases[1].slots==2)
assert(m.replacementDelta(cases[1],equipped,{ITEM_MOD_SPELL_POWER_SHORT=40},read)==10)
cases=m.replacements("INVTYPE_WEAPONMAINHAND",equipped,false)
assert(m.replacementDelta(cases[1],equipped,{ITEM_MOD_SPELL_POWER_SHORT=40},read)==20)
cases=m.replacements("INVTYPE_FINGER",equipped,false)
assert(#cases==2 and m.replacementDelta(cases[1],equipped,{},read)==-5)
assert(m.replacementDelta(cases[2],equipped,{},read)==0)
assert(#m.replacements("INVTYPE_WEAPON",equipped,true)==2)
assert(#m.replacements("INVTYPE_WEAPON",equipped,false)==1)
equipped[16].loc="INVTYPE_2HWEAPON";equipped[17]=nil
assert(#m.replacements("INVTYPE_HOLDABLE",equipped,false)==0)
assert(#m.replacements("INVTYPE_WEAPON",equipped,true)==1)
assert(m.replacementDelta({slots={16}},equipped,{},function() return nil end)==nil)
print("replacement cases passed")
