local ns={}
for _,file in ipairs({"ResourceModel","EventQueue","APL","CombatKernel"}) do
    assert(loadfile("addon/GearForge/"..file..".lua"))("GearForge",ns)
end
local pool={model="mana_five_second",max=100,initial=100,castingPerSecond=2,idlePerSecond=10}
local manager=ns.ResourceModel.new({mana=pool})
manager:spend("mana",50)
manager:advance(3000);manager:tick();assert(manager.values.mana==56)
manager:advance(6000);manager:tick();assert(manager.values.mana==70)
assert(manager:availableAt("mana",75)==6500)
manager:spend("mana",0)
manager:advance(6500);manager:tick();assert(manager.values.mana==75,"zero cost must not refresh five-second rule")
manager:spend("mana",50,14500)
manager:advance(13500);manager:tick();assert(manager.values.mana==39,"paid channels suppress regeneration beyond five seconds")
manager:advance(15000);manager:tick();assert(manager.values.mana==46)
local action={id="spell",kind="damage",castMs=1000,gcdMs=1000,cooldownMs=0,min=100,max=100,
    hit=1,crit=0,critMultiplier=1.5,costs={mana=10},gains={},costTiming="completion"}
local profile={source="synthetic",durationMs=10000,resources={mana={model="mana_five_second",max=10,initial=10,
    castingPerSecond=0,idlePerSecond=10}},actions={action}}
local result=ns.CombatKernel.simulate(profile,1)
assert(result.actions.spell.casts==2 and result.resources.mana==0)
assert(result.spent.mana==20)
assert(math.abs(10+result.generated.mana-result.spent.mana-result.wasted.mana-result.resources.mana)<1e-7)
local eventOnly=ns.ResourceModel.new({rage={model="none",max=100,initial=0}})
eventOnly:advance(60000);assert(eventOnly.values.rage==0)
eventOnly:gain("rage",20);eventOnly:spend("rage",10);assert(eventOnly.values.rage==10)
assert(eventOnly:availableAt("rage",11)==math.huge)
assert(not pcall(ns.ResourceModel.validate,{model="mana_five_second",max=100,initial=0,regenPerSecond=10}))
action.castMs=0;action.costTiming="start";action.cooldownMs=20000;action.costs.mana=50
action.min=0;action.max=0
action.channel={intervalMs=1000,ticks=8,min=10,max=10,hit=1,crit=0,critMultiplier=1.5}
profile.resources.mana={model="mana_five_second",max=100,initial=100,castingPerSecond=2,idlePerSecond=10}
local channeled=ns.CombatKernel.simulate(profile,1)
assert(channeled.actions.spell.casts==1 and channeled.actions.spell.ticks==8)
assert(math.abs(channeled.resources.mana-86)<1e-7,"paid channel suppression must last through its final tick")
local sliced=ns.CombatKernel.newTrial(profile,1)
while not sliced:stepEvents(1) do end
assert(sliced:result().resources.mana==channeled.resources.mana)
profile.durationMs=250
profile.resources.mana.initial=0
action.costs.mana=1;action.channel=nil;action.cooldownMs=0;action.gcdMs=1000
local rounded=ns.CombatKernel.simulate(profile,1)
assert(rounded.actions.spell.casts==1 and math.abs(rounded.resources.mana-.2)<1e-7,"mana is credited on ticks, not fractional encounter endpoints")
profile.resources={energy={model="energy_ticks",max=100,initial=0}}
action.costs={energy=2}
local energy=ns.CombatKernel.simulate(profile,1)
assert(energy.actions.spell.casts==1 and energy.resources.energy==0 and energy.generated.energy==2)
profile.durationMs=199
assert(not ns.CombatKernel.simulate(profile,1).actions.spell,"energy cannot be spent before its credit tick")
print("resource timing and mana suppression tests passed")