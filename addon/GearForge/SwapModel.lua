-- Structural hypothetical weapon pairs, and per-instance stat deltas.
-- Class/proficiency/unique restrictions still require validation.
local _,ns=...
local M={}
ns.SwapModel=M
local function finite(v) return type(v)=="number" and v==v and v~=math.huge and v~=-math.huge end
local function main(loc) return loc=="INVTYPE_WEAPONMAINHAND" or loc=="INVTYPE_WEAPON" end
local function off(loc,dual)
    return loc=="INVTYPE_HOLDABLE" or loc=="INVTYPE_SHIELD" or
        (dual==true and (loc=="INVTYPE_WEAPONOFFHAND" or loc=="INVTYPE_WEAPON"))
end
function M.cases(candidate,equipped,bags,dual,level,allPairs)
    local cases=ns.DirectPreview.replacements(candidate.loc,equipped,dual)
    if not allPairs and equipped[16] and equipped[16].loc~="INVTYPE_2HWEAPON" then return cases end
    -- Pair a hovered one-hand item with an actual complementary bag instance.
    -- Do not assume the same item link represents two distinct physical items.
    local seen={}
    for _,i in ipairs(bags or {}) do
        if i.equippable==true and i.modifierStatus=="ok" and i.itemString and i.itemString~=candidate.link and
            finite(i.minLevel) and i.minLevel<=level and not (i.classId==2 and i.subclassId==20) and not seen[i.itemString] then
            local candidateMain=main(candidate.loc) and off(i.equipLoc,dual)
            local candidateOff=off(candidate.loc,dual) and main(i.equipLoc)
            if candidateMain or candidateOff then
                seen[i.itemString]=true
                local partner={link=i.itemString,name=i.name,loc=i.equipLoc,bag=i.bag,slot=i.slot}
                if candidateMain then cases[#cases+1]={label="pair",slots={16,17},partner=partner,partnerSlot=17} end
                if candidateOff and (allPairs or not candidateMain) then
                    cases[#cases+1]={label="pair",slots={16,17},partner=partner,partnerSlot=16}
                end
            end
        end
    end
    return cases
end
-- Project additions and removals individually, not merged stat tables (alias safety).
function M.delta(case,equipped,newStats,readStats,measure)
    local v=measure(newStats)
    if not finite(v) then return nil end
    if case.partner then
        local p=measure(readStats(case.partner.link))
        if not finite(p) then return nil end
        v=v+p
    end
    for _,slot in ipairs(case.slots) do
        if equipped[slot] then
            local old=measure(readStats(equipped[slot].link))
            if not finite(old) then return nil end
            v=v-old
        end
    end
    return v
end
function M.intellect(stats)
    if type(stats)~="table" then return nil end
    local v=stats.ITEM_MOD_INTELLECT_SHORT or 0
    return finite(v) and v or nil
end
-- The client function returns a fractional spell-crit contribution (0.01 = 1%).
-- Convert to percentage points before combining with rating and character-sheet crit.
-- Effective intellect is assumed to change by the raw item delta; multiplicative
-- attribute buffs/talents and rounding after an actual equip are not modeled.
function M.intellectCrit(current,delta,convert)
    if not finite(current) or not finite(delta) or current<0 or current+delta<0 then return nil end
    if delta==0 then return 0 end
    if type(convert)~="function" then return nil end
    local ok,a=pcall(convert,4,current)
    local ok2,b=pcall(convert,4,current+delta)
    if not ok or not ok2 or not finite(a) or not finite(b) or a<0 or b<0 or a>1 or b>1 then return nil end
    if (delta>0 and b<a) or (delta<0 and b>a) then return nil end
    return (b-a)*100
end
