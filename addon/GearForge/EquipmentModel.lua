local _,ns=...
local M={}
ns.EquipmentModel=M

local statNames={["2"]="stamina",["3"]="intellect",["4"]="healingPower",["5"]="spellPower",["13"]="spirit",
    ["17"]="hitRating",["18"]="critRating",["27"]="armor"}
local function integer(value,minimum,maximum)
    return type(value)=="number" and value>=minimum and value<=maximum and value%1==0
end

local function lookup(id)
    if ns.SpellMechanicData.specialItems[id] then return nil,"unsupported_item_effect" end
    return ns.SpellMechanicData.staticItems[id],"unsupported_item"
end

local function resolve(item,slot,level)
    local catalog,reason=lookup(item.id)
    if not catalog then return nil,reason end
    if catalog.slot~=slot or level<catalog.requiredLevel then return nil,"unsupported_item_slot_or_level" end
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

function M.hoverDelta(snapshot,itemString,itemLevel)
    local character=type(snapshot)=="table" and snapshot.character
    if type(character)~="table" or not integer(character.level,1,60) or type(snapshot.equipped)~="table"
        or (snapshot.warnings~=nil and (type(snapshot.warnings)~="table" or next(snapshot.warnings))) then
        return nil,"incomplete_equipment_capture"
    end
    local id=type(itemString)=="string" and tonumber(itemString:match("^item:(%d+):"))
    local catalog,reason=lookup(id)
    if not catalog then return nil,reason end
    local candidate
    candidate,reason=resolve({id=id,itemLevel=itemLevel,itemString=itemString,modifierStatus="ok",enchantId=0,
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