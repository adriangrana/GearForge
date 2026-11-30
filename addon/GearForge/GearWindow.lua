-- Native addon UI; no browser, external executable or network required.
local _, ns = ...
local M = {}
ns.GearWindow = M
local es = GetLocale()=="esES" or GetLocale()=="esMX"
local function tr(a,b) return es and a or b end
local function name(i) return i and (i.name or ("Item "..i.id)) or tr("Vacío","Empty") end
local function slotName(i)
    local n=ns.GearOptions.slotNames[i]
    return n and n[es and 1 or 2] or tostring(i)
end
local function itemNames(items)
    local r={}
    for _,i in ipairs(items) do r[#r+1]=name(i) end
    return #r>0 and table.concat(r," + ") or tr("Vacío","Empty")
end
local function colorName(i)
    local c=ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[i and i.quality or 1]
    return c and c.r or .9,c and c.g or .9,c and c.b or .9
end
local function label(parent,template,x,y,width)
    local f=parent:CreateFontString(nil,"OVERLAY",template or "GameFontHighlight")
    f:SetPoint("TOPLEFT",x,y)
    if width then f:SetWidth(width) end
    f:SetJustifyH("LEFT")
    return f
end
local function button(parent,text,x,y,w,h)
    local b=CreateFrame("Button",nil,parent,"UIPanelButtonTemplate")
    b:SetSize(w,h);b:SetPoint("TOPLEFT",x,y);b:SetText(text)
    return b
end
local function tooltip(b)
    if b.item and b.item.itemString then
        GameTooltip:SetOwner(b,"ANCHOR_RIGHT")
        GameTooltip:SetHyperlink(b.item.itemString)
        GameTooltip:Show()
    end
end
local function statName(k)
    local value=_G[k]
    if type(value)=="string" and not value:find("%%") then return value end
    local text=k:gsub("^ITEM_MOD_",""):gsub("_SHORT$",""):gsub("_"," "):lower()
    return text:sub(1,1):upper()..text:sub(2)
end
local function fmt(v) return string.format("%.2f",v):gsub("0+$",""):gsub("%.$","") end
local function iconFor(i)
    if i and i.icon then return i.icon end
    if i and C_Item and C_Item.GetItemIconByID then
        local ok,value=pcall(C_Item.GetItemIconByID,i.id)
        if ok and value then return value end
    end
    return 134400
end
local function itemButton(parent,x,y)
    local b=CreateFrame("Button",nil,parent)
    b:SetSize(34,34);b:SetPoint("TOPLEFT",x,y)
    b.tex=b:CreateTexture(nil,"ARTWORK");b.tex:SetAllPoints()
    b:SetScript("OnEnter",tooltip);b:SetScript("OnLeave",function() GameTooltip:Hide() end)
    return b
end
local function setIcon(b,i)
    b.item=i;b.tex:SetTexture(iconFor(i));b:SetShown(i~=nil)
end
local function stopExperiment()
    M.experimentToken=nil
    if M.experiment then M.experiment:cancel();M.experiment=nil end
end
function M.invalidateExperiment()
    M.snapshot=nil
    stopExperiment()
    if M.panel then
        M.panel.experimentButton:SetText("Frostbolt Lab")
        M.panel.note:SetText(tr("Captura caducada. Actualiza para comparar.","Capture expired. Refresh to compare."))
    end
end
local function runExperiment()
    local panel=M.panel
    if M.experiment and M.experiment.active then
        stopExperiment()
        panel.note:SetText(tr("Comparacion cancelada.","Comparison cancelled."))
        panel.experimentButton:SetText("Frostbolt Lab")
        return
    end
    local row,snapshot=M.selected,M.snapshot
    if InCombatLockdown() or not snapshot or not ns.simulations or not row then
        panel.note:SetText(tr("Actualiza y selecciona fuera de combate.","Refresh and select an item out of combat."))
        return
    end
    local experiment=ns.ExperimentalCompare
    local ok,pair,reason=pcall(experiment.build,snapshot,#row.candidate==1 and row.candidate[1] or nil,row.slot)
    if not ok or not pair then
        panel.note:SetText(tr("Sin resultado: ","No result: ")..tostring(ok and reason or pair))
        return
    end
    local started=debugprofilestop()
    local token={}; M.experimentToken=token
    local function display(status,result,progress,errorText,cacheHit)
        if M.experimentToken~=token then return end
        local elapsed=debugprofilestop()-started
        if status=="complete" then
            local metric=result.metrics.dps
            local interval=metric.deltaCI95
            local verdict=experiment.classify(metric,experiment.oracleInterval(pair))
            local text=verdict=="improvement" and tr("Mejora en el control","Improves in control")
                or verdict=="regression" and tr("Empeora en el control","Worse in control")
                or tr("Inconcluso","Inconclusive")
            panel.note:SetText(string.format("Frostbolt: %+.2f DPS [%.2f, %.2f] | %s\n%d %s | %.0f ms | %s",
                metric.delta,interval.low,interval.high,text,result.iterations,tr("pares","pairs"),elapsed,
                cacheHit and tr("cache","cache hit") or tr("calculado","computed")))
        elseif status=="running" or status=="queued" then
            panel.note:SetText(string.format("Frostbolt | %.0f%% | %.0f ms",progress*100,elapsed))
            return
        else
            panel.note:SetText(tr("Sin resultado: ","No result: ")..tostring(errorText or status))
        end
        panel.experimentButton:SetText("Frostbolt Lab")
    end
    local submitting=true
    ok,M.experiment,reason=pcall(ns.simulations.compare,ns.simulations,pair.baseline,pair.alternative,
        experiment.iterations,experiment.seed,function(status,result,progress,errorText)
            display(status,result,progress,errorText,submitting and status=="complete")
        end)
    submitting=false
    if not ok or not M.experiment then
        display("failed",nil,0,ok and reason or M.experiment)
        M.experiment=nil
    elseif M.experiment.active then
        panel.experimentButton:SetText(tr("Cancelar","Cancel"))
        display("queued",nil,0)
    end
end
local function create(refresh)
    local p=CreateFrame("Frame","GearForgeMainWindow",UIParent,"BackdropTemplate")
    p:SetScript("OnHide",stopExperiment)
    p:SetSize(840,550);p:SetPoint("CENTER");p:SetFrameStrata("DIALOG")
    p:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Tooltips\\UI-Tooltip-Border",edgeSize=16})
    p:SetBackdropColor(.055,.085,.075,.99);p:EnableMouse(true);p:SetMovable(true);p:RegisterForDrag("LeftButton")
    p:SetScript("OnDragStart",p.StartMoving);p:SetScript("OnDragStop",p.StopMovingOrSizing)
    local close=CreateFrame("Button",nil,p,"UIPanelCloseButton");close:SetPoint("TOPRIGHT",-3,-3)
    local title=label(p,"GameFontNormalLarge",18,-16,600);title:SetText("GearForge | 0.1.19 experimental")
    p.status=label(p,"GameFontHighlightSmall",18,-43,650)
    local update=button(p,tr("Actualizar","Refresh"),705,-40,112,25)
    update:SetScript("OnClick",refresh)
    p.previewToggle=button(p,tr("Diagnostico","Diagnostic"),510,-11,140,25)
    p.previewToggle:SetScript("OnClick",function()
        if type(GearForgeSettings)=="table" and GearForgeSettings.mode~="off" then
            ns.PreviewTooltip.disable()
        else
            ns.PreviewTooltip.enableAuto()
        end
        refresh()
    end)
    p.previewStatus=label(p,"GameFontHighlightSmall",18,-60,475)
    p.targetButton=button(p,tr("Objetivo +0","Target +0"),510,-40,140,25)
    p.targetButton:SetScript("OnClick",function()
        ns.PreviewTooltip.cycleTarget()
        p.targetButton:SetText(tr("Objetivo +","Target +")..ns.PreviewTooltip.targetOffset())
    end)
    label(p,"GameFontNormal",18,-78,350):SetText(tr("Alternativas de las bolsas","Bag alternatives"))
    label(p,"GameFontNormal",400,-78,350):SetText(tr("Comparación de equipo","Equipment comparison"))
    p.search=CreateFrame("EditBox",nil,p,"InputBoxTemplate")
    p.search:SetSize(350,27);p.search:SetPoint("TOPLEFT",22,-102);p.search:SetAutoFocus(false);p.search:SetMaxLetters(100)
    p.search:SetScript("OnEscapePressed",function(self) self:ClearFocus() end)
    p.search:SetScript("OnEnterPressed",function(self) self:ClearFocus() end)
    p.search:SetText("")
    p.searchLabel=label(p,"GameFontDisableSmall",30,-110,330);p.searchLabel:SetText(tr("Buscar objeto o ranura…","Search item or slot…"))
    p.search:SetScript("OnEditFocusGained",function() p.searchLabel:Hide() end)
    p.search:SetScript("OnEditFocusLost",function(self) p.searchLabel:SetShown(self:GetText()=="") end)
    p.buttons={}
    for index=1,7 do
        local y=-139-(index-1)*44
        local b=CreateFrame("Button",nil,p,"BackdropTemplate")
        b:SetSize(354,40);b:SetPoint("TOPLEFT",18,y)
        b:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8"})
        b:SetBackdropColor(.12,.17,.14,.9)
        b.icon=b:CreateTexture(nil,"ARTWORK");b.icon:SetSize(32,32);b.icon:SetPoint("LEFT",4,0)
        b.name=label(b,"GameFontHighlight",43,-4,305)
        b.name:SetWordWrap(false)
        b.slot=label(b,"GameFontHighlightSmall",43,-23,305)
        b:SetScript("OnEnter",tooltip);b:SetScript("OnLeave",function() GameTooltip:Hide() end)
        b:SetScript("OnClick",function(self) if self.row then M.selected=self.row;M.render() end end)
        p.buttons[index]=b
    end
    p.prev=button(p,"<",18,-491,40,26);p.next=button(p,">",330,-491,40,26)
    p.page=label(p,"GameFontHighlightSmall",66,-498,255);p.page:SetJustifyH("CENTER")
    p.prev:SetScript("OnClick",function() M.page=M.page-1;M.selected=nil;M.render() end)
    p.next:SetScript("OnClick",function() M.page=M.page+1;M.selected=nil;M.render() end)
    p.current=label(p,"GameFontHighlightSmall",400,-105,410)
    p.currentIcons={itemButton(p,400,-133),itemButton(p,440,-133)}
    p.candidate=label(p,"GameFontHighlightSmall",400,-180,410)
    p.candidateIcons={itemButton(p,400,-209),itemButton(p,440,-209)}
    p.scroll=CreateFrame("ScrollFrame",nil,p,"UIPanelScrollFrameTemplate")
    p.scroll:SetPoint("TOPLEFT",400,-286);p.scroll:SetPoint("BOTTOMRIGHT",-35,65)
    p.statChild=CreateFrame("Frame",nil,p.scroll);p.statChild:SetSize(400,190);p.scroll:SetScrollChild(p.statChild)
    p.statRows={}
    label(p,"GameFontNormalSmall",402,-264,185):SetText(tr("Estadística","Stat"))
    local columns={{590,tr("Actual","Current")},{659,tr("Nueva","New")},{728,tr("Cambio","Change")}}
    for _,c in ipairs(columns) do
        local f=label(p,"GameFontNormalSmall",c[1],-264,66);f:SetJustifyH("RIGHT");f:SetText(c[2])
    end
    p.experimentButton=button(p,"Frostbolt Lab",680,-497,125,23)
    p.experimentButton:SetScript("OnClick",runExperiment)
    p.note=label(p,"GameFontHighlightSmall",400,-491,272)
    p.note:SetText(tr("Cambios de equipo, no DPS de combate. Efectos y restricciones pendientes.","Gear changes, not combat DPS. Effects and restrictions unverified."))
    p.search:SetScript("OnTextChanged",function(self)
        p.searchLabel:SetShown(self:GetText()=="" and not self:HasFocus())
        M.page=1;M.selected=nil;M.render()
    end)
    table.insert(UISpecialFrames,"GearForgeMainWindow")
    M.panel=p
    return p
end
function M.render()
    local p=M.panel
    if not p then return end
    local filter=p.search:GetText():lower()
    local rows={}
    for _,r in ipairs(M.rows or {}) do
        if filter=="" or (itemNames(r.candidate).." "..slotName(r.slot)):lower():find(filter,1,true) then rows[#rows+1]=r end
    end
    local pages=math.max(1,math.ceil(#rows/7))
    M.page=math.max(1,math.min(M.page or 1,pages))
    local found=false
    for _,r in ipairs(rows) do if r==M.selected then found=true;break end end
    if not found then M.selected=rows[(M.page-1)*7+1] end
    for j,b in ipairs(p.buttons) do
        local r=rows[(M.page-1)*7+j]
        b.row=r;b.item=r and r.candidate[1] or nil;b:SetShown(r~=nil)
        if r then
            b.icon:SetTexture(iconFor(b.item));b.name:SetText(itemNames(r.candidate));b.name:SetTextColor(colorName(b.item))
            b.slot:SetText(slotName(r.slot));b:SetBackdropColor(r==M.selected and .21 or .12,r==M.selected and .32 or .17,r==M.selected and .24 or .14,.95)
        end
    end
    p.prev:SetEnabled(M.page>1);p.next:SetEnabled(M.page<pages)
    p.page:SetText(string.format("%d / %d  ·  %d %s",M.page,pages,#rows,tr("opciones","options")))
    local r=M.selected
    if M.experimentSelection~=r then
        stopExperiment()
        M.experimentSelection=r
        p.experimentButton:SetText("Frostbolt Lab")
        if M.lab then
            p.note:SetText(tr("Frostbolt: 30 s, objetivo 63. No es DPS total.","Frostbolt: 30 s, level 63 target. Not total DPS."))
        end
    end
    p.current:SetText(tr("Actual: ","Current: ")..(r and itemNames(r.current) or "—"))
    p.candidate:SetText(tr("Alternativa: ","Alternative: ")..(r and itemNames(r.candidate) or "—"))
    for j=1,2 do setIcon(p.currentIcons[j],r and r.current[j]);setIcon(p.candidateIcons[j],r and r.candidate[j]) end
    local entries={}
    if r then
        for k,v in pairs(r.delta) do
            if math.abs(v)>0.00001 then entries[#entries+1]={name=statName(k),old=r.before[k] or 0,new=r.after[k] or 0,delta=v} end
        end
        table.sort(entries,function(a,b) return a.name<b.name end)
        for j=1,2 do
            local old,new=r.weaponBefore[j],r.weaponAfter[j]
            if old~=new and (old~=nil or new~=nil) then
                local text=r.slot==18 and tr("DPS arma a distancia","Ranged weapon DPS") or (j==1 and tr("DPS arma principal","Main-hand weapon DPS") or tr("DPS arma secundaria","Off-hand weapon DPS"))
                entries[#entries+1]={name=text,old=old,new=new,delta=old and new and new-old or nil,neutral=true}
            end
        end
    end
    for _,line in ipairs(p.statRows) do line:Hide() end
    for j,e in ipairs(entries) do
        local line=p.statRows[j]
        if not line then
            line=CreateFrame("Frame",nil,p.statChild)
            line:SetSize(398,24);line:SetPoint("TOPLEFT",0,-(j-1)*24)
            if j%2==1 then local bg=line:CreateTexture(nil,"BACKGROUND");bg:SetAllPoints();bg:SetColorTexture(.13,.19,.16,.7) end
            line.name=label(line,"GameFontHighlightSmall",3,-5,180)
            line.name:SetWordWrap(false)
            line.old=label(line,"GameFontHighlightSmall",190,-5,66);line.old:SetJustifyH("RIGHT")
            line.new=label(line,"GameFontHighlightSmall",259,-5,66);line.new:SetJustifyH("RIGHT")
            line.delta=label(line,"GameFontHighlightSmall",328,-5,66);line.delta:SetJustifyH("RIGHT")
            p.statRows[j]=line
        end
        line.name:SetText(e.name);line.old:SetText(e.old~=nil and fmt(e.old) or "-")
        line.new:SetText(e.new~=nil and fmt(e.new) or "-")
        line.delta:SetText(e.delta~=nil and ((e.delta>0 and "+" or "")..fmt(e.delta)) or "-")
        if e.neutral or not e.delta or e.delta==0 then line.delta:SetTextColor(.75,.75,.75)
        elseif e.delta>0 then line.delta:SetTextColor(.35,.9,.55)
        else line.delta:SetTextColor(1,.35,.35) end
        line:Show()
    end
    if not p.empty then p.empty=label(p.statChild,"GameFontHighlightSmall",3,-5,390) end
    p.empty:SetText(r and tr("Sin cambios en las estadísticas capturadas.","No captured stat changes.") or tr("No hay alternativas disponibles.","No alternatives available."))
    p.empty:SetShown(#entries==0)
    p.statChild:SetHeight(math.max(190,#entries*24));p.scroll:SetVerticalScroll(0)
end
function M.show(snapshot,refresh,lab)
    M.refresh=refresh
    local p=M.panel or create(function() M.refresh() end)
    if M.lab~=lab then stopExperiment();M.experimentSelection=nil end
    M.lab=lab
    p.experimentButton:SetShown(lab==true)
    p.note:SetText(lab and tr("Control interno Frostbolt, no DPS total.","Internal Frostbolt control, not total DPS.")
        or tr("Cambios de equipo, no DPS de combate.","Gear changes, not combat DPS."))
    local dual=false
    if type(CanDualWield)=="function" then local ok,v=pcall(CanDualWield);dual=ok and v==true end
    M.snapshot=snapshot
    M.rows=ns.GearOptions.build(snapshot,dual);M.page=1;M.selected=nil
    local c=snapshot.character
    p.status:SetText((c.name or "").." · "..c.class.." · "..tr("Nivel ","Level ")..c.level.."  |  "..#snapshot.bags.." "..tr("entradas en bolsas","bag entries"))
    p.previewStatus:SetText(ns.PreviewTooltip.performanceStatus())
    p.targetButton:SetText(tr("Objetivo +","Target +")..ns.PreviewTooltip.targetOffset())
    p.previewToggle:SetText(type(GearForgeSettings)=="table" and GearForgeSettings.mode=="off" and tr("Activar diagnostico","Enable diagnostic") or tr("Quitar diagnostico","Disable diagnostic"))
    M.render();p:Show()
end
