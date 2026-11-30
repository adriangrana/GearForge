local _,ns=...
local M={}
ns.TalentResolver=M
function M.inspect(snapshot)
    local character=type(snapshot)=="table" and snapshot.character or {}
    local class=character and ns.TalentData.classes[character.class]
    local result={status="unsupported",mappingComplete=false,combatComplete=false,
        revision=ns.TalentData.revision,points=0,trees={},unresolved={},blockers={},
        specialization={status="unresolved",candidates={},method="talent_point_distribution"}}
    if not class then result.blockers[1]="unknown_class";return result end
    local level=character.level
    if type(level)~="number" or not (level>=1 and level<=60) or level~=math.floor(level) then
        result.blockers[1]="invalid_level";return result
    end
    if type(snapshot.talents)~="table" or (level>=10 and snapshot.talentStatus~="ok") then
        result.blockers[1]="incomplete_talents";return result
    end
    for index,name in ipairs(class.trees) do result.trees[index]={name=name,points=0} end
    local seen={}
    for _,entry in ipairs(snapshot.talents) do
        local id=type(entry)=="table" and entry.definitionId
        local rank=type(entry)=="table" and entry.rank
        local definition=id and class.definitions[id]
        if not definition or seen[id] then
            result.blockers[#result.blockers+1]="unknown_or_duplicate_definition"
        elseif type(rank)~="number" or not (rank>=1 and rank<=definition.maxRank) or rank~=math.floor(rank) then
            result.blockers[#result.blockers+1]="invalid_talent_rank"
        else
            seen[id]=true
            result.points=result.points+rank
            result.trees[definition.tree].points=result.trees[definition.tree].points+rank
            result.unresolved[#result.unresolved+1]={definitionId=id,field=definition.field,rank=rank,spellId=definition.spellId}
        end
    end
    result.mappingComplete=#result.blockers==0
    if result.mappingComplete then
        local maximum=0
        local specialization=result.specialization
        for _,tree in ipairs(result.trees) do maximum=math.max(maximum,tree.points) end
        if maximum==0 then specialization.status="unspent"
        else
            for index,tree in ipairs(result.trees) do
                if tree.points==maximum then specialization.candidates[#specialization.candidates+1]=index end
            end
            if #specialization.candidates==1 then
                specialization.status="dominant_tree"
                specialization.treeIndex=specialization.candidates[1]
                specialization.name=result.trees[specialization.treeIndex].name
            else specialization.status="hybrid" end
        end
    end
    result.status=result.mappingComplete and "mapped_effects_unresolved" or "unsupported"
    if #result.unresolved>0 then result.blockers[#result.blockers+1]="talent_effects_unresolved" end
    result.blockers[#result.blockers+1]="combat_profile_unvalidated"
    return result
end