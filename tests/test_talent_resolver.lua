local ns={}
for _,file in ipairs({"TalentData","TalentResolver"}) do
    assert(loadfile("addon/GearForge/"..file..".lua"))("GearForge",ns)
end
local classes,definitions=0,0
for class,data in pairs(ns.TalentData.classes) do
    classes=classes+1
    assert(#data.trees==3 and #data.sha256==64)
    for id,definition in pairs(data.definitions) do
        definitions=definitions+1
        for _,level in ipairs({1,10,46,60}) do
            local snapshot={character={class=class,level=level},talentStatus="ok",talents={}}
            if level>=10 then snapshot.talents[1]={definitionId=id,rank=definition.maxRank} end
            local result=ns.TalentResolver.inspect(snapshot)
            assert(result.mappingComplete and not result.combatComplete)
            assert(result.points==(level>=10 and definition.maxRank or 0))
            if level>=10 then assert(result.unresolved[1].field==definition.field) end
        end
    end
end
assert(classes==9 and definitions==ns.TalentData.count)
for class,data in pairs(ns.TalentData.classes) do
    local snapshot={character={class=class,level=60},talentStatus="ok",talents={}}
    assert(ns.TalentResolver.inspect(snapshot).specialization.status=="unspent")
    local chosen={}
    for id,definition in pairs(data.definitions) do
        if not chosen[definition.tree] then chosen[definition.tree]=id end
    end
    snapshot.talents={{definitionId=chosen[2],rank=1}}
    local detected=ns.TalentResolver.inspect(snapshot).specialization
    assert(detected.status=="dominant_tree" and detected.treeIndex==2 and detected.name==data.trees[2])
    snapshot.talents[2]={definitionId=chosen[1],rank=1}
    detected=ns.TalentResolver.inspect(snapshot).specialization
    assert(detected.status=="hybrid" and detected.treeIndex==nil and #detected.candidates==2)
    snapshot.talentStatus="partial"
    assert(ns.TalentResolver.inspect(snapshot).specialization.status=="unresolved")
end
local snapshot={character={class="MAGE",level=46},talentStatus="ok",talents={{definitionId=-1,rank=1}}}
assert(not ns.TalentResolver.inspect(snapshot).mappingComplete)
snapshot.talents={{definitionId=135309,rank=6}}
assert(not ns.TalentResolver.inspect(snapshot).mappingComplete)
snapshot.talents={{definitionId=135309,rank=1},{definitionId=135309,rank=1}}
assert(not ns.TalentResolver.inspect(snapshot).mappingComplete)
snapshot.talents={};snapshot.talentStatus="partial"
assert(not ns.TalentResolver.inspect(snapshot).mappingComplete)
print("native talent identity tests passed: "..classes.." classes, "..definitions.." definitions; effects not certified")