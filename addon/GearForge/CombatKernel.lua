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
    if p.reactionMs~=nil then number(p.reactionMs,0,5000,"reaction time",true) end
    assert(p.pickAtHardcastEnd==nil or p.pickAtHardcastEnd==true,"invalid hardcast pick mode")
    if p.targetCount~=nil then number(p.targetCount,1,40,"target count",true) end
    assert(type(p.resources)=="table" and type(p.actions)=="table" and #p.actions>=1 and #p.actions<=100,"invalid resources/actions")
    local ids={}
    for k,r in pairs(p.resources) do
        assert(type(k)=="string" and type(r)=="table","invalid resource")
        ns.ResourceModel.validate(r)
    end
    local comboPool=p.resources.combo
    if comboPool then
        assert(comboPool.model=="none" and (p.targetCount or 1)==1,"combo points require one target and an event-only pool")
        number(comboPool.max,1,100,"combo maximum",true)
        number(comboPool.initial,0,comboPool.max,"initial combo points",true)
    end
    if p.incomingRage~=nil then
        assert(p.resources.rage and p.resources.rage.model=="none","incoming rage requires an event-only rage pool")
        assert(type(p.incomingRage)=="table" and #p.incomingRage<=1000,"invalid incoming rage timeline")
        local count=#p.incomingRage
        for index,event in pairs(p.incomingRage) do
            number(index,1,count,"incoming rage index",true)
            assert(type(event)=="table","invalid incoming rage event")
            number(event.atMs,0,p.durationMs,"incoming rage time",true)
            number(event.level,1,63,"attacker level",true)
            assert(event.outcome=="landed" or event.outcome=="miss" or event.outcome=="full_block","invalid incoming outcome")
            assert(event.kind=="white" or event.kind=="periodic_or_magic" or event.kind=="physical_special","invalid incoming damage kind")
            if event.outcome=="landed" then
                if event.kind=="physical_special" then number(event.postOutcome,-1e7,1e7,"post-outcome damage")
                else number(event.preArmor,0,1e7,"pre-armor damage") end
            end
            if event.multiplier~=nil then number(event.multiplier,0,100,"incoming rage multiplier") end
        end
        for index=1,count do assert(p.incomingRage[index],"sparse incoming rage timeline") end
    end
    if p.distanceYards~=nil then number(p.distanceYards,0,1000,"initial distance") end
    for _,a in ipairs(p.actions) do
        assert(type(a.id)=="string" and a.id~="" and not ids[a.id],"invalid or duplicate action id")
        ids[a.id]=a
        assert(a.kind=="damage" or a.kind=="heal" or a.kind=="utility","unsupported action kind")
        if a.spellPowerCoefficient~=nil then
            number(a.spellPowerCoefficient,0,100,"spell power coefficient")
            number(a.schoolMask,1,127,"school mask",true)
        end
        number(a.castMs,0,600000,"castMs",true)
        assert(a.resetsSwing==nil or (type(a.resetsSwing)=="boolean" and
            (not a.resetsSwing or a.castMs>0)),"swing reset requires a hardcast")
        number(a.gcdMs,0,600000,"gcdMs",true)
        number(a.cooldownMs,0,600000,"cooldownMs",true)
        if a.charges then
            assert(not a.triggeredOnly,"triggered actions cannot have charges")
            number(a.charges.max,1,100,"max charges",true)
            number(a.charges.initial or a.charges.max,0,a.charges.max,"initial charges",true)
            number(a.charges.rechargeMs,1,600000,"recharge time",true)
        end
        if a.consumeAura then
            assert(type(a.consumeAura.id)=="string","invalid consumed aura")
            number(a.consumeAura.stacks,1,100,"consumed stacks",true)
            assert(a.consumeAura.timing=="start" or a.consumeAura.timing=="completion","missing aura consumption timing")
            assert(not a.triggeredOnly,"triggered aura consumers are unsupported")
        end
        if a.spendAuraAfterCast then
            local spend=a.spendAuraAfterCast
            assert(a.kind=="damage" and not a.channel and not a.periodic and not a.triggeredOnly
                and not a.autoSwing and not a.meleeWhite and not a.meleeSpecial and not a.consumeAura
                and type(spend.id)=="string","invalid delayed aura consumer")
            number(spend.delayMs,1,1000,"aura spend delay",true)
        end
        if a.selfAuraDamage then
            local mod=a.selfAuraDamage
            assert(a.kind=="damage" and not a.channel and not a.periodic and not a.meleeWhite and not a.meleeSpecial
                and type(mod.id)=="string","invalid aura damage modifier")
            number(mod.multiplier,1,100,"aura damage multiplier")
            number(mod.critBonus or 0,0,1,"aura crit bonus")
        end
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
        if a.meleeWhite~=nil or a.meleeSpecial~=nil then
            assert(a.meleeWhite==nil or a.meleeSpecial==nil,"ambiguous melee outcome model")
            local attack=a.meleeWhite or a.meleeSpecial
            assert(a.kind=="damage" and a.hit==1 and not a.periodic and not a.channel and not p.talentSnapshot
                and (a.spellPowerCoefficient or 0)==0,"melee attacks require explicit physical inputs")
            assert(type(attack)=="table" and type(attack.front)=="boolean","invalid melee attack position")
            for _,outcome in ipairs({"miss","dodge","parry","block"}) do
                number(attack[outcome],0,1,"melee attack probability")
            end
            if a.meleeWhite then
                number(attack.glance,0,1,"glance probability")
                number(attack.glanceMin,0,1,"minimum glance multiplier")
                number(attack.glanceMax,attack.glanceMin,1,"maximum glance multiplier")
            end
            number(attack.blockValue,0,1e9,"block value")
        end
        assert(a.enabled==nil or type(a.enabled)=="boolean","invalid action availability")
        if a.combo~=nil then
            assert(comboPool and type(a.combo)=="table" and a.kind=="damage" and not a.triggeredOnly
                and not a.channel and a.castMs==0,"combo actions require an instant direct action and a combo pool")
            assert(a.combo.spend==true or a.combo.spend==nil,"invalid combo spend flag")
            if a.combo.spend then assert(a.combo.generate==nil,"combo finisher cannot generate points")
            else number(a.combo.generate,1,comboPool.max,"combo generation",true) end
        end
        assert(a.triggeredOnly==nil or type(a.triggeredOnly)=="boolean","invalid triggered action")
        if a.triggeredOnly then
            assert(a.castMs==0 and a.gcdMs==0 and a.cooldownMs==0 and next(a.costs)==nil,
                "triggered actions must be immediate and free")
        end
        if a.autoSwing~=nil then
            assert(a.triggeredOnly and a.meleeWhite and type(a.autoSwing)=="table","auto swing requires a triggered white attack")
            number(a.autoSwing.firstMs,0,600000,"first swing offset",true)
            number(a.autoSwing.intervalMs,1,600000,"swing interval",true)
        end
        if a.weapon~=nil then
            assert(a.autoSwing and type(a.weapon)=="table","weapon inputs require an auto swing")
            assert(a.weapon.hand=="main" or a.weapon.hand=="off","invalid weapon hand")
            number(a.weapon.baseSpeedMs,1,600000,"base weapon speed",true)
            number(a.weapon.attackPower,0,1e9,"weapon attack power")
            if a.weapon.rage~=nil then
                local rage=a.weapon.rage
                assert(type(rage)=="table" and p.resources.rage and p.resources.rage.model=="none","swing rage requires an event-only rage pool")
                assert(type(rage.twoHand)=="boolean" and (not rage.twoHand or a.weapon.hand=="main"),"invalid two-hand rage setting")
                number(rage.multiplier,0,100,"base rage multiplier")
                number(rage.offHandMultiplier,0,100,"off-hand rage multiplier")
            end
        end
        if a.procs~=nil then
            assert(not a.proc and type(a.procs)=="table" and #a.procs>=1 and #a.procs<=8,"invalid proc list")
            for index in pairs(a.procs) do
                assert(type(index)=="number" and index%1==0 and index>=1 and index<=#a.procs,"invalid proc list")
            end
        end
        for index=1,a.procs and #a.procs or (a.proc and 1 or 0) do
            local proc=a.procs and a.procs[index] or a.proc
            assert(type(proc)=="table" and (proc.trigger=="hit" or proc.trigger=="crit"),"unsupported proc trigger")
            number(proc.chance,0,1,"proc probability")
            number(proc.icdMs,0,600000,"proc cooldown",true)
            assert(proc.group==nil or (type(proc.group)=="string" and proc.group~=""),"invalid proc cooldown group")
            assert(proc.oncePerTimestamp==nil or proc.oncePerTimestamp==true,"invalid proc attempt policy")
        end
        if a.aura then
            assert(type(a.aura.id)=="string" and a.aura.id~="","invalid aura id")
            assert(a.aura.target==nil or (a.aura.target==true and not a.aura.power
                and ((p.targetCount or 1)==1 or (p.clusteredBossTargets and a.triggeredOnly))),
                "unsupported target aura")
            number(a.aura.durationMs,1,600000,"aura duration",true)
            number(a.aura.maxStacks,1,100,"aura max stacks",true)
            number(a.aura.stacks,1,a.aura.maxStacks,"aura stacks",true)
            if a.aura.damageMultiplier then
                assert(not a.aura.target and type(a.aura.damageMultiplier)=="table","invalid aura damage multiplier")
                for spellId,multiplier in pairs(a.aura.damageMultiplier) do
                    number(spellId,1,1e9,"aura damage spell",true)
                    number(multiplier,0,10,"aura damage multiplier")
                end
            end
            if a.aura.power then
                number(a.aura.power.damage,0,1e9,"aura spell damage")
                number(a.aura.power.healing,0,1e9,"aura healing power")
                number(a.aura.power.schoolMask,1,127,"aura power school mask",true)
                for _,affected in ipairs(p.actions) do
                    assert(affected.kind=="utility" or affected.spellPowerCoefficient~=nil,"missing power coefficient for aura")
                    local tick=affected.periodic or affected.channel
                    if tick then assert(tick.spellPowerCoefficient~=nil,"missing tick power coefficient") end
                end
            end
        end
        if a.kind=="utility" then
            assert(a.min==0 and a.max==0 and not a.periodic and (not a.channel or a.channel.manaRegenPerSecond)
                and not a.proc and not a.procs,"utility cannot deal damage or trigger damage procs")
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
            if channel.manaRegenPerSecond~=nil then
                assert(a.kind=="utility" and p.resources.mana and p.resources.mana.model=="mana_five_second",
                    "mana channel requires mana regeneration pool")
                number(channel.manaRegenPerSecond,0,1e6,"channel mana regeneration")
            end
        end
        local tick=a.periodic or a.channel
        if tick and tick.spellPowerCoefficient~=nil then
            number(tick.spellPowerCoefficient,0,100,"tick power coefficient")
            number(tick.schoolMask,1,127,"tick school mask",true)
            assert(tick.powerTiming=="dynamic" or tick.powerTiming=="application","missing tick power policy")
        end
        for _,field in ipairs({"costs","gains"}) do
            assert(type(a[field])=="table","missing "..field)
            for k,v in pairs(a[field]) do
                assert(p.resources[k],"unknown resource "..tostring(k))
                assert(k~="combo","combo points require explicit combo rules")
                number(v,0,p.resources[k].max,field)
            end
        end
    end
    if p.prepull~=nil then
        assert(type(p.prepull)=="table" and #p.prepull<=10,"invalid prepull schedule")
        local previous=-60001
        for _,entry in ipairs(p.prepull) do
            local at=number(entry.atMs,-60000,-1,"prepull time",true)
            local action=ids[entry.action]
            assert(at>previous and action and action.enabled~=false and not action.triggeredOnly and not action.channel
                and not action.periodic and not action.resetsSwing and not action.combo
                and not action.refundOnMiss and not action.meleeWhite and not action.meleeSpecial
                and at+action.castMs<=0,"unsupported prepull action")
            assert(action.kind=="utility" or (action.kind=="damage" and (action.projectileYardsPerSecond
                or at+action.castMs+(action.travelMs or 0)>=0)),
                "prepull damage cannot land before combat")
            for index=1,action.procs and #action.procs or (action.proc and 1 or 0) do
                local proc=action.procs and action.procs[index] or action.proc
                assert((proc.phase or "impact")=="impact","prepull proc must wait for impact")
            end
            previous=at
        end
    end
    for _,action in ipairs(p.actions) do
        if action.targetStackDamage then
            local modifier=action.targetStackDamage
            assert(((p.targetCount or 1)==1 or p.clusteredBossTargets) and action.kind=="damage" and not action.channel and not action.periodic
                and not action.travelMs and not action.meleeWhite and not action.meleeSpecial,"unsupported target stack damage")
            local found=false
            for _,source in ipairs(p.actions) do
                if source.aura and source.aura.target and source.aura.id==modifier.id then found=true end
            end
            assert(found,"unknown target stack damage aura")
            number(modifier.basePerStack,0,1e9,"target stack base damage")
            number(modifier.powerCoefficientPerStack,0,100,"target stack coefficient")
            number(modifier.multiplierPerStack,0,10,"target stack multiplier")
        end
        if action.directVariance then number(action.directVariance,0,1,"direct damage variance") end
        if action.areaDamage then
            assert(action.areaDamage==true and p.clusteredBossTargets==true and action.kind=="damage"
                and not action.travelMs and not action.projectileYardsPerSecond and not action.periodic
                and not action.meleeWhite and not action.meleeSpecial and not action.combo and not action.aura,
                "area damage requires clustered fixed targets")
        end
        if action.tickOnly then
            assert(action.tickOnly==true and action.areaDamage and action.channel and action.min==0 and action.max==0,
                "tick-only damage requires an area channel")
        end
        if action.pierceShare then
            assert(action.kind=="damage" and action.schoolMask==16,"unsupported piercing outcome")
            number(action.pierceShare,.01,.1,"piercing share")
        end
        if action.manaRestore then
            local gain=action.manaRestore
            assert(p.resources.mana and action.kind=="utility" and action.castMs==0 and not action.channel
                and action.oneUse==true and type(gain)=="table","invalid one-use mana restoration")
            number(gain.min,0,1e6,"minimum mana restore",true)
            number(gain.max,gain.min,1e6,"maximum mana restore",true)
        end
        if action.freeManaAura then
            local found
            for _,source in ipairs(p.actions) do
                if source.aura and not source.aura.target and source.aura.id==action.freeManaAura then found=true end
            end
            assert(found and action.kind=="damage" and action.costs.mana and action.costs.mana>0,"invalid clearcast binding")
        end
        if action.requiresUsed then
            local previous=ids[action.requiresUsed]
            assert(previous and previous~=action and previous.oneUse==true and action.oneUse==true,"invalid action prerequisite")
        end
        if action.maxRangeYards~=nil then
            assert(p.distanceYards~=nil,"range requires position")
            number(action.maxRangeYards,0,1000,"maximum range")
        end
        if action.movement~=nil then
            assert(p.distanceYards~=nil and action.kind=="utility" and not action.triggeredOnly
                and action.castMs==0 and type(action.movement)=="table","invalid movement action")
            number(action.movement.leapYards,0,1000,"leap distance")
            number(action.movement.durationMs,1,600000,"movement time",true)
        end
        if action.travelMs~=nil or action.projectileYardsPerSecond~=nil then
            if action.projectileYardsPerSecond~=nil then
                assert(p.distanceYards~=nil and action.travelMs==nil,"dynamic travel requires position and speed only")
                number(action.projectileYardsPerSecond,2,10000,"projectile speed")
            else number(action.travelMs,0,600000,"projectile travel time",true) end
            assert(action.kind=="damage" and not action.meleeWhite and not action.meleeSpecial and not action.channel
                and not action.periodic and not action.combo and not action.aura and not action.refundOnMiss,
                "projectile requires a direct spell without application effects")
        end
        if action.refundOnMiss~=nil then
            assert(type(action.refundOnMiss)=="table" and action.kind=="damage" and not action.channel
                and not action.triggeredOnly,"refunds require a non-channel damage action")
            for key,ratio in pairs(action.refundOnMiss) do
                assert((key=="energy" or key=="rage") and action.costs[key]~=nil,"refund requires a matching resource cost")
                number(ratio,0,1,"refund fraction")
            end
        end
        if action.consumeAura then
            local found=false
            for _,source in ipairs(p.actions) do
                if source.aura and source.aura.id==action.consumeAura.id and source.aura.maxStacks>=action.consumeAura.stacks then found=true end
            end
            assert(found,"unknown or insufficient aura charge source")
        end
        if action.resetCooldowns then
            local resets=action.resetCooldowns
            assert(action.kind=="utility" and not action.triggeredOnly and type(resets)=="table"
                and #resets>=1 and #resets<=20,"invalid cooldown reset")
            for index,id in pairs(resets) do
                local target=ids[id]
                assert(type(index)=="number" and index%1==0 and index>=1 and index<=#resets
                    and target and target~=action and target.cooldownMs>0 and not target.charges and not target.sharedCooldown,
                    "invalid reset target")
            end
            for index=1,#resets do assert(resets[index],"sparse cooldown resets") end
        end
        for _,field in ipairs({"spendAuraAfterCast","selfAuraDamage"}) do
            local effect=action[field]
            if effect then
            local found=false
            for _,source in ipairs(p.actions) do
                    if source.aura and not source.aura.target and source.aura.id==effect.id then found=true end
            end
                assert(found,"unknown self aura source")
            end
        end
        for index=1,action.procs and #action.procs or (action.proc and 1 or 0) do
            local proc=action.procs and action.procs[index] or action.proc
            local target=ids[proc.action]
            assert(target and target.triggeredOnly and not target.autoSwing,"unknown triggered action")
            assert(not action.triggeredOnly or action.autoSwing,"recursive proc chains are unsupported")
            local phase=proc.phase
            if proc.requiresSelfAura then
                assert(phase=="castResult","aura-gated proc requires cast result")
                local found=false
                for _,source in ipairs(p.actions) do
                    if source.aura and not source.aura.target and source.aura.id==proc.requiresSelfAura then found=true end
                end
                assert(found,"unknown proc aura")
            end
            assert(phase==nil or phase=="impact" or phase=="castResult" or (phase=="channelStart" and action.tickOnly),
                "unsupported proc phase")
            if phase=="castResult" then
                assert(action.kind=="damage" and not action.meleeWhite and not action.meleeSpecial and not action.channel
                    and not action.periodic and not action.triggeredOnly,"cast-result proc requires a direct spell")
            end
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
    if prepared.talentSnapshot then ns.TalentEffects.apply(prepared,prepared.talentSnapshot) end
    if prepared.upstreamAPL then
        assert(not prepared.apl and not prepared.prepull,"ambiguous APL policy")
        prepared.apl,prepared.prepull=ns.APL.fromUpstream(prepared.upstreamAPL,prepared)
        prepared.upstreamAPL=nil
    end
    if profile.talentSnapshot or profile.upstreamAPL then validate(prepared) end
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
function M.nextTrialSeed(seed)
    return (seed*48271)%2147483647
end
local function sharesSchool(left,right)
    while left>0 and right>0 do
        if left%2==1 and right%2==1 then return true end
        left=math.floor(left/2);right=math.floor(right/2)
    end
    return false
end
local function iteration(p,random)
    local start=p.prepull and p.prepull[1] and p.prepull[1].atMs or 0
    local queue=ns.EventQueue.new(start)
    local now,gcd,eventCount=start,start,0
    local casting,decisionAt,decisionVersion=false,nil,0
    local procReady,procAttemptedAt,sharedReady,charges,used={},{},{},{},{}
    local activeChannel,movement
    local distance=p.distanceYards
    local resourceModel=ns.ResourceModel.new(p.resources,start)
    local ready,resources,totals,actions,periodics={},resourceModel.values,{damage=0,heal=0},{},{}
    local spent,wasted=resourceModel.spent,resourceModel.wasted
    local auras,known,actionById,auraHistory={},{},{},{}
    local targets={auras}
    for index=2,p.targetCount or 1 do targets[index]={} end
    for _,action in ipairs(p.actions) do known[action.id]=action.enabled~=false;actionById[action.id]=action end
    local policy=ns.APL.compile(p)
    local state={resources=resources,pools=p.resources,ready=ready,auras=auras,known=known,
        durationMs=p.durationMs,targetCount=p.targetCount or 1,resourceModel=resourceModel,
        actions=actionById,sharedReady=sharedReady,charges=charges,periodics=periodics,
        reactionMs=p.reactionMs,auraHistory=auraHistory}
    local trial={status="pending"}
    local function advance(to)
        resourceModel:advance(to)
        if movement then
            local fraction=math.min(1,(to-movement.start)/(movement.finish-movement.start))
            distance=movement.origin+(movement.destination-movement.origin)*fraction
            if fraction==1 then movement=nil end
        end
        now=to
    end
    local function enqueue(at,priority,kind,payload)
        if at<=p.durationMs then queue:push(at,priority,kind,payload) end
    end
    local swings={}
    local function scheduleSwing(action,at)
        local event={action=action,triggered=true}
        swings[action.id]=event
        enqueue(at,2,"completion",event)
    end
    local function decide(at)
        at=math.max(0,at)
        if casting or at>=p.durationMs or (decisionAt and decisionAt<=at) then return end
        decisionAt=at;decisionVersion=decisionVersion+1
        enqueue(at,0,"decision",{version=decisionVersion})
    end
    local function earliest(action)
        local at=math.max(now,ready[action.id] or now,action.gcdMs>0 and gcd or now)
        if (action.oneUse and used[action.id]) or (action.requiresUsed and not used[action.requiresUsed]) then return math.huge end
        if movement then
            at=math.max(at,movement.finish)
            if action.maxRangeYards and movement.destination>action.maxRangeYards then return math.huge end
        elseif action.maxRangeYards and distance>action.maxRangeYards then return math.huge end
        if action.combo and action.combo.spend and resources.combo<1 then return math.huge end
        local charge=charges[action.id]
        if charge and charge.count==0 then at=math.max(at,charge.nextAt) end
        if action.consumeAura then
            local aura=auras[action.consumeAura.id]
            if not aura or aura.expires<=now or aura.stacks<action.consumeAura.stacks then return math.huge end
        end
        if action.sharedCooldown then at=math.max(at,sharedReady[action.sharedCooldown.id] or now) end
        local free=action.freeManaAura and auras[action.freeManaAura]
        for key,cost in pairs(action.costs) do
            if key~="mana" or not free or free.expires<=at+(action.costTiming=="completion" and action.castMs or 0) then
                at=math.max(at,resourceModel:availableAt(key,cost))
            end
        end
        return at
    end
    local function trackAuraStacks(id,old,new)
        if p.reactionMs==nil or old==new then return end
        local history=auraHistory[id]
        local previous=old
        if history and now-history.changedAt<p.reactionMs then previous=history.previous end
        auraHistory[id]={previous=previous,current=new,changedAt=now}
    end
    local function removeAuraStacks(id,count)
        local aura=auras[id]
        if aura and aura.expires>now then
            local previous=aura.stacks
            aura.stacks=math.max(0,previous-count)
            trackAuraStacks(id,previous,aura.stacks)
            if aura.stacks==0 then auras[id]=nil end
        end
    end
    local function consumeAura(action,timing)
        local effect=action.consumeAura
        if effect and effect.timing==timing then removeAuraStacks(effect.id,effect.stacks) end
    end
    local function pay(action)
        for key,cost in pairs(action.costs) do
            local free=key=="mana" and action.freeManaAura and auras[action.freeManaAura]
            if free and free.expires>now then removeAuraStacks(action.freeManaAura,1)
            else resourceModel:spend(key,cost,action.channel and now+action.channel.intervalMs*action.channel.ticks) end
        end
    end
    local function powerBonus(action,effect,coefficient)
        local amount=0
        coefficient=coefficient or effect.spellPowerCoefficient
        if coefficient then
            for _,aura in pairs(auras) do
                if aura.power and aura.expires>now and sharesSchool(aura.power.schoolMask,effect.schoolMask) then
                    local power=action.kind=="heal" and aura.power.healing or aura.power.damage
                    amount=amount+power*aura.stacks*coefficient
                end
            end
        end
        return amount
    end
    local function samplePower(action,effect)
        if effect.powerTiming~="application" then return effect end
        local sampled=copy(effect)
        local bonus=powerBonus(action,effect)
        sampled.min=sampled.min+bonus;sampled.max=sampled.max+bonus
        sampled.spellPowerCoefficient=nil
        return sampled
    end
    local whiteOrder={"miss","dodge","parry","glance","block"}
    local function meleeOutcome(attack,isWhite,crit,roll)
        local threshold=0
        for _,outcome in ipairs(whiteOrder) do
            if (isWhite or outcome~="glance") and (attack.front or (outcome~="parry" and outcome~="block")) then
                threshold=threshold+attack[outcome]
                if roll<threshold then return outcome end
            end
        end
        return roll<threshold+crit and "crit" or "hit"
    end
    local function triggerProc(action,critical,phase,target)
        for index=1,action.procs and #action.procs or (action.proc and 1 or 0) do
            local proc=action.procs and action.procs[index] or action.proc
            local ready=procReady[action.id]
            local aura=proc.requiresSelfAura and auras[proc.requiresSelfAura]
            if (proc.phase or "impact")==phase and (proc.trigger=="hit" or critical)
                and (not proc.requiresSelfAura or (aura and aura.expires>now))
                and now>=((proc.group and procReady[proc.group]) or (not proc.group and ready and ready[index]) or 0)
                and (not proc.oncePerTimestamp or procAttemptedAt[proc]~=now) then
                if proc.oncePerTimestamp then procAttemptedAt[proc]=now end
                if random()<proc.chance then
                    if not ready then ready={};procReady[action.id]=ready end
                    if proc.group then procReady[proc.group]=now+proc.icdMs else ready[index]=now+proc.icdMs end
                    local candidate=actionById[proc.action]
                    if candidate.enabled~=false then enqueue(now,2,"completion",{action=candidate,triggered=true,target=target}) end
                end
            end
        end
    end
    local function deal(action,amount,critical,weapon,target)
        local row=actions[action.id]
        row.hits=row.hits+1
        if critical then row.crits=row.crits+1 end
        row.total=row.total+amount
        totals[action.kind]=totals[action.kind]+amount
        if weapon and weapon.rage then
            local rage=weapon.rage
            local factor=rage.twoHand and 4.5 or 3.46
            if weapon.hand=="off" then factor=factor*.5*rage.offHandMultiplier end
            if critical then factor=factor*2 end
            resourceModel:gain("rage",factor*weapon.baseSpeedMs/1000*rage.multiplier)
        end
        triggerProc(action,critical,"impact",target)
    end
    local function resolve(action,effect,isTick,target)
        target=target or 1
        local row=actions[action.id] or {casts=0,ticks=0,hits=0,crits=0,total=0,resolvedHits=0,resolvedCrits=0}
        actions[action.id]=row
        if target==1 or not action.areaDamage then
            if isTick then row.ticks=row.ticks+1 else row.casts=row.casts+1 end
        end
        if action.kind=="utility" then return true end
        if action.tickOnly and not isTick then
            triggerProc(action,false,"channelStart",target)
            return true
        end
        local white=effect.meleeWhite
        local attack=white or effect.meleeSpecial
        local outcome
        if attack then
            outcome=meleeOutcome(attack,white~=nil,white and effect.crit or 0,random())
            if outcome=="miss" or outcome=="dodge" or outcome=="parry" then return false end
        elseif random()>=effect.hit then return false end
        local amount=effect.min+(effect.max-effect.min)*random()+powerBonus(action,effect)
        local modifier=action.targetStackDamage
        local targetAura=modifier and targets[target][modifier.id]
        if targetAura and targetAura.expires>now then
            local stacks=targetAura.stacks
            amount=(amount+stacks*(modifier.basePerStack+powerBonus(action,effect,modifier.powerCoefficientPerStack)))
                *(1+modifier.multiplierPerStack*stacks)
            if target==1 then trackAuraStacks(modifier.id,stacks,0) end
            targets[target][modifier.id]=nil
        end
        for _,aura in pairs(auras) do
            if aura.damageMultiplier and aura.expires>now then
                amount=amount*(aura.damageMultiplier[action.spellId] or 1)
            end
        end
        if not isTick and action.directVariance and action.directVariance>0 then
            amount=amount*(1+(random()-.5)*action.directVariance)
        end
        if (not isTick or action.tickOnly) and action.pierceShare then
            local roll=random()
            if roll<2.5*action.pierceShare then amount=amount*1.2
            elseif roll<7.5*action.pierceShare then amount=amount*1.1 end
        end
        local critical
        if white then
            local weapon=effect.weapon
            if weapon then
                amount=amount+weapon.baseSpeedMs*weapon.attackPower/14000
                if weapon.hand=="off" then amount=amount*.5 end
            end
            critical=outcome=="crit"
            if outcome=="glance" then amount=amount*(white.glanceMin+random()*(white.glanceMax-white.glanceMin)) end
        else
            local mod=not isTick and action.selfAuraDamage
            local aura=mod and auras[mod.id]
            local bonus=0
            if aura and aura.expires>now then amount=amount*mod.multiplier;bonus=mod.critBonus or 0 end
            critical=random()<effect.crit+bonus
        end
        if critical then amount=amount*effect.critMultiplier end
        if outcome=="block" then amount=math.max(0,amount-attack.blockValue) end
        if not isTick then
            row.resolvedHits=row.resolvedHits+1
            if critical then row.resolvedCrits=row.resolvedCrits+1 end
            triggerProc(action,critical,"castResult",target)
        end
        local travel=action.projectileYardsPerSecond and math.floor(distance*1000/action.projectileYardsPerSecond)
            or action.travelMs or 0
        assert(now>=0 or now+travel>=0,"prepull damage cannot land before combat")
        if not isTick and travel>0 then
            enqueue(now+travel,2,"impact",{action=action,amount=amount,critical=critical})
        else deal(action,amount,critical,effect.weapon,target) end
        return true
    end
    local function resolveArea(action,effect,isTick,target)
        local landed=resolve(action,effect,isTick,target)
        if action.areaDamage and (isTick or not action.tickOnly) then
            for index=2,#targets do
                if resolve(action,effect,isTick,index) then landed=true end
            end
        end
        return landed
    end
    local function startCast(choice,entry)
        casting=true
        used[choice.id]=true
        consumeAura(choice,"start")
        if choice.costTiming~="completion" then pay(choice) end
        local charge=charges[choice.id]
        if charge then
            charge.count=charge.count-1
            if not charge.nextAt then
                charge.nextAt=now+choice.charges.rechargeMs
                enqueue(charge.nextAt,1,"recharge",{action=choice})
            end
        end
        ready[choice.id]=now+choice.cooldownMs+(choice.cooldownTiming=="completion" and choice.castMs or 0)
        if choice.sharedCooldown then
            sharedReady[choice.sharedCooldown.id]=now+choice.sharedCooldown.durationMs+
                (choice.cooldownTiming=="completion" and choice.castMs or 0)
        end
        gcd=math.max(gcd,now+choice.gcdMs)
        if choice.resetsSwing then
            for _,swing in ipairs(p.actions) do
                if swings[swing.id] then scheduleSwing(swing,now+choice.castMs+swing.autoSwing.intervalMs) end
            end
        end
        enqueue(now+choice.castMs,2,"completion",{action=choice,entry=entry})
    end
    local function handle(event)
        local action=event.payload and event.payload.action
        if event.kind=="prepull" then
            assert(not casting and earliest(action)<=now,"prepull action not ready at scheduled time")
            startCast(action)
        elseif event.kind=="decision" then
            if event.payload.version~=decisionVersion then return end
            decisionAt=nil
            if now>=p.durationMs then return end
            state.now=now
            local choice,nextAt,entry=ns.APL.choose(policy,state,earliest)
            if not choice then decide(nextAt)
            elseif now+choice.castMs<=p.durationMs then startCast(choice,entry) end
        elseif event.kind=="completion" then
            if action.autoSwing then
                if swings[action.id]~=event.payload then return end
                scheduleSwing(action,now+action.autoSwing.intervalMs)
            end
            local queued,queuedEntry
            if p.pickAtHardcastEnd and not event.payload.triggered and not action.channel and action.castMs>0
                and now>=0 and now<p.durationMs then
                state.now=now;state.castingId=action.id
                local choice,_,entry=ns.APL.choose(policy,state,earliest)
                queued,queuedEntry=choice,entry
                state.castingId=nil
            end
            if not event.payload.triggered then casting=action.channel~=nil end
            if action.costTiming=="completion" then pay(action) end
            local landed=resolveArea(action,action,false,event.payload.target)
            if landed and action.movement then
                local move=action.movement
                movement={origin=distance,destination=math.abs(distance-move.leapYards),start=now,finish=now+move.durationMs}
                enqueue(movement.finish,1,"movement_end")
            end
            if landed and action.resetCooldowns then
                for _,id in ipairs(action.resetCooldowns) do ready[id]=now end
            end
            if not landed and action.refundOnMiss then
                for key,ratio in pairs(action.refundOnMiss) do resourceModel:refund(key,action.costs[key]*ratio) end
            end
            if landed and action.combo then
                if action.combo.spend then resourceModel:spend("combo",resources.combo)
                else resourceModel:gain("combo",action.combo.generate) end
            end
            consumeAura(action,"completion")
            local spend=action.spendAuraAfterCast
            local usedAura=spend and auras[spend.id]
            if usedAura and usedAura.expires>now then
                enqueue(now+spend.delayMs,3,"aura_spend",{id=spend.id,aura=usedAura})
            end
            if landed and action.aura then
                local effect=action.aura
                local holder=effect.target and targets[event.payload.target or 1] or auras
                local previous=holder[effect.id]
                local aura={stacks=math.min(effect.maxStacks,(previous and previous.stacks or 0)+effect.stacks),
                    startedAt=previous and previous.expires>now and previous.startedAt or now,
                    expires=now+effect.durationMs,power=effect.power,damageMultiplier=effect.damageMultiplier}
                if holder==auras then trackAuraStacks(effect.id,previous and previous.stacks or 0,aura.stacks) end
                holder[effect.id]=aura
                enqueue(aura.expires,3,"expire",{id=effect.id,aura=aura,holder=holder})
            end
            for key,gain in pairs(action.gains) do
                resourceModel:gain(key,gain)
            end
            if action.manaRestore then
                local gain=action.manaRestore
                resourceModel:gain("mana",gain.min+random()*(gain.max-gain.min))
            end
            if landed and action.periodic then
                local instance={expires=now+action.periodic.intervalMs*action.periodic.ticks}
                periodics[action.id]=instance
                enqueue(now+action.periodic.intervalMs,3,"tick",{action=action,instance=instance,index=1,
                    effect=samplePower(action,action.periodic)})
            end
            if action.channel then
                if action.channel.manaRegenPerSecond then resourceModel:beginManaChannel(action.channel.manaRegenPerSecond) end
                activeChannel={action=action,entry=event.payload.entry}
                enqueue(now+action.channel.intervalMs,3,"channel_tick",{action=action,index=1,
                    effect=samplePower(action,action.channel),channel=activeChannel})
                enqueue(now+action.channel.intervalMs*action.channel.ticks,1,"channel_end",{action=action,channel=activeChannel})
            end
            if queued and earliest(queued)<=now and now+queued.castMs<=p.durationMs then startCast(queued,queuedEntry)
            else decide(now) end
        elseif event.kind=="movement_end" then
            decide(now)
        elseif event.kind=="impact" then
            deal(action,event.payload.amount,event.payload.critical)
            decide(now)
        elseif event.kind=="recharge" then
            local charge=charges[action.id]
            charge.count=charge.count+1;charge.nextAt=nil
            if charge.count<action.charges.max then
                charge.nextAt=now+action.charges.rechargeMs
                enqueue(charge.nextAt,1,"recharge",{action=action})
            end
            decide(now)
        elseif event.kind=="incoming_rage" then
            resourceModel:gain("rage",ns.ResourceModel.incomingRage(event.payload))
            decide(now)
        elseif event.kind=="resource_tick" then
            resourceModel:tick()
            decide(now)
            enqueue(now+100,1,"resource_tick")
        elseif event.kind=="channel_tick" then
            if activeChannel~=event.payload.channel then return end
            resolveArea(action,event.payload.effect,true)
            if event.payload.index<action.channel.ticks then
                enqueue(now,1,"channel_check",{action=action,channel=activeChannel})
                enqueue(now+action.channel.intervalMs,3,"channel_tick",{action=action,index=event.payload.index+1,
                    effect=event.payload.effect,channel=activeChannel})
            end
        elseif event.kind=="channel_check" then
            if activeChannel~=event.payload.channel or now<gcd then return end
            local entry=activeChannel.entry
            state.now=now
            if entry and entry.interruptIf and ns.APL.evaluate(entry.interruptIf,state) then
                local nextAction=ns.APL.choose(policy,state,earliest)
                if nextAction and (nextAction.id~=action.id or entry.allowRecast) then
                    activeChannel=nil;casting=false;resourceModel:endChannel();decide(now)
                end
            end
        elseif event.kind=="channel_end" then
            if activeChannel~=event.payload.channel then return end
            activeChannel=nil;casting=false;resourceModel:endChannel();decide(now)
        elseif event.kind=="aura_spend" then
            local id=event.payload.id
            if auras[id]==event.payload.aura then removeAuraStacks(id,1);decide(now) end
        elseif event.kind=="expire" then
            local id=event.payload.id
            local holder=event.payload.holder
            if holder[id]==event.payload.aura then
                if holder==auras then trackAuraStacks(id,holder[id].stacks,0) end
                holder[id]=nil;decide(now)
            end
        elseif event.kind=="tick" and periodics[action.id]==event.payload.instance then
            resolve(action,event.payload.effect,true)
            if event.payload.index<action.periodic.ticks then
                enqueue(now+action.periodic.intervalMs,3,"tick",{
                    action=action,instance=event.payload.instance,index=event.payload.index+1,effect=event.payload.effect})
            end
        end
    end
    for _,action in ipairs(p.actions) do
        if action.autoSwing and action.enabled~=false then
            scheduleSwing(action,action.autoSwing.firstMs)
        end
        if action.charges then
            local count=action.charges.initial or action.charges.max
            charges[action.id]={count=count}
            if count<action.charges.max then
                charges[action.id].nextAt=action.charges.rechargeMs
                enqueue(action.charges.rechargeMs,1,"recharge",{action=action})
            end
        end
    end
    for _,incoming in ipairs(p.incomingRage or {}) do enqueue(incoming.atMs,1,"incoming_rage",incoming) end
    for _,entry in ipairs(p.prepull or {}) do enqueue(entry.atMs,0,"prepull",{action=actionById[entry.action]}) end
    decide(0)
    if resourceModel.hasTicks then enqueue((math.floor(start/100)+1)*100,1,"resource_tick") end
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
            actions=copy(actions),resources=copy(resources),spent=copy(spent),wasted=copy(wasted),refunded=copy(resourceModel.refunded),
            auras=copy(auras),events=eventCount,sharedCooldowns=copy(sharedReady),generated=copy(resourceModel.generated),charges=copy(charges)}
    end
    return trial
end
function M.newTrial(profile,seed)
    number(seed,1,2147483646,"seed",true)
    return iteration(M.prepare(profile),rng(seed))
end
function M.trialFactory(profile)
    local prepared=M.prepare(profile)
    return function(seed)
        number(seed,1,2147483646,"seed",true)
        return iteration(prepared,rng(seed))
    end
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
    local actionSquares={}
    function job:stepEvents(count)
        number(count,1,1000,"event batch",true)
        assert(self.status~="cancelled","job cancelled")
        local used=0
        while self.done<self.total and used<count do
            self.status="running"
            if not trial then
                trialSeed=M.nextTrialSeed(trialSeed)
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
                    local a=self.actions[id] or {}
                    local squares=actionSquares[id] or {}
                    self.actions[id]=a
                    actionSquares[id]=squares
                    for k,v in pairs(values) do
                        a[k]=(a[k] or 0)+v
                        squares[k]=(squares[k] or 0)+v*v
                    end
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
        local out={status="synthetic_only",iterations=self.done,seed=seed,metrics={},actions={},actionStandardErrors={}}
        for k,m in pairs(self.metrics) do
            out.metrics[k]={mean=m.mean,stdev=math.sqrt(math.max(0,m.m2/self.done)),
                standardError=self.done>1 and math.sqrt(math.max(0,m.m2/(self.done-1))/self.done) or nil}
        end
        for id,values in pairs(self.actions) do
            out.actions[id]={}
            local errors={}
            out.actionStandardErrors[id]=errors
            for k,v in pairs(values) do
                out.actions[id][k]=v/self.done
                if self.done>1 then
                    errors[k]=math.sqrt(math.max(0,(actionSquares[id][k] or 0)-v*v/self.done)/(self.done*(self.done-1)))
                end
            end
        end
        return out
    end
    return job
end
