-- Experimental discrete-event kernel. Only synthetic profiles are accepted.
-- No WoW API calls, no tooltip parsing, no class or item IDs.
local _, ns = ...
local M = {}
ns.CombatKernel = M

local function number(v,lo,hi,label,integer)
    assert(type(v)=="number" and v==v and v>=lo and v<=hi and
        (not integer or v==math.floor(v)), "invalid "..label)
    return v
end
local function validate(p)
    assert(type(p)=="table" and p.source=="synthetic","only synthetic profiles are enabled")
    number(p.durationMs,1,600000,"durationMs",true)
    if p.targetCount~=nil then number(p.targetCount,1,40,"target count",true) end
    assert(type(p.resources)=="table" and type(p.actions)=="table" and #p.actions>=1 and #p.actions<=100,"invalid resources/actions")
    local ids={}
    for k,r in pairs(p.resources) do
        assert(type(k)=="string" and type(r)=="table","invalid resource")
        ns.ResourceModel.validate(r)
    end
    for _,a in ipairs(p.actions) do
        assert(type(a.id)=="string" and a.id~="" and not ids[a.id],"invalid or duplicate action id")
        ids[a.id]=a
        assert(a.kind=="damage" or a.kind=="heal" or a.kind=="utility","unsupported action kind")
        if a.spellPowerCoefficient~=nil then
            number(a.spellPowerCoefficient,0,100,"spell power coefficient")
            number(a.schoolMask,1,127,"school mask",true)
        end
        number(a.castMs,0,600000,"castMs",true)
        number(a.gcdMs,0,600000,"gcdMs",true)
        number(a.cooldownMs,0,600000,"cooldownMs",true)
        if a.sharedCooldown then
            assert(type(a.sharedCooldown.id)=="string" and a.sharedCooldown.id~="","invalid shared cooldown")
            number(a.sharedCooldown.durationMs,1,600000,"shared cooldown duration",true)
        end
        assert(a.castMs+a.gcdMs+a.cooldownMs>0 or a.triggeredOnly==true,"action has no time constraint")
        number(a.min,0,1e9,"min")
        number(a.max,a.min,1e9,"max")
        number(a.hit,0,1,"hit probability")
        number(a.crit,0,1,"crit probability")
        number(a.critMultiplier,1,10,"crit multiplier")
        assert(a.enabled==nil or type(a.enabled)=="boolean","invalid action availability")
        assert(a.triggeredOnly==nil or type(a.triggeredOnly)=="boolean","invalid triggered action")
        if a.triggeredOnly then
            assert(a.castMs==0 and a.gcdMs==0 and a.cooldownMs==0 and next(a.costs)==nil,
                "triggered actions must be immediate and free")
        end
        if a.proc then
            assert(a.proc.trigger=="hit" or a.proc.trigger=="crit","unsupported proc trigger")
            number(a.proc.chance,0,1,"proc probability")
            number(a.proc.icdMs,0,600000,"proc cooldown",true)
        end
        if a.aura then
            assert(type(a.aura.id)=="string" and a.aura.id~="","invalid aura id")
            number(a.aura.durationMs,1,600000,"aura duration",true)
            number(a.aura.maxStacks,1,100,"aura max stacks",true)
            number(a.aura.stacks,1,a.aura.maxStacks,"aura stacks",true)
            if a.aura.power then
                number(a.aura.power.damage,0,1e9,"aura spell damage")
                number(a.aura.power.healing,0,1e9,"aura healing power")
                number(a.aura.power.schoolMask,1,127,"aura power school mask",true)
                for _,affected in ipairs(p.actions) do
                    assert(not affected.periodic and not affected.channel,"power auras require periodic snapshot rules")
                    assert(affected.kind=="utility" or affected.spellPowerCoefficient~=nil,"missing power coefficient for aura")
                end
            end
        end
        if a.kind=="utility" then
            assert(a.min==0 and a.max==0 and not a.periodic and not a.channel and not a.proc,"utility cannot deal damage or trigger damage procs")
        end
        assert(a.costTiming==nil or a.costTiming=="start" or a.costTiming=="completion","invalid cost timing")
        assert(a.cooldownTiming==nil or a.cooldownTiming=="start" or a.cooldownTiming=="completion","invalid cooldown timing")
        if a.periodic then
            local effect=a.periodic
            number(effect.intervalMs,1,600000,"tick interval",true)
            number(effect.ticks,1,1000,"tick count",true)
            number(effect.min,0,1e9,"tick min")
            number(effect.max,effect.min,1e9,"tick max")
            number(effect.hit,0,1,"tick hit")
            number(effect.crit,0,1,"tick crit")
            number(effect.critMultiplier,1,10,"tick crit multiplier")
            assert(effect.refresh=="replace","unsupported periodic refresh policy")
        end
        if a.channel then
            local channel=a.channel
            assert(a.castMs==0 and a.costTiming~="completion" and not a.triggeredOnly and not a.periodic,
                "channels must start immediately, pay at start and have no separate periodic effect")
            number(channel.intervalMs,1,600000,"channel tick interval",true)
            number(channel.ticks,1,1000,"channel ticks",true)
            number(channel.intervalMs*channel.ticks,1,600000,"channel duration",true)
            number(channel.min,0,1e9,"channel min")
            number(channel.max,channel.min,1e9,"channel max")
            number(channel.hit,0,1,"channel hit")
            number(channel.crit,0,1,"channel crit")
            number(channel.critMultiplier,1,10,"channel crit multiplier")
        end
        for _,field in ipairs({"costs","gains"}) do
            assert(type(a[field])=="table","missing "..field)
            for k,v in pairs(a[field]) do
                assert(p.resources[k],"unknown resource "..tostring(k))
                number(v,0,p.resources[k].max,field)
            end
        end
    end
    for _,action in ipairs(p.actions) do
        if action.proc then
            assert(ids[action.proc.action] and ids[action.proc.action].triggeredOnly,"unknown triggered action")
            assert(not action.triggeredOnly,"recursive proc chains are unsupported")
        end
    end
end
local function copy(value,ancestors,depth)
    if type(value)~="table" then return value end
    ancestors=ancestors or {}
    depth=depth or 0
    assert(not ancestors[value] and depth<32,"cyclic or deeply nested profile")
    ancestors[value]=true
    local out={}
    for key,entry in pairs(value) do out[key]=copy(entry,ancestors,depth+1) end
    ancestors[value]=nil
    return out
end
function M.prepare(profile)
    validate(profile)
    local prepared=copy(profile)
    if prepared.upstreamAPL then
        assert(not prepared.apl,"ambiguous APL policy")
        prepared.apl=ns.APL.fromUpstream(prepared.upstreamAPL,prepared)
        prepared.upstreamAPL=nil
    end
    if prepared.talentSnapshot then
        ns.TalentEffects.apply(prepared,prepared.talentSnapshot)
        validate(prepared)
    end
    ns.APL.compile(prepared)
    return prepared
end
local function rng(seed)
    -- Park-Miller: integer arithmetic stays exact in Lua's double representation.
    return function()
        seed=(seed*16807)%2147483647
        return seed/2147483647
    end
end
local function sharesSchool(left,right)
    while left>0 and right>0 do
        if left%2==1 and right%2==1 then return true end
        left=math.floor(left/2);right=math.floor(right/2)
    end
    return false
end
local function iteration(p,random)
    local queue=ns.EventQueue.new()
    local now,gcd,eventCount=0,0,0
    local casting,decisionAt,decisionVersion=false,nil,0
    local procReady,sharedReady={},{}
    local resourceModel=ns.ResourceModel.new(p.resources)
    local ready,resources,totals,actions,periodics={},resourceModel.values,{damage=0,heal=0},{},{}
    local spent,wasted=resourceModel.spent,resourceModel.wasted
    local auras,known,actionById={},{},{}
    for _,action in ipairs(p.actions) do known[action.id]=action.enabled~=false;actionById[action.id]=action end
    local policy=ns.APL.compile(p)
    local state={resources=resources,pools=p.resources,ready=ready,auras=auras,known=known,
        durationMs=p.durationMs,targetCount=p.targetCount or 1,resourceModel=resourceModel,
        actions=actionById,sharedReady=sharedReady}
    local trial={status="pending"}
    local function advance(to)
        resourceModel:advance(to)
        now=to
    end
    local function enqueue(at,priority,kind,payload)
        if at<=p.durationMs then queue:push(at,priority,kind,payload) end
    end
    local function decide(at)
        if casting or at>=p.durationMs or (decisionAt and decisionAt<=at) then return end
        decisionAt=at;decisionVersion=decisionVersion+1
        enqueue(at,0,"decision",{version=decisionVersion})
    end
    local function earliest(action)
        local at=math.max(now,ready[action.id] or 0,action.gcdMs>0 and gcd or 0)
        if action.sharedCooldown then at=math.max(at,sharedReady[action.sharedCooldown.id] or 0) end
        for key,cost in pairs(action.costs) do
            at=math.max(at,resourceModel:availableAt(key,cost))
        end
        return at
    end
    local function pay(action)
        for key,cost in pairs(action.costs) do
            resourceModel:spend(key,cost,action.channel and now+action.channel.intervalMs*action.channel.ticks)
        end
    end
    local function resolve(action,effect,isTick)
        local row=actions[action.id] or {casts=0,ticks=0,hits=0,crits=0,total=0}
        actions[action.id]=row
        if isTick then row.ticks=row.ticks+1 else row.casts=row.casts+1 end
        if action.kind=="utility" then return true end
        if random()>=effect.hit then return false end
        row.hits=row.hits+1
        local amount=effect.min+(effect.max-effect.min)*random()
        if effect.spellPowerCoefficient then
            for _,aura in pairs(auras) do
                if aura.power and aura.expires>now and sharesSchool(aura.power.schoolMask,effect.schoolMask) then
                    local power=action.kind=="heal" and aura.power.healing or aura.power.damage
                    amount=amount+power*aura.stacks*effect.spellPowerCoefficient
                end
            end
        end
        local critical=random()<effect.crit
        if critical then amount=amount*effect.critMultiplier;row.crits=row.crits+1 end
        row.total=row.total+amount
        totals[action.kind]=totals[action.kind]+amount
        local proc=action.proc
        if proc and (proc.trigger=="hit" or critical) and now>=(procReady[action.id] or 0) and random()<proc.chance then
            procReady[action.id]=now+proc.icdMs
            for _,candidate in ipairs(p.actions) do
                if candidate.id==proc.action and candidate.enabled~=false then
                    enqueue(now,2,"completion",{action=candidate,triggered=true})
                    break
                end
            end
        end
        return true
    end
    local function handle(event)
        local action=event.payload and event.payload.action
        if event.kind=="decision" then
            if event.payload.version~=decisionVersion then return end
            decisionAt=nil
            if now>=p.durationMs then return end
            state.now=now
            local choice,nextAt=ns.APL.choose(policy,state,earliest)
            if not choice then
                decide(nextAt)
            elseif now+choice.castMs<=p.durationMs then
                casting=true
                if choice.costTiming~="completion" then pay(choice) end
                ready[choice.id]=now+choice.cooldownMs+(choice.cooldownTiming=="completion" and choice.castMs or 0)
                if choice.sharedCooldown then
                    sharedReady[choice.sharedCooldown.id]=now+choice.sharedCooldown.durationMs+
                        (choice.cooldownTiming=="completion" and choice.castMs or 0)
                end
                gcd=math.max(gcd,now+choice.gcdMs)
                enqueue(now+choice.castMs,2,"completion",{action=choice})
            end
        elseif event.kind=="completion" then
            if not event.payload.triggered then casting=action.channel~=nil end
            if action.costTiming=="completion" then pay(action) end
            local landed=resolve(action,action,false)
            if landed and action.aura then
                local effect=action.aura
                local previous=auras[effect.id]
                local aura={stacks=math.min(effect.maxStacks,(previous and previous.stacks or 0)+effect.stacks),
                    expires=now+effect.durationMs,power=effect.power}
                auras[effect.id]=aura
                enqueue(aura.expires,3,"expire",{id=effect.id,aura=aura})
            end
            for key,gain in pairs(action.gains) do
                resourceModel:gain(key,gain)
            end
            if landed and action.periodic then
                local generation=(periodics[action.id] or 0)+1
                periodics[action.id]=generation
                enqueue(now+action.periodic.intervalMs,3,"tick",{action=action,generation=generation,index=1})
            end
            if action.channel then
                enqueue(now+action.channel.intervalMs,3,"channel_tick",{action=action,index=1})
                enqueue(now+action.channel.intervalMs*action.channel.ticks,1,"channel_end",{action=action})
            end
            decide(now)
        elseif event.kind=="resource_tick" then
            resourceModel:tick()
            decide(now)
            enqueue(now+100,1,"resource_tick")
        elseif event.kind=="channel_tick" then
            resolve(action,action.channel,true)
            if event.payload.index<action.channel.ticks then
                enqueue(now+action.channel.intervalMs,3,"channel_tick",{action=action,index=event.payload.index+1})
            end
        elseif event.kind=="channel_end" then
            casting=false;decide(now)
        elseif event.kind=="expire" then
            if auras[event.payload.id]==event.payload.aura then auras[event.payload.id]=nil;decide(now) end
        elseif event.kind=="tick" and periodics[action.id]==event.payload.generation then
            resolve(action,action.periodic,true)
            if event.payload.index<action.periodic.ticks then
                enqueue(now+action.periodic.intervalMs,3,"tick",{
                    action=action,generation=event.payload.generation,index=event.payload.index+1})
            end
        end
    end
    decide(0)
    if resourceModel.hasMana then enqueue(100,1,"resource_tick") end
    function trial:stepEvents(limit)
        number(limit,1,1000,"event batch",true)
        assert(self.status~="cancelled","job cancelled")
        local used=0
        while queue:peek() and used<limit do
            self.status="running"
            local event=queue:pop()
            eventCount=eventCount+1;used=used+1
            assert(eventCount<=20000,"event limit exceeded")
            advance(event.at)
            handle(event)
        end
        if not queue:peek() then advance(p.durationMs);self.status="complete" end
        self.timeMs=now;self.events=eventCount
        return self.status=="complete",used
    end
    function trial:cancel()
        if self.status=="complete" then return false end
        queue:clear();self.status="cancelled"
        return true
    end
    function trial:result()
        assert(self.status=="complete","trial incomplete")
        return {dps=totals.damage*1000/p.durationMs,hps=totals.heal*1000/p.durationMs,
            actions=copy(actions),resources=copy(resources),spent=copy(spent),wasted=copy(wasted),
            auras=copy(auras),events=eventCount,sharedCooldowns=copy(sharedReady),generated=copy(resourceModel.generated)}
    end
    return trial
end
function M.newTrial(profile,seed)
    number(seed,1,2147483646,"seed",true)
    return iteration(M.prepare(profile),rng(seed))
end
function M.simulate(profile,seed)
    local trial=M.newTrial(profile,seed)
    while not trial:stepEvents(1000) do end
    return trial:result()
end
function M.newJob(profile,iterations,seed)
    profile=M.prepare(profile)
    number(iterations,1,10000,"iterations",true)
    number(seed,1,2147483646,"seed",true)
    local trial,trialSeed=nil,seed
    local job={done=0,total=iterations,status="pending",metrics={dps={mean=0,m2=0},hps={mean=0,m2=0}},actions={}}
    function job:stepEvents(count)
        number(count,1,1000,"event batch",true)
        assert(self.status~="cancelled","job cancelled")
        local used=0
        while self.done<self.total and used<count do
            self.status="running"
            if not trial then
                trialSeed=(trialSeed*16807)%2147483647
                trial=iteration(profile,rng(trialSeed))
            end
            local complete,consumed=trial:stepEvents(count-used)
            used=used+consumed
            if complete then
                local row=trial:result()
                trial=nil
                self.done=self.done+1
                for k,m in pairs(self.metrics) do
                    local delta=row[k]-m.mean
                    m.mean=m.mean+delta/self.done
                    m.m2=m.m2+delta*(row[k]-m.mean)
                end
                for id,values in pairs(row.actions) do
                    local a=self.actions[id] or {casts=0,ticks=0,hits=0,crits=0,total=0}
                    self.actions[id]=a
                    for k,v in pairs(values) do a[k]=a[k]+v end
                end
            end
        end
        if self.done==self.total then self.status="complete" end
        return self.status=="complete",used
    end
    function job:step(count)
        number(count,1,25,"step count",true)
        assert(self.status~="cancelled","job cancelled")
        local target=math.min(self.total,self.done+count)
        while self.done<target do self:stepEvents(1) end
        return self.done==self.total
    end
    function job:cancel()
        if self.status=="complete" then return false end
        if trial then trial:cancel() end
        trial=nil;profile=nil;self.status="cancelled"
        return true
    end
    function job:result()
        assert(self.status=="complete","job incomplete")
        local out={status="synthetic_only",iterations=self.done,seed=seed,metrics={},actions={}}
        for k,m in pairs(self.metrics) do
            out.metrics[k]={mean=m.mean,stdev=math.sqrt(math.max(0,m.m2/self.done)),
                standardError=self.done>1 and math.sqrt(math.max(0,m.m2/(self.done-1))/self.done) or nil}
        end
        for id,values in pairs(self.actions) do
            out.actions[id]={}
            for k,v in pairs(values) do out.actions[id][k]=v/self.done end
        end
        return out
    end
    return job
end
