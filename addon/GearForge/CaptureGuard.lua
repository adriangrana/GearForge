-- Do not persist an uninitialized client snapshot.
local _, ns = ...
local M = {}
ns.CaptureGuard = M
function M.validate(s)
    if type(s)~="table" then return false,"snapshot_not_ready" end
    local c = s.character or {}
    if not c.name or c.name == "" or not c.class or not c.race or type(c.level) ~= "number" or
        c.level~=c.level or c.level<1 or c.level>60 or c.level~=math.floor(c.level) then
        return false, "character_not_ready"
    end
    local book=s.spellbook or {}
    if book.status~="captured" or type(book.count)~="number" or not (book.count>0) or
        (book.incompleteSkillLines or 0)>0 then return false, "spellbook_not_ready" end
    if c.level >= 10 and s.talentStatus ~= "ok" then
        return false, "talents_" .. tostring(s.talentReason or s.talentStatus)
    end
    for _, warning in ipairs(s.warnings or {}) do
        if warning == "container_api_unavailable" or warning:match("^bag_unavailable:") or
            warning:match("^inventory_unavailable:") or warning:match("^container_slot_unavailable:") or
            warning:match("^item_unavailable:") then
            return false, warning
        end
    end
    return true
end
