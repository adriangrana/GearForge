local addonName,ns=...
local function version(read)
    if type(read)~="function" then return end
    local ok,value=pcall(read,addonName,"Version")
    if ok and type(value)=="string" and value~="" then return value end
end
ns.version=version(C_AddOns and C_AddOns.GetAddOnMetadata) or version(GetAddOnMetadata) or "unknown"