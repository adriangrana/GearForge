-- Read-only live item tooltip, opt-in and explicit single-spell scope.
local _,ns=...
local M={installed=false}
ns.PreviewTooltip=M
local es=GetLocale()=="esES" or GetLocale()=="esMX"
local function tr(a,b) return es and a or b end
local function safe(fn,...)
    if type(fn)~="function" then return nil end
    local ok,a,b,c,d,e,f,g,h,i=pcall(fn,...)
    if ok then return a,b,c,d,e,f,g,h,i end
end
local function payload(v)
    if type(v)~="string" or (issecretvalue and issecretvalue(v)) then return nil end
    return v:match("item:[%-%d:]+")
end
local function number(v)
    if issecretvalue and issecretvalue(v) then return nil end
    if type(v)=="number" and v==v and v~=math.huge and v~=-math.huge then return v end
end
local function settings()
    if type(GearForgeSettings)~="table" then GearForgeSettings={mode="auto"} end
    return GearForgeSettings
end
function M.refresh(snapshot)
    M.spell=nil
    local row,mode=ns.PreviewProfile.resolve(ns.SpellModel.known(snapshot),settings())
    M.mode=mode
    if not row then return false,mode end
    if not M.install() then M.mode="hook_unavailable";return false,M.mode end
    M.spell=row
    return true,row.name
end
function M.select(snapshot,id)
    local row=ns.PreviewProfile.choose(ns.SpellModel.known(snapshot),id)
    if not row then return false,tr("Hechizo no compatible con esta prueba.","Spell not supported by this benchmark.") end
    if not M.install() then return false,tr("API de tooltip no disponible.","Tooltip API unavailable.") end
    local s=settings()
    s.mode="manual";s.spellId=id
    return M.refresh(snapshot)
end
function M.disable()
    local s=settings()
    s.mode="off";s.spellId=nil
    M.spell=nil;M.mode="off"
end
function M.auto(snapshot)
    local s=settings()
    s.mode="auto";s.spellId=nil
    return M.refresh(snapshot)
end
function M.invalidate() M.spell=nil end
function M.targetOffset()
    local value=settings().targetOffset
    return type(value)=="number" and value>=0 and value<=3 and value==math.floor(value) and value or 0
end
function M.cycleTarget()
    settings().targetOffset=(M.targetOffset()+1)%4
end
function M.status()
    local s=settings()
    if s.mode=="off" then return tr("Tooltip: desactivado","Tooltip: off") end
    if not M.spell then return tr("Tooltip: sin perfil compatible","Tooltip: no supported profile") end
    return tr("Tooltip: ","Tooltip: ")..M.spell.name.." ("..
        (M.mode=="manual" and tr("manual","manual") or tr("auto","auto"))..")"
end
local function append(tooltip)
    if tooltip~=GameTooltip or not M.spell or InCombatLockdown() then return end
    -- Avoid duplicate lines if tooltip processors run more than once.
    local name=tooltip:GetName()
    if name and tooltip.NumLines then
        for i=1,tooltip:NumLines() do
            local line=_G[name.."TextLeft"..i]
            local text=line and line:GetText()
            if type(text)=="string" and not (issecretvalue and issecretvalue(text)) and text:find("GearForge |",1,true) then return end
        end
    end
    local _,link=safe(tooltip.GetItem,tooltip)
    local item=payload(link)
    if not item then return end
    local info=(C_Item and C_Item.GetItemInfo) or GetItemInfo
    local itemName,_,_,_,minLevel,_,_,_,loc=safe(info,item)
    local level=number(UnitLevel("player"))
    if not itemName or not loc or not level or not number(minLevel) or minLevel>level then return end
    local equipped={}
    for slot=1,18 do
        local raw=safe(GetInventoryItemLink,"player",slot)
        local old=payload(raw)
        if raw and not old then return end
        if old then
            local oldName,_,_,_,_,_,_,_,oldLoc=safe(info,old)
            if not oldName or not oldLoc then return end
            equipped[slot]={link=old,loc=oldLoc,name=oldName}
        end
    end
    local cases=ns.DirectPreview.replacements(loc,equipped,safe(CanDualWield))
    if #cases==0 then return end
    local statsFn=(C_Item and C_Item.GetItemStats) or GetItemStats
    local newStats=safe(statsFn,item)
    local function readStats(link) return safe(statsFn,link) end
    -- Recheck learned spell and current cadence before reading current power.
    local spell=M.spell
    local known=safe(IsPlayerSpell,spell.id)
    if known==nil then known=safe(IsSpellKnown,spell.id) end
    if known~=true then return end
    local detail=C_Spell and safe(C_Spell.GetSpellInfo,spell.id)
    local cast=type(detail)=="table" and number(detail.castTime)
    local power=number(safe(GetSpellBonusDamage,spell.school))
    if not cast or not power then return end
    local liveHaste=number(safe(UnitSpellHaste,"player"))
    local hit=number(safe(GetSpellHitModifier))
    local crit=number(safe(GetSpellCritChance,spell.school))
    local target=level+M.targetOffset()
    -- Explicit ordinary magic assumption: 150% crit, zero resistance.
    -- Talent-specific damage/crit multipliers and attribute conversions are unresolved.
    if hit==nil or crit==nil then return end
    local results={}
    for _,case in ipairs(cases) do
        local names,same={},false
        for _,slot in ipairs(case.slots) do
            local entry=equipped[slot]
            if entry then
                names[#names+1]=entry.name
                if entry.link==item then same=true end
            end
        end
        if not same then
            local delta=ns.DirectPreview.replacementDelta(case,equipped,newStats,readStats)
            local haste=ns.RatingModel.replacementDelta("haste",case,equipped,newStats,readStats,level)
            local newCast=cast
            if haste~=nil and haste~=0 then
                newCast=ns.RatingModel.castAfter(cast,liveHaste,haste)
            end
            -- If the haste change is ambiguous or cannot be projected, do not report a number.
            local r=delta~=nil and haste~=nil and newCast and ns.DirectPreview.compare(spell.id,level,power,0,delta,cast,newCast)
            local dh=ns.RatingModel.replacementDelta("hit",case,equipped,newStats,readStats,level)
            local dc=ns.RatingModel.replacementDelta("crit",case,equipped,newStats,readStats,level)
            r=r and dh~=nil and dc~=nil and ns.MagicOutcome.compare(r,level,target,hit,crit,dh,dc,1.5)
            if r then
                r.replaces=#names>0 and table.concat(names," + ") or tr("Ranura vacía","Empty slot")
                results[#results+1]=r
            end
        end
    end
    if #results==0 then return end
    tooltip:AddLine(" ")
    tooltip:AddLine("GearForge | "..tr("DPS directo estimado","Estimated direct DPS"),1,.82,.35)
    tooltip:AddLine(spell.name.." | "..(M.mode=="auto" and tr("Referencia automática","Automatic benchmark") or tr("Referencia manual","Manual benchmark")),1,.96,.87)
    tooltip:AddLine(tr("Objetivo nivel ","Target level ")..target.." | "..tr("Crítico base 150%","Base crit 150%"),1,.96,.87)
    tooltip:AddDoubleLine(tr("DPS directo actual","Current direct DPS"),string.format("%.2f",results[1].baseline),1,.96,.87,1,1,1)
    for _,r in ipairs(results) do
        tooltip:AddLine(tr("Sustituye: ","Replaces: ")..r.replaces,1,.96,.87,true)
        tooltip:AddDoubleLine(tr("DPS directo alternativo","Alternative direct DPS"),string.format("%.2f",r.alternative),1,.96,.87,1,1,1)
        local red,green,blue=1,.96,.87
        if r.delta>0.00001 then red,green,blue=.35,1,.45
        elseif r.delta<-.00001 then red,green,blue=1,.48,.48 end
        tooltip:AddDoubleLine(tr("Cambio parcial","Partial change"),string.format("%+.2f DPS (%+.2f%%)",r.delta,r.percent),1,.96,.87,red,green,blue)
    end
    tooltip:AddLine(tr("Parcial: sin rotación, maná ni efectos especiales.",
        "Partial: no rotation, mana or special effects."),1,.93,.75,true)
    tooltip:AddLine(tr("Sin resistencias ni cambios de atributos/talentos.","No resistance or attribute/talent changes."),1,.93,.75,true)
    tooltip:AddLine(tr("Compatibilidad no verificada.","Equip legality not verified."),1,.93,.75,true)
    tooltip:Show()
end
function M.install()
    if M.installed then return true end
    local function handler(tooltip)
        -- Tooltip failure must never interfere with the normal game tooltip.
        pcall(append,tooltip)
    end
    if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType and Enum.TooltipDataType.Item then
        local ok=pcall(TooltipDataProcessor.AddTooltipPostCall,Enum.TooltipDataType.Item,handler)
        if ok then M.installed=true;return true end
    end
    if GameTooltip and GameTooltip.HookScript then
        local ok=pcall(GameTooltip.HookScript,GameTooltip,"OnTooltipSetItem",handler)
        if ok then M.installed=true;return true end
    end
    return false
end
