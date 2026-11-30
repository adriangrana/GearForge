local _,ns=...
local M={}
ns.APL=M
local comparisons={
    eq=function(left,right) return left==right end,
    ne=function(left,right) return left~=right end,
    gt=function(left,right) return left>right end,
    gte=function(left,right) return left>=right end,
    lt=function(left,right) return left<right end,
    lte=function(left,right) return left<=right end,
}
function M.compile(profile)
    local actions,auras={},{}
    for _,action in ipairs(profile.actions) do
        actions[action.id]=action
        if action.aura then auras[action.aura.id]=true end
    end
    local nodes=0
    local function value(node)
        if type(node)=="number" then
            assert(node==node and math.abs(node)<=1e12,"invalid APL constant")
            return
        end
        assert(type(node)=="table","invalid APL value")
        if node.kind=="resource" or node.kind=="resourcePct" or node.kind=="resourceDeficit" then
            assert(profile.resources[node.id],"unknown APL resource")
        elseif node.kind=="casting" then
            assert(profile.pickAtHardcastEnd==true and actions[node.id],"unimplemented casting read")
        elseif node.kind=="cooldownMs" or node.kind=="charges" or node.kind=="chargeMs" then
            assert(actions[node.id],"unknown APL action")
            if node.kind~="cooldownMs" then assert(actions[node.id].charges,"action has no charges") end
        elseif node.kind=="auraMs" or node.kind=="auraStacks" or node.kind=="auraActive" then
            assert(auras[node.id],"unknown APL aura")
            assert(node.reaction==nil or (node.kind~="auraMs" and node.reaction==true and profile.reactionMs~=nil),
                "unsupported APL aura reaction")
        elseif node.kind=="dotMs" then
            assert((profile.targetCount or 1)==1 and actions[node.id] and actions[node.id].periodic,"APL requires a single-target periodic action")
        else assert(node.kind=="timeMs" or node.kind=="remainingMs" or node.kind=="targetCount","unknown APL value") end
    end
    local function condition(node,depth)
        if node==nil then return end
        nodes=nodes+1
        assert(type(node)=="table" and depth<=16 and nodes<=512,"invalid or excessive APL conditions")
        if node.op=="and" or node.op=="or" then
            assert(type(node.args)=="table" and #node.args>=1 and #node.args<=32,"invalid APL operands")
            for _,child in ipairs(node.args) do condition(child,depth+1) end
        elseif node.op=="not" then
            assert(node.arg,"missing APL operand");condition(node.arg,depth+1)
        elseif node.op=="known" then assert(actions[node.id],"unknown APL action")
        else
            assert(comparisons[node.op],"unknown APL operator")
            value(node.left);value(node.right)
        end
    end
    local policy={}
    if profile.apl then
        assert(type(profile.apl)=="table" and #profile.apl>=1 and #profile.apl<=100,"invalid APL")
        for _,entry in ipairs(profile.apl) do
            assert(type(entry)=="table" and actions[entry.action],"unknown APL action")
            assert(not actions[entry.action].triggeredOnly,"triggered action cannot enter APL")
            condition(entry.condition,1)
            if entry.interruptIf then
                assert(actions[entry.action].channel,"interrupt condition requires channel")
                condition(entry.interruptIf,1)
            end
            assert(entry.allowRecast==nil or type(entry.allowRecast)=="boolean","invalid channel recast")
            policy[#policy+1]={action=actions[entry.action],condition=entry.condition,
                interruptIf=entry.interruptIf,allowRecast=entry.allowRecast}
        end
    else
        for _,action in ipairs(profile.actions) do
            if not action.triggeredOnly then policy[#policy+1]={action=action} end
        end
    end
    return policy
end
local function value(node,state)
    if type(node)=="number" then return node,0,math.huge end
    local kind=node.kind
    if kind=="timeMs" then return state.now,1,math.huge end
    if kind=="remainingMs" then return state.durationMs-state.now,-1,math.huge end
    if kind=="targetCount" then return state.targetCount,0,math.huge end
    if kind=="resource" or kind=="resourcePct" or kind=="resourceDeficit" then
        local pool=state.pools[node.id]
        local current=state.resources[node.id]
        local slope,boundary=state.resourceModel:slope(node.id)
        if kind=="resourceDeficit" then return pool.max-current,-slope,boundary end
        local scale=kind=="resourcePct" and (pool.max>0 and 100/pool.max or 0) or 1
        return current*scale,slope*scale,boundary
    end
    if kind=="casting" then return state.castingId==node.id and 1 or 0,0,math.huge end
    if kind=="cooldownMs" then
        local shared=state.actions[node.id].sharedCooldown
        local ready=math.max(state.ready[node.id] or 0,shared and state.sharedReady[shared.id] or 0)
        local charges=state.charges and state.charges[node.id]
        if charges and charges.count==0 then ready=math.max(ready,charges.nextAt) end
        local remaining=math.max(0,ready-state.now)
        return remaining,remaining>0 and -1 or 0,remaining>0 and state.now+remaining or math.huge
    end
    if kind=="charges" or kind=="chargeMs" then
        local charges=state.charges[node.id]
        local nextAt=charges.nextAt or math.huge
        if kind=="charges" then return charges.count,0,nextAt end
        return charges.nextAt and math.max(0,nextAt-state.now) or 0,charges.nextAt and -1 or 0,nextAt
    end
    if kind=="auraStacks" and node.reaction then
        local history=state.auraHistory[node.id]
        if not history then return 0,0,math.huge end
        local visibleAt=history.changedAt+state.reactionMs
        if state.now<visibleAt then return history.previous,0,visibleAt end
        return history.current,0,math.huge
    end
    local aura=kind=="dotMs" and state.periodics[node.id] or (kind~="dotMs" and state.auras[node.id])
    if not aura or aura.expires<=state.now then return 0,0,math.huge end
    if kind=="auraActive" then
        local visibleAt=node.reaction and aura.startedAt+state.reactionMs or state.now
        if state.now<visibleAt then return 0,0,math.min(visibleAt,aura.expires) end
        return 1,0,aura.expires
    end
    if kind=="auraStacks" then return aura.stacks,0,aura.expires end
    return aura.expires-state.now,-1,aura.expires
end
function M.evaluate(node,state)
    if not node then return true,math.huge end
    if node.op=="known" then return state.known[node.id],math.huge end
    if node.op=="not" then
        local result,wake=M.evaluate(node.arg,state)
        return not result,wake
    end
    if node.op=="and" or node.op=="or" then
        local result,wake=node.op=="and",math.huge
        for _,child in ipairs(node.args) do
            local matches,nextAt=M.evaluate(child,state)
            if node.op=="and" then result=result and matches else result=result or matches end
            wake=math.min(wake,nextAt)
        end
        return result,wake
    end
    local left,leftSlope,leftBoundary=value(node.left,state)
    local right,rightSlope,rightBoundary=value(node.right,state)
    local wake=math.min(leftBoundary,rightBoundary)
    if leftSlope~=rightSlope then
        local crossing=(right-left)/(leftSlope-rightSlope)
        if crossing>=0 then wake=math.min(wake,state.now+math.max(1,math.ceil(crossing))) end
    end
    return comparisons[node.op](left,right),wake
end
function M.choose(policy,state,earliest)
    local wake=math.huge
    for _,entry in ipairs(policy) do
        if state.known[entry.action.id] then
            local allowed,conditionWake=M.evaluate(entry.condition,state)
            wake=math.min(wake,conditionWake)
            if allowed then
                local at=earliest(entry.action)
                if at<=state.now then return entry.action,wake,entry end
                wake=math.min(wake,at)
            end
        end
    end
    return nil,wake
end
function M.fromUpstream(rotation,profile)
    local function fields(node,allowed)
        assert(type(node)=="table","invalid upstream APL node")
        for key in pairs(node) do assert(allowed[key],"unsupported upstream APL field: "..tostring(key)) end
    end
    fields(rotation,{type=true,prepullActions=true,priorityList=true,groups=true})
    assert(rotation.type=="TypeAPL","unsupported upstream rotation type")
    local spells,auras,groups,auraDurations,targetAuras={},{},{},{},{}
    for _,action in ipairs(profile.actions) do
        if action.spellId then
            assert(not spells[action.spellId],"ambiguous upstream spell mapping")
            spells[action.spellId]=action
        end
        if action.aura and action.aura.spellId then
            local registry=action.aura.target and targetAuras or auras
            assert(not registry[action.aura.spellId],"ambiguous upstream aura mapping")
            registry[action.aura.spellId]=action.aura.id
            if not action.aura.target then auraDurations[action.aura.spellId]=action.aura.durationMs end
            if action.aura.aliasSpellId then
                assert(not registry[action.aura.aliasSpellId],"ambiguous upstream aura alias")
                registry[action.aura.aliasSpellId]=action.aura.id
            end
        end
    end
    for _,group in ipairs(rotation.groups or {}) do
        fields(group,{name=true,actions=true})
        assert(type(group.name)=="string" and not groups[group.name],"invalid or duplicate upstream APL group")
        groups[group.name]=group.actions
    end
    local function identifier(node)
        fields(node,{spellId=true})
        assert(type(node.spellId)=="number","unsupported upstream action ID")
        return node.spellId
    end
    local function prepullSeconds(node,depth)
        assert(type(node)=="table" and depth<=8,"invalid upstream prepull expression")
        local key=next(node)
        assert(key,"empty upstream prepull expression")
        fields(node,{[key]=true})
        local value=node[key]
        if key=="math" then
            fields(value,{op=true,lhs=true,rhs=true})
            assert(value.op=="OpAdd" or value.op=="OpMul","unsupported upstream prepull operator")
            local left,right=prepullSeconds(value.lhs,depth+1),prepullSeconds(value.rhs,depth+1)
            if value.op=="OpAdd" then return left+right end
            return left*right
        elseif key=="const" then
            fields(value,{val=true})
            local amount=type(value.val)=="string" and tonumber(value.val:match("^([%+%-]?%d+%.?%d*)s?$"))
            assert(amount and math.abs(amount)<=600,"invalid upstream prepull constant")
            return amount
        elseif key=="auraDuration" then
            fields(value,{auraId=true})
            return assert(auraDurations[identifier(value.auraId)],"unknown upstream prepull aura")/1000
        end
        local timeField=({spellCastTime="castMs",spellTravelTime="travelMs",spellGcdHastedDuration="gcdMs"})[key]
        assert(timeField,"unsupported upstream prepull value")
        fields(value,{spellId=true})
        local action=assert(spells[identifier(value.spellId)],"unknown upstream prepull spell")
        if timeField=="travelMs" and action.projectileYardsPerSecond then
            return math.floor(profile.distanceYards*1000/action.projectileYardsPerSecond)/1000
        end
        return (action[timeField] or 0)/1000
    end
    local prepull={}
    if rotation.prepullActions~=nil then
        assert(type(rotation.prepullActions)=="table" and #rotation.prepullActions<=10,"invalid upstream prepull actions")
        for _,entry in ipairs(rotation.prepullActions) do
            fields(entry,{action=true,doAtValue=true})
            fields(entry.action,{castSpell=true})
            fields(entry.action.castSpell,{spellId=true})
            local action=assert(spells[identifier(entry.action.castSpell.spellId)],"unknown upstream prepull cast")
            prepull[#prepull+1]={action=action.id,atMs=math.floor(prepullSeconds(entry.doAtValue,1)*1000+.5)}
        end
        table.sort(prepull,function(left,right) return left.atMs<right.atMs end)
    end
    local function aura(node,allowReaction)
        fields(node,{auraId=true,includeReactionTime=true,sourceUnit=true})
        assert(node.includeReactionTime==nil or type(node.includeReactionTime)=="boolean","invalid APL reaction flag")
        local registry=auras
        if node.sourceUnit~=nil then
            fields(node.sourceUnit,{type=true})
            assert(node.sourceUnit.type=="CurrentTarget" and ((profile.targetCount or 1)==1 or profile.clusteredBossTargets),
                "unsupported APL aura unit")
            registry=targetAuras
        end
        assert(not node.includeReactionTime or (allowReaction and profile.reactionMs~=nil),"unsupported APL aura reaction")
        local id=registry[identifier(node.auraId)]
        assert(id,"unimplemented upstream aura")
        return id
    end
    local function dot(node)
        fields(node,{spellId=true})
        local action=spells[identifier(node.spellId)]
        assert((profile.targetCount or 1)==1 and action and action.periodic,"unimplemented upstream single-target periodic")
        return {kind="dotMs",id=action.id}
    end
    local function scalar(node,expectedUnit)
        local key=next(node)
        fields(node,{[key]=true})
        local value=node[key]
        if key=="const" then
            fields(value,{val=true})
            assert(type(value.val)=="string","invalid upstream constant")
            local amount,suffix=value.val:match("^([%+%-]?%d+%.?%d*)([%%s]?)$")
            amount=tonumber(amount)
            assert(amount,"unsupported upstream constant")
            local unit=suffix=="%" and "percent" or suffix=="s" and "ms" or expectedUnit or "number"
            return unit=="ms" and amount*1000 or amount,unit
        end
        if key=="currentMana" or key=="currentManaPercent" then
            fields(value,{})
            assert(profile.resources.mana,"upstream APL requires mana")
            return {kind=key=="currentMana" and "resource" or "resourcePct",id="mana"},key=="currentMana" and "number" or "percent"
        end
        local resource=({currentEnergy="energy",currentRage="rage",currentComboPoints="combo"})[key]
        if resource then
            fields(value,{})
            assert(profile.resources[resource],"upstream APL requires "..resource)
            return {kind="resource",id=resource},"number"
        end
        if key=="currentTime" or key=="remainingTime" or key=="numberTargets" then
            fields(value,{})
            return {kind=key=="currentTime" and "timeMs" or key=="remainingTime" and "remainingMs" or "targetCount"},
                key=="numberTargets" and "number" or "ms"
        end
        if key=="spellTimeToReady" then
            fields(value,{spellId=true})
            local action=spells[identifier(value.spellId)]
            assert(action,"unimplemented upstream spell")
            return {kind="cooldownMs",id=action.id},"ms"
        end
        if key=="auraNumStacks" or key=="auraRemainingTime" then
            local stacks=key=="auraNumStacks"
            return {kind=stacks and "auraStacks" or "auraMs",id=aura(value,stacks),
                reaction=value.includeReactionTime or nil},stacks and "number" or "ms"
        end
        if key=="dotRemainingTime" then return dot(value),"ms" end
        error("unsupported upstream APL value: "..tostring(key))
    end
    local operators={OpEq="eq",OpNe="ne",OpLt="lt",OpLe="lte",OpGt="gt",OpGe="gte"}
    local nodes=0
    local function condition(node,depth)
        if node==nil then return nil end
        nodes=nodes+1
        assert(type(node)=="table" and depth<=16 and nodes<=512,"excessive upstream APL conditions")
        local key=next(node)
        fields(node,{[key]=true})
        local value=node[key]
        if key=="and" or key=="or" then
            fields(value,{vals=true})
            assert(type(value.vals)=="table" and #value.vals>0 and #value.vals<=32,"invalid upstream logical operands")
            local args={}
            for _,child in ipairs(value.vals) do args[#args+1]=condition(child,depth+1) end
            return {op=key,args=args}
        elseif key=="not" then
            fields(value,{val=true});assert(value.val,"missing upstream not operand")
            return {op="not",arg=condition(value.val,depth+1)}
        elseif key=="cmp" then
            fields(value,{op=true,lhs=true,rhs=true})
            local left,leftUnit=scalar(value.lhs)
            local right,rightUnit=scalar(value.rhs,leftUnit)
            assert(operators[value.op] and leftUnit==rightUnit,"unsupported upstream comparison units")
            return {op=operators[value.op],left=left,right=right}
        elseif key=="auraIsActive" or key=="auraIsInactive" then
            return {op=key=="auraIsActive" and "gt" or "eq",left={kind="auraActive",id=aura(value,true),
                reaction=value.includeReactionTime or nil},right=0}
        elseif key=="dotIsActive" then
            return {op="gt",left=dot(value),right=0}
        elseif key=="spellIsCasting" then
            fields(value,{spellId=true})
            local action=spells[identifier(value.spellId)]
            assert(profile.pickAtHardcastEnd==true and action,"unimplemented upstream casting read")
            return {op="eq",left={kind="casting",id=action.id},right=1}
        end
        error("unsupported upstream APL condition: "..tostring(key))
    end
    local policy,activeGroups={},{}
    local function append(entries,parent,depth)
        assert(type(entries)=="table" and depth<=16,"invalid upstream APL actions")
        for _,entry in ipairs(entries) do
            fields(entry,{action=true,hide=true})
            assert(entry.hide==nil or type(entry.hide)=="boolean","invalid upstream hidden action")
            if not entry.hide then
                local action=entry.action
                fields(action,{condition=true,castSpell=true,channelSpell=true,groupReference=true,autocastOtherCooldowns=true})
                local guard=condition(action.condition,1)
                if parent then guard=guard and {op="and",args={parent,guard}} or parent end
                local choices=(action.castSpell and 1 or 0)+(action.channelSpell and 1 or 0)
                    +(action.groupReference and 1 or 0)+(action.autocastOtherCooldowns and 1 or 0)
                assert(choices==1,"invalid upstream APL action")
                if action.groupReference then
                    fields(action.groupReference,{groupName=true})
                    local name=action.groupReference.groupName
                    assert(groups[name] and not activeGroups[name],"missing or recursive upstream APL group")
                    local unreachable=profile.context and profile.context.oracleFrostMatrix and not profile.clusteredBossTargets and name=="AOE"
                        and guard and guard.op=="gte" and type(guard.left)=="table" and guard.left.kind=="targetCount"
                        and guard.right==3 and profile.targetCount==1
                    if not unreachable then
                        activeGroups[name]=true;append(groups[name],guard,depth+1);activeGroups[name]=nil
                    end
                elseif action.autocastOtherCooldowns then
                    fields(action.autocastOtherCooldowns,{})
                    assert(profile.autocastManaGems==true and profile.resources.mana,"unconfigured upstream autocast")
                    for _,candidate in ipairs(profile.actions) do
                        if candidate.manaRestore then
                            local fits={op="gte",left={kind="resourceDeficit",id="mana"},right=candidate.manaRestore.max}
                            policy[#policy+1]={action=candidate.id,condition=guard and {op="and",args={guard,fits}} or fits}
                        end
                    end
                else
                    local cast=action.castSpell or action.channelSpell
                    fields(cast,action.channelSpell and {spellId=true,interruptIf=true,allowRecast=true} or {spellId=true})
                    local spellId=identifier(cast.spellId)
                    local mapped=spells[spellId]
                    local unlearned=not mapped and not action.channelSpell and spellId==1259705 and profile.context
                        and profile.context.oracleFrostMatrix
                    if not unlearned then
                        assert(mapped and mapped.enabled~=false,"upstream APL spell unavailable")
                        assert(not action.channelSpell or mapped.channel,"upstream channel has no implementation")
                        policy[#policy+1]={action=mapped.id,condition=guard,interruptIf=condition(cast.interruptIf,1),allowRecast=cast.allowRecast}
                    end
                    assert(#policy<=100,"excessive upstream APL actions")
                end
            end
        end
    end
    append(rotation.priorityList,nil,1)
    assert(#policy>0,"empty upstream APL")
    return policy,#prepull>0 and prepull or nil
end