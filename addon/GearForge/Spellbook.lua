-- Generic read-only spellbook capture. No translated tooltip parsing.
local _, ns = ...
local M = {}
ns.Spellbook = M
local function call(fn,...)
    if type(fn)~="function" then return nil end
    local ok,a,b,c,d=pcall(fn,...)
    if ok then return a,b,c,d end
end
local function plain(v,t)
    if issecretvalue and issecretvalue(v) then return nil end
    if t=="number" and (v~=v or v==math.huge or v==-math.huge) then return nil end
    if type(v)==t then return v end
end
local function num(fn,...) return plain(call(fn,...),"number") end
function M.capture()
    local data={status="unavailable",entries={},schools={},resources={},stats={},attributes={}}
    local p,t=call(UnitPowerType,"player")
    data.primaryPowerType=plain(p,"number")
    data.primaryPowerToken=plain(t,"string")
    if data.primaryPowerType~=nil then
        data.resources[tostring(p)]={maximum=num(UnitPowerMax,"player",p),current=num(UnitPower,"player",p)}
    end
    local mana=num(UnitPowerMax,"player",0)
    if mana and mana>0 then data.resources["0"]={maximum=mana,current=num(UnitPower,"player",0)} end
    local idleRegen,castingRegen=call(GetManaRegen)
    data.manaRegen={outOfCastingPerSecond=plain(idleRegen,"number"),whileCastingPerSecond=plain(castingRegen,"number"),
        provenance="client_effective_observation"}
    local idlePower,activePower=call(GetPowerRegen)
    data.powerRegen={inactivePerSecond=plain(idlePower,"number"),activePerSecond=plain(activePower,"number"),
        provenance="client_effective_observation"}
    data.stats.health=num(UnitHealthMax,"player")
    data.stats.currentHealth=num(UnitHealth,"player")
    data.stats.meleeCritPct=num(GetCritChance)
    data.stats.rangedCritPct=num(GetRangedCritChance)
    data.stats.hastePct=num(UnitSpellHaste,"player")
    data.stats.spellHitModifier=num(GetSpellHitModifier)
    data.stats.spellHitRatingPct=CR_HIT_SPELL and num(GetCombatRatingBonus,CR_HIT_SPELL)
    data.stats.spellHasteRatingPct=CR_HASTE_SPELL and num(GetCombatRatingBonus,CR_HASTE_SPELL)
    if data.stats.spellHitModifier and data.stats.spellHitRatingPct then
        data.stats.spellHitPct=data.stats.spellHitModifier+data.stats.spellHitRatingPct
    end
    data.stats.healingPower=num(GetSpellBonusHealing)
    data.stats.dodgePct=num(GetDodgeChance)
    data.stats.parryPct=num(GetParryChance)
    data.stats.blockPct=num(GetBlockChance)
    for index=1,5 do
        local base,effective,positive,negative=call(UnitStat,"player",index)
        data.stats["attribute"..index]=plain(effective,"number")
        data.attributes[tostring(index)]={base=plain(base,"number"),effective=plain(effective,"number"),
            positive=plain(positive,"number"),negative=plain(negative,"number"),provenance="client_reported_not_gear_decomposed"}
    end
    local base,pos,neg=call(UnitAttackPower,"player")
    if plain(base,"number") and plain(pos,"number") and plain(neg,"number") then data.stats.attackPower=base+pos+neg end
    for school=2,7 do data.schools[tostring(school)]={power=num(GetSpellBonusDamage,school),critPct=num(GetSpellCritChance,school)} end
    local book=C_SpellBook
    local bank=Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player
    if not book or bank==nil then return data end
    local lines=num(book.GetNumSpellBookSkillLines)
    if not lines then return data end
    local count,skipped,incomplete=0,0,0
    for line=1,lines do
        local info=call(book.GetSpellBookSkillLineInfo,line)
        if type(info)=="table" and plain(info.itemIndexOffset,"number") and plain(info.numSpellBookItems,"number") then
            for slot=info.itemIndexOffset+1,info.itemIndexOffset+info.numSpellBookItems do
                local kind,action,id=call(book.GetSpellBookItemType,slot,bank)
                id=plain(id,"number")
                if id and id>0 then
                    local row={id=id,baseId=plain(action,"number"),itemType=plain(kind,"number"),skillLine=line,
                        passive=plain(call(book.IsSpellBookItemPassive,slot,bank),"boolean"),
                        levelLearned=num(book.GetSpellBookItemLevelLearned,slot,bank),costs={}}
                    local detail=C_Spell and call(C_Spell.GetSpellInfo,id)
                    if type(detail)=="table" then row.name=plain(detail.name,"string");row.castTimeMs=plain(detail.castTime,"number") end
                    local costs=C_Spell and call(C_Spell.GetSpellPowerCost,id)
                    row.costStatus=type(costs)=="table" and "captured" or "unavailable"
                    if type(costs)=="table" then
                        for j,c in ipairs(costs) do row.costs[tostring(j)]={type=plain(c.type,"number"),cost=plain(c.cost,"number"),minCost=plain(c.minCost,"number")} end
                    end
                    data.entries[tostring(slot)]=row
                    count=count+1
                elseif plain(kind,"number")==nil then incomplete=incomplete+1
                else skipped=skipped+1 end
            end
        else incomplete=incomplete+1 end
    end
    data.count=count
    data.skippedNonSpellOrUnavailable=skipped
    data.incompleteSkillLines=incomplete
    data.status=count>0 and (incomplete==0 and "captured" or "partial") or "unavailable"
    return data
end
function M.format(data)
    local lines={"GENERAL SPELLBOOK | ALL CLASSES","Status: "..data.status,
        "Spell entries: "..tostring(data.count or 0),"Primary resource: "..tostring(data.primaryPowerToken or "?"),
        "Diagnostic only. No simulated DPS.",""}
    local slots={}
    for s in pairs(data.entries) do slots[#slots+1]=tonumber(s) end
    table.sort(slots)
    for _,slot in ipairs(slots) do
        local s=data.entries[tostring(slot)]
        lines[#lines+1]=string.format("%s (%d) | %s",s.name or "Unknown spell",s.id,s.passive and "passive" or "active/unknown")
    end
    return table.concat(lines,"\n")
end
