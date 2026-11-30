local _,ns=...
local M={}
ns.SimulationRunner=M
local function clone(value)
    if type(value)~="table" then return value end
    local result={}
    for key,entry in pairs(value) do result[key]=clone(entry) end
    return result
end
local function keyFor(value)
    local visiting,nodes={},0
    local function encode(entry,depth)
        nodes=nodes+1
        assert(nodes<=12000 and depth<=32,"simulation key exceeds limits")
        local kind=type(entry)
        if kind=="nil" then return "z" end
        if kind=="boolean" then return entry and "b1" or "b0" end
        if kind=="number" then
            assert(entry==entry and math.abs(entry)<math.huge,"nonfinite simulation key")
            return "n"..string.format("%.17g",entry)..";"
        end
        if kind=="string" then
            assert(#entry<=4096,"simulation key string exceeds limits")
            return "s"..#entry..":"..entry
        end
        assert(kind=="table" and not visiting[entry],"invalid simulation key")
        visiting[entry]=true
        local entries={}
        for key,child in pairs(entry) do
            assert(type(key)=="string" or type(key)=="number","invalid simulation key field")
            entries[#entries+1]=encode(key,depth+1)..encode(child,depth+1)
        end
        table.sort(entries)
        visiting[entry]=nil
        local encoded="t{"..table.concat(entries).."}"
        assert(#encoded<=65536,"simulation key exceeds size limit")
        return encoded
    end
    return encode(value,0)
end
function M.new(options)
    options=options or {}
    local clock=options.clock
    assert(type(clock)=="function","a millisecond clock is required")
    local budget=options.budgetMs or 2
    local maxEvents=options.maxEvents or 100
    local maxEntries=options.maxEntries or 16
    local maxQueued=options.maxQueued or 8
    assert(type(budget)=="number" and budget>=.1 and budget<=8,"invalid frame budget")
    for _,value in ipairs({maxEvents,maxEntries,maxQueued}) do
        assert(type(value)=="number" and value>=1 and value<=1000 and value==math.floor(value),"invalid runner limit")
    end
    local queue,pending,cache={},{},{}
    local sequence,generation=0,0
    local runner={}
    local function notify(handle,status,result,progress,reason)
        if not handle.active then return end
        handle.status=status;handle.progress=progress;handle.error=reason
        handle.result=result and clone(result) or nil
        local callback=handle.callback
        if status~="queued" and status~="running" then handle.active=false;handle.callback=nil end
        if callback then pcall(callback,status,handle.result,progress,reason) end
    end
    local function remove(request)
        pending[request.key]=nil
        for index,entry in ipairs(queue) do
            if entry==request then table.remove(queue,index);break end
        end
    end
    local function store(key,result)
        sequence=sequence+1
        cache[key]={result=clone(result),used=sequence}
        local count,oldestKey,oldest=0,nil,math.huge
        for candidate,entry in pairs(cache) do
            count=count+1
            if entry.used<oldest then oldest=entry.used;oldestKey=candidate end
        end
        if count>maxEntries then cache[oldestKey]=nil end
    end
    function runner:compare(baseline,alternative,iterations,seed,callback)
        assert(callback==nil or type(callback)=="function","invalid result callback")
        local key=keyFor({engine="native-events-v1",baseline=baseline,alternative=alternative,iterations=iterations,seed=seed})
        local handle={active=true,status="queued",progress=0,callback=callback}
        local request=pending[key]
        function handle:cancel()
            if not self.active then return false end
            notify(self,"cancelled",nil,self.progress)
            if request then
                local active=false
                for _,listener in ipairs(request.listeners) do if listener.active then active=true end end
                if not active then request.job:cancel();remove(request) end
            end
            return true
        end
        if cache[key] then
            sequence=sequence+1;cache[key].used=sequence
            handle.cacheHit=true
            notify(handle,"complete",cache[key].result,1)
            return handle
        end
        if request then
            if #request.listeners>=32 then return nil,"subscriber_limit" end
            request.listeners[#request.listeners+1]=handle
        else
            if #queue>=maxQueued then return nil,"queue_full" end
            request={key=key,generation=generation,job=ns.PerformanceCompare.newJob(baseline,alternative,iterations,seed),listeners={handle}}
            queue[#queue+1]=request;pending[key]=request
        end
        return handle
    end
    function runner:tick()
        if #queue==0 then return 0 end
        local start=clock()
        local events=0
        while #queue>0 and events<maxEvents and clock()-start<budget do
            local request=queue[1]
            local ok,complete,used=pcall(request.job.stepEvents,request.job,1)
            events=events+(ok and used or 1)
            if not ok or used==0 or complete then
                remove(request)
                if ok and complete then
                    local result=request.job:result()
                    if request.generation==generation then store(request.key,result) end
                    for _,handle in ipairs(request.listeners) do
                        if request.generation==generation then notify(handle,"complete",result,1)
                        else notify(handle,"cancelled",nil,handle.progress) end
                    end
                else
                    request.job:cancel()
                    for _,handle in ipairs(request.listeners) do
                        notify(handle,"failed",nil,request.job.done/request.job.total,tostring(complete))
                    end
                end
            end
        end
        local request=queue[1]
        if request then
            for _,handle in ipairs(request.listeners) do
                notify(handle,"running",nil,request.job.done/request.job.total)
            end
        end
        return events
    end
    function runner:invalidate()
        generation=generation+1
        local oldQueue=queue
        queue={};pending={};cache={}
        for _,request in ipairs(oldQueue) do
            request.job:cancel()
            for _,handle in ipairs(request.listeners) do notify(handle,"cancelled",nil,handle.progress) end
        end
    end
    function runner:counts()
        local entries=0
        for _ in pairs(cache) do entries=entries+1 end
        return #queue,entries
    end
    return runner
end