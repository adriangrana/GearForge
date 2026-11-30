-- Explicit, opt-in single-spell benchmark. Not a character DPS prediction.
local _,ns=...
local M={}
ns.DirectPreview=M
local function finite(v) return type(v)=="number" and v==v and v~=math.huge and v~=-math.huge end
-- This is the exact expectation of continuous direct-only successful noncritical
-- casts, with a fixed cadence and no resource constraint. No Monte Carlo needed.
function M.compare(id,level,sp,ap,deltaSP,castMs,newCastMs)
    if not finite(deltaSP) or not finite(castMs) or castMs<1500 then return nil,"unsupported_cast" end
    local old,reason=ns.SpellModel.direct(id,level,sp,ap)
    if not old then return nil,reason end
    if old.spellPowerCoefficient<=0 or old.attackPowerCoefficient~=0 or sp+deltaSP<0 then return nil,"unsupported_power_model" end
    local new=ns.SpellModel.direct(id,level,sp+deltaSP,ap)
    if not new or old.mean<=0 then return nil,"invalid_damage" end
    newCastMs=newCastMs or castMs
    if not finite(newCastMs) or newCastMs<1500 then return nil,"unsupported_new_cast" end
    local a,b=old.mean*1000/castMs,new.mean*1000/newCastMs
    return {baseline=a,alternative=b,delta=b-a,percent=(b-a)/a*100,
        damageDelta=new.mean-old.mean,castMs=castMs,newCastMs=newCastMs,status="direct_only"}
end
-- Allow only ordinary, single armor slots in this first benchmark. Paired
-- weapons/rings/trinkets and their effects need separate replacement logic.
M.slots={INVTYPE_HEAD=1,INVTYPE_NECK=2,INVTYPE_SHOULDER=3,INVTYPE_CHEST=5,
    INVTYPE_ROBE=5,INVTYPE_WAIST=6,INVTYPE_LEGS=7,INVTYPE_FEET=8,
    INVTYPE_WRIST=9,INVTYPE_HAND=10,INVTYPE_CLOAK=15}
function M.powerDelta(old,new)
    local k="ITEM_MOD_SPELL_POWER_SHORT"
    if type(old)~="table" or type(new)~="table" then return nil end
    local a,b=old[k] or 0,new[k] or 0
    if not finite(a) or not finite(b) then return nil end
    return b-a
end

-- Return explicit hypothetical replacement cases, never a legality verdict.
-- equipped is indexed by actual inventory slot; entries contain link and loc.
function M.replacements(loc,equipped,dual)
    local cases={}
    local function add(label,slots)
        cases[#cases+1]={label=label,slots=slots}
    end
    if M.slots[loc] then add("single",{M.slots[loc]})
    elseif loc=="INVTYPE_FINGER" then add("ring1",{11});add("ring2",{12})
    elseif loc=="INVTYPE_TRINKET" then add("trinket1",{13});add("trinket2",{14})
    elseif loc=="INVTYPE_RANGED" or loc=="INVTYPE_RANGEDRIGHT" or loc=="INVTYPE_THROWN" or loc=="INVTYPE_RELIC" then add("ranged",{18})
    elseif loc=="INVTYPE_2HWEAPON" then add("twohand",{16,17})
    elseif loc=="INVTYPE_WEAPONMAINHAND" or loc=="INVTYPE_WEAPON" then
        add("main",{16})
        if loc=="INVTYPE_WEAPON" and dual==true and equipped[16] and equipped[16].loc~="INVTYPE_2HWEAPON" then add("off",{17}) end
    elseif loc=="INVTYPE_WEAPONOFFHAND" or loc=="INVTYPE_HOLDABLE" or loc=="INVTYPE_SHIELD" then
        -- Do not assume a one-handed weapon exists when a two-hander is equipped.
        if equipped[16] and equipped[16].loc~="INVTYPE_2HWEAPON" and
            (loc~="INVTYPE_WEAPONOFFHAND" or dual==true) then add("off",{17}) end
    end
    return cases
end
function M.replacementDelta(case,equipped,newStats,readStats)
    local removed=0
    for _,slot in ipairs(case.slots) do
        local entry=equipped[slot]
        if entry then
            local value=M.powerDelta({},readStats(entry.link))
            if value==nil then return nil end
            removed=removed+value
        end
    end
    local added=M.powerDelta({},newStats)
    if added==nil then return nil end
    return added-removed
end
