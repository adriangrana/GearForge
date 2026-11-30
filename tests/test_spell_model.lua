local ns={}
assert(loadfile("addon/GearForge/DirectSpellData.lua"))("GearForge",ns)
assert(loadfile("addon/GearForge/SpellModel.lua"))("GearForge",ns)
local count=0
for id,d in pairs(ns.DirectSpellData) do
 assert(type(id)=="number" and #d==13);count=count+1
end
assert(count==511)
local m=ns.SpellModel
local a=assert(m.direct(10179,46,134,0))
local b=assert(m.direct(10179,46,142,0))
assert(math.abs(a.mean-357.676)<.001)
assert(math.abs(b.mean-a.mean-6.512)<.001)
assert(not m.direct(10179,30,134,0))
assert(not m.direct(-1,46,134,0))
local c=assert(m.direct(10179,60,134,0))
assert(math.abs(c.mean-362.276)<.001)
assert(not m.direct(10179,46,nil,0))
local snapshot={character={level=46,class="MAGE"},spellbook={schools={["5"]={power=134}},stats={attackPower=0},entries={a={id=10179,name="Frostbolt",passive=false,castTimeMs=2500},b={id=10179,passive=false}}}}
local known=m.known(snapshot)
assert(#known==1 and known[1].id==10179)
print("spell model tests passed")
