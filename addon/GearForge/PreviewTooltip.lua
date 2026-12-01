-- Read-only live item comparisons and optional analytical diagnostic.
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
    if ns.EquipmentModel then return (ns.EquipmentModel.itemPayload(v)) end
    if type(v)~="string" or (issecretvalue and issecretvalue(v)) then return nil end
    return v:match("item:[%-%d:]+")
end
local function number(v)
    if issecretvalue and issecretvalue(v) then return nil end
    if type(v)=="number" and v==v and v~=math.huge and v~=-math.huge then return v end
end
local function settings()
    if type(GearForgeSettings)~="table" then GearForgeSettings={} end
    if GearForgeSettings.mode==nil then GearForgeSettings.mode="off" end
    return GearForgeSettings
end
local function clearHover()
    local requests=M.hoverRequests
    M.hoverRequests=nil
    for _,handle in ipairs(requests or {}) do if handle.active then handle:cancel() end end
end
function M.refresh(snapshot)
    clearHover()
    M.spell=nil
    M.snapshot=snapshot
    M.coverage=ns.TalentResolver and ns.TalentResolver.inspect(snapshot) or nil
    M.bags=snapshot.bags or {}
    local row,mode=ns.PreviewProfile.resolve(ns.SpellModel.known(snapshot),settings())
    M.mode=mode
    if not M.install() then M.mode="hook_unavailable";return false,M.mode end
    if not row then return false,mode end
    M.spell=row
    return true,row.name
end
function M.select(snapshot,id)
    local row=ns.PreviewProfile.choose(ns.SpellModel.known(snapshot),id)
    if not row then return false,tr("Hechizo no compatible con esta prueba.","Spell not supported by this benchmark.") end
    if not M.install() then return false,tr("API de tooltip no disponible.","Tooltip API unavailable.") end
    local s=settings()
    s.mode="manual";s.spellId=id
    M.invalidate()
    return M.refresh(snapshot)
end
function M.disable()
    local s=settings()
    s.mode="off";s.spellId=nil
    M.invalidate();M.mode="off"
end
function M.enableAuto()
    local s=settings()
    s.mode="auto";s.spellId=nil
    M.invalidate()
end
function M.auto(snapshot)
    M.enableAuto()
    return M.refresh(snapshot)
end
function M.invalidate()
    clearHover()
    M.spell=nil;M.bags=nil;M.coverage=nil;M.mode=nil;M.snapshot=nil
    if ns.simulations then ns.simulations:invalidate() end
end
function M.targetOffset()
    local value=settings().targetOffset
    return type(value)=="number" and value>=0 and value<=3 and value==math.floor(value) and value or 0
end
function M.cycleTarget()
    settings().targetOffset=(M.targetOffset()+1)%4
    if ns.simulations then ns.simulations:invalidate() end
end
function M.status()
    local s=settings()
    if s.mode=="off" then return tr("Diagnostico parcial: desactivado","Partial diagnostic: off") end
    if not M.spell then return tr("Diagnostico parcial: sin perfil compatible","Partial diagnostic: no supported profile") end
    return tr("Diagnostico parcial: ","Partial diagnostic: ")..M.spell.name.." ("..
        (M.mode=="manual" and tr("manual","manual") or tr("auto","auto"))..")"
end
function M.performanceStatus()
    return tr("Rendimiento del personaje no calculado: sin perfil validado.",
        "Character performance not calculated: no validated profile.")
end
local statLabels={strength={"Fuerza","Strength"},agility={"Agilidad","Agility"},armor={"Armadura","Armor"},stamina={"Aguante","Stamina"},intellect={"Intelecto","Intellect"},
    spirit={"Espiritu","Spirit"},spellPower={"Poder con hechizos","Spell power"},healingPower={"Sanacion","Healing power"},
    hitRating={"Indice de golpe","Hit rating"},critRating={"Indice de critico","Crit rating"}}
local statOrder={"armor","strength","agility","stamina","intellect","spirit","spellPower","healingPower","hitRating","critRating"}
local function slotMatches(slot,replaced)
    local idOK,currentId=pcall(GetInventoryItemID,"player",slot)
    local linkOK,currentLink=pcall(GetInventoryItemLink,"player",slot)
    local current=payload(currentLink)
    if not idOK or not linkOK or current~=replaced or (currentLink~=nil and not current) then return false end
    if current then return number(currentId)==tonumber(current:match("^item:(%d+)")) end
    return currentId==nil or number(currentId)==0
end
local function partnerLink(partner)
    local info=safe(C_Container and C_Container.GetContainerItemInfo,partner.bag,partner.slot)
    if type(info)~="table" or (issecretvalue and issecretvalue(info)) then return end
    if payload(info.hyperlink)==partner.link and number(info.itemID)==tonumber(partner.link:match("^item:(%d+)")) then
        return info.hyperlink
    end
end
local function currentMatches(result)
    if result.partner and not partnerLink(result.partner) then return false end
    if result.expected then return slotMatches(16,result.expected[16]) and slotMatches(17,result.expected[17]) end
    return slotMatches(result.slot,result.replaced)
end
local function clientIntellectCrit(stat,value)
    return number(safe(GetSpellCritChanceFromStat,stat,value))
end
local projectionReasons={
    intellect_mana_curve_unverified={"Falta intelecto observado o queda fuera de la curva verificada.","Observed intellect is missing or outside the verified mana curve."},
    missing_intellect_projection={"Falta la conversion de critico o la reserva de mana.","Spell crit conversion or mana pool is missing."},
    casting_regen_projection_unverified={"Regeneracion durante lanzamiento no proyectable.","Casting mana regeneration cannot be projected."},
    missing_projection_inputs={"Faltan estadisticas observadas para la proyeccion.","Observed stats required for projection are missing."},
}
local function effectBlock(item)
    return ns.EquipmentModel.performanceBlock(ns.EquipmentModel.inspect(item,M.snapshot.character.level,
        ns.EquipmentModel.effectHint(item.itemString)))
end
local function appendPerformance(tooltip,item,catalog,summary)
    if not M.hoverLifecycle or not ns.simulations or not ns.FrostReference then return end
    for _,entry in ipairs(M.snapshot.equipped) do
        local block=effectBlock(entry)
        if block then
            tooltip:AddLine(tr("Sin DPS: pieza equipada sin verificar (ranura ","No DPS: unverified equipped item (slot ")..entry.slot..")",1,.93,.75,true)
            tooltip:Show()
            return
        end
    end
    if catalog.partner and ns.EquipmentModel.effectHint(catalog.partner.link)=="detected" then
        tooltip:AddLine(tr("Sin DPS: efecto en el objeto de bolsa.","No DPS: effect on bag partner."),1,.93,.75,true)
        tooltip:Show()
        return
    end
    local baseline,alternative=ns.FrostReference.buildLevelingPair(M.snapshot,catalog.delta,clientIntellectCrit)
    if not baseline then
        local label=projectionReasons[alternative]
        if label then tooltip:AddLine((summary and summary..": " or "")..tr(label[1],label[2]),1,.93,.75,true);tooltip:Show() end
        return
    end
    local requests=M.hoverRequests or {}
    M.hoverRequests=requests
    local handle=ns.simulations:compare(baseline,alternative,96,12345,function(status,result)
        if status~="complete" or M.hoverRequests~=requests or InCombatLockdown()
            or not tooltip:IsShown() or not currentMatches(catalog) then return end
        local _,link=safe(tooltip.GetItem,tooltip)
        if payload(link)~=item then return end
        local metric=result.metrics.dps
        local interval=metric.deltaCI95
        local seconds=baseline.durationMs/1000
        if summary then
            local scope=#baseline.apl==2 and "Frostbolt + Fire Blast" or "Frostbolt"
            tooltip:AddDoubleLine(summary.." | "..scope,string.format("%+.2f [%+.2f, %+.2f]",metric.delta,interval.low,interval.high))
            tooltip:Show()
            return
        end
        tooltip:AddLine("GearForge | "..tr("Rendimiento parcial","Partial performance"),1,.82,.35)
        tooltip:AddLine(string.format(tr("%g s | objetivo inmovil nivel %d, 20 yd","%g s | stationary level %d target, 20 yd"),
            seconds,baseline.context.targetLevel),1,.96,.87)
        tooltip:AddDoubleLine(tr("Dano simulado: actual / alternativo","Simulated damage: current / alternate"),
            string.format("%.1f / %.1f",metric.baseline*seconds,metric.alternative*seconds))
        tooltip:AddDoubleLine(tr("DPS parcial: actual / alternativo","Partial DPS: current / alternate"),
            string.format("%.2f / %.2f",metric.baseline,metric.alternative))
        for _,spell in ipairs(baseline.actions) do
            local amount=result.damageByAction[spell.id]
            if amount then
                local detail=C_Spell and safe(C_Spell.GetSpellInfo,spell.spellId)
                local name=type(detail)=="table" and detail.name or
                    (spell.id=="fireBlast" and tr("Explosion de Fuego","Fire Blast") or tr("Descarga de Escarcha","Frostbolt"))
                tooltip:AddDoubleLine(name..tr(" (dano)"," (damage)"),
                    string.format("%.1f / %.1f",amount.baseline,amount.alternative))
                tooltip:AddDoubleLine(name.." (DPS)",
                    string.format("%.2f / %.2f",amount.baseline/seconds,amount.alternative/seconds))
            end
        end
        tooltip:AddDoubleLine(tr("Delta DPS (IC 95%)","DPS delta (95% CI)"),
            string.format("%+.2f [%+.2f, %+.2f]",metric.delta,interval.low,interval.high))
        tooltip:AddLine(string.format(tr("%d pares | sin resistencias ni efectos de equipo especiales. IC: solo muestreo, no precision validada.",
            "%d pairs | no resistances or special gear effects. CI: sampling only, not validated accuracy."),result.iterations),1,.93,.75,true)
        tooltip:Show()
    end)
    if handle then requests[#requests+1]=handle end
    return handle~=nil
end
local equipmentReasons={
    unsupported_item={"ID no presente en el catalogo fijado.","Item ID absent from the pinned catalog."},
    unsupported_item_variant={"Variante o escalado del objeto pendiente.","Item variant or scaling is not modeled."},
    item_restrictions_unverified={"Restricciones de equipo pendientes de validar.","Equip restrictions have not been verified."},
    item_level_requirement_unverified={"Nivel requerido no confirmado.","Required character level is unverified."},
    unsupported_static_model={"Comparacion estatica aun no modelada para este objeto.","Static comparison is not modeled for this item."},
    unsupported_item_effect={"Efecto o conjunto no compatible.","Unsupported item or set effect."},
    unsupported_item_slot_or_level={"Ranura o nivel no compatible.","Unsupported slot or level."},
    unsupported_item_scaling={"Nivel de objeto distinto del catalogo.","Item level differs from the catalog."},
    missing_item_payload={"Datos de modificadores incompletos.","Incomplete item modifier data."},
    invalid_item_payload={"Identificador de objeto no valido.","Invalid item payload."},
    unsupported_item_modifier={"Encantamiento o variante no compatible.","Unsupported enchant or item variant."},
    unsupported_item_stat={"Atributo del catalogo no compatible.","Unsupported catalog stat."},
    incomplete_equipment_capture={"Captura de equipo incompleta.","Incomplete equipment capture."},
    invalid_equipped_slot={"Ranura equipada incoherente.","Inconsistent equipped slot."},
    weapon_slot_mismatch={"Tipo de mano distinto del catalogo.","Hand type differs from the catalog."},
    weapon_proficiency_unverified={"Competencia con el arma no confirmada.","Weapon proficiency could not be verified."},
    weapon_requires_compatible_main_hand={"Falta un arma principal compatible.","A compatible main-hand weapon is required."},
    client_item_info_unavailable={"Datos del objeto no disponibles; vuelve a abrir el tooltip.","Item data unavailable; reopen the tooltip to retry."},
    client_item_stats_unavailable={"La API no devolvio atributos de esta instancia.","The API did not return stats for this instance."},
    client_item_stats_invalid={"Atributos de la API incoherentes.","Inconsistent client stats."},
    equipped_stats_unavailable={"Faltan atributos del objeto equipado.","Equipped item stats unavailable."},
    effects_unverified={"Efectos sin verificar.","Item effects unverified."},
    instance_effects_unverified={"Aporte de encantamiento, sufijo o variante sin verificar.","Enchant, suffix or variant contribution unverified."},
    client_catalog_stat_mismatch={"Los atributos del cliente difieren del catalogo.","Client stats differ from the catalog."},
    level_blocked={"El nivel requerido supera el del personaje.","Required level exceeds the character level."},
    not_equippable={"El cliente no identifica este objeto como equipable.","The client does not identify this item as equippable."},
    restrictions_unverified={"Restricciones de equipo pendientes de validar.","Equip restrictions have not been verified."},
    no_structural_swap={"No hay una ranura estructuralmente compatible.","No structurally compatible slot."},
    stale_equipment={"El equipo cambio; espera a que se actualice la captura.","Equipment changed; wait for the capture to refresh."},
    already_equipped={"El enlace coincide con el objeto equipado.","Link matches the equipped item."},
    tooltip_error={"No se pudo completar la comparacion.","Could not complete the comparison."},
    capture_unavailable={"Captura de equipo no disponible.","Equipment capture unavailable."},
    stale_bag_item={"El objeto complementario ya no coincide con la bolsa.","Bag partner no longer matches the captured slot."},
}
local function equipmentReason(reason)
    local label=equipmentReasons[reason]
    return label and tr(label[1],label[2]) or tostring(reason)
end
local function equipmentBlocked(tooltip,reason,item,detail)
    local id=item and tonumber(item:match("^item:(%d+)"))
    local record=ns.EquipmentModel.catalogItem(id)
    tooltip:AddLine("GearForge | "..(record and tr("Objeto reconocido","Catalog item recognized") or tr("Equipo","Equipment")),1,.82,.35)
    tooltip:AddLine(equipmentReason(reason),1,.93,.75,true)
    if detail and detail~=reason then tooltip:AddLine(equipmentReason(detail),1,.93,.75,true) end
    tooltip:Show()
end
local function appendStats(tooltip,result)
    local changed=false
    for _,key in ipairs(statOrder) do
        local value=result.delta[key]
        if value and value~=0 then
            local label=statLabels[key]
            tooltip:AddDoubleLine(tr(label[1],label[2]),string.format("%+g",value))
            changed=true
        end
    end
    if not changed then tooltip:AddLine(tr("Sin cambio de atributos.","No stat changes."),1,.93,.75) end
    if not ns.CharacterStats then return end
    local observed=ns.CharacterStats.observe(M.snapshot)
    local derived=observed and ns.CharacterStats.primaryDelta(observed,result.delta,clientIntellectCrit)
    if not derived then return end
    local labels={{"health","Salud","Health"},{"mana","Mana","Mana"},{"armor","Armadura","Armor"},
        {"attackPower","Poder de ataque","Attack power"},{"rangedAttackPower","Poder de ataque a distancia","Ranged attack power"},
        {"idleManaPerSecond","Mana/s fuera de lanzamiento","Mana/s while not casting"},{"spellCritPct","Critico con hechizos (pp)","Spell crit (pp)"}}
    local heading=false
    for _,row in ipairs(labels) do
        local value=derived[row[1]]
        if value and value~=0 then
            if not heading then tooltip:AddLine(tr("Derivados estimados","Estimated derived stats"),1,.93,.75);heading=true end
            tooltip:AddDoubleLine(tr(row[2],row[3]),string.format("%+.2f",value))
        end
    end
end
local handItems={INVTYPE_WEAPON=true,INVTYPE_WEAPONMAINHAND=true,INVTYPE_WEAPONOFFHAND=true,
    INVTYPE_2HWEAPON=true,INVTYPE_SHIELD=true,INVTYPE_HOLDABLE=true}
local function appendClient(tooltip,item,observed,reason,readIssue)
    local swaps,why=ns.EquipmentModel.clientSwaps(M.snapshot,item,observed,safe(CanDualWield),function(old,slot)
        if not slotMatches(slot,old.itemString) then return nil,"stale_equipment" end
        return ns.EquipmentModel.readClient(safe(GetInventoryItemLink,"player",slot))
    end,function(partner)
        local link=partnerLink(partner)
        if not link then return nil,"stale_bag_item" end
        return ns.EquipmentModel.readClient(link)
    end)
    if not swaps then
        equipmentBlocked(tooltip,observed.stats and why or reason or why,item.itemString,readIssue)
        return
    end
    local valid={}
    for _,result in ipairs(swaps) do
        local matches=true
        for _,slot in ipairs(result.slots) do
            if not slotMatches(slot,result.expected[slot]) then matches=false end
        end
        if matches and (not handItems[item.equipLoc] or currentMatches(result)) then valid[#valid+1]=result end
    end
    if #valid==0 then equipmentBlocked(tooltip,"stale_equipment",item.itemString);return end
    tooltip:AddLine("GearForge | "..tr("Atributos observados por el cliente","Client-observed stats"),1,.82,.35)
    tooltip:AddLine(tr("Cambio hipotetico; no confirma que se pueda equipar.","Hypothetical swap; equip legality not confirmed."),1,.93,.75,true)
    for index,result in ipairs(valid) do
        if index>4 then break end
        if result.partner then tooltip:AddLine(tr("Con ","With ")..(result.partner.name or result.partner.link),1,.96,.87,true)
        elseif #valid>1 then tooltip:AddLine(tr("Ranura ","Slot ")..table.concat(result.slots," + ")) end
        local keys={}
        for key,value in pairs(result.delta) do if value~=0 then keys[#keys+1]=key end end
        table.sort(keys)
        for _,key in ipairs(keys) do
            local label=statLabels[key]
            local localized=_G[key]
            tooltip:AddDoubleLine(label and tr(label[1],label[2]) or (type(localized)=="string" and localized or key),
                string.format("%+g",result.delta[key]))
        end
        if #keys==0 then tooltip:AddLine(tr("Sin diferencia en los atributos devueltos.","No difference in returned stats."),1,.93,.75) end
    end
    if #valid>4 then tooltip:AddLine(string.format(tr("%d opciones adicionales","%d additional options"),#valid-4)) end
    tooltip:AddLine(tr("Sin DPS: ","No DPS: ")..equipmentReason(reason or observed.block or "effects_unverified"),1,.93,.75,true)
    tooltip:Show()
end
local function appendCatalog(tooltip,item,itemLevel,loc,minLevel)
    if not ns.EquipmentModel or not M.snapshot then return end
    if handItems[loc] then
        local swaps,reason=ns.EquipmentModel.weaponSwaps(M.snapshot,item,itemLevel,loc,safe(CanDualWield),function(spell)
            return safe(IsPlayerSpell,spell)==true or safe(IsSpellKnown,spell)==true
        end,minLevel)
        if not swaps then return nil,reason end
        if #swaps==0 then return nil,"already_equipped" end
        local fresh={}
        for _,result in ipairs(swaps) do if currentMatches(result) then fresh[#fresh+1]=result end end
        swaps=fresh
        if #swaps==0 then return nil,"stale_equipment" end
        clearHover()
        tooltip:AddLine("GearForge | "..tr("Cambios de armas, no DPS","Weapon stat changes, not DPS"),1,.82,.35)
        local labels={main={"Mano principal","Main hand"},off={"Mano secundaria","Off hand"},twohand={"Dos manos","Two-handed"}}
        local names={}
        for index,result in ipairs(swaps) do
            if index>4 then break end
            local label=labels[result.label]
            names[index]=result.partner and tr("Con ","With ")..(result.partner.name or result.partner.link)
                ..(result.partnerSlot==16 and tr(" (principal)"," (main hand)") or tr(" (secundaria)"," (off hand)"))
                or tr(label[1],label[2])
            tooltip:AddLine(names[index],1,.96,.87,true)
            appendStats(tooltip,result)
        end
        if #swaps>4 then tooltip:AddLine(string.format(tr("%d opciones adicionales","%d additional options"),#swaps-4)) end
        tooltip:Show()
        if #swaps==1 then appendPerformance(tooltip,item,swaps[1])
        else
            local queued=false
            for index,name in ipairs(names) do
                queued=appendPerformance(tooltip,item,swaps[index],name) or queued
            end
            if queued then
                tooltip:AddLine(tr("Delta DPS parcial | 15 s, objetivo del mismo nivel | IC 95% de muestreo",
                    "Partial DPS delta | 15 s, same-level target | 95% sampling CI"),1,.93,.75,true)
                tooltip:Show()
            end
        end
        return true
    end
    local result,reason=ns.EquipmentModel.hoverDelta(M.snapshot,item,itemLevel,minLevel)
    if not result then return nil,reason end
    if not currentMatches(result) then return nil,"stale_equipment" end
    if result.replaced==item then return nil,"already_equipped" end
    tooltip:AddLine("GearForge | "..tr("Atributos del catalogo, no DPS","Catalog stat changes, not DPS"),1,.82,.35)
    appendStats(tooltip,result)
    tooltip:Show()
    clearHover()
    appendPerformance(tooltip,item,result)
    return true
end
local function append(tooltip)
    if tooltip~=GameTooltip or InCombatLockdown() then return end
    if (not M.mode and not ns.EquipmentModel) or M.mode=="hook_unavailable" then return end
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
    clearHover()
    local level=number(safe(UnitLevel,"player"))
    if ns.EquipmentModel then
        local client,reason=ns.EquipmentModel.readClient(link)
        if not client then equipmentBlocked(tooltip,reason,item);return end
        if client.equipLoc=="" then return end
        if not M.snapshot or not M.snapshot.character or not level or M.snapshot.character.level~=level then
            equipmentBlocked(tooltip,"capture_unavailable",item);return
        end
        local observed=ns.EquipmentModel.inspect(client,level,ns.EquipmentModel.effectHint(link))
        if not number(client.minLevel) then equipmentBlocked(tooltip,"item_level_requirement_unverified",item);return end
        if client.minLevel>level then equipmentBlocked(tooltip,"unsupported_item_slot_or_level",item);return end
        local permitted=not ns.EquipmentModel.performanceBlock(observed)
        local shown,catalogReason
        if permitted and (not reason or reason=="client_item_stats_unavailable") then
            shown,catalogReason=appendCatalog(tooltip,item,number(client.itemLevel),client.equipLoc,client.minLevel)
        end
        if not shown then appendClient(tooltip,client,observed,catalogReason or observed.block or reason,reason) end
        return
    end
    local info=(C_Item and C_Item.GetItemInfo) or GetItemInfo
    local itemName,_,_,itemLevel,minLevel,_,_,_,loc=safe(info,item)
    if not itemName or not loc or loc=="" or not level then return end
    minLevel=number(minLevel)
    if not minLevel or minLevel>level then
        local id=tonumber(item:match("^item:(%d+)"))
        if ns.EquipmentModel and ns.EquipmentModel.catalogItem(id) then
            equipmentBlocked(tooltip,minLevel and "unsupported_item_slot_or_level" or "item_level_requirement_unverified",item)
        end
        return
    end
    if not M.spell then
        tooltip:AddLine("GearForge | "..tr("Cobertura","Coverage"),1,.82,.35)
        tooltip:AddLine(M.performanceStatus(),1,.93,.75,true)
        tooltip:Show()
        return
    end
    local equipped={}
    if type(GetInventoryItemLink)~="function" or type(GetInventoryItemID)~="function" then return end
    for slot=1,18 do
        local ok,raw=pcall(GetInventoryItemLink,"player",slot)
        local idOK,id=pcall(GetInventoryItemID,"player",slot)
        if not ok or not idOK or (id~=nil and number(id)==nil) then return end
        local old=payload(raw)
        if raw and not old then return end
        if id and id~=0 and not old then return end
        if old and not id then return end
        if old then
            local oldName,_,_,_,_,_,_,_,oldLoc=safe(info,old)
            if not oldName or not oldLoc then return end
            equipped[slot]={link=old,loc=oldLoc,name=oldName}
        end
    end
    local cases=ns.SwapModel.cases({loc=loc,link=item},equipped,M.bags,safe(CanDualWield),level)
    if #cases==0 then return end
    local statsFn=(C_Item and C_Item.GetItemStats) or GetItemStats
    local newStats=safe(statsFn,item)
    local statCache={}
    local function readStats(link)
        if statCache[link]==nil then statCache[link]=safe(statsFn,link) or false end
        return statCache[link] or nil
    end
    local function swapDelta(case,measure)
        return ns.SwapModel.delta(case,equipped,newStats,readStats,measure)
    end
    local function ratingDelta(case,kind)
        return swapDelta(case,function(s) return ns.RatingModel.delta(kind,{},s,level) end)
    end
    -- Recheck learned spell and current cadence before reading current power.
    local spell=M.spell
    local known=safe(IsPlayerSpell,spell.id)
    if known==nil then known=safe(IsSpellKnown,spell.id) end
    if known~=true then return end
    local detail=C_Spell and safe(C_Spell.GetSpellInfo,spell.id)
    local cast=type(detail)=="table" and number(detail.castTime)
    local power=number(safe(GetSpellBonusDamage,spell.school))
    if not cast or not power then return end
    local ratingHaste=CR_HASTE_SPELL and number(safe(GetCombatRatingBonus,CR_HASTE_SPELL))
    local hitModifier=number(safe(GetSpellHitModifier))
    local hitRating=CR_HIT_SPELL and number(safe(GetCombatRatingBonus,CR_HIT_SPELL))
    local hit=hitModifier and hitRating and hitModifier+hitRating
    local crit=number(safe(GetSpellCritChance,spell.school))
    local target=level+M.targetOffset()
    -- Explicit ordinary magic assumption: 150% crit, zero resistance.
    -- Talent-specific damage/crit multipliers and attribute conversions are unresolved.
    if hit==nil or crit==nil then return end
    local _,effectiveInt=safe(UnitStat,"player",4)
    effectiveInt=number(effectiveInt)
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
            local delta=swapDelta(case,function(s) return ns.DirectPreview.powerDelta({},s) end)
            local haste=ratingDelta(case,"haste")
            local newCast=cast
            if haste~=nil and haste~=0 then
                newCast=ns.RatingModel.castAfter(cast,ratingHaste,haste)
            end
            -- If the haste change is ambiguous or cannot be projected, do not report a number.
            local r=delta~=nil and haste~=nil and newCast and ns.DirectPreview.compare(spell.id,level,power,0,delta,cast,newCast)
            local dh=ratingDelta(case,"hit")
            local dc=ratingDelta(case,"crit")
            local di=swapDelta(case,ns.SwapModel.intellect)
            local intCrit
            if di==0 then intCrit=0
            elseif di~=nil and effectiveInt~=nil then
                intCrit=ns.SwapModel.intellectCrit(effectiveInt,di,function(stat,value)
                    return number(safe(GetSpellCritChanceFromStat,stat,value))
                end)
            end
            r=r and dh~=nil and dc~=nil and ns.MagicOutcome.compare(r,level,target,hit,crit,dh,dc+(intCrit or 0),1.5)
            if r then
                r.replaces=#names>0 and table.concat(names," + ") or tr("Ranura vacía","Empty slot")
                r.partner=case.partner and (case.partner.name or case.partner.link)
                r.intResolved=intCrit~=nil
                r.intDelta=di
                r.intCrit=intCrit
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
    -- Keep tooltips bounded. Show the standalone case and up to three pair cases,
    -- ordered by partial DPS, never by a claimed full-combat improvement.
    table.sort(results,function(a,b)
        if (a.partner==nil)~=(b.partner==nil) then return a.partner==nil end
        if a.alternative~=b.alternative then return a.alternative>b.alternative end
        return (a.partner or a.replaces)<(b.partner or b.replaces)
    end)
    local intIncomplete=false
    local anyIntChange=false
    for index,r in ipairs(results) do
        if index>4 then break end
        if not r.intResolved then intIncomplete=true end
        if r.intDelta and r.intDelta~=0 then anyIntChange=true end
        if r.partner then tooltip:AddLine(tr("Con: ","With: ")..r.partner,1,.96,.87,true) end
        tooltip:AddLine(tr("Sustituye: ","Replaces: ")..r.replaces,1,.96,.87,true)
        tooltip:AddDoubleLine(tr("DPS directo alternativo","Alternative direct DPS"),string.format("%.2f",r.alternative),1,.96,.87,1,1,1)
        local red,green,blue=1,.96,.87
        if r.delta>0.00001 then red,green,blue=.35,1,.45
        elseif r.delta<-.00001 then red,green,blue=1,.48,.48 end
        tooltip:AddDoubleLine(tr("Cambio parcial","Partial change"),string.format("%+.2f DPS (%+.2f%%)",r.delta,r.percent),1,.96,.87,red,green,blue)
    end
    if #results>4 then tooltip:AddLine(tr("Combinaciones adicionales: ","Additional combinations: ")..(#results-4),1,.96,.87) end
    if intIncomplete then tooltip:AddLine(tr("Cambio de intelecto no calculado.","Intellect change not calculated."),1,.93,.75,true)
    elseif anyIntChange then tooltip:AddLine(tr("Incluye crítico por intelecto (estimado).","Includes estimated intellect crit."),1,.96,.87,true) end
    tooltip:AddLine(tr("Parcial: sin rotación, maná ni efectos especiales.",
        "Partial: no rotation, mana or special effects."),1,.93,.75,true)
    tooltip:AddLine(tr("Sin resistencias ni multiplicadores de atributos/talentos.","No resistance or attribute/talent multipliers."),1,.93,.75,true)
    if M.coverage then
        if not M.coverage.mappingComplete then
            tooltip:AddLine(tr("Captura de talentos no resuelta.","Talent capture unresolved."),1,.93,.75,true)
        elseif #M.coverage.unresolved>0 then
            tooltip:AddLine(tr("Efectos de talentos pendientes: ","Unresolved talent effects: ")..#M.coverage.unresolved,1,.93,.75,true)
        end
    end
    tooltip:AddLine(tr("Compatibilidad no verificada.","Equip legality not verified."),1,.93,.75,true)
    tooltip:AddLine(M.performanceStatus(),1,.93,.75,true)
    tooltip:Show()
end
function M.install()
    if M.installed then return true end
    if GameTooltip and GameTooltip.HookScript and not M.hoverLifecycle then
        M.hoverLifecycle=pcall(GameTooltip.HookScript,GameTooltip,"OnTooltipCleared",clearHover)
    end
    local function handler(tooltip)
        -- Tooltip failure must never interfere with the normal game tooltip.
        local ok=pcall(append,tooltip)
        if not ok and tooltip==GameTooltip and ns.EquipmentModel then
            clearHover()
            pcall(equipmentBlocked,tooltip,"tooltip_error")
        end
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
