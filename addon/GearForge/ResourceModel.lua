local _,ns=...
local M={}
ns.ResourceModel=M
local function finite(value)
    return type(value)=="number" and value==value and value>=0 and value<=1e9
end
function M.validate(pool)
    assert(type(pool)=="table" and finite(pool.max) and finite(pool.initial) and pool.initial<=pool.max,"invalid resource pool")
    local mode=pool.model or "continuous"
    assert(mode=="continuous" or mode=="mana_five_second" or mode=="none","unsupported resource model")
    if mode=="mana_five_second" then
        assert(finite(pool.castingPerSecond) and finite(pool.idlePerSecond),"missing mana regeneration rates")
        assert(pool.regenPerSecond==nil or pool.regenPerSecond==0,"ambiguous mana regeneration")
    elseif mode=="continuous" then assert(finite(pool.regenPerSecond),"invalid continuous regeneration")
    else assert(pool.regenPerSecond==nil or pool.regenPerSecond==0,"event-only resource cannot regenerate") end
end
function M.new(pools)
    local manager={values={},spent={},generated={},wasted={},hasMana=false}
    local credited,suppressed={},{}
    local now=0
    for key,pool in pairs(pools) do
        M.validate(pool)
        manager.values[key]=pool.initial;manager.spent[key]=0;manager.generated[key]=0;manager.wasted[key]=0
        credited[key]=0;suppressed[key]=0
        if pool.model=="mana_five_second" then manager.hasMana=true end
    end
    function manager:gain(key,amount)
        assert(pools[key] and finite(amount),"invalid resource gain")
        local value=self.values[key]+amount
        self.generated[key]=self.generated[key]+amount
        self.wasted[key]=self.wasted[key]+math.max(0,value-pools[key].max)
        self.values[key]=math.min(pools[key].max,value)
    end
    local function credit(key,to)
        local pool=pools[key]
        local elapsed=to-credited[key]
        if elapsed<=0 then return end
        local amount
        if pool.model=="mana_five_second" then
            local castingMs=math.max(0,math.min(to,suppressed[key])-credited[key])
            amount=(castingMs*pool.castingPerSecond+(elapsed-castingMs)*pool.idlePerSecond)/1000
        else amount=elapsed*(pool.regenPerSecond or 0)/1000 end
        manager:gain(key,amount)
        credited[key]=to
    end
    function manager:advance(to)
        assert(to>=now,"resource time moved backwards")
        now=to
        for key,pool in pairs(pools) do if pool.model~="mana_five_second" then credit(key,to) end end
    end
    function manager:tick()
        for key,pool in pairs(pools) do if pool.model=="mana_five_second" then credit(key,now) end end
    end
    function manager:spend(key,amount,channelUntil)
        assert(pools[key] and finite(amount),"invalid resource cost")
        if amount>0 and pools[key].model=="mana_five_second" then
            if suppressed[key]<now then credit(key,now) end
            suppressed[key]=math.max(now+5000,channelUntil or now)
        end
        assert(self.values[key]+1e-8>=amount,"insufficient resource at completion")
        self.values[key]=math.max(0,self.values[key]-amount)
        self.spent[key]=self.spent[key]+amount
    end
    function manager:availableAt(key,desired)
        local pool=pools[key]
        local deficit=desired-self.values[key]
        if deficit<=1e-8 then return now end
        if desired>pool.max then return math.huge end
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
        if pool.model=="mana_five_second" then return 0,(math.floor(now/100)+1)*100 end
        local slope=self.values[key]<pool.max and (pool.regenPerSecond or 0)/1000 or 0
        return slope,slope>0 and now+math.ceil((pool.max-self.values[key])/slope) or math.huge
    end
    return manager
end