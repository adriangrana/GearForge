local _,ns=...
local M={}
ns.LevelingPolicy=M

local policies={
    MAGE={
        {id="frostbolt",ranks={116,205,837,7322,8406,8407,8408,10179,10180,10181,25304},optional=true},
        {id="fireball",ranks={133,143,145,3140,8400,8401,8402,10148,10149,10150,10151,25306},optional=true},
    },
    DRUID={{id="wrath",ranks={5176,5177,5178,5179,5180,6780,8905,9912}}},
    PRIEST={{id="smite",ranks={585,591,598,984,1004,6060,10933,10934}}},
    SHAMAN={{id="lightningBolt",ranks={403,529,548,915,943,6041,10391,10392,15207,15208}}},
    WARLOCK={{id="shadowBolt",ranks={686,695,705,1088,1106,7641,11659,11660,11661,25307}}},
}

function M.resolve(snapshot)
    local stats,reason=ns.CharacterStats.observe(snapshot)
    if not stats then return nil,reason end
    local policy=policies[stats.class]
    if not policy then return nil,"no_leveling_policy" end
    local ranks,detail,action=ns.SpellModel.bindRanks(snapshot,policy)
    if not ranks then return nil,detail,action end
    return {stats=stats,ranks=ranks,status="leveling_priority_only"}
end

function M.compile(snapshot,handlers)
    local plan,reason,detail=M.resolve(snapshot)
    if not plan then return nil,reason,detail end
    local result={stats=plan.stats,actions={},apl={}}
    for _,rank in ipairs(plan.ranks) do
        local handler=type(handlers)=="table" and handlers[rank.id]
        if type(handler)~="function" then return nil,"unsupported_leveling_action",rank.id end
        local action,failure=handler(rank.spellId,plan.stats,snapshot)
        if not action then return nil,failure or "unsupported_leveling_action",rank.id end
        if type(action)~="table" or action.id~=rank.id or action.spellId~=rank.spellId then
            return nil,"invalid_leveling_action",rank.id
        end
        result.actions[#result.actions+1]=action
        result.apl[#result.apl+1]={action=rank.id}
    end
    return result
end

function M.format(snapshot)
    local lines={"GEARFORGE | LEVELING PRIORITY", "Learned ranks only. No combat DPS or gear estimate."}
    local plan,reason,detail=M.resolve(snapshot)
    if plan then
        for index,rank in ipairs(plan.ranks) do
            lines[#lines+1]=string.format("%d. %s (spell %d)",index,rank.id,rank.spellId)
        end
    else
        lines[#lines+1]=reason..(detail and (": "..detail) or "")
    end
    return table.concat(lines,"\n")
end