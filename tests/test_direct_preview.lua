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
