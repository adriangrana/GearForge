-- CombatRatings.txt in WoWSims Forever v1.0.19: levels 1..60 share these values.
-- These are rating-to-percent conversions, NOT class stat weights.
local _,ns=...
local M={}
ns.RatingModel=M
local function finite(v) return type(v)=="number" and v==v and v~=math.huge and v~=-math.huge end
local keys={
    crit={"ITEM_MOD_CRIT_RATING_SHORT","ITEM_MOD_SPELL_CRIT_RATING_SHORT"},
    hit={"ITEM_MOD_HIT_RATING_SHORT","ITEM_MOD_SPELL_HIT_RATING_SHORT"},
    haste={"ITEM_MOD_HASTE_RATING_SHORT","ITEM_MOD_SPELL_HASTE_RATING_SHORT"},
}
local perPercent={crit=14,hit=10,haste=10}
function M.delta(kind,before,after,level)
    if not keys[kind] or not finite(level) or level~=math.floor(level) or level<1 or level>60 then return nil end
    if type(before)~="table" or type(after)~="table" then return nil end
    local function sum(s)
        local a,b=s[keys[kind][1]],s[keys[kind][2]]
        -- Do not double count when the client reports both generic and school-specific aliases.
        if a~=nil and b~=nil then return nil end
        local v=a or b or 0
        if not finite(v) then return nil end
        return v
    end
    local a,b=sum(before),sum(after)
    if a==nil or b==nil then return nil end
    return (b-a)/perPercent[kind]
end
function M.castAfter(castMs,ratingHastePct,deltaHastePct)
    if not finite(castMs) or castMs<1500 or not finite(ratingHastePct) or not finite(deltaHastePct) then return nil end
    if ratingHastePct<0 or ratingHastePct+deltaHastePct<0 then return nil end
    local old,new=1+ratingHastePct/100,1+(ratingHastePct+deltaHastePct)/100
    if old<=0 or new<=0 then return nil end
    local cast=castMs*old/new
    -- Do not extrapolate into the GCD-limited regime until spell-specific GCD is modeled.
    if cast<1500 then return nil end
    return cast
end
function M.replacementDelta(kind,case,equipped,newStats,readStats,level)
    local added=M.delta(kind,{},newStats,level)
    if added==nil then return nil end
    local removed=0
    for _,slot in ipairs(case.slots) do
        if equipped[slot] then
            local v=M.delta(kind,{},readStats(equipped[slot].link),level)
            if v==nil then return nil end
            removed=removed+v
        end
    end
    return added-removed
end
