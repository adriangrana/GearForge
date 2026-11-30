local ns={}
for _,file in ipairs({"DirectSpellData","SpellModel","PreviewProfile"}) do
    assert(loadfile("addon/GearForge/"..file..".lua"))("GearForge",ns)
end
local function row(id,mean,cast,coef)
    return {id=id,mean=mean,castMs=cast,spellPowerCoefficient=coef or .8,attackPowerCoefficient=0}
end
local rows={row(10179,365,2500),row(10148,400,3500),row(10205,183,1500),row(1240045,82,1500,0),row(116,78,1000)}
local p=ns.PreviewProfile
local r,mode=p.resolve(rows,{})
assert(r.id==10179 and mode=="auto")
r,mode=p.resolve(rows,{mode="manual",spellId=10148})
assert(r.id==10148 and mode=="manual")
r,mode=p.resolve(rows,{mode="manual",spellId=1})
assert(r==nil and mode=="manual_unavailable")
r,mode=p.resolve(rows,{mode="off"})
assert(r==nil and mode=="off")
r,mode=p.resolve({rows[4],rows[5]},nil)
assert(r==nil and mode=="unsupported")
local alternative=row(10148,600,3500)
assert(p.choose({rows[1],alternative}).id==10148)
print("automatic benchmark selection tests passed")
