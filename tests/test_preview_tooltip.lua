do
local ns={}
local hovered="item:18814::::::::60::::0"
local equipped="item:22403::::::::60::::0"
local captured=equipped
GetLocale=function() return "enUS" end
InCombatLockdown=function() return false end
UnitLevel=function() return 60 end
GetInventoryItemID=function() return equipped and tonumber(equipped:match("^item:(%d+)")) end
GetInventoryItemLink=function() return equipped end
GetItemInfo=function() return "Test item",nil,nil,78,60,nil,nil,nil,"INVTYPE_NECK" end
local callback,cleared,lines
GameTooltip={HookScript=function(self,event,handler)
        if event=="OnTooltipCleared" then cleared=handler else callback=handler end
    end,IsShown=function() return true end,
    GetName=function() end,GetItem=function() return "Test item",hovered end,Show=function() end,
    AddLine=function(self,label) lines[label]=true end,AddDoubleLine=function(self,label,value) lines[label]=value end}
for _,name in ipairs({"SpellMechanicData","ItemCatalog","EquipmentModel","DirectSpellData","SpellModel","PreviewProfile","PreviewTooltip",
    "MagicOutcome","TalentData","TalentResolver","TalentEffects","CharacterStats","RatingModel","FrostReference","SwapModel","DirectPreview",
    "EventQueue","ResourceModel","APL","CombatKernel","PerformanceCompare","SimulationRunner"}) do
    assert(loadfile("addon/GearForge/"..name..".lua"))("GearForge",ns)
end
ns.PreviewTooltip.refresh({character={level=60},equipped={{id=22403,slot=2,location="equipped",itemLevel=61,
    itemString=captured,modifierStatus="ok",enchantId=0,randomSuffixId=0}}})
assert(GearForgeSettings.mode=="off")
lines={}
callback(GameTooltip)
assert(lines["Spell power"]=="+25" and lines["Hit rating"]=="-10")
equipped=nil
lines={}
callback(GameTooltip)
assert(lines["Equipment changed; wait for the capture to refresh."] and not lines["Spell power"])
hovered="item:18820::::::::60::::0"
lines={}
callback(GameTooltip)
assert(lines["Unsupported item or set effect."] and not lines["Spell power"])
assert(lines["GearForge | Catalog item recognized"])
hovered="item:99999999::::::::60::::0"
lines={};callback(GameTooltip)
assert(lines["Item effects unverified."] and not lines["GearForge | Catalog item recognized"])
equipped=captured
hovered="|cff00ff00|Hitem:99999999:7:::::42::60::::2:11:12|h[Client fixture]|h|r"
GetItemStats=function(link)
    if link==hovered then return {ITEM_MOD_INTELLECT_SHORT=9} end
    if link==equipped then return {ITEM_MOD_INTELLECT_SHORT=2} end
end
lines={};callback(GameTooltip)
assert(lines["GearForge | Client-observed stats"] and lines["Intellect"]=="+7")
assert(lines["No DPS: Item effects unverified."] and not lines["DPS delta (95% CI)"])
equipped=nil
GetItemStats=nil
hovered="item:23125::::::::60::::0"
GetItemInfo=function() return "Test item",nil,nil,60,55,nil,nil,nil,"INVTYPE_NECK" end
ns.simulations=ns.SimulationRunner.new({clock=function() return 0 end})
local snapshot={character={class="MAGE",race="Human",level=60},equipped={},talentStatus="ok",talents={},
    spellbook={status="captured",schools={["3"]={power=70,critPct=5},["5"]={power=70,critPct=5}},
    resources={["0"]={maximum=5000}},stats={spellHitPct=0,spellHitModifier=0,spellHitRatingPct=0,hastePct=0},
    manaRegen={outOfCastingPerSecond=10,whileCastingPerSecond=0},entries={
        {id=10181,passive=false,castTimeMs=3000,costStatus="captured",costs={{type=0,cost=260}}},
        {id=10199,passive=false,castTimeMs=0,costStatus="captured",costs={{type=0,cost=340}}}}}}
ns.PreviewTooltip.refresh(snapshot)
local function drain()
    for step=1,1000 do ns.simulations:tick() end
end
lines={};callback(GameTooltip)
assert(lines["Spell power"]=="+22" and not lines["DPS delta (95% CI)"])
cleared();lines={};drain()
assert(not next(lines),"cleared tooltip received a stale result")
callback(GameTooltip);drain()
assert(lines["GearForge | Partial performance"] and lines["DPS delta (95% CI)"])
assert(lines["Frostbolt (DPS)"] and lines["Fire Blast (DPS)"] and lines["Simulated damage: current / alternate"])
assert(lines["Frostbolt (damage)"] and lines["Fire Blast (damage)"])
cleared();lines={};callback(GameTooltip)
assert(lines["DPS delta (95% CI)"],"repeated hover must use the finished result")
snapshot.equipped={{id=99999999,itemString="item:99999999::::::::60::::0",slot=3,location="equipped"}}
ns.PreviewTooltip.refresh(snapshot)
cleared();lines={};callback(GameTooltip);drain()
assert(lines["Spell power"]=="+22" and lines["No DPS: unverified equipped item (slot 3)"])
assert(not lines["DPS delta (95% CI)"])
snapshot.equipped={}
ns.PreviewTooltip.refresh(snapshot)
cleared();lines={}
hovered="item:18814::::::::60::::0"
GetItemInfo=function() return "Test item",nil,nil,78,60,nil,nil,nil,"INVTYPE_NECK" end
callback(GameTooltip);drain()
assert(lines["Intellect"]=="+7" and not lines["DPS delta (95% CI)"])
assert(lines["Observed intellect is missing or outside the verified mana curve."])
snapshot.spellbook.attributes={["4"]={effective=125}}
GetSpellCritChanceFromStat=function(index,value) assert(index==4);return value*.000168 end
ns.PreviewTooltip.refresh(snapshot)
cleared();lines={};callback(GameTooltip);drain()
assert(lines["Mana"]=="+105.00" and lines["Spell crit (pp)"]=="+0.12" and lines["DPS delta (95% CI)"])
GetSpellCritChanceFromStat=nil
local staff="item:1664::::::::48::::0"
local secondary="item:7685::::::::48::::0"
C_Container={GetContainerItemInfo=function(bag,slot)
    for _,entry in ipairs(snapshot.bags or {}) do
        if entry.bag==bag and entry.slot==slot then return {hyperlink=entry.itemString,itemID=entry.id} end
    end
end}
snapshot.character.level=48
snapshot.spellbook.entries[1].id=10179
snapshot.spellbook.entries[2].id=10197
GetSpellCritChanceFromStat=function(_,value) return value*.000168 end
snapshot.equipped={{id=1664,itemString=staff,equipLoc="INVTYPE_2HWEAPON",slot=16,location="equipped",
    itemLevel=41,modifierStatus="ok",enchantId=0,randomSuffixId=0}}
snapshot.bags={{id=7685,itemString=secondary,equipLoc="INVTYPE_HOLDABLE",slot=1,bag=0,location="bag",
    itemLevel=37,minLevel=32,modifierStatus="ok",enchantId=0,randomSuffixId=0,equippable=true,name="Fixture off-hand"}}
hovered="item:274998::::::::48::::0"
UnitLevel=function() return 48 end
GetInventoryItemLink=function(_,slot) return slot==16 and staff or nil end
GetInventoryItemID=function(_,slot) return slot==16 and staff and 1664 or nil end
GetItemInfo=function() return "Fixture weapon",nil,nil,45,40,nil,nil,nil,"INVTYPE_WEAPONMAINHAND" end
IsPlayerSpell=function(spell) return spell==1180 end
ns.PreviewTooltip.refresh(snapshot)
cleared();lines={};callback(GameTooltip)
assert(lines["Main hand"] and lines["With Fixture off-hand (off hand)"] and lines["Spell power"]=="+46")
drain()
assert(lines["Main hand | Frostbolt + Fire Blast"] and lines["With Fixture off-hand (off hand) | Frostbolt + Fire Blast"])
GetSpellCritChanceFromStat=nil
staff=nil
cleared();lines={};callback(GameTooltip)
assert(lines["Equipment changed; wait for the capture to refresh."] and not lines["Spell power"],
    "weapon tooltip must suppress stale equipped input")
staff="item:1664::::::::48::::0"
snapshot.bags={{id=274998,itemString=hovered,equipLoc="INVTYPE_WEAPONMAINHAND",slot=1,bag=0,location="bag",
    itemLevel=45,minLevel=40,modifierStatus="ok",enchantId=0,randomSuffixId=0,equippable=true,name="Fixture main hand"}}
hovered="item:11859::::::::48::::0"
local required=45
GetItemInfo=function() return "Fixture orb",nil,nil,45,required,nil,nil,nil,"INVTYPE_HOLDABLE" end
ns.PreviewTooltip.refresh(snapshot)
cleared();lines={};callback(GameTooltip)
assert(lines["With Fixture main hand (main hand)"] and lines["Spirit"]=="+8")
required=nil
cleared();lines={};callback(GameTooltip)
assert(lines["Required character level is unverified."] and not lines["Spirit"])
required=49
cleared();lines={};callback(GameTooltip)
assert(lines["Unsupported slot or level."] and not lines["Spirit"])
print("automatic catalog tooltip tests passed")
end

local ns={}
GetLocale=function() return "enUS" end
InCombatLockdown=function() return false end
UnitLevel=function() return 46 end
IsPlayerSpell=function() return true end
GetSpellBonusDamage=function() return 100 end
GetSpellHitModifier=function() return 0 end
GetSpellCritChance=function() return 0 end
UnitSpellHaste=function() return 30 end
CR_HIT_SPELL,CR_HASTE_SPELL=8,20
GetCombatRatingBonus=function(kind) return kind==CR_HIT_SPELL and 4 or 0 end
C_Spell={GetSpellInfo=function() return {castTime=2500} end}
GetInventoryItemLink=function(_,slot) return slot==1 and "item:1" or nil end
GetInventoryItemID=function(_,slot) return slot==1 and 1 or nil end
GetItemInfo=function(link) return link,nil,1,1,1,nil,nil,nil,"INVTYPE_HEAD" end
GetItemStats=function() return {} end
local handler,lines=nil,{}
GameTooltip={
    HookScript=function(_,_,callback) handler=callback end,
    GetName=function() return "FixtureTooltip" end,
    NumLines=function() return #lines end,
    GetItem=function() return "Candidate","item:2" end,
    AddLine=function(_,text)
        lines[#lines+1]=text
        _G["FixtureTooltipTextLeft"..#lines]={GetText=function() return text end}
    end,
    AddDoubleLine=function(self,left,right) self:AddLine(left..": "..right) end,
    Show=function() end,
}
for _,file in ipairs({"DirectSpellData","SpellModel","DirectPreview","MagicOutcome","RatingModel","SwapModel","PreviewProfile","PreviewTooltip"}) do
    assert(loadfile("addon/GearForge/"..file..".lua"))("GearForge",ns)
end
local tooltip=ns.PreviewTooltip
GearForgeSettings=nil
local enabled,initialMode=tooltip.refresh({bags={}})
assert(not enabled and initialMode=="off" and handler,"coverage must not opt in to the partial diagnostic")
handler(GameTooltip)
assert(#lines==2 and lines[2]==tooltip.performanceStatus())
lines={}
GearForgeSettings={targetOffset=2,customPreference=true}
tooltip.refresh({bags={}})
assert(GearForgeSettings.mode=="off" and GearForgeSettings.targetOffset==2 and GearForgeSettings.customPreference)
GearForgeSettings={mode="manual",spellId=10179,targetOffset=3,customPreference=true}
tooltip.disable();tooltip.enableAuto()
assert(GearForgeSettings.mode=="auto" and GearForgeSettings.spellId==nil)
assert(GearForgeSettings.targetOffset==3 and GearForgeSettings.customPreference)
assert(tooltip.install() and handler)
tooltip.spell={id=10179,name="Fixture spell",school=5};tooltip.mode="auto"
GearForgeSettings.targetOffset=0
local observedHit,observedHaste
local compare=ns.MagicOutcome.compare
ns.MagicOutcome.compare=function(result,level,target,hit,...)
    observedHit=hit
    return compare(result,level,target,hit,...)
end
handler(GameTooltip)
assert(observedHit==4,"equipped spell hit rating must be included")
assert(#lines>0)
local count=#lines
handler(GameTooltip);assert(#lines==count,"duplicate tooltip lines")
lines={}
GetCombatRatingBonus=function() return nil end
handler(GameTooltip);assert(#lines==0,"missing hit API must not fabricate hit")
GetCombatRatingBonus=function(kind) return kind==CR_HIT_SPELL and 4 or 0 end
GetItemStats=function(link) return link=="item:2" and {ITEM_MOD_HASTE_RATING_SHORT=100} or {} end
local castAfter=ns.RatingModel.castAfter
ns.RatingModel.castAfter=function(cast,rating,delta)
    observedHaste=rating
    return castAfter(cast,rating,delta)
end
handler(GameTooltip)
assert(observedHaste==0 and #lines>0,"haste projection must exclude multiplicative buffs")
lines={}
GetInventoryItemLink=function() error("API not ready") end
handler(GameTooltip);assert(#lines==0,"inventory failure must not be treated as empty equipment")
lines={};tooltip.invalidate();handler(GameTooltip);assert(#lines==0)
tooltip.mode="unsupported";handler(GameTooltip)
assert(#lines==2 and lines[2]==tooltip.performanceStatus())
local invalidations=0
ns.simulations={invalidate=function() invalidations=invalidations+1 end}
tooltip.cycleTarget();tooltip.invalidate();tooltip.disable()
assert(invalidations==3)
handler=nil;tooltip.installed=false;GearForgeSettings.mode="auto"
ns.SpellModel.known=function() return {} end
local supported,mode=tooltip.refresh({bags={}})
assert(not supported and mode=="unsupported" and handler,"unsupported characters still need a coverage hook")
print("native tooltip adapter tests passed")