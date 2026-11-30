# Native combat kernel (experimental)

The addon is the product. This kernel is pure Lua and contains no WoW API dependencies or class-specific code. It currently only accepts explicit synthetic test profiles, so no gameplay prediction is exposed.

Implemented and unit tested: stable time/priority/sequence event queue; casts, GCD and individual cooldowns; explicit cost/cooldown start-versus-completion timing; continuous synthetic resource pools; resource spending/waste accounting; direct damage/raw healing; hit and crit; replacement periodic effects; timed stacking auras; explicit hit/crit procs with internal cooldown and no recursive chains; seeded RNG; isolated profiles/iterations; per-action metrics; means, population deviation and sample standard error.

Additional tested contracts include fixed-interval channels with limited interruption, shared cooldowns, sequential charges, fixed weapon swings, direct projectile travel, and explicit-rate mana five-second/tick regeneration. Not modeled: complete class/resource rules, level-dependent stat reconstruction, armor/resistance, pet combat, effective healing/overheal, threat, general mitigation, target death or full item/talent effects. Target count is a condition input, not multi-target damage. A synthetic healing total is raw healing, not effective HPS. No game gear ranking is enabled.

Next milestones: versioned game data and mechanic contracts; verify level-dependent attributes and spell ranks across classes; implement shared effects and per-class mechanic modules; compare against upstream at level 60 and real-client observations below 60; only enable profiles that pass coverage gates. The external Go engine remains an optional verification reference, not a public addon dependency.

Run from repository root with Lua 5.1 (or the development runner):

    lua tests/test_combat_kernel.lua

The fixture is synthetic and not a player's character.

Paired performance comparison: PerformanceCompare.lua runs baseline and alternative with matching duration and action IDs, paired trial seeds, mean absolute/relative delta and standard error of paired differences. Synthetic-only; does not establish equivalence of real encounter or item legality. No tooltip results are enabled yet.

## Incremental Contract

`newTrial(profile, seed)` and both job types expose `stepEvents(1..1000)`, `cancel()` and `result()`. Results are unavailable before completion or after cancellation. Legacy `step(1..25)` runs whole iterations and is for offline tests, not tooltip handlers. Maximum 20,000 dispatched events per trial; pathological inputs fail explicitly. All time is integral milliseconds. No new cast starts at encounter end; a completion or tick exactly at the boundary counts. Stable equal-time priorities: periodic/channel tick/expiry 3, completion/proc 2, mana tick/channel end 1, decision 0. This adapts upstream priority principles, not every upstream timing detail.

Each job trial uses a separately derived Park-Miller seed. Paired arms use the same seed; streams can diverge when action sequences differ. This is common-seed pairing, not event-keyed common random numbers. Identical arms produce zero paired delta and zero delta standard error.

APL is a bounded structured AST, not executable Lua: comparisons `eq/ne/gt/gte/lt/lte`, `and/or/not`, `known`; values for resources/percent, cooldown milliseconds, aura milliseconds/stacks, elapsed/remaining time and target count. Resource/time thresholds determine wake events. Unknown operators, IDs and excessive recursion are rejected. Without APL the old priority order is retained only for synthetic compatibility. No automatic real rotation is selected by this engine.

`SimulationRunner` coalesces identical jobs, caps pending requests (8), listeners (32/job) and cached results (16 LRU), copies delivered results, and keys all profile/context/iteration/seed inputs plus engine contract version. Input key size and depth are bounded. Default `tick()` dispatches at most 100 events with a 2 ms cooperative clock budget. Clock checks occur between events: one event, result copy or consumer callback may exceed the budget. OnUpdate calls it only when work exists; no synthetic results are submitted to the player UI. Equipment, bags, talents, skills, level, player aura/stat events, combat transitions, target configuration and logout invalidate affected runtime work. No long-lived cache survives reload.

Healing, auras, procs and resource gains are explicit test inputs, not inferred Forever formulas. Real profiles require separate versioned mechanic validation and must preserve full character/encounter context across variants.

## Sourced Component Contracts

- `ResourceModel`: `continuous` keeps synthetic `regenPerSecond`; `none` accepts explicit event gains only. `mana_five_second` requires `castingPerSecond` and `idlePerSecond`, credits on 100 ms ticks, activates suppression only on positive spending, and extends it through a paid channel. No level-dependent rate is invented. Results expose generated/spent/wasted/current amounts for conservation checks.
- `channel={intervalMs,ticks,min,max,hit,crit,critMultiplier}` requires zero cast time and payment at start. Channel length blocks subsequent actions; final partial encounters keep only completed ticks. This is not channel interruption or a full Arcane Missiles implementation.
- `sharedCooldown={id,durationMs}` uses the action's cooldown timing; readiness and APL cooldown values both include it.
- `kind="utility"` bypasses damage RNG/procs. An aura may carry `power={damage,healing,schoolMask}`. Affected components require explicit coefficients and schools; ticks also require `powerTiming="dynamic"` or `"application"` to sample temporary power at each tick or at application.
- A direct projectile rolls its outcome at cast completion and credits damage only on impact. Hit and crit procs default to `phase="impact"`. A direct spell can opt into `phase="castResult"` to trigger from the landed roll even when the projectile is still in flight; this does not implement Frost-specific charge or stack rules.
- Bounded prepull casts share the regular GCD, mana, cooldown and completion paths. The upstream importer accepts the static timing expressions used by the Frost opening, evaluated after talent application. Prepull damage may first land at zero; negative-time proc chains, overlapping casts and prepull channels are rejected.
- `charges={max,initial,rechargeMs}` recharges serially; `consumeAura={id,stacks,timing}` consumes at `start` or `completion`. `energy_ticks` credits one energy every 100 ms at a fixed phase, independently of mana suppression.
- `meleeWhite={front,miss,dodge,parry,glance,block,glanceMin,glanceMax,blockValue}` uses one ordered outcome roll, with `crit` as a table probability and `hit=1`. Inputs are explicit synthetic probabilities and damage values; the kernel does not derive weapon or armor stats. Rear attacks omit parry and block.
- `autoSwing={firstMs,intervalMs}` schedules a triggered white attack independently of casts unless a hardcast specifies `resetsSwing=true`. No haste changes or interrupted-cast resets. `weapon={hand,baseSpeedMs,attackPower}` adds AP scaling and off-hand damage reduction; optional `weapon.rage={multiplier,offHandMultiplier,twoHand}` credits landed swings.
- `incomingRage` schedules resolved damage events into an event-only rage pool. Its three kinds select pre-armor white damage, pre-armor periodic or magic damage, or physical special post-outcome damage. Misses and full blocks grant zero.
- `meleeSpecial={front,miss,dodge,parry,block,blockValue}` uses separate crit and avoidance rolls. A blocked critical hit applies the crit multiplier before reduction. `combo={generate=points}` or `combo={spend=true}` changes an event-only single-target combo pool on a landed instant action. `refundOnMiss={energy=fraction}` or `{rage=fraction}` credits a fraction of the paid cost; actual refunds are included in `generated` and reported separately as `refunded`.
- `talentSnapshot` is applied during preparation only to action inputs marked `modifierProvenance="base_without_talents"`. `TalentEffects` records applied and unresolved effects, preserves raw caller inputs and cannot certify combat. Re-preparing the output does not reapply talents. Damage modifiers scale the direct power coefficient as well as base damage.
- `upstreamAPL` accepts a structured table, not executable text. It supports casts, channels, flattened conditional groups and a subset of values. Supported `interruptIf` conditions are evaluated after eligible ticks; recasting the same channel requires `allowRecast`. Prepull, reaction time and the full Frost policy remain unsupported.
- `ItemEffects.onUse(18820,level,instanceId)` returns the pinned base-catalog utility action and separate non-certifying coverage. Required level is checked; legality, item strings/variants, sets and enchants must be resolved before building a real profile. Other item IDs fail explicitly. No WoW equip/use API is called.
- Paired jobs require matching talent configuration, spell IDs/ranks and resource models, in addition to APL and context. They are still component comparisons, not a completed gear optimizer.
