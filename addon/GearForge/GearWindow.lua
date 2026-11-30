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
local function create(refresh)
    local p=CreateFrame("Frame","GearForgeMainWindow",UIParent,"BackdropTemplate")
    p:SetSize(790,510);p:SetPoint("CENTER");p:SetFrameStrata("DIALOG")
    p:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Tooltips\\UI-Tooltip-Border",edgeSize=16})
    p:SetBackdropColor(.055,.085,.075,.99);p:EnableMouse(true);p:SetMovable(true);p:RegisterForDrag("LeftButton")
    p:SetScript("OnDragStart",p.StartMoving);p:SetScript("OnDragStop",p.StopMovingOrSizing)
    local close=CreateFrame("Button",nil,p,"UIPanelCloseButton");close:SetPoint("TOPRIGHT",-3,-3)
    local title=label(p,"GameFontNormalLarge",18,-16,600);title:SetText("GearForge | 0.1.7 alpha")
    p.status=label(p,"GameFontHighlightSmall",18,-43,750)
    local update=button(p,tr("Actualizar","Refresh"),655,-40,112,25)
    update:SetScript("OnClick",refresh)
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
    p.prev=button(p,"<",18,-451,40,26);p.next=button(p,">",330,-451,40,26)
    p.page=label(p,"GameFontHighlightSmall",66,-458,255);p.page:SetJustifyH("CENTER")
    p.prev:SetScript("OnClick",function() M.page=M.page-1;M.render() end)
    p.next:SetScript("OnClick",function() M.page=M.page+1;M.render() end)
    p.current=label(p,"GameFontHighlightSmall",400,-105,365)
    p.currentIcons={itemButton(p,400,-133),itemButton(p,440,-133)}
    p.candidate=label(p,"GameFontHighlightSmall",400,-180,365)
    p.candidateIcons={itemButton(p,400,-209),itemButton(p,440,-209)}
    p.scroll=CreateFrame("ScrollFrame",nil,p,"UIPanelScrollFrameTemplate")
    p.scroll:SetPoint("TOPLEFT",400,-260);p.scroll:SetPoint("BOTTOMRIGHT",-35,58)
    p.statChild=CreateFrame("Frame",nil,p.scroll);p.statChild:SetSize(345,190);p.scroll:SetScrollChild(p.statChild)
    p.statRows={}
    p.note=label(p,"GameFontDisableSmall",400,-461,365)
    p.note:SetText(tr("Estadísticas de objetos, no DPS. Restricciones y efectos no verificados.","Item stats, not DPS. Restrictions and effects not verified."))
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
    p.current:SetText(tr("Actual: ","Current: ")..(r and itemNames(r.current) or "—"))
    p.candidate:SetText(tr("Alternativa: ","Alternative: ")..(r and itemNames(r.candidate) or "—"))
    for j=1,2 do setIcon(p.currentIcons[j],r and r.current[j]);setIcon(p.candidateIcons[j],r and r.candidate[j]) end
    local keys={}
    if r then for k,v in pairs(r.delta) do if math.abs(v)>0.00001 then keys[#keys+1]=k end end end
    table.sort(keys,function(a,b) return statName(a)<statName(b) end)
    for j,f in ipairs(p.statRows) do f:Hide() end
    for j,k in ipairs(keys) do
        local f=p.statRows[j]
        if not f then f=label(p.statChild,"GameFontHighlight",2,-(j-1)*24,338);p.statRows[j]=f end
        local v=r.delta[k]
        f:SetText(statName(k)..": "..fmt(r.before[k] or 0).." → "..fmt(r.after[k] or 0).."   "..(v>0 and "+" or "")..fmt(v))
        f:SetTextColor(v>0 and .35 or 1,v>0 and .9 or .35,v>0 and .55 or .35);f:Show()
    end
    if #keys==0 then
        local f=p.statRows[1] or label(p.statChild,"GameFontHighlight",2,0,338);p.statRows[1]=f
        f:SetText(r and tr("Sin cambios en las estadísticas capturadas.","No captured stat changes.") or tr("No hay alternativas disponibles.","No alternatives available."))
        f:SetTextColor(.85,.85,.85);f:Show()
    end
    p.statChild:SetHeight(math.max(190,#keys*24));p.scroll:SetVerticalScroll(0)
end
function M.show(snapshot,refresh)
    local p=M.panel or create(refresh)
    local dual=false
    if type(CanDualWield)=="function" then local ok,v=pcall(CanDualWield);dual=ok and v==true end
    M.rows=ns.GearOptions.build(snapshot,dual);M.page=1;M.selected=nil
    local c=snapshot.character
    p.status:SetText((c.name or "").." · "..c.class.." · "..tr("Nivel ","Level ")..c.level.."  |  "..#snapshot.bags.." "..tr("entradas en bolsas","bag entries"))
    M.render();p:Show()
end
