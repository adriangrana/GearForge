-- Automatic benchmark selection, NOT specialization or rotation inference.
local _,ns=...
local M={}
ns.PreviewProfile=M
local function finite(v) return type(v)=="number" and v==v and v~=math.huge and v~=-math.huge end
function M.supported(row)
    local d=ns.DirectSpellData[row.id]
    return d and d[12]==0 and finite(row.mean) and row.mean>0
        and finite(row.spellPowerCoefficient) and row.spellPowerCoefficient>0
        and row.attackPowerCoefficient==0 and finite(row.castMs) and row.castMs>=1500
end
function M.choose(rows,id)
    local best,score
    for _,row in ipairs(rows) do
        if M.supported(row) then
            if id then
                if row.id==id then return row end
            else
                local value=row.mean*1000/row.castMs
                if not best or value>score or (value==score and row.id<best.id) then
                    best,score=row,value
                end
            end
        end
    end
    return best
end
function M.resolve(rows,settings)
    if type(settings)~="table" then settings={} end
    if settings.mode=="off" then return nil,"off" end
    if settings.mode=="manual" then
        local row=M.choose(rows,settings.spellId)
        if type(settings.spellId)~="number" or not row then return nil,"manual_unavailable" end
        return row,"manual"
    end
    local row=M.choose(rows)
    return row,row and "auto" or "unsupported"
end
