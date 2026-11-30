-- Read-only static weapon comparisons for Mage. Not a DPS engine.
local _, ns = ...
local M = {}
ns.Compare = M
local keys = {
    {"ITEM_MOD_SPELL_POWER_SHORT", "Spell power"},
    {"ITEM_MOD_INTELLECT_SHORT", "Intellect"},
    {"ITEM_MOD_STAMINA_SHORT", "Stamina"},
    {"ITEM_MOD_SPIRIT_SHORT", "Spirit"},
    {"ITEM_MOD_MANA_REGENERATION_SHORT", "Mana regeneration"},
    {"ITEM_MOD_SPELL_CRIT_RATING_SHORT", "Spell critical rating"},
    {"ITEM_MOD_CRIT_RATING_SHORT", "Critical rating"},
    {"ITEM_MOD_SPELL_HIT_RATING_SHORT", "Spell hit rating"},
    {"ITEM_MOD_HIT_RATING_SHORT", "Hit rating"},
    {"ITEM_MOD_HASTE_RATING_SHORT", "Haste rating"},
    {"ITEM_MOD_SPELL_HASTE_RATING_SHORT", "Spell haste rating"}
}
local function eligible(item,level)
    return item and item.equippable == true and type(item.minLevel) == "number"
        and item.minLevel <= level and type(item.stats) == "table"
        and item.modifierStatus == "ok"
end
local function main(item,level)
    if not eligible(item,level) or item.classId ~= 2 then return false end
    local s, loc = item.subclassId,item.equipLoc
    if loc == "INVTYPE_2HWEAPON" then return s == 10 end -- staff; not fishing pole
    return (loc == "INVTYPE_WEAPON" or loc == "INVTYPE_WEAPONMAINHAND")
        and (s == 7 or s == 15) -- one-handed sword or dagger
end
local function off(item,level)
    return eligible(item,level) and item.classId == 4 and item.equipLoc == "INVTYPE_HOLDABLE"
end
local function sum(a,b,key)
    return (a and a.stats[key] or 0) + (b and b.stats[key] or 0)
end
local function label(a,b)
    local function name(x) return x and (x.name or ("Item " .. x.id)) or "(empty)" end
    return name(a) .. (b and (" + " .. name(b)) or "")
end
function M.build(snapshot)
    if snapshot.character.class ~= "MAGE" then return nil,"Weapon comparison currently supports Mage only." end
    local level = snapshot.character.level
    local current, currentOff
    for _, i in ipairs(snapshot.equipped) do
        if i.slot == 16 then current = i elseif i.slot == 17 then currentOff = i end
    end
    if not main(current,level) or (currentOff and not off(currentOff,level)) then
        return nil,"Current weapon data missing or unsupported; refresh after items are cached."
    end
    local mains, offs = {current}, {}
    if currentOff then offs[#offs+1] = currentOff end
    for _, i in ipairs(snapshot.bags) do
        if main(i,level) then mains[#mains+1] = i end
        if off(i,level) then offs[#offs+1] = i end
    end
    local rows, seen = {}, {}
    local function add(a,b)
        local signature = (a.itemString or tostring(a.id)) .. "|" .. (b and (b.itemString or tostring(b.id)) or "")
        if seen[signature] then return end
        seen[signature] = true
        local row = {name=label(a,b), stats={}, delta={}, baseline=a == current and b == currentOff}
        for _, k in ipairs(keys) do
            row.stats[k[1]] = sum(a,b,k[1])
            row.delta[k[1]] = row.stats[k[1]] - sum(current,currentOff,k[1])
        end
        rows[#rows+1] = row
    end
    add(current,currentOff)
    for _, a in ipairs(mains) do
        if a.equipLoc == "INVTYPE_2HWEAPON" then
            add(a,nil)
        else
            add(a,nil)
            for _, b in ipairs(offs) do add(a,b) end
        end
    end
    return rows
end
function M.format(snapshot)
    local rows, err = M.build(snapshot)
    if not rows then return err end
    local lines = {
        "WEAPON COMPARISON | MAGE | STATIC STATS",
        "Current gear vs available bag weapons",
        "No simulated DPS. Effects, enchants, sets and proficiency not modeled.",
        "Check actual equip restrictions in game.",
        ""
    }
    for _, row in ipairs(rows) do
        lines[#lines+1] = (row.baseline and "CURRENT: " or "OPTION: ") .. row.name
        for _, k in ipairs(keys) do
            local value,delta = row.stats[k[1]],row.delta[k[1]]
            if value ~= 0 or delta ~= 0 then
                lines[#lines+1] = string.format("  %s: %g (%+g)",k[2],value,delta)
            end
        end
        lines[#lines+1] = ""
    end
    return table.concat(lines,"\n")
end
