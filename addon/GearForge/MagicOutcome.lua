-- Expected direct magical outcome, NOT a full combat model.
-- WoWSims Forever v1.0.19: sim/core/attack_table_test.go,
-- sim/core/spell_result.go, sim/core/spell_outcome.go and sim/core/spell.go.
local _,ns=...
local M={}
ns.MagicOutcome=M
local function finite(v) return type(v)=="number" and v==v and v~=math.huge and v~=-math.huge end
local function clamp(v) return math.max(0,math.min(1,v)) end
function M.baseMiss(player,target)
    if not finite(player) or not finite(target) or player~=math.floor(player) or target~=math.floor(target) or player<1 or player>60 or target<1 or target>63 then return nil end
    local diff=target-player
    if diff>=3 then return .17 end
    return math.max(0,.04+diff*.01)
end
function M.expected(rawDps,player,target,hitPct,critPct,critMultiplier)
    local miss=M.baseMiss(player,target)
    if not miss or not finite(rawDps) or rawDps<0 or not finite(hitPct) or not finite(critPct) or not finite(critMultiplier) or critMultiplier<1 or critMultiplier>5 then return nil end
    local hit=clamp(1-miss+hitPct/100)
    local crit=clamp(critPct/100)
    return rawDps*hit*(1+crit*(critMultiplier-1))
end
function M.compare(raw,player,target,hitPct,critPct,deltaHit,deltaCrit,critMultiplier)
    if type(raw)~="table" or not finite(deltaHit) or not finite(deltaCrit) or not finite(hitPct) or not finite(critPct) then return nil end
    local a=M.expected(raw.baseline,player,target,hitPct,critPct,critMultiplier)
    local b=M.expected(raw.alternative,player,target,hitPct+deltaHit,critPct+deltaCrit,critMultiplier)
    if not a or not b or a<=0 then return nil end
    return {baseline=a,alternative=b,delta=b-a,percent=(b-a)/a*100,status="expected_direct_magic"}
end
