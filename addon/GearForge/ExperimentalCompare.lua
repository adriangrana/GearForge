local _,ns=...
local M={iterations=1000,seed=12345}
ns.ExperimentalCompare=M

local inputs={"spellPower","intellect","spirit","hitRating","critRating"}
local oracle={
    ["9:8:0:10:0>34:7:0:0:0"]={low=4.41343,high=5.24071},
    ["27:17:14:10:0>12:8:12:10:0"]={low=-3.99163,high=-3.86778},
    ["9:8:0:10:0>29:24:0:10:14"]={low=5.74832,high=6.05784},
}
local function key(profile)
    local values={}
    for index,name in ipairs(inputs) do values[index]=profile.equipment.stats[name] or 0 end
    return table.concat(values,":")
end
function M.oracleInterval(pair)
    if not pair then return nil end
    local before,after=key(pair.baseline),key(pair.alternative)
    local direct=oracle[before..">"..after]
    if direct then return {low=direct.low,high=direct.high} end
    local reverse=oracle[after..">"..before]
    if reverse then return {low=-reverse.high,high=-reverse.low} end
end

function M.build(snapshot,candidate,destination)
    local character=snapshot and snapshot.character
    local talents=snapshot and snapshot.talents
    if not character or character.class~="MAGE" or character.race~="Human" or character.level~=60
        or type(talents)~="table" or #talents~=1 or type(talents[1])~="table"
        or talents[1].definitionId~=135309 or talents[1].rank~=5
        or snapshot.talentStatus~="ok" then return nil,"unsupported_experimental_profile" end
    if not candidate then return nil,"select_single_bag_item" end
    local record=ns.SpellMechanicData.staticItems[candidate.id]
    if record and record.slot~=destination then return nil,"unsupported_experimental_slot" end
    local pair,reason=ns.FrostReference.buildCapturePair(snapshot,candidate.bag,candidate.slot,
        {durationMs=30000,targetLevel=63,distanceYards=28,buffPolicy="self"})
    if not pair then return nil,reason end
    if pair.baseline.actions[1].spellId~=10181 or pair.baseline.statLayers.selfBuffs.intellect~=31
        or not pair.baseline.talentCoverage.effectsComplete or not pair.alternative.talentCoverage.effectsComplete then
        return nil,"unsupported_experimental_profile"
    end
    return pair
end

function M.classify(metric,oracle)
    local interval=metric.deltaCI95
    if not interval or not oracle then return "inconclusive" end
    local margin=math.max(1,metric.baseline*.005)
    local low,high=interval.low-oracle.high,interval.high-oracle.low
    local tolerance=math.max(1,metric.baseline*.01)
    if low < -tolerance or high > tolerance then return "inconclusive" end
    if interval.low>margin and oracle.low>margin then return "improvement" end
    if interval.high< -margin and oracle.high< -margin then return "regression" end
    return "inconclusive"
end