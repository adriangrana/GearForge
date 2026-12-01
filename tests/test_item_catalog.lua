local ns={}
for _,name in ipairs({"SpellMechanicData","ItemCatalog","EquipmentModel"}) do
    assert(loadfile("addon/GearForge/"..name..".lua"))("GearForge",ns)
end
local categories,total,static,effects={},{},0,0
for id,record in pairs(ns.ItemCatalog) do
    total[#total+1]=id
    categories[record.category]=true
    assert(type(record.name)=="string" and #record.name>0)
    assert(ns.EquipmentModel.catalogItem(id)==record)
    if record.status=="static_candidate" then
        static=static+1
        assert(ns.SpellMechanicData.staticItems[id] and not record.effects and not record.restrictions)
    else
        assert(not ns.SpellMechanicData.staticItems[id])
    end
    if record.effects then
        effects=effects+1
        assert(record.status=="unsupported_item_effect")
    end
end
assert(#total==7423 and static==939 and effects==2068)
for _,name in ipairs({"Cloth","Leather","Mail","Plate","One-handed weapons","Two-handed weapons","Held off-hands",
    "Shields","Relics","Wands","Ranged weapons","Rings","Necklaces","Trinkets","Cloaks","Other armor","Unclassified in source"}) do
    assert(categories[name],name)
end
local orb=assert(ns.EquipmentModel.catalogItem(11859))
assert(orb.name=="Jademoon Orb" and orb.category=="Held off-hands" and orb.reqLvl==nil)
assert(ns.SpellMechanicData.staticItems[11859].stats["13"]==8)
print("full pinned equipment catalog coverage passed")