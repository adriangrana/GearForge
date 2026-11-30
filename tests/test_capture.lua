local ns={}
local eventHandler,timers=nil,{}
local scripts={}
local frame={RegisterEvent=function() end,SetScript=function(_,kind,handler)
    scripts[kind]=handler
    if kind=="OnEvent" then eventHandler=handler end
end}
CreateFrame=function() return frame end
C_Timer={After=function(_,callback) timers[#timers+1]=callback end}
UnitClass=function() return "Mage","MAGE" end
UnitRace=function() return "Human","Human" end
UnitName=function() return "Synthetic" end
UnitLevel=function() return 9 end
GetRealmName=function() return "Fixture" end
GetLocale=function() return "enUS" end
GetBuildInfo=function() return "fixture","0","",16001 end
GetInventoryItemID=function() return nil end
GetInventoryItemLink=function() return nil end
InCombatLockdown=function() return false end
time=function() return 123 end
SlashCmdList={}
C_Container={GetContainerNumSlots=function() return 1 end,GetContainerItemInfo=function() return nil end}
local book={status="captured",count=1,entries={}}
ns.Spellbook={capture=function() return book end}
ns.Spells={capture=function() return {} end}
local refreshed=0
local invalidated,ticks=0,0
local experimentsInvalidated=0
ns.GearWindow={invalidateExperiment=function() experimentsInvalidated=experimentsInvalidated+1 end}
debugprofilestop=function() return 0 end
ns.SimulationRunner={new=function(options)
    assert(options.clock==debugprofilestop)
    return {tick=function() ticks=ticks+1 end}
end}
ns.PreviewTooltip={invalidate=function() invalidated=invalidated+1 end,
    refresh=function() refreshed=refreshed+1 end,status=function() return "fixture" end}
assert(loadfile("addon/GearForge/CaptureGuard.lua"))("GearForge",ns)
assert(loadfile("addon/GearForge/Core.lua"))("GearForge",ns)
eventHandler(frame,"PLAYER_ENTERING_WORLD")
timers[1]()
assert(refreshed==1 and GearForgeDB.snapshotJSON:find('"equipped":%[%]'))
scripts.OnUpdate();assert(ticks==1 and ns.simulations)
local previousInvalidations=invalidated
local previousExperiments=experimentsInvalidated
eventHandler(frame,"UNIT_AURA","target")
assert(invalidated==previousInvalidations,"other unit aura must not invalidate player work")
assert(experimentsInvalidated==previousExperiments)
eventHandler(frame,"UNIT_AURA","player")
assert(invalidated==previousInvalidations+1)
assert(experimentsInvalidated==previousExperiments+1)
timers[#timers]()
local saved=GearForgeDB
local function attempt()
    eventHandler(frame,"BAG_UPDATE_DELAYED")
    timers[#timers]()
end
book.status="partial"
attempt();assert(GearForgeDB==saved,"partial spellbook replaced saved data")
book.status="captured"
GetInventoryItemID=function() error("API not ready") end
attempt();assert(GearForgeDB==saved,"inventory exception replaced saved data")
GetInventoryItemID=function() return 123 end
attempt();assert(GearForgeDB==saved,"uncached item replaced saved data")
GetInventoryItemID=function() return nil end
C_Container.GetContainerItemInfo=function() error("bag not ready") end
attempt();assert(GearForgeDB==saved,"bag slot exception replaced saved data")
C_Container.GetContainerItemInfo=function() return nil end
attempt();assert(GearForgeDB~=saved,"legitimate empty slots must be accepted")
saved=GearForgeDB
eventHandler(frame,"PLAYER_LOGOUT")
attempt();assert(GearForgeDB==saved,"logout must not overwrite data")
local sample={character={name="Fixture",class="MAGE",race="Human",level=0/0},spellbook=book}
assert(not ns.CaptureGuard.validate(sample))
assert(not ns.CaptureGuard.validate(nil))
print("capture persistence tests passed")