-- Paired experimental kernel results. Never publish synthetic numbers as player DPS.
local _,ns=...
local M={}
ns.PerformanceCompare=M
local function equal(left,right)
    if type(left)~=type(right) then return false end
    if type(left)~="table" then return left==right end
    for key,value in pairs(left) do if not equal(value,right[key]) then return false end end
    for key in pairs(right) do if left[key]==nil then return false end end
    return true
end
function M.newJob(baseline,alternative,iterations,seed)
    baseline=ns.CombatKernel.prepare(baseline)
    alternative=ns.CombatKernel.prepare(alternative)
    assert(baseline.source=="synthetic" and alternative.source=="synthetic","unsupported game profiles")
    assert(baseline.durationMs==alternative.durationMs,"encounter duration differs")
    assert((baseline.targetCount or 1)==(alternative.targetCount or 1),"target count differs")
    assert(equal(baseline.apl,alternative.apl),"APL policy differs")
    assert(equal(baseline.prepull,alternative.prepull),"prepull schedule differs")
    assert(baseline.reactionMs==alternative.reactionMs,"reaction time differs")
    assert(baseline.distanceYards==alternative.distanceYards,"initial distance differs")
    assert(baseline.clusteredBossTargets==alternative.clusteredBossTargets,"target layout differs")
    assert(baseline.pickAtHardcastEnd==alternative.pickAtHardcastEnd,"hardcast pick mode differs")
    assert(equal(baseline.context,alternative.context),"character or encounter context differs")
    assert(equal(baseline.incomingRage,alternative.incomingRage),"incoming rage timelines differ")
    assert(equal(baseline.talentContext,alternative.talentContext),"talent configuration differs")
    assert(type(iterations)=="number" and iterations>=1 and iterations<=10000 and iterations==math.floor(iterations),"invalid iterations")
    assert(type(seed)=="number" and seed>=1 and seed<=2147483646 and seed==math.floor(seed),"invalid seed")
    assert(#baseline.actions==#alternative.actions,"action priorities differ")
    for i,a in ipairs(baseline.actions) do
        assert(a.id==alternative.actions[i].id and a.kind==alternative.actions[i].kind,"action priorities differ")
        assert(a.spellId==alternative.actions[i].spellId,"spell ranks differ")
        local white,otherWhite=a.meleeWhite,alternative.actions[i].meleeWhite
        assert((white==nil)==(otherWhite==nil) and (not white or white.front==otherWhite.front),"attack outcome contexts differ")
        local special,otherSpecial=a.meleeSpecial,alternative.actions[i].meleeSpecial
        assert((special==nil)==(otherSpecial==nil) and (not special or special.front==otherSpecial.front),"special outcome contexts differ")
        assert((a.autoSwing==nil)==(alternative.actions[i].autoSwing==nil),"auto attack contexts differ")
        assert((a.resetsSwing==true)==(alternative.actions[i].resetsSwing==true),"swing reset rules differ")
        assert(equal(a.combo,alternative.actions[i].combo),"combo rules differ")
        assert(equal(a.refundOnMiss,alternative.actions[i].refundOnMiss),"refund rules differ")
        assert(equal(a.resetCooldowns,alternative.actions[i].resetCooldowns),"cooldown reset targets differ")
        local other=alternative.actions[i]
        assert(equal(a.movement,other.movement) and a.maxRangeYards==other.maxRangeYards
            and a.projectileYardsPerSecond==other.projectileYardsPerSecond,"distance rules differ")
        assert(a.areaDamage==other.areaDamage and a.tickOnly==other.tickOnly,"area damage rules differ")
        assert(a.itemId==other.itemId and equal(a.manaRestore,other.manaRestore) and a.oneUse==other.oneUse
            and a.requiresUsed==other.requiresUsed,"mana restore rules differ")
        local weapon,otherWeapon=a.weapon,alternative.actions[i].weapon
        assert((weapon==nil)==(otherWeapon==nil) and (not weapon or weapon.hand==otherWeapon.hand),"weapon hands differ")
        assert(a.enabled==alternative.actions[i].enabled and a.triggeredOnly==alternative.actions[i].triggeredOnly,
            "action availability differs")
    end
    for k,pool in pairs(baseline.resources) do
        assert(alternative.resources[k],"resource pools differ")
        assert((pool.model or "continuous")== (alternative.resources[k].model or "continuous"),"resource models differ")
    end
    for k in pairs(alternative.resources) do assert(baseline.resources[k],"resource pools differ") end
    local baselineTrial,alternativeTrial=ns.CombatKernel.trialFactory(baseline),ns.CombatKernel.trialFactory(alternative)
    local job={done=0,total=iterations,seed=seed,status="pending",metrics={}}
    local damageByAction={}
    for _,action in ipairs(baseline.actions) do
        if action.kind=="damage" then damageByAction[action.id]={baseline=0,alternative=0} end
    end
    local trial,baselineResult
    for _,k in ipairs({"dps","hps"}) do job.metrics[k]={baseline=0,alternative=0,delta=0,m2=0} end
    function job:stepEvents(count)
        assert(type(count)=="number" and count>=1 and count<=1000 and count==math.floor(count),"invalid event batch")
        assert(self.status~="cancelled","job cancelled")
        local used=0
        while self.done<self.total and used<count do
            self.status="running"
            if not trial then
                if not baselineResult then self.seed=ns.CombatKernel.nextTrialSeed(self.seed) end
                trial=(baselineResult and alternativeTrial or baselineTrial)(self.seed)
            end
            local complete,consumed=trial:stepEvents(count-used)
            used=used+consumed
            if complete then
                local result=trial:result()
                trial=nil
                if not baselineResult then baselineResult=result
                else
                    local a,b=baselineResult,result
                    baselineResult=nil
                    self.done=self.done+1
                    for k,m in pairs(self.metrics) do
                        m.baseline=m.baseline+(a[k]-m.baseline)/self.done
                        m.alternative=m.alternative+(b[k]-m.alternative)/self.done
                        local delta=b[k]-a[k]
                        local change=delta-m.delta
                        m.delta=m.delta+change/self.done
                        m.m2=m.m2+change*(delta-m.delta)
                    end
                    for id,amount in pairs(damageByAction) do
                        local before,after=a.actions[id],b.actions[id]
                        amount.baseline=amount.baseline+((before and before.total or 0)-amount.baseline)/self.done
                        amount.alternative=amount.alternative+((after and after.total or 0)-amount.alternative)/self.done
                    end
                end
            end
        end
        if self.done==self.total then self.status="complete" end
        return self.status=="complete",used
    end
    function job:step(count)
        assert(type(count)=="number" and count>=1 and count<=25 and count==math.floor(count),"invalid step")
        assert(self.status~="cancelled","job cancelled")
        local target=math.min(self.total,self.done+count)
        while self.done<target do self:stepEvents(1) end
        return self.done==self.total
    end
    function job:cancel()
        if self.status=="complete" then return false end
        if trial then trial:cancel() end
        trial=nil;baselineResult=nil;baselineTrial=nil;alternativeTrial=nil;self.status="cancelled"
        return true
    end
    function job:result()
        assert(self.status=="complete","job incomplete")
        local out={status="synthetic_only",iterations=self.done,seed=seed,metrics={},damageByAction={}}
        for id,amount in pairs(damageByAction) do
            out.damageByAction[id]={baseline=amount.baseline,alternative=amount.alternative}
        end
        for k,m in pairs(self.metrics) do
            local se=self.done>1 and math.sqrt(math.max(0,m.m2/(self.done-1))/self.done) or nil
            local degrees=self.done-1
            local critical=degrees>=30 and (1.96+2.373/degrees+2.836/(degrees*degrees)) or nil
            out.metrics[k]={baseline=m.baseline,alternative=m.alternative,delta=m.delta,
                percent=m.baseline>0 and 100*m.delta/m.baseline or nil,
                deltaSE=se,deltaCI95=critical and {low=m.delta-critical*se,high=m.delta+critical*se} or nil}
        end
        return out
    end
    return job
end
