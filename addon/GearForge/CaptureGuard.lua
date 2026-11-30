-- Do not persist an uninitialized client snapshot.
local _, ns = ...
local M = {}
ns.CaptureGuard = M
function M.validate(s)
    local c = s.character or {}
    if not c.name or c.name == "" or not c.class or not c.race or type(c.level) ~= "number" or c.level < 1 then
        return false, "character_not_ready"
    end
    if ((s.spellbook or {}).count or 0) == 0 then return false, "spellbook_not_ready" end
    if c.level >= 10 and s.talentStatus ~= "ok" then
        return false, "talents_" .. tostring(s.talentReason or s.talentStatus)
    end
    for _, warning in ipairs(s.warnings or {}) do
        if warning == "container_api_unavailable" or warning:match("^bag_unavailable:") then
            return false, warning
        end
    end
    return true
end
