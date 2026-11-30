local _,ns=...
local M={}
ns.BuffModel=M

local policies={none={},self={own=true},external={external=true},self_and_external={own=true,external=true}}

function M.resolve(snapshot,policy,external)
    local options=policies[policy]
    if not options or (external~=nil and (not options.external or type(external)~="table")) then
        return nil,"unsupported_reference_buffs"
    end
    local data=ns.SpellMechanicData.buffs
    local winners={}
    local function consider(id,record,source)
        local previous=winners[record.group]
        if not previous or record.value>previous.value
            or (record.value==previous.value and source==previous.source and id<previous.id) then
            winners[record.group]={id=id,stat=record.stat,value=record.value,source=source}
        end
    end
    if options.own then
        local book=snapshot.spellbook
        if type(book)~="table" or book.status~="captured" or type(book.entries)~="table" then
            return nil,"incomplete_spellbook"
        end
        for _,entry in pairs(book.entries) do
            if type(entry)~="table" or type(entry.id)~="number" then return nil,"incomplete_spellbook" end
            local record=data[entry.id]
            if record and not entry.passive and record.class==snapshot.character.class
                and snapshot.character.level>=record.level then
                consider(entry.id,record,"selfBuffs")
            end
        end
    end
    if external then
        local count=0
        for index,id in pairs(external) do
            if type(index)~="number" or index%1~=0 or index<1 or index>#external or not data[id] then
                return nil,"unsupported_external_buff"
            end
            count=count+1
            consider(id,data[id],"externalBuffs")
        end
        if count~=#external then return nil,"unsupported_external_buff" end
    end
    local layers={selfBuffs={},externalBuffs={},active=winners}
    for _,record in pairs(winners) do
        local layer=layers[record.source]
        layer[record.stat]=(layer[record.stat] or 0)+record.value
    end
    return layers
end