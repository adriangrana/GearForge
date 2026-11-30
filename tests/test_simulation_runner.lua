local ns={}
for _,file in ipairs({"EventQueue","ResourceModel","APL","CombatKernel","PerformanceCompare","SimulationRunner"}) do
    assert(loadfile("addon/GearForge/"..file..".lua"))("GearForge",ns)
end
local function profile(damage)
    return {source="synthetic",durationMs=10000,resources={},actions={{id="action",kind="damage",
        castMs=2000,gcdMs=1500,cooldownMs=0,min=damage,max=damage,hit=1,crit=0,critMultiplier=2,costs={},gains={}}}}
end
local now=0
local runner=ns.SimulationRunner.new({clock=function() now=now+.25;return now end,budgetMs=1,maxEvents=2,maxEntries=1,maxQueued=2})
local first,second=profile(100),profile(110)
local handle=runner:compare(first,second,3,17)
local listener=runner:compare(first,second,3,17)
assert(runner:counts()==1,"identical pending requests must share work")
assert(runner:tick()<=2 and handle.status=="running")
listener:cancel();assert(listener.status=="cancelled" and runner:counts()==1)
local frames=0
while handle.status~="complete" do
    assert(runner:tick()<=2);frames=frames+1;assert(frames<200)
end
assert(handle.result.metrics.dps.delta==5 and frames>1)
handle.result.metrics.dps.delta=999
local cached=runner:compare(first,second,3,17)
assert(cached.status=="complete" and cached.cacheHit and cached.result.metrics.dps.delta==5,"cached result was mutable")
second.actions[1].min=120;second.actions[1].max=120
local changed=runner:compare(first,second,3,17)
assert(changed.status=="queued","full profile must participate in cache identity")
while changed.status~="complete" do runner:tick() end
local queued,entries=runner:counts()
assert(queued==0 and entries==1,"LRU size limit")
second=profile(110)
assert(runner:compare(first,second,3,17).status=="queued","old LRU entry not evicted")
runner:invalidate();queued,entries=runner:counts();assert(queued==0 and entries==0)
local abandoned=runner:compare(first,second,3,17)
runner:tick();runner:invalidate()
assert(abandoned.status=="cancelled" and abandoned.result==nil)
local pending=runner:compare(first,second,3,17)
runner:compare(first,second,3,18)
local overflow,reason=runner:compare(first,second,3,19)
assert(overflow==nil and reason=="queue_full")
pending:cancel();assert(runner:counts()==1)
runner:invalidate()
local callback=runner:compare(first,second,1,17,function() error("consumer failed") end)
while callback.status~="complete" do runner:tick() end
assert(callback.result.status=="synthetic_only")
runner:invalidate()
local reentrant=runner:compare(first,second,1,17,function(status)
    if status=="complete" then runner:invalidate() end
end)
local stale=runner:compare(first,second,1,17)
while reentrant.status~="complete" do runner:tick() end
assert(stale.status=="cancelled" and stale.result==nil,"invalidated callback received stale result")
local _,cachedCount=runner:counts();assert(cachedCount==0)
runner:compare(first,second,1,17)
runner:invalidate()
local originalNewJob=ns.PerformanceCompare.newJob
ns.PerformanceCompare.newJob=function()
    return {done=0,total=1,stepEvents=function() error("model failure") end,cancel=function() end}
end
local failed=runner:compare(first,second,1,17)
runner:tick()
assert(failed.status=="failed" and failed.result==nil and failed.error:find("model failure",1,true))
assert(runner:counts()==0)
ns.PerformanceCompare.newJob=originalNewJob
print("frame budget, cache and cancellation tests passed")