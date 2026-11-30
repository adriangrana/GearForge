local source="addon/GearForge/"
local manifest=assert(io.open(source.."GearForge.toc","r"))
local text=manifest:read("*a")
manifest:close()
local expected=assert(text:match("## Version: ([^%s]+)"))
assert(text:find("Version.lua",1,true)<text:find("Core.lua",1,true))
local loadVersion=assert(loadfile(source.."Version.lua"))
local function metadata(name,key)
    assert(name=="GearForgeFixture" and key=="Version")
    return expected
end
local ns={}
C_AddOns={GetAddOnMetadata=metadata}
loadVersion("GearForgeFixture",ns)
assert(ns.version==expected)
C_AddOns.GetAddOnMetadata=function() error("metadata unavailable") end
GetAddOnMetadata=metadata
ns={}
loadVersion("GearForgeFixture",ns)
assert(ns.version==expected)
for _,name in ipairs({"Core.lua","GearWindow.lua"}) do
    local file=assert(io.open(source..name,"r"))
    local runtime=file:read("*a")
    file:close()
    assert(runtime:find('"GearForge | "..ns.version',1,true))
    if name=="Core.lua" then assert(runtime:find("addonVersion=ns.version",1,true)) end
end
print("manifest version tests passed")