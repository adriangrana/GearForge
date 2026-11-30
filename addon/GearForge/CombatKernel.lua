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
    assert(type(p.resources)=="table" and type(p.actions)=="table" and #p.actions>=1 and #p.actions<=100,"invalid resources/actions")
    local ids={}
    for k,r in pairs(p.resources) do
        assert(type(k)=="string" and type(r)=="table","invalid resource")
        number(r.max,0,1e9,"resource max")
        number(r.initial,0,r.max,"resource initial")
        number(r.regenPerSecond,0,1e9,"resource regeneration")
    end
    for _,a in ipairs(p.actions) do
        assert(type(a.id)=="string" and a.id~="" and not ids[a.id],"invalid or duplicate action id")
        ids[a.id]=true
        assert(a.kind=="damage" or a.kind=="heal","unsupported action kind")
        number(a.castMs,0,600000,"castMs",true)
        number(a.gcdMs,0,600000,"gcdMs",true)
        number(a.cooldownMs,0,600000,"cooldownMs",true)
        assert(a.castMs+a.gcdMs+a.cooldownMs>0,"action has no time constraint")
        number(a.min,0,1e9,"min")
        number(a.max,a.min,1e9,"max")
        number(a.hit,0,1,"hit probability")
        number(a.crit,0,1,"crit probability")
        number(a.critMultiplier,1,10,"crit multiplier")
        for _,field in ipairs({"costs","gains"}) do
            assert(type(a[field])=="table","missing "..field)
            for k,v in pairs(a[field]) do
                assert(p.resources[k],"unknown resource "..tostring(k))
                number(v,0,p.resources[k].max,field)
            end
        end
    end
end
local function rng(seed)
    -- Park-Miller: integer arithmetic stays exact in Lua's double representation.
    return function()
        seed=(seed*16807)%2147483647
        return seed/2147483647
    end
end
local function iteration(p,random)
    local t,gcd,events=0,0,0
    local ready,resources,totals,actions={},{},{damage=0,heal=0},{}
    for k,r in pairs(p.resources) do resources[k]=r.initial end
    local function advance(to)
        local elapsed=(to-t)/1000
        for k,r in pairs(p.resources) do
            resources[k]=math.min(r.max,resources[k]+r.regenPerSecond*elapsed)
        end
        t=to
    end
    local function earliest(a)
        local at=math.max(t,ready[a.id] or 0,a.gcdMs>0 and gcd or 0)
        for k,c in pairs(a.costs) do
            local deficit=c-resources[k]
            if deficit>1e-8 then
                local rate=p.resources[k].regenPerSecond
                if rate==0 then return math.huge end
                at=math.max(at,t+math.ceil(deficit*1000/rate))
            end
        end
        return at
    end
    while t<p.durationMs do
        events=events+1
        assert(events<=20000,"event limit exceeded")
        local choice,nextAt=nil,math.huge
        for _,a in ipairs(p.actions) do
            local at=earliest(a)
            if at<=t then choice=a;break end
            nextAt=math.min(nextAt,at)
        end
        if not choice then
            advance(math.min(p.durationMs,nextAt))
        else
            local a=choice
            if t+a.castMs>p.durationMs then advance(p.durationMs);break end
            for k,c in pairs(a.costs) do resources[k]=math.max(0,resources[k]-c) end
            ready[a.id]=t+a.cooldownMs
            gcd=math.max(gcd,t+a.gcdMs)
            advance(t+a.castMs)
            local row=actions[a.id] or {casts=0,hits=0,crits=0,total=0}
            actions[a.id]=row;row.casts=row.casts+1
            if random()<a.hit then
                row.hits=row.hits+1
                local amount=a.min+(a.max-a.min)*random()
                if random()<a.crit then amount=amount*a.critMultiplier;row.crits=row.crits+1 end
                row.total=row.total+amount;totals[a.kind]=totals[a.kind]+amount
            end
            -- Explicit unconditional gains at completion, not assumed game rules.
            for k,v in pairs(a.gains) do resources[k]=math.min(p.resources[k].max,resources[k]+v) end
        end
    end
    return {dps=totals.damage*1000/p.durationMs,hps=totals.heal*1000/p.durationMs,
        actions=actions,resources=resources}
end
function M.simulate(profile,seed)
    validate(profile)
    number(seed,1,2147483646,"seed",true)
    return iteration(profile,rng(seed))
end
function M.newJob(profile,iterations,seed)
    validate(profile)
    number(iterations,1,10000,"iterations",true)
    number(seed,1,2147483646,"seed",true)
    local random=rng(seed)
    local job={done=0,total=iterations,metrics={dps={mean=0,m2=0},hps={mean=0,m2=0}},actions={}}
    function job:step(count)
        number(count,1,25,"step count",true)
        for _=1,math.min(count,self.total-self.done) do
            local row=iteration(profile,random)
            self.done=self.done+1
            for k,m in pairs(self.metrics) do
                local delta=row[k]-m.mean
                m.mean=m.mean+delta/self.done
                m.m2=m.m2+delta*(row[k]-m.mean)
            end
            for id,values in pairs(row.actions) do
                local a=self.actions[id] or {casts=0,hits=0,crits=0,total=0}
                self.actions[id]=a
                for k,v in pairs(values) do a[k]=a[k]+v end
            end
        end
        return self.done==self.total
    end
    function job:result()
        assert(self.done==self.total,"job incomplete")
        local out={status="synthetic_only",iterations=self.done,seed=seed,metrics={},actions={}}
        for k,m in pairs(self.metrics) do
            out.metrics[k]={mean=m.mean,stdev=math.sqrt(math.max(0,m.m2/self.done))}
        end
        for id,values in pairs(self.actions) do
            out.actions[id]={}
            for k,v in pairs(values) do out.actions[id][k]=v/self.done end
        end
        return out
    end
    return job
end
