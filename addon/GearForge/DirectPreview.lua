-- Explicit, opt-in single-spell benchmark. Not a character DPS prediction.
local _,ns=...
local M={}
ns.DirectPreview=M
local function finite(v) return type(v)=="number" and v==v and v~=math.huge and v~=-math.huge end
-- This is the exact expectation of continuous direct-only successful noncritical
-- casts, with a fixed cadence and no resource constraint. No Monte Carlo needed.
function M.compare(id,level,sp,ap,deltaSP,castMs)
    if not finite(deltaSP) or not finite(castMs) or castMs<1500 then return nil,"unsupported_cast" end
    local old,reason=ns.SpellModel.direct(id,level,sp,ap)
    if not old then return nil,reason end
    if old.spellPowerCoefficient<=0 or old.attackPowerCoefficient~=0 or sp+deltaSP<0 then return nil,"unsupported_power_model" end
    local new=ns.SpellModel.direct(id,level,sp+deltaSP,ap)
    if not new or old.mean<=0 then return nil,"invalid_damage" end
    local a,b=old.mean*1000/castMs,new.mean*1000/castMs
    return {baseline=a,alternative=b,delta=b-a,percent=(b-a)/a*100,
        damageDelta=new.mean-old.mean,castMs=castMs,status="direct_only"}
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
