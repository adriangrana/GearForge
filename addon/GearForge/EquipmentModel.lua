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

local function readable(value)
    return not issecretvalue or not issecretvalue(value)
end

local function invoke(fn,...)
    if type(fn)~="function" then return end
    local ok,a,b,c,d,e,f,g,h,i,j,k,l,m=pcall(fn,...)
    if ok then return a,b,c,d,e,f,g,h,i,j,k,l,m end
end

function M.itemPayload(link)
    if not readable(link) or type(link)~="string" then return nil,"missing_item_payload" end
    local payload=link:match("|H(item:[^|]+)|h") or link:match("^(item:[^|]+)$")
    local field=payload and payload:match("^item:([^:]+)")
    local id=field and field:match("^%d+$") and tonumber(field)
    if not integer(id,1,2147483647) or #payload>4096 then return nil,"missing_item_payload" end
    return payload,id
end

local function modifiers(payload)
    local fields={}
    for field in (payload..":"):gmatch("(.-):") do fields[#fields+1]=field end
    local plain=#fields>=14
    for index=3,#fields do
        local value=fields[index]=="" and 0 or tonumber(fields[index])
        if not (index==10 and integer(value,0,60) or index==11 and integer(value,0,1e9)
            or index==13 and value==1 or value==0) then plain=false end
    end
    return {plain=plain,enchant=tonumber(fields[3]),suffix=tonumber(fields[8])}
end

function M.itemIdentity(link)
    local payload,id=M.itemPayload(link)
    if not payload then return nil,id end
    local instance=modifiers(payload)
    return {id=id,itemString=payload,enchantId=instance.enchant or 0,randomSuffixId=instance.suffix or 0,modifierStatus="ok"}
end

local function numberField(value)
    if readable(value) and type(value)=="number" and value==value and math.abs(value)<math.huge then return value end
end

local function clientAttributes(link)
    local invalid=false
    local function attributes(fn,source)
        local stats=invoke(fn,link)
        if not readable(stats) or type(stats)~="table" then return end
        local values={}
        for key,value in pairs(stats) do
            if not readable(key) or type(key)~="string" or not numberField(value) then invalid=true;return end
            values[key]=value
        end
        return values,source
    end
    local values,source=attributes(C_Item and C_Item.GetItemStats,"C_Item.GetItemStats")
    if not values then values,source=attributes(GetItemStats,"GetItemStats") end
    return values,source,not values and (invalid and "client_item_stats_invalid" or "client_item_stats_unavailable") or nil
end

function M.readClient(link)
    local item,why=M.itemIdentity(link)
    if not item then return nil,why end
    local function metadata(fn,source)
        local name,_,quality,ilvl,minimum,_,_,_,loc,icon,_,classId,subclassId=invoke(fn,link)
        if readable(name) and type(name)=="string" and name~="" and readable(loc) and type(loc)=="string" then
            item.name,item.equipLoc,item.itemLevel,item.minLevel=name,loc,numberField(ilvl),numberField(minimum)
            item.quality,item.icon,item.classId,item.subclassId=numberField(quality),numberField(icon),numberField(classId),numberField(subclassId)
            return source
        end
    end
    local info=metadata(C_Item and C_Item.GetItemInfo,"C_Item.GetItemInfo") or metadata(GetItemInfo,"GetItemInfo")
    if not info then return nil,"client_item_info_unavailable" end
    local equippable=invoke(C_Item and C_Item.IsEquippableItem,link)
    if not readable(equippable) or type(equippable)~="boolean" then equippable=invoke(IsEquippableItem,link) end
    if readable(equippable) and type(equippable)=="boolean" then item.equippable=equippable end
    local values,stats,reason=clientAttributes(link)
    item.stats=values
    return item,reason,{info=info,stats=stats}
end

local clientAliases={ITEM_MOD_STRENGTH_SHORT="strength",ITEM_MOD_AGILITY_SHORT="agility",ITEM_MOD_STAMINA_SHORT="stamina",
    ITEM_MOD_INTELLECT_SHORT="intellect",ITEM_MOD_SPIRIT_SHORT="spirit",ITEM_MOD_ARMOR_SHORT="armor",RESISTANCE0_NAME="armor",
    ITEM_MOD_SPELL_POWER_SHORT="spellPower",ITEM_MOD_SPELL_DAMAGE_DONE_SHORT="spellPower",
    ITEM_MOD_HEALING_DONE_SHORT="healingPower",ITEM_MOD_HIT_RATING_SHORT="hitRating",ITEM_MOD_SPELL_HIT_RATING_SHORT="hitRating",
    ITEM_MOD_CRIT_RATING_SHORT="critRating",ITEM_MOD_SPELL_CRIT_RATING_SHORT="critRating"}

function M.effectHint(link)
    local data=invoke(C_TooltipInfo and C_TooltipInfo.GetHyperlink,link)
    local kinds=Enum and Enum.TooltipDataLineType
    if not readable(data) or type(data)~="table" or not kinds or not readable(data.lines) or type(data.lines)~="table" then
        return "unavailable"
    end
    for _,line in ipairs(data.lines) do
        if readable(line) and type(line)=="table" and readable(line.type) then
            if (kinds.ItemSpell and line.type==kinds.ItemSpell) or (kinds.ItemSetName and line.type==kinds.ItemSetName)
                or (kinds.ItemSetBonus and line.type==kinds.ItemSetBonus) then return "detected" end
        end
    end
    return "no_typed_hint"
end

function M.inspect(item,level,hint)
    local record=M.catalogItem(item.id)
    local static=ns.SpellMechanicData and ns.SpellMechanicData.staticItems[item.id]
    local instance=type(item.itemString)=="string" and modifiers(item.itemString) or {}
    local required=item.minLevel
    local legality="unverified"
    if integer(level,1,60) and integer(required,0,60) and required>level then legality="level_blocked"
    elseif item.equippable==false then legality="not_equippable"
    elseif item.location=="equipped" then legality="equipped"
    elseif record and record.restrictions then legality="restrictions_unverified" end
    local out={catalog=record,instance=instance,legality=legality,effectHint=hint or "unchecked"}
    if type(item.stats)=="table" and instance.plain~=nil and item.itemString:match("^item:(%d+)")==tostring(item.id) then
        local values={}
        for key,value in pairs(item.stats) do
            local canonical=clientAliases[key] or key
            if type(key)~="string" or type(value)~="number" or value~=value or math.abs(value)==math.huge
                or (values[canonical]~=nil and values[canonical]~=value) then
                out.block="client_item_stats_invalid"
                return out
            end
            values[canonical]=value
        end
        out.stats,out.source=values,"client_instance"
    end
    if legality=="level_blocked" or legality=="not_equippable" then out.block=legality
    elseif hint=="detected" or (record and record.effects) then out.block="unsupported_item_effect"
    elseif legality=="restrictions_unverified" then out.block=legality
    elseif not record then out.block="effects_unverified"
    elseif not instance.plain then out.block="instance_effects_unverified"
    elseif not static or record.status~="static_candidate" then out.block=record.status
    elseif item.itemLevel~=static.itemLevel then out.block="unsupported_item_scaling"
    elseif out.stats then
        for key,value in pairs(static.stats) do
            if (out.stats[statNames[key]] or 0)~=value then out.block="client_catalog_stat_mismatch" end
        end
        for key,value in pairs(out.stats) do
            local expected=0
            for id,name in pairs(statNames) do if name==key then expected=static.stats[id] or 0;break end end
            if value~=expected and key~="ITEM_MOD_DAMAGE_PER_SECOND_SHORT" then out.block="client_catalog_stat_mismatch" end
        end
    else out.block="client_item_stats_unavailable" end
    return out
end

function M.performanceBlock(result)
    if result.block~="client_item_stats_unavailable" then return result.block end
end

function M.diagnose(equipped,bags,warnings,level)
    local lines={}
    local base={}
    local function availability(label,fn)
        return label..": "..(type(fn)=="function" and "available" or "unavailable")
    end
    lines[#lines+1]=availability("C_Item.GetItemInfo",C_Item and C_Item.GetItemInfo).." | "..availability("GetItemInfo",GetItemInfo)
    lines[#lines+1]=availability("C_Item.GetItemStats",C_Item and C_Item.GetItemStats).." | "..availability("GetItemStats",GetItemStats)
    lines[#lines+1]=availability("C_TooltipInfo.GetHyperlink",C_TooltipInfo and C_TooltipInfo.GetHyperlink)
    for _,warning in ipairs(warnings) do lines[#lines+1]="Scan: "..warning end
    for _,group in ipairs({equipped,bags}) do
        for _,item in ipairs(group) do
            local result=M.inspect(item,level,item.clientEffectHint)
            local where=item.bag and ("Bag "..item.bag..":"..item.slot) or ("Equipped "..item.slot)
            local evidence=item.clientEvidence or {}
            local count=0
            for _ in pairs(item.stats or {}) do count=count+1 end
            lines[#lines+1]=""
            lines[#lines+1]=where.." | "..(item.name or ("ID "..item.id)).." | "..(item.equipLoc or "?")
            lines[#lines+1]=(item.itemString or "missing_item_payload").." | enchant="..tostring(item.enchantId or "?")
                .." suffix="..tostring(item.randomSuffixId or "?").." | "..(result.instance.plain and "base" or "modified or incomplete")
            lines[#lines+1]="Info: "..(evidence.info or "unavailable").." | Stats: "..(evidence.stats or "unavailable").." ("..count..")"
                ..(item.clientIssue and (" | "..item.clientIssue) or "")
            lines[#lines+1]="Catalog: "..(result.catalog and result.catalog.status or "absent").." | Equip: "..result.legality
                .." | Effect hint: "..result.effectHint.." | "..(result.block or "static evidence only; profile checks remain")
            if result.instance.plain==false and item.stats and evidence.stats then
                if not base[item.id] then
                    local stats,source=clientAttributes("item:"..item.id)
                    base[item.id]={stats=stats,source=source}
                end
                local reference=base[item.id]
                if reference.stats and reference.source==evidence.stats then
                    local changed={}
                    for key,value in pairs(item.stats) do if value~=reference.stats[key] then changed[#changed+1]=key end end
                    for key in pairs(reference.stats) do if not item.stats[key] then changed[#changed+1]=key end end
                    table.sort(changed)
                    lines[#lines+1]="Full link vs base API: "..(#changed>0 and table.concat(changed,", ") or "same returned stats")
                else lines[#lines+1]="Full link vs base API: not comparable" end
            end
        end
    end
    return table.concat(lines,"\n")
end

function M.clientSwaps(snapshot,item,observed,dual,read,readBag)
    local level=snapshot.character.level
    if not observed.stats then return nil,"client_item_stats_unavailable" end
    if not integer(item.minLevel,0,60) then return nil,"item_level_requirement_unverified" end
    if item.equippable==false then return nil,"not_equippable" end
    if item.minLevel>level then return nil,"level_blocked" end
    if type(snapshot.equipped)~="table" or (snapshot.warnings and next(snapshot.warnings)) then
        return nil,"incomplete_equipment_capture"
    end
    local equipped,instances,expected={}, {}, {}
    for _,entry in ipairs(snapshot.equipped) do
        if not integer(entry.slot,1,19) or instances[entry.slot] then return nil,"invalid_equipped_slot" end
        instances[entry.slot]=entry
        expected[entry.slot]=entry.itemString
        if not entry.itemString then return nil,"missing_item_payload" end
        equipped[entry.slot]={loc=entry.equipLoc,link=entry.itemString}
    end
    if (equipped[16] and not equipped[16].loc) or (equipped[17] and not equipped[17].loc) then
        return nil,"client_item_info_unavailable"
    end
    local cases=ns.SwapModel.cases({loc=item.equipLoc,link=item.itemString},equipped,readBag and snapshot.bags or nil,dual,level)
    local results,failed={},nil
    local weaponDps="ITEM_MOD_DAMAGE_PER_SECOND_SHORT"
    local cached={}
    local function add(delta,stats,sign)
        for key,value in pairs(stats) do
            if key~=weaponDps then delta[key]=(delta[key] or 0)+sign*value end
        end
    end
    for _,case in ipairs(cases) do
        local delta,block,same={},nil,false
        add(delta,observed.stats,1)
        if case.partner then
            local partner,why=readBag(case.partner)
            local stats=partner and M.inspect(partner,level).stats
            if stats then add(delta,stats,1) else block=why or "client_item_stats_unavailable" end
        end
        for _,slot in ipairs(case.slots) do
            if block then break end
            local old=instances[slot]
            if old then
                if old.itemString==item.itemString then same=true;break end
                if not cached[slot] then
                    local previous,why=read(old,slot)
                    cached[slot]={stats=previous and M.inspect(previous,level).stats,reason=why}
                end
                local previous=cached[slot]
                if not previous.stats then block=previous.reason or "equipped_stats_unavailable";break end
                add(delta,previous.stats,-1)
            end
        end
        if block then failed=block
        elseif not same then results[#results+1]={slots=case.slots,expected=expected,delta=delta,label=case.label,partner=case.partner} end
    end
    if #results>0 then return results end
    return nil,failed or (#cases>0 and "already_equipped" or "no_structural_swap")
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
    local observed=M.inspect(item,level)
    if observed.block=="client_catalog_stat_mismatch" or observed.block=="client_item_stats_invalid"
        or observed.block=="unsupported_item_effect" or observed.block=="restrictions_unverified" then
        return nil,observed.block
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