-- Generic, read-only equipment alternatives. No stat weights or combat estimates.
local _, ns = ...
local M = {}
ns.GearOptions = M
local slots = {
    INVTYPE_HEAD={1}, INVTYPE_NECK={2}, INVTYPE_SHOULDER={3},
    INVTYPE_CHEST={5}, INVTYPE_ROBE={5}, INVTYPE_WAIST={6}, INVTYPE_LEGS={7},
    INVTYPE_FEET={8}, INVTYPE_WRIST={9}, INVTYPE_HAND={10},
    INVTYPE_FINGER={11,12}, INVTYPE_TRINKET={13,14}, INVTYPE_CLOAK={15},
    INVTYPE_WEAPON={16}, INVTYPE_WEAPONMAINHAND={16}, INVTYPE_WEAPONOFFHAND={17},
    INVTYPE_2HWEAPON={16}, INVTYPE_SHIELD={17}, INVTYPE_HOLDABLE={17},
    INVTYPE_RANGED={18}, INVTYPE_RANGEDRIGHT={18}, INVTYPE_THROWN={18}, INVTYPE_RELIC={18},
}
M.slotNames = {
    [1]={"Cabeza","Head"},[2]={"Cuello","Neck"},[3]={"Hombros","Shoulders"},
    [5]={"Pecho","Chest"},[6]={"Cintura","Waist"},[7]={"Piernas","Legs"},
    [8]={"Pies","Feet"},[9]={"Muñecas","Wrists"},[10]={"Manos","Hands"},
    [11]={"Anillo 1","Ring 1"},[12]={"Anillo 2","Ring 2"},
    [13]={"Abalorio 1","Trinket 1"},[14]={"Abalorio 2","Trinket 2"},
    [15]={"Espalda","Back"},[16]={"Armas","Weapons"},[17]={"Mano izquierda","Off hand"},
    [18]={"A distancia","Ranged"},
}
local function finite(v) return type(v)=="number" and v==v and v~=math.huge and v~=-math.huge end
local function hasStats(i)
    if not i or type(i.stats)~="table" or i.modifierStatus~="ok" then return false end
    for _,v in pairs(i.stats) do if not finite(v) then return false end end
    return true
end
local function eligible(i,level)
    return hasStats(i) and i.equippable==true and finite(i.minLevel) and i.minLevel<=level
        and slots[i.equipLoc]~=nil and not (i.classId==2 and i.subclassId==20)
end
local weaponDpsKey="ITEM_MOD_DAMAGE_PER_SECOND_SHORT"
-- Weapon DPS is intrinsic to a weapon, not an additive character stat.
-- In a pair, each weapon keeps its own DPS. Shield/held item has none.
function M.weaponDps(items)
    local values={}
    for index,i in ipairs(items) do
        local v=i.stats and i.stats[weaponDpsKey]
        if finite(v) then values[index]=v end
    end
    return values
end
local function totals(list)
    local out={}
    for _,i in ipairs(list) do
        if not hasStats(i) then return nil end
        for k,v in pairs(i.stats) do if k~=weaponDpsKey then out[k]=(out[k] or 0)+v end end
    end
    return out
end
local function list(a,b)
    local r={}
    if a then r[#r+1]=a end
    if b then r[#r+1]=b end
    return r
end
local function sig(i)
    if not i then return "-" end
    return i.itemString or tostring(i.id)
end
function M.build(s,dualWield)
    local equipped,rows,seen={}, {}, {}
    for _,i in ipairs(s.equipped or {}) do equipped[i.slot]=i end
    local level=s.character.level
    local function add(slot,old,new)
        local before,after=totals(old),totals(new)
        if not before or not after then return end
        local a,b={},{}
        for _,i in ipairs(old) do a[#a+1]=sig(i) end
        for _,i in ipairs(new) do b[#b+1]=sig(i) end
        local previous,nextKey=table.concat(a,"|"),table.concat(b,"|")
        if previous==nextKey then return end
        local key=slot..":"..nextKey
        if seen[key] then return end
        seen[key]=true
        local delta={}
        for k,v in pairs(before) do delta[k]=-v end
        for k,v in pairs(after) do delta[k]=(delta[k] or 0)+v end
        rows[#rows+1]={slot=slot,current=old,candidate=new,before=before,after=after,delta=delta,weaponBefore=M.weaponDps(old),weaponAfter=M.weaponDps(new)}
    end
    local main,off=equipped[16],equipped[17]
    local mains,offs=list(main),list(off)
    for _,i in ipairs(s.bags or {}) do
        if eligible(i,level) then
            local destinations=slots[i.equipLoc]
            if destinations[1]==16 then
                mains[#mains+1]=i
                if dualWield==true and i.equipLoc=="INVTYPE_WEAPON" then offs[#offs+1]=i end
            elseif destinations[1]==17 then
                if i.equipLoc~="INVTYPE_WEAPONOFFHAND" or dualWield==true then offs[#offs+1]=i end
            else
                for _,slot in ipairs(destinations) do add(slot,list(equipped[slot]),list(i)) end
            end
        end
    end
    -- Compare complete weapon pairs, so switching to a staff removes the offhand.
    -- Do not reuse one physical item, or infer exceptional two-hand dual wield.
    local baseline=list(main,off)
    for _,a in ipairs(mains) do
        add(16,baseline,list(a))
        if a.equipLoc~="INVTYPE_2HWEAPON" then
            for _,b in ipairs(offs) do
                if a~=b then add(16,baseline,list(a,b)) end
            end
        end
    end
    table.sort(rows,function(a,b)
        if a.slot~=b.slot then return a.slot<b.slot end
        local function name(x) return x.candidate[1].name or tostring(x.candidate[1].id) end
        if name(a)~=name(b) then return name(a)<name(b) end
        return #a.candidate<#b.candidate
    end)
    return rows
end
