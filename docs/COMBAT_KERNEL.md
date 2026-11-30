# Native combat kernel (experimental)

The addon is the product. This kernel is pure Lua and contains no WoW API dependencies or class-specific code. It currently only accepts explicit synthetic test profiles, so no gameplay prediction is exposed.

Implemented and unit tested: stable time/priority/sequence event queue; casts, GCD and individual cooldowns; explicit cost/cooldown start-versus-completion timing; continuous synthetic resource pools; resource spending/waste accounting; direct damage/raw healing; hit and crit; replacement periodic effects; timed stacking auras; explicit hit/crit procs with internal cooldown and no recursive chains; seeded RNG; isolated profiles/iterations; per-action metrics; means, population deviation and sample standard error.

Additional tested contracts: fixed-interval channels, shared cooldowns visible to APL, explicit-rate mana five-second/tick regeneration, utility actions and direct spell/healing power auras. Not modeled: complete class/resource rules, level-dependent stat reconstruction, armor/resistance, weapon swings, travel time, ability charges, channel interruption, pet combat, effective healing/overheal, threat, mitigation, incoming damage, target death or full item/talent effects. Target count is a condition input, not multi-target damage. A synthetic healing total is raw healing, not effective HPS. No game gear ranking or parity claim is enabled.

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
- `kind="utility"` bypasses damage RNG/procs. An aura may carry `power={damage,healing,schoolMask}`; direct actions must expose `spellPowerCoefficient` and `schoolMask`. Periodic/channel profiles are rejected with power auras until snapshot rules exist.
- `talentSnapshot` is applied during preparation only to action inputs marked `modifierProvenance="base_without_talents"`. `TalentEffects` records applied and unresolved effects, preserves raw caller inputs and cannot certify combat. Re-preparing the output does not reapply talents. Damage modifiers scale the direct power coefficient as well as base damage.
- `upstreamAPL` accepts a structured table, not executable text. The strict importer supports cast actions, simple channels, flattened conditional groups and a subset of values. Unsupported fields, prepull, reaction time and interrupt conditions fail. Full Frost policy execution remains blocked.
- `ItemEffects.onUse(18820,level,instanceId)` returns the pinned base-catalog utility action and separate non-certifying coverage. Required level is checked; legality, item strings/variants, sets and enchants must be resolved before building a real profile. Other item IDs fail explicitly. No WoW equip/use API is called.
- Paired jobs require matching talent configuration, spell IDs/ranks and resource models, in addition to APL and context. They are still component comparisons, not a completed gear optimizer.
