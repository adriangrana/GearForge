local _,ns=...
local M={}
ns.ItemEffects=M
function M.onUse(itemId,level,instanceId)
    local data=ns.SpellMechanicData.items[itemId]
    if not data then return nil,"item_effect_unimplemented" end
    if type(level)~="number" or level~=math.floor(level) or level<data.requiredLevel or level>60 then
        return nil,"item_level_requirement"
    end
    if type(instanceId)~="string" or instanceId=="" or #instanceId>256 then return nil,"missing_item_instance" end
    local effect=data.effect
    local stats=effect.scalingOptions["0"].stats
    for stat in pairs(stats) do
        if stat~="4" and stat~="5" then return nil,"item_stat_effect_unimplemented" end
    end
    local id="item:"..instanceId
    return {id=id,itemId=itemId,instanceId=instanceId,kind="utility",castMs=0,gcdMs=0,
        cooldownMs=effect.onUse.cooldownMs,min=0,max=0,hit=1,crit=0,critMultiplier=1,
        costs={},gains={},sharedCooldown={id="item-category:"..effect.onUse.categoryId,durationMs=effect.onUse.categoryCooldownMs},
        aura={id=id..":aura",spellId=effect.buffId,durationMs=effect.effectDurationMs,stacks=1,maxStacks=1,
            power={damage=stats["5"] or 0,healing=stats["4"] or 0,schoolMask=126}}},
        {revision=ns.SpellMechanicData.revision,effectComplete=true,combatComplete=false,legalityComplete=false,
            scope="catalog_base_on_use_only"}
end