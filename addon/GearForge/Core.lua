-- GearForge: read-only snapshot exporter. No combat automation or network I/O.
local _, ns = ...
local GF = {}
local inWorld = false
local frame = CreateFrame("Frame")
if ns.SimulationRunner and type(debugprofilestop)=="function" then
    ns.simulations=ns.SimulationRunner.new({clock=debugprofilestop})
    frame:SetScript("OnUpdate",function() ns.simulations:tick() end)
end
local arrayMT = {}
local function array() return setmetatable({}, arrayMT) end
local function quote(s)
    return '"' .. s:gsub('[%z\1-\31\\"]', function(c)
        if c == '"' or c == '\\' then return '\\' .. c end
        return string.format("\\u%04x", string.byte(c))
    end) .. '"'
end
local function json(v)
    local t = type(v)
    if t == "nil" then return "null" end
    if t == "boolean" then return tostring(v) end
    if t == "number" then
        assert(v == v and v ~= math.huge and v ~= -math.huge)
        return tostring(v)
    end
    if t == "string" then return quote(v) end
    assert(t == "table", "unsupported JSON type")
    local parts = {}
    if getmetatable(v) == arrayMT then
        for i, value in ipairs(v) do parts[i] = json(value) end
        return "[" .. table.concat(parts, ",") .. "]"
    end
    for k, value in pairs(v) do
        parts[#parts+1] = quote(tostring(k)) .. ":" .. json(value)
    end
    table.sort(parts)
    return "{" .. table.concat(parts, ",") .. "}"
end
local function safe(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, a,b,c,d = pcall(fn, ...)
    if ok then return a,b,c,d end
end
local function readable(v)
    return not (issecretvalue and issecretvalue(v))
end
local function observed(warnings,label,fn,...)
    if type(fn)=="function" then
        local ok,value=pcall(fn,...)
        if ok and readable(value) then return value end
    end
    warnings[#warnings+1]=label
end
local function item(link, id, location, slot, bag, count, diagnose)
    if not readable(link) or not readable(id) then return nil end
    local model=ns.EquipmentModel
    local identity=model.itemIdentity(link)
    id=id or (identity and identity.id)
    if not id or id == 0 then return nil end
    local result,issue,evidence
    if identity and identity.id==id then result,issue,evidence=model.readClient(link)
    else identity,issue=nil,identity and "invalid_item_payload" or "missing_item_payload" end
    result=result or identity or {id=id,modifierStatus="unavailable"}
    result.location,result.slot,result.bag,result.count=location,slot,bag,count
    if diagnose then
        result.clientEvidence,result.clientIssue=evidence,issue
        if identity then result.clientEffectHint=model.effectHint(link) end
    end
    if not result.name and type(link) == "string" then result.name = link:match("%[(.-)%]") end
    return result
end
local function captureTalents()
    local result = array()
    if not C_Traits then return result, "unavailable", "missing_trait_api" end
    local config = C_ClassTalents and safe(C_ClassTalents.GetActiveConfigID)
    if (not config or config == 0) and C_SpecializationInfo then
        local group = safe(C_SpecializationInfo.GetActiveSpecGroup) or 1
        config = safe(C_SpecializationInfo.GetCombatConfigIDForSpecGroup, group)
    end
    if not config or config == 0 then return result, "unavailable", "missing_active_config" end
    local info = safe(C_Traits.GetConfigInfo, config)
    if not info or not info.treeIDs or #info.treeIDs == 0 then return result, "unavailable", "missing_config_trees" end
    for _, tree in ipairs(info.treeIDs) do
        local nodes = safe(C_Traits.GetTreeNodes, tree)
        if not nodes then return result, "partial", "missing_tree_nodes:" .. tree end
        for _, nodeID in ipairs(nodes) do
            local node = safe(C_Traits.GetNodeInfo, config, nodeID)
            if not node then return result, "partial", "missing_node:" .. nodeID end
            local rank = node.currentRank or node.ranksPurchased or 0
            if rank > 0 then
                local entry = node.activeEntry and safe(C_Traits.GetEntryInfo, config, node.activeEntry.entryID)
                if not entry or not entry.definitionID then return result, "partial", "missing_active_entry:" .. nodeID end
                result[#result+1] = {definitionId=entry.definitionID, rank=rank}
            end
        end
    end
    return result, "ok"
end
local function scanEquipment(diagnose)
    local equipped, bags = array(), array()
    local warnings = array()
    for slot=1,19 do
        local label="inventory_unavailable:"..slot
        local id = observed(warnings,label,GetInventoryItemID, "player", slot)
        local link = observed(warnings,label,GetInventoryItemLink, "player", slot)
        local entry = item(link,id,"equipped",slot,nil,nil,diagnose)
        if entry and (not entry.itemString or not entry.equipLoc or entry.equipLoc=="" or not entry.stats) then
            warnings[#warnings+1]="item_unavailable:equipped:"..slot
        end
        if entry then equipped[#equipped+1] = entry end
    end
    if C_Container and C_Container.GetContainerNumSlots and C_Container.GetContainerItemInfo then
        local maxBag = NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4
        for bag=0,maxBag do
            local slots = safe(C_Container.GetContainerNumSlots, bag)
            if slots == nil then warnings[#warnings+1] = "bag_unavailable:" .. bag end
            for slot=1,slots or 0 do
                local info = observed(warnings,"container_slot_unavailable:"..bag..":"..slot,
                    C_Container.GetContainerItemInfo, bag, slot)
                if info then
                    local entry = item(info.hyperlink,info.itemID,"bag",slot,bag,info.stackCount,diagnose)
                    if not entry or not entry.itemString then
                        warnings[#warnings+1]="item_unavailable:bag:"..bag..":"..slot
                    end
                    if entry then bags[#bags+1] = entry end
                end
            end
        end
    else
        warnings[#warnings+1] = "container_api_unavailable"
    end
    return equipped,bags,warnings
end
function GF.capture()
    local _, class = UnitClass("player")
    local _, race = UnitRace("player")
    local version, build, _, interface = GetBuildInfo()
    local equipped,bags,warnings=scanEquipment()
    local talents, talentStatus, talentReason = captureTalents()
    local snapshot = {
        schemaVersion=2, addonVersion=ns.version, capturedAt=time(),
        client={version=version,build=build,interface=interface,locale=GetLocale()},
        character={name=UnitName("player"), realm=GetRealmName(), class=class, race=race, level=UnitLevel("player")},
        equipped=equipped, bags=bags, talents=talents, talentStatus=talentStatus, talentReason=talentReason, warnings=warnings,
        spellbook=ns.Spellbook.capture(), combat=ns.Spells.capture()
    }
    local valid, reason = ns.CaptureGuard.validate(snapshot)
    if not valid then return nil, reason end
    local encoded = json(snapshot)
    GearForgeDB = { schemaVersion=2, snapshotJSON=encoded }
    return snapshot, encoded
end
local function refresh(quiet)
    if not inWorld or InCombatLockdown() then
        if not quiet then print("GearForge: wait until fully logged in and out of combat.") end
        return nil
    end
    local ok, snapshot, encoded = pcall(GF.capture)
    if not ok then
        ns.PreviewTooltip.invalidate()
        print("|cffff6666GearForge: capture failed:|r " .. tostring(snapshot))
        return nil
    end
    if not snapshot then
        ns.PreviewTooltip.invalidate()
        if ns.PreviewTooltip.install then ns.PreviewTooltip.install() end
        if not quiet then print("GearForge: capture not saved (" .. tostring(encoded) .. "); previous data preserved.") end
        return nil
    end
    local previewOK=pcall(ns.PreviewTooltip.refresh,snapshot)
    if not previewOK then ns.PreviewTooltip.invalidate() end
    return snapshot, encoded
end
local function show(mode)
    local snapshot,encoded,report,status
    if mode=="diagnose" then
        if not inWorld then print("GearForge: wait until fully logged in.");return end
        local equipped,bags,warnings=scanEquipment(true)
        report=ns.EquipmentModel.diagnose(equipped,bags,warnings,safe(UnitLevel,"player"))
        status=string.format("Inventory diagnostics | Equipped: %d | Bags: %d | Scan warnings: %d",#equipped,#bags,#warnings)
    else
        snapshot,encoded=refresh()
        if not snapshot then return end
    end
    if mode == "gear" or mode == "lab" then
        ns.GearWindow.show(snapshot,function() show(mode) end,mode=="lab")
        return
    end
    if not GF.panel then
        local p = CreateFrame("Frame", "GearForgeExportFrame", UIParent, "BackdropTemplate")
        p:SetSize(620, 410)
        p:SetPoint("CENTER")
        p:SetFrameStrata("DIALOG")
        p:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8", edgeFile="Interface\\Tooltips\\UI-Tooltip-Border", edgeSize=14})
        p:SetBackdropColor(.07,.09,.13,.98)
        p:EnableMouse(true)
        p:SetMovable(true)
        p:RegisterForDrag("LeftButton")
        p:SetScript("OnDragStart", p.StartMoving)
        p:SetScript("OnDragStop", p.StopMovingOrSizing)
        local title = p:CreateFontString(nil,"OVERLAY","GameFontNormalLarge")
        title:SetPoint("TOPLEFT",16,-15)
        title:SetText("GearForge | "..ns.version)
        local close = CreateFrame("Button",nil,p,"UIPanelCloseButton")
        close:SetPoint("TOPRIGHT",-2,-2)
        local status = p:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
        status:SetPoint("TOPLEFT",16,-45)
        local scroll = CreateFrame("ScrollFrame",nil,p,"UIPanelScrollFrameTemplate")
        scroll:SetPoint("TOPLEFT",16,-75)
        scroll:SetPoint("BOTTOMRIGHT",-34,48)
        local edit = CreateFrame("EditBox",nil,scroll)
        edit:SetMultiLine(true)
        edit:SetFontObject(ChatFontNormal)
        edit:SetWidth(550)
        edit:SetAutoFocus(false)
        edit:SetScript("OnEscapePressed", function(self) self:ClearFocus(); p:Hide() end)
        scroll:SetScrollChild(edit)
        local hint = p:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
        hint:SetPoint("BOTTOMLEFT",16,18)
        hint:SetText("Ctrl+C | /reload saves snapshot to disk | No DPS calculation yet")
        GF.panel, GF.edit, GF.status, GF.hint = p,edit,status,hint
        table.insert(UISpecialFrames,"GearForgeExportFrame")
    end
    GF.status:SetText(status or string.format("%s %s | Level %d | Equipped: %d | Bags: %d | Talents: %s",
        snapshot.character.race or "",snapshot.character.class or "",snapshot.character.level,#snapshot.equipped,#snapshot.bags,snapshot.talentStatus))
    GF.panel:Show()
    if mode == "diagnose" then
        GF.hint:SetText("Read-only inventory scan | No DPS certification")
        GF.edit:SetText(report)
        GF.edit:ClearFocus()
        GF.edit:SetCursorPosition(0)
    elseif mode == "model" then
        GF.hint:SetText("/gearforge | Raw direct component, not combat DPS")
        GF.edit:SetText(ns.SpellModel.format(snapshot))
        GF.edit:ClearFocus()
        GF.edit:SetCursorPosition(0)
    elseif mode == "leveling" then
        GF.hint:SetText("Leveling priority | Learned spell ranks")
        local text=ns.LevelingPolicy.format(snapshot)
        if snapshot.character.class=="MAGE" then text=text.."\n\n"..ns.FrostReference.formatLeveling(snapshot) end
        GF.edit:SetText(text)
        GF.edit:ClearFocus()
        GF.edit:SetCursorPosition(0)
    elseif mode == "spellbook" then
        GF.hint:SetText("/gearforge export | General spellbook diagnostics")
        GF.edit:SetText(ns.Spellbook.format(snapshot.spellbook))
        GF.edit:ClearFocus()
        GF.edit:SetCursorPosition(0)
    elseif mode == "spells" then
        GF.hint:SetText("/gearforge export | Combat diagnostics, no DPS yet")
        GF.edit:SetText(ns.Spells.format(snapshot.combat))
        GF.edit:ClearFocus()
        GF.edit:SetCursorPosition(0)
    elseif mode == "compare" then
        GF.hint:SetText("/gearforge export | Static stats only, not DPS")
        GF.edit:SetText(ns.Compare.format(snapshot))
        GF.edit:ClearFocus()
        GF.edit:SetCursorPosition(0)
    else
        GF.hint:SetText("Ctrl+C | /reload saves snapshot | /gearforge compare")
        GF.edit:SetText(encoded)
        GF.edit:SetFocus()
        GF.edit:HighlightText()
    end
end
local pending = false
local function schedule()
    if pending then return end
    pending = true
    C_Timer.After(0.5,function()
        pending = false
        if inWorld and not InCombatLockdown() then refresh(true) end
    end)
end
frame:RegisterEvent("PLAYER_LOGIN")
frame:RegisterEvent("PLAYER_ENTERING_WORLD")
frame:RegisterEvent("PLAYER_LEAVING_WORLD")
frame:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
frame:RegisterEvent("BAG_UPDATE_DELAYED")
frame:RegisterEvent("PLAYER_LEVEL_UP")
frame:RegisterEvent("PLAYER_REGEN_ENABLED")
frame:RegisterEvent("PLAYER_LOGOUT")
pcall(frame.RegisterEvent,frame,"SPELLS_CHANGED")
pcall(frame.RegisterEvent,frame,"TRAIT_CONFIG_UPDATED")
pcall(frame.RegisterEvent,frame,"ACTIVE_COMBAT_CONFIG_CHANGED")
for _,event in ipairs({"UNIT_AURA","UNIT_STATS","UNIT_ATTACK_POWER","UNIT_RANGED_ATTACK_POWER",
    "UNIT_MAXPOWER","COMBAT_RATING_UPDATE","PLAYER_REGEN_DISABLED"}) do pcall(frame.RegisterEvent,frame,event) end
frame:SetScript("OnEvent",function(_,event,unit)
    if event:match("^UNIT_") and unit~="player" then return end
    ns.GearWindow.invalidateExperiment()
    if event == "PLAYER_LOGOUT" or event == "PLAYER_LEAVING_WORLD" then
        inWorld = false
        ns.PreviewTooltip.invalidate()
        return
    elseif event == "PLAYER_ENTERING_WORLD" then
        inWorld = true
        schedule()
        for _, delay in ipairs({2,5,10}) do
            C_Timer.After(delay,function()
                if inWorld and not InCombatLockdown() then refresh(true) end
            end)
        end
    elseif inWorld then
        ns.PreviewTooltip.invalidate()
        schedule()
    end
end)
SLASH_GEARFORGE1 = "/gearforge"
SLASH_GEARFORGE2 = "/gearforgesim"
SlashCmdList.GEARFORGE = function(msg)
    if InCombatLockdown() then print("GearForge: available out of combat."); return end
    local previewId=msg:match("^preview%s+(%d+)$")
    if previewId then
        local s=refresh()
        if s then
            local ok,reason=ns.PreviewTooltip.select(s,tonumber(previewId))
            print("GearForge: "..(ok and ("Direct benchmark enabled: "..reason) or reason))
        end
    elseif msg == "preview auto" then
        local s=refresh()
        if s then ns.PreviewTooltip.auto(s);print("GearForge: "..ns.PreviewTooltip.status()) end
    elseif msg == "preview off" then
        ns.PreviewTooltip.disable()
        print("GearForge: direct benchmark disabled.")
    elseif msg == "status" then
        local s = refresh()
        if s then print("GearForge: "..ns.PreviewTooltip.status()) end
        if s then print("GearForge: " .. #s.equipped .. " equipped, " .. #s.bags .. " bag entries; talents: " .. s.talentStatus .. " (" .. #s.talents .. " entries)" .. (s.talentReason and "; " .. s.talentReason or "")) end
    elseif msg == "diagnose" then show("diagnose")
    elseif msg == "model" then show("model")
    elseif msg == "leveling" then show("leveling")
    elseif msg == "lab" then show("lab")
    elseif msg == "spellbook" then show("spellbook")
    elseif msg == "spells" then show("spells")
    elseif msg == "export" then show("export")
    elseif msg == "weapons" then show("compare")
    else show("gear") end
end
