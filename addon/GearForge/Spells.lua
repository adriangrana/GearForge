-- Read-only combat inputs for the leveling engine. No combat actions.
local _, ns = ...
local M = {}
ns.Spells = M
-- Frostbolt rank IDs: wowsims/forever sim/mage/spell_data_auto_gen.go.
local frostbolt = {116,205,837,7322,8406,8407,8408,10179,10180,10181,25304}
local function call(fn,...)
    if type(fn) ~= "function" then return nil end
    local ok,a,b,c,d,e = pcall(fn,...)
    if ok then return a,b,c,d,e end
end
local function plain(v,kind)
    if issecretvalue and issecretvalue(v) then return nil end
    if type(v) == kind then return v end
end
local function number(fn,...)
    return plain(call(fn,...),"number")
end
local function known(id)
    for _, fn in ipairs({IsPlayerSpell or false, IsSpellKnown or false,
            (C_SpellBook and C_SpellBook.IsSpellKnown) or false}) do
        local value = plain(call(fn,id),"boolean")
        if value ~= nil then return value end
    end
end
function M.capture()
    local _, class = UnitClass("player")
    local result = {status="partial", school="frost", spells={}}
    if class ~= "MAGE" then result.status="unsupported_class"; return result end
    result.stats = {
        spellPower=number(GetSpellBonusDamage,5),
        critPct=number(GetSpellCritChance,5),
        hastePct=number(UnitSpellHaste,"player"),
        spellHitModifier=number(GetSpellHitModifier),
        mana=number(UnitPowerMax,"player",0),
        intellect=plain(select(2,call(UnitStat,"player",4)),"number"),
        spirit=plain(select(2,call(UnitStat,"player",5)),"number")
    }
    local count, unknown = 0,0
    for _, id in ipairs(frostbolt) do
        local k = known(id)
        local row = {id=id, knownStatus=k == nil and "unknown" or (k and "known" or "not_known")}
        if k == nil then unknown=unknown+1 end
        if k then
            count=count+1
            local info=C_Spell and call(C_Spell.GetSpellInfo,id)
            if type(info)=="table" then
                row.name=plain(info.name,"string")
                row.castTimeMs=plain(info.castTime,"number")
            end
            row.description=C_Spell and plain(call(C_Spell.GetSpellDescription,id),"string")
            local costs=C_Spell and call(C_Spell.GetSpellPowerCost,id)
            if type(costs)=="table" then
                for _, cost in ipairs(costs) do
                    if cost.type==0 then row.manaCost=plain(cost.cost,"number");break end
                end
            end
        end
        -- Object keys avoid a sparse Lua array and preserve rank IDs.
        result.spells[tostring(id)]=row
    end
    result.knownRanks=count
    if unknown==0 and count>0 and result.stats.spellPower~=nil then result.status="captured" end
    return result
end
function M.format(data)
    local lines={"FROSTBOLT | LIVE CLIENT INPUTS", "Status: "..tostring(data.status),
        "Diagnostic data only; no simulated DPS.", ""}
    for _, key in ipairs({"spellPower","critPct","hastePct","spellHitModifier","mana","intellect","spirit"}) do
        local value=data.stats and data.stats[key]
        lines[#lines+1]=key..": "..tostring(value or "unavailable")
    end
    for _, id in ipairs(frostbolt) do
        local s=data.spells[tostring(id)]
        if s and s.knownStatus=="known" then
            lines[#lines+1]=""
            lines[#lines+1]=(s.name or "Frostbolt").." ("..id..")"
            lines[#lines+1]="Cast ms: "..tostring(s.castTimeMs or "?").." | Mana: "..tostring(s.manaCost or "?")
            lines[#lines+1]=s.description or "Description unavailable"
        end
    end
    return table.concat(lines,"\n")
end
