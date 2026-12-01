local _,ns=...
local M={}
ns.EquipmentModel=M

local statNames={["0"]="strength",["1"]="agility",["2"]="stamina",["3"]="intellect",["4"]="healingPower",["5"]="spellPower",["13"]="spirit",
    ["17"]="hitRating",["18"]="critRating",["27"]="armor"}
local function integer(value,minimum,maximum)
    return type(value)=="number" and value>=minimum and value<=maximum and value%1==0
end

function M.catalogItem(id)
    return ns.ItemCatalog and ns.ItemCatalog[id]
end

local function lookup(id)
    local entry=M.catalogItem(id)
    if entry and entry.status~="static_candidate" then return nil,entry.status end
    if ns.SpellMechanicData.specialItems[id] then return nil,"unsupported_item_effect" end
    return ns.SpellMechanicData.staticItems[id],"unsupported_item"
end

local function resolve(item,slot,level)
    local catalog,reason=lookup(item.id)
    if not catalog then return nil,reason end
    local required=catalog.requiredLevel or item.minLevel
    if not integer(required,0,60) then return nil,"item_level_requirement_unverified" end
    if catalog.slot~=slot or level<required then return nil,"unsupported_item_slot_or_level" end
    if item.itemLevel~=catalog.itemLevel then return nil,"unsupported_item_scaling" end
    local payload=item.itemString
    if item.modifierStatus~="ok" or type(payload)~="string" or #payload>256 or not payload:match("^item:[%d:%-]+$") then
        return nil,"missing_item_payload"
    end
    local fields={}
    for field in (payload..":"):gmatch("(.-):") do
        if field~="" and not field:match("^%-?%d+$") and field~="item" then return nil,"invalid_item_payload" end
        fields[#fields+1]=field
    end
    if #fields<14 or tonumber(fields[2])~=item.id then return nil,"invalid_item_payload" end
    if item.enchantId~=0 or item.randomSuffixId~=0 then return nil,"unsupported_item_modifier" end
    for index=3,#fields do
        local value=fields[index]=="" and 0 or tonumber(fields[index])
        if not (index==10 and integer(value,0,60) or index==11 and integer(value,0,1e9)
            or index==13 and value==1 or value==0) then return nil,"unsupported_item_modifier" end
    end
    local stats={}
    for id,value in pairs(catalog.stats) do
        local name=statNames[id]
        if not name then return nil,"unsupported_item_stat" end
        stats[name]=value
    end
    return {id=item.id,itemString=payload,sourceSlot=item.slot,sourceBag=item.bag,stats=stats}
end

local function assemble(slots)
    local stats={}
    for _,item in pairs(slots) do
        for key,value in pairs(item.stats) do stats[key]=(stats[key] or 0)+value end
    end
    return {slots=slots,stats=stats,provenance="pinned_base_equipment",revision=ns.SpellMechanicData.revision}
end

function M.hoverDelta(snapshot,itemString,itemLevel,minLevel)
    local character=type(snapshot)=="table" and snapshot.character
    if type(character)~="table" or not integer(character.level,1,60) or type(snapshot.equipped)~="table"
        or (snapshot.warnings~=nil and (type(snapshot.warnings)~="table" or next(snapshot.warnings))) then
        return nil,"incomplete_equipment_capture"
    end
    local id=type(itemString)=="string" and tonumber(itemString:match("^item:(%d+):"))
    local catalog,reason=lookup(id)
    if not catalog then return nil,reason end
    local candidate
    candidate,reason=resolve({id=id,itemLevel=itemLevel,minLevel=minLevel,itemString=itemString,modifierStatus="ok",enchantId=0,
        randomSuffixId=0},catalog.slot,character.level)
    if not candidate then return nil,reason end
    local previous
    for _,item in pairs(snapshot.equipped) do
        if type(item)~="table" then return nil,"incomplete_equipment_capture" end
        if item.slot==catalog.slot then
            if previous or item.location~="equipped" then return nil,"invalid_equipped_slot" end
            previous,reason=resolve(item,catalog.slot,character.level)
            if not previous then return nil,reason end
        end
    end
    local delta={}
    for key,value in pairs(candidate.stats) do delta[key]=value end
    for key,value in pairs(previous and previous.stats or {}) do delta[key]=(delta[key] or 0)-value end
    return {slot=catalog.slot,delta=delta,replaced=previous and previous.itemString,status="static_catalog_delta"}
end

local handLocs={"INVTYPE_WEAPONMAINHAND","INVTYPE_WEAPON","INVTYPE_WEAPONOFFHAND","INVTYPE_2HWEAPON"}
local proficiency={[1]={196,197},[2]={1180,1180},[3]={15590,15590},[4]={198,199},
    [6]={200,200},[7]={9116,9116},[8]={227,227},[9]={201,202}}
local function weaponLoc(row)
    if row.weaponType==5 then return "INVTYPE_HOLDABLE" end
    if row.weaponType==7 then return "INVTYPE_SHIELD" end
    return handLocs[row.handType]
end

function M.weaponSwaps(snapshot,itemString,itemLevel,loc,dual,knows,minLevel)
    local character=snapshot and snapshot.character
    if not character or not integer(character.level,1,60) or type(snapshot.equipped)~="table"
        or (snapshot.warnings~=nil and (type(snapshot.warnings)~="table" or next(snapshot.warnings))) then
        return nil,"incomplete_equipment_capture"
    end
    local level=character.level
    local function getRow(link)
        return lookup(type(link)=="string" and tonumber(link:match("^item:(%d+):")))
    end
    local candidate,reason=getRow(itemString)
    if not candidate then return nil,reason end
    if not candidate.weaponType or weaponLoc(candidate)~=loc then return nil,"weapon_slot_mismatch" end
    local id=tonumber(itemString:match("^item:(%d+):"))
    local added
    added,reason=resolve({id=id,itemString=itemString,itemLevel=itemLevel,minLevel=minLevel,modifierStatus="ok",enchantId=0,
        randomSuffixId=0},candidate.slot,level)
    if not added then return nil,reason end
    local equipped,stats,expected,learned={},{},{},{}
    local function skill(row)
        local spells=proficiency[row.weaponType]
        return spells and spells[row.handType==4 and 2 or 1]
    end
    for _,item in pairs(snapshot.equipped) do
        if item.slot==16 or item.slot==17 then
            if equipped[item.slot] or item.location~="equipped" then return nil,"invalid_equipped_slot" end
            local row,why=getRow(item.itemString)
            if not row then return nil,why end
            if not row.weaponType or weaponLoc(row)~=item.equipLoc then return nil,"weapon_slot_mismatch" end
            local entry
            entry,why=resolve(item,row.slot,level)
            if not entry then return nil,why end
            equipped[item.slot]={loc=item.equipLoc,link=item.itemString}
            expected[item.slot]=item.itemString
            stats[item.itemString]=entry.stats
            local spell=skill(row)
            if spell then learned[spell]=true end
        end
    end
    local function usable(row)
        local spell=skill(row)
        return row.weaponType==5 or (spell and (learned[spell] or type(knows)=="function" and knows(spell)==true))
    end
    if not usable(candidate) then return nil,"weapon_proficiency_unverified" end
    local bags={}
    for _,item in ipairs(snapshot.bags or {}) do
        local row=getRow(item.itemString)
        if item.location=="bag" and item.equippable==true and row and row.weaponType and weaponLoc(row)==item.equipLoc
            and usable(row) then
            local entry=resolve(item,row.slot,level)
            if entry then
                bags[#bags+1]=item
                stats[item.itemString]=entry.stats
            end
        end
    end
    local cases=ns.SwapModel.cases({loc=loc,link=itemString},equipped,bags,dual,level,true)
    local results={}
    for _,case in ipairs(cases) do
        local same=false
        for _,slot in ipairs(case.slots) do if expected[slot]==itemString then same=true end end
        if not same then
            local delta={}
            for _,key in pairs(statNames) do
                delta[key]=ns.SwapModel.delta(case,equipped,added.stats,function(link) return stats[link] end,
                    function(values) return values and (values[key] or 0) end)
            end
            results[#results+1]={slots=case.slots,expected=expected,delta=delta,partner=case.partner,
                partnerSlot=case.partnerSlot,label=case.label}
        end
    end
    if #cases==0 then return nil,"weapon_requires_compatible_main_hand" end
    return results
end

function M.resolvePair(snapshot,bag,slot)
    if type(snapshot)~="table" or snapshot.schemaVersion~=2 or type(snapshot.character)~="table"
        or not integer(snapshot.character.level,1,60) or type(snapshot.equipped)~="table" or type(snapshot.bags)~="table"
        or (snapshot.warnings~=nil and (type(snapshot.warnings)~="table" or next(snapshot.warnings))) then
        return nil,"incomplete_equipment_capture"
    end
    if not integer(bag,0,20) or not integer(slot,1,100) then return nil,"invalid_bag_location" end
    local baseline,alternative={},{}
    for _,item in pairs(snapshot.equipped) do
        if type(item)~="table" or item.location~="equipped" or not integer(item.slot,1,19) or baseline[item.slot] then
            return nil,"invalid_equipped_slot"
        end
        local resolved,reason=resolve(item,item.slot,snapshot.character.level)
        if not resolved then return nil,reason end
        baseline[item.slot]=resolved
        alternative[item.slot]=resolved
    end
    local selected
    for _,item in pairs(snapshot.bags) do
        if type(item)=="table" and item.bag==bag and item.slot==slot then
            if selected or item.location~="bag" or item.equippable~=true then return nil,"invalid_bag_item" end
            selected=item
        end
    end
    if not selected then return nil,"missing_bag_item" end
    local catalog,reason=lookup(selected.id)
    if not catalog then return nil,reason end
    local destination=catalog.slot
    local replacement,reason=resolve(selected,destination,snapshot.character.level)
    if not replacement then return nil,reason end
    alternative[destination]=replacement
    return assemble(baseline),assemble(alternative)
end