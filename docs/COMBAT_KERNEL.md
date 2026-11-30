# Native combat kernel (experimental)

The addon is the product. This kernel is pure Lua and contains no WoW API dependencies or class-specific code. It currently only accepts explicit synthetic test profiles, so no gameplay prediction is exposed.

Implemented: priority actions, cast times, GCD, cooldowns, continuous resource regeneration, multiple resource pools, costs and unconditional gains, direct damage and raw healing, hit and crit rolls, seeded RNG, per-action metrics, iteration mean and population standard deviation. Jobs support bounded iteration batches for future scheduling in the UI; iteration cost is still bounded by an event limit, not a measured frame-time budget.

Not modeled: real game rules, level scaling, target armor/resistance, weapon swings, travel time, periodic effects, channels, auras, procs, pets, healing effective/overheal, threat, mitigation, incoming damage, conditional rotations or full item effects. No gear ranking is enabled. A healing total in a synthetic profile is raw healing, not effective HPS. No claim of parity with WoWSims.

Next milestones: versioned game data and mechanic contracts; verify level-dependent attributes and spell ranks across classes; implement shared effects and per-class mechanic modules; compare against upstream at level 60 and real-client observations below 60; only enable profiles that pass coverage gates. The external Go engine remains an optional verification reference, not a public addon dependency.

Run from repository root with Lua 5.1+:

    lua tests/test_combat_kernel.lua

The fixture is synthetic and not a player's character.

Paired performance comparison: PerformanceCompare.lua runs baseline and alternative with matching duration and action IDs, paired trial seeds, mean absolute/relative delta and standard error of paired differences. Synthetic-only; does not establish equivalence of real encounter or item legality. No tooltip results are enabled yet.
