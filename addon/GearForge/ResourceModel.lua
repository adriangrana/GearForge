local _,ns=...
local M={}
ns.ResourceModel=M
local rageArmor={{38,.218},{42,.239},{44,.31},{46,.36},{47,.377},{50,.38},{55,.381},{59,.38},{63,.40}}
function M.incomingRage(event)
    if event.outcome~="landed" then return 0 end
    local level=event.level
    local reduction=rageArmor[1][2]
    for index=2,#rageArmor do
        local lower,upper=rageArmor[index-1],rageArmor[index]
        if level<=lower[1] then break end
        reduction=lower[2]+(upper[2]-lower[2])*math.min(1,(level-lower[1])/(upper[1]-lower[1]))
        if level<=upper[1] then break end
    end
    local damage=event.kind=="physical_special" and math.max(0,event.postOutcome) or event.preArmor
    local conversion=.0091107836*level*level+3.225598133*level+4.2652911
    return 2.5*(1-reduction)*damage/conversion*(event.kind=="white" and 1 or 2)*(event.multiplier or 1)
end
local function finite(value)
    return type(value)=="number" and value==value and value>=0 and value<=1e9
end
function M.validate(pool)
    assert(type(pool)=="table" and finite(pool.max) and finite(pool.initial) and pool.initial<=pool.max,"invalid resource pool")
    local mode=pool.model or "continuous"
    assert(mode=="continuous" or mode=="mana_five_second" or mode=="energy_ticks" or mode=="none","unsupported resource model")
    if mode=="mana_five_second" then
        assert(finite(pool.castingPerSecond) and finite(pool.idlePerSecond),"missing mana regeneration rates")
        assert(pool.regenPerSecond==nil or pool.regenPerSecond==0,"ambiguous mana regeneration")
    elseif mode=="continuous" then assert(finite(pool.regenPerSecond),"invalid continuous regeneration")
    elseif mode=="energy_ticks" then assert(pool.regenPerSecond==nil,"energy ticks cannot use continuous regeneration")
    else assert(pool.regenPerSecond==nil or pool.regenPerSecond==0,"event-only resource cannot regenerate") end
end
function M.new(pools,startMs)
    local manager={values={},spent={},generated={},wasted={},refunded={},hasTicks=false}
    local credited,suppressed,fiveSecond={},{},{}
    local now=startMs or 0
    for key,pool in pairs(pools) do
        M.validate(pool)
        manager.values[key]=pool.initial;manager.spent[key]=0;manager.generated[key]=0;manager.wasted[key]=0
        manager.refunded[key]=0
        credited[key]=now;suppressed[key]=now;fiveSecond[key]=now
        if pool.model=="mana_five_second" or pool.model=="energy_ticks" then manager.hasTicks=true end
    end
    function manager:gain(key,amount)
        assert(pools[key] and finite(amount),"invalid resource gain")
        local value=self.values[key]+amount
        self.generated[key]=self.generated[key]+amount
        self.wasted[key]=self.wasted[key]+math.max(0,value-pools[key].max)
        self.values[key]=math.min(pools[key].max,value)
    end
    function manager:refund(key,amount)
        local before=self.values[key]
        self:gain(key,amount)
        self.refunded[key]=self.refunded[key]+self.values[key]-before
    end
    local channelManaRate
    local function credit(key,to)
        local pool=pools[key]
        local elapsed=to-credited[key]
        if elapsed<=0 then return end
        local amount
        if key=="mana" and channelManaRate then
            amount=elapsed*channelManaRate/1000
        elseif pool.model=="mana_five_second" then
            local castingMs=math.max(0,math.min(to,suppressed[key])-credited[key])
            amount=(castingMs*pool.castingPerSecond+(elapsed-castingMs)*pool.idlePerSecond)/1000
        else amount=elapsed*(pool.regenPerSecond or 0)/1000 end
        manager:gain(key,amount)
        credited[key]=to
    end
    function manager:advance(to)
        assert(to>=now,"resource time moved backwards")
        now=to
        for key,pool in pairs(pools) do
            if not pool.model or pool.model=="continuous" then credit(key,to) end
        end
    end
    function manager:tick()
        for key,pool in pairs(pools) do
            if pool.model=="mana_five_second" then credit(key,now)
            elseif pool.model=="energy_ticks" then
                local tickAt=math.floor(now/100)*100
                if tickAt>credited[key] then
                    self:gain(key,(tickAt-credited[key])/100)
                    credited[key]=tickAt
                end
            end
        end
    end
    function manager:spend(key,amount,channelUntil)
        assert(pools[key] and finite(amount),"invalid resource cost")
        if amount>0 and pools[key].model=="mana_five_second" then
            if suppressed[key]<now then credit(key,now) end
            fiveSecond[key]=now+5000
            suppressed[key]=math.max(fiveSecond[key],channelUntil or now)
        end
        assert(self.values[key]+1e-8>=amount,"insufficient resource at completion")
        self.values[key]=math.max(0,self.values[key]-amount)
        self.spent[key]=self.spent[key]+amount
    end
    function manager:beginManaChannel(rate)
        credit("mana",now)
        channelManaRate=rate
    end
    function manager:endChannel()
        for key,pool in pairs(pools) do
            if pool.model=="mana_five_second" then
                credit(key,now)
                suppressed[key]=fiveSecond[key]
            end
        end
        channelManaRate=nil
    end
    function manager:availableAt(key,desired)
        local pool=pools[key]
        local deficit=desired-self.values[key]
        if deficit<=1e-8 then return now end
        if desired>pool.max then return math.huge end
        if pool.model=="energy_ticks" then return math.floor(now/100)*100+math.ceil(deficit-1e-8)*100 end
        if pool.model=="mana_five_second" then
            local start=credited[key]
            local window=math.max(0,suppressed[key]-start)
            local during=pool.castingPerSecond*window/1000
            local reached
            if during>=deficit and pool.castingPerSecond>0 then reached=start+deficit*1000/pool.castingPerSecond
            elseif pool.idlePerSecond>0 then reached=start+window+(deficit-during)*1000/pool.idlePerSecond
            else return math.huge end
            return math.max((math.floor(now/100)+1)*100,math.ceil(reached/100)*100)
        end
        local rate=pool.regenPerSecond or 0
        return rate>0 and now+math.ceil(deficit*1000/rate) or math.huge
    end
    function manager:slope(key)
        local pool=pools[key]
        if pool.model=="mana_five_second" or pool.model=="energy_ticks" then return 0,(math.floor(now/100)+1)*100 end
        local slope=self.values[key]<pool.max and (pool.regenPerSecond or 0)/1000 or 0
        return slope,slope>0 and now+math.ceil((pool.max-self.values[key])/slope) or math.huge
    end
    return manager
end