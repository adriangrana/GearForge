local ns={}
for _,name in ipairs({"EquipmentModel","DirectPreview","SwapModel"}) do
    assert(loadfile("addon/GearForge/"..name..".lua"))("GearForge",ns)
end
local link="|Hitem:999990:7:::::42::48::::2:11:12|h[Test crafted item]|h"
C_Item={GetItemInfo=function() error("not ready") end,GetItemStats=function() return nil end}
GetItemInfo=function(value)
    assert(value==link)
    return "Test crafted item",nil,2,43,35,nil,nil,nil,"INVTYPE_SHOULDER",7,nil,4,1
end
GetItemStats=function(value)
    assert(value==link)
    return {ITEM_MOD_INTELLECT_SHORT=6}
end
local item=assert(ns.EquipmentModel.readClient(link))
assert(item.itemString=="item:999990:7:::::42::48::::2:11:12" and item.stats.ITEM_MOD_INTELLECT_SHORT==6)
local observed=ns.EquipmentModel.inspect(item,48)
assert(observed.source=="client_instance" and observed.stats.intellect==6 and observed.block=="effects_unverified")
assert(not observed.instance.plain and observed.instance.enchant==7 and observed.instance.suffix==42)
ns.ItemCatalog={[item.id]={status="static_candidate"}}
ns.SpellMechanicData={staticItems={[item.id]={itemLevel=43,stats={["3"]=4}}}}
assert(ns.EquipmentModel.inspect(item,48).block=="instance_effects_unverified")
item.itemString="item:999990::::::::48::::0"
observed=ns.EquipmentModel.inspect(item,48)
assert(observed.stats.intellect==6 and observed.block=="client_catalog_stat_mismatch")
item.stats.ITEM_MOD_INTELLECT_SHORT=4
assert(not ns.EquipmentModel.inspect(item,48).block)
Enum={TooltipDataLineType={ItemSpell=9}}
C_TooltipInfo={GetHyperlink=function() return {lines={{type=9}}} end}
assert(ns.EquipmentModel.inspect(item,48,ns.EquipmentModel.effectHint(link)).block=="unsupported_item_effect")
local old={id=99,itemString="item:99::::::::48::::0",slot=3,stats={ITEM_MOD_INTELLECT_SHORT=2}}
local snapshot={character={level=48},equipped={old}}
local changes=assert(ns.EquipmentModel.clientSwaps(snapshot,item,observed,false,function(entry) return entry end))
assert(#changes==1 and changes[1].delta.intellect==4 and changes[1].expected[3]==old.itemString)
item.equipLoc="INVTYPE_FINGER"
changes=assert(ns.EquipmentModel.clientSwaps(snapshot,item,observed,false,function(entry) return entry end))
assert(#changes==2 and changes[1].slots[1]==11 and changes[2].slots[1]==12)
local staff={id=98,itemString="item:98::::::::48::::0",slot=16,equipLoc="INVTYPE_2HWEAPON",stats={ITEM_MOD_INTELLECT_SHORT=3}}
local main={id=97,itemString="item:97::::::::48::::0",slot=2,bag=1,minLevel=30,equippable=true,modifierStatus="ok",
    equipLoc="INVTYPE_WEAPONMAINHAND",stats={ITEM_MOD_INTELLECT_SHORT=5,ITEM_MOD_DAMAGE_PER_SECOND_SHORT=30}}
snapshot.equipped,snapshot.bags={staff},{main}
item.equipLoc="INVTYPE_HOLDABLE"
changes=assert(ns.EquipmentModel.clientSwaps(snapshot,item,observed,false,function(entry) return entry end,function(partner)
    assert(partner.slot==main.slot and partner.bag==main.bag and partner.link==main.itemString)
    return main
end))
assert(#changes==1 and changes[1].delta.intellect==8 and not changes[1].delta.ITEM_MOD_DAMAGE_PER_SECOND_SHORT)
GetItemStats=function() return {} end
assert(next(assert(ns.EquipmentModel.readClient(link)).stats)==nil)
GetItemStats=nil
local partial,reason=ns.EquipmentModel.readClient(link)
assert(partial.name=="Test crafted item" and not partial.stats and reason=="client_item_stats_unavailable")
GetItemInfo=nil
local unavailable,why=ns.EquipmentModel.readClient(link)
assert(not unavailable and why=="client_item_info_unavailable")