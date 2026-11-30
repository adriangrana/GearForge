-- Raw direct damage component from versioned data, not a combat DPS simulator.
local _,ns=...
local M={}
ns.SpellModel=M
local schools={[2]=2,[4]=3,[8]=4,[16]=5,[32]=6,[64]=7}
local function finite(v) return type(v)=="number" and v==v and v~=math.huge and v~=-math.huge end
function M.direct(id,level,sp,ap)
    local d=ns.DirectSpellData[id]
    if not d then return nil,"unsupported_direct_effect" end
    if not finite(level) or level~=math.floor(level) or level<1 or level>60 or level<d[2] then return nil,"invalid_level" end
    if not finite(sp) or (d[8]~=0 and not finite(ap)) then return nil,"missing_power" end
    local effective=d[4]>0 and math.min(level,d[4]) or level
    local base=d[5]+math.max(0,effective-d[3])*d[6]
    local mean=base+sp*d[7]+(ap or 0)*d[8]
    if not finite(mean) or mean<0 then return nil,"invalid_amount" end
    return {mean=mean,base=base,spellPowerCoefficient=d[7],attackPowerCoefficient=d[8],school=schools[d[1]],
        effects=d[13],status="raw_direct_component"}
end
function M.known(snapshot)
    local result={}
    local book=snapshot.spellbook or {}
    local seen={}
    for _,entry in pairs(book.entries or {}) do
        local d=ns.DirectSpellData[entry.id]
        local school=d and (book.schools or {})[tostring(schools[d[1]])]
        if d and school and not seen[entry.id] and entry.passive==false then
            local r=M.direct(entry.id,snapshot.character.level,school.power,(book.stats or {}).attackPower)
            if r then
                r.id=entry.id;r.name=entry.name or tostring(entry.id);r.castMs=entry.castTimeMs
                seen[entry.id]=true;result[#result+1]=r
            end
        end
    end
    table.sort(result,function(a,b) return a.id<b.id end)
    return result
end
function M.format(snapshot)
    local lines={"GEARFORGE | RAW DIRECT DAMAGE COMPONENT",
        "WoWSims Forever v1.0.19 | 511 data records",
        "Unmodified direct damage only. NOT combat DPS.",
        "Talents, auras, resistance, crits, additional effects not modeled.",""}
    local rows=M.known(snapshot)
    lines[#lines+1]="Learned matching spells: "..#rows
    for _,r in ipairs(rows) do
        lines[#lines+1]=string.format("%s (%d): %.2f | SP coeff %.4f | AP coeff %.4f",r.name,r.id,r.mean,r.spellPowerCoefficient,r.attackPowerCoefficient)
    end
    return table.concat(lines,"\n")
end
