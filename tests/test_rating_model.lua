local ns={}
for _,file in ipairs({"DirectSpellData","SpellModel","DirectPreview","RatingModel"}) do
    assert(loadfile("addon/GearForge/"..file..".lua"))("GearForge",ns)
end
local m=ns.RatingModel
assert(m.delta("crit",{}, {ITEM_MOD_CRIT_RATING_SHORT=14},46)==1)
assert(m.delta("hit",{}, {ITEM_MOD_HIT_RATING_SHORT=10},30)==1)
assert(m.delta("haste",{}, {ITEM_MOD_HASTE_RATING_SHORT=100},60)==10)
assert(m.delta("haste",{}, {ITEM_MOD_HASTE_RATING_SHORT=10,ITEM_MOD_SPELL_HASTE_RATING_SHORT=10},46)==nil)
assert(m.delta("crit",{}, {},0)==nil)
assert(math.abs(m.castAfter(2500,0,10)-2500/1.1)<.00001)
assert(math.abs(m.castAfter(2500,10,-10)-2750)<.00001)
assert(m.castAfter(1500,0,10)==nil)
assert(m.castAfter(2500,nil,10)==nil)
assert(m.castAfter(2500,0,-10)==nil)
local buffedCast=3250/1.3
assert(math.abs(m.castAfter(buffedCast,0,10)-3250/(1.3*1.1))<.00001)
local before={[16]={link="main"},[17]={link="off"}}
local stats={main={ITEM_MOD_HASTE_RATING_SHORT=10},off={ITEM_MOD_HASTE_RATING_SHORT=20}}
assert(m.replacementDelta("haste",{slots={16,17}},before,{ITEM_MOD_HASTE_RATING_SHORT=50},function(link) return stats[link] end,46)==2)
local r=assert(ns.DirectPreview.compare(10179,46,134,0,0,2500,m.castAfter(2500,0,10)))
assert(math.abs(r.percent-10)<.00001)
print("rating model tests passed")
