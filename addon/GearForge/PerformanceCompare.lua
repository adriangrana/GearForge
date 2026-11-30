-- Paired experimental kernel results. Never publish synthetic numbers as player DPS.
local _,ns=...
local M={}
ns.PerformanceCompare=M
function M.newJob(baseline,alternative,iterations,seed)
    assert(baseline.source=="synthetic" and alternative.source=="synthetic","unsupported game profiles")
    assert(baseline.durationMs==alternative.durationMs,"encounter duration differs")
    assert(type(iterations)=="number" and iterations>=1 and iterations<=10000 and iterations==math.floor(iterations),"invalid iterations")
    assert(type(seed)=="number" and seed>=1 and seed<=2147483646 and seed==math.floor(seed),"invalid seed")
    assert(#baseline.actions==#alternative.actions,"action priorities differ")
    for i,a in ipairs(baseline.actions) do
        assert(a.id==alternative.actions[i].id and a.kind==alternative.actions[i].kind,"action priorities differ")
    end
    for k in pairs(baseline.resources) do assert(alternative.resources[k],"resource pools differ") end
    for k in pairs(alternative.resources) do assert(baseline.resources[k],"resource pools differ") end
    local job={done=0,total=iterations,seed=seed,metrics={}}
    for _,k in ipairs({"dps","hps"}) do job.metrics[k]={baseline=0,alternative=0,delta=0,m2=0} end
    function job:step(count)
        assert(type(count)=="number" and count>=1 and count<=25 and count==math.floor(count),"invalid step")
        for _=1,math.min(count,self.total-self.done) do
            -- Same seed for both arms on each trial; stream divergence can occur as rotations diverge.
            self.seed=(self.seed*16807)%2147483647
            local a=ns.CombatKernel.simulate(baseline,self.seed)
            local b=ns.CombatKernel.simulate(alternative,self.seed)
            self.done=self.done+1
            for k,m in pairs(self.metrics) do
                m.baseline=m.baseline+(a[k]-m.baseline)/self.done
                m.alternative=m.alternative+(b[k]-m.alternative)/self.done
                local d=b[k]-a[k]
                local change=d-m.delta
                m.delta=m.delta+change/self.done
                m.m2=m.m2+change*(d-m.delta)
            end
        end
        return self.done==self.total
    end
    function job:result()
        assert(self.done==self.total,"job incomplete")
        local out={status="synthetic_only",iterations=self.done,seed=seed,metrics={}}
        for k,m in pairs(self.metrics) do
            out.metrics[k]={baseline=m.baseline,alternative=m.alternative,delta=m.delta,
                percent=m.baseline>0 and 100*m.delta/m.baseline or nil,
                deltaSE=self.done>1 and math.sqrt(math.max(0,m.m2/(self.done-1))/self.done) or nil}
        end
        return out
    end
    return job
end
