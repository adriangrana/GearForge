# Progress

## Audit Baseline (2026-11-30)

- Initial HEAD: b469d16146fb1de37955dad1226eb559b3fe0384; clean worktree. Runtime version 0.1.17-alpha, Interface 16001, snapshot schema 2.
- All 67 tracked files inspected, generated databases inspected for schema/provenance. No private snapshots read or game files modified.
- Verified configured upstream reference: WoWSims Forever v1.0.19, commit 933a712647a31ac12184a430ad664a904ec385f6. Client 1.60.1/build 71139 is historical evidence, not a new live observation.
- Existing Python: 34 tests pass. Existing Lua: 11 scripts pass with Lupa 2.6 Lua 5.1 on Windows.
- Confirmed queued CombatKernel jobs used mutable caller profiles. Fixed by snapshotting validated profiles; regression passes.
- Added repeatable Lua runner and Windows/Linux CI definition. CI remote execution has not been observed.

## Active Work

Working version 0.1.18-alpha; schema remains 2. Full game DPS remains disabled. Implemented/tested stable EventQueue, event-sliced trials, typed conditional APL, replacement periodics, timed stacking auras, bounded explicit procs, resource accounting, isolated paired jobs and native cooperative runner/cache/invalidation. No synthetic job is submitted as player DPS.

Generated 467 native talent definitions from nine pinned upstream trees; all existing IDs/ranges match and `--check` reproduces output. Spellbook capture records current resources and base/effective attribute provenance. TalentResolver now infers dominant tree, tied hybrid or unspent points for all nine classes; incomplete captures remain unresolved. This is point-distribution inference, not validated build legality or rotation selection.

Implemented the next shared-engine slice: channels, shared cooldowns visible to APL, utility actions without damage RNG, temporary spell/healing power auras, and mana credited every 100 ms with positive-cost five-second suppression and paid-channel extension. Mana rates are explicit inputs, not level-60 stat assumptions. Event-only resources are distinct from synthetic continuous pools; actual rage/energy rules are not implied.

SpellMechanicData is generated from the pinned spell blob and verified item catalog. It preserves masks, talent rank curves and raw multi-pool costs. TalentEffects applies supported static effects from 15 mage talent handlers to explicit unmodified action inputs; unknown talent/effect parts remain listed. Tests cover Ice Shards bonus-only crit scaling, cast reduction, school/class masks, non-linear damage curves, multiplicative damage, mana cost, hit/crit and no double application. Partial handlers do not certify a character.

APL.fromUpstream translates a strict subset of structured priority/group/condition inputs, including seconds-to-milliseconds conversion. Unknown actions, reaction time, prepull and channel interrupts reject the rotation. The pinned full Frost APL is not executable yet. ItemEffects builds the catalog-base on-use action for Talisman of Ephemeral Power (18820): generated 15-second buff, 90-second own cooldown and 15-second shared category lock. Coefficient/talent interaction is tested; item variants and equip legality remain unimplemented. No real capture is relabeled synthetic to produce player numbers.

The partial tooltip diagnostic is opt-in for new settings. Existing explicit auto/manual/off preferences and unrelated settings survive. Commands and the native toggle still activate it; it remains separate from the new mechanics.

## Continuation

Completed reliability fixes: queued profile isolation; partial capture preservation; inventory/bag API failure detection; hit rating inclusion; multiplicative haste projection; settings preservation; malformed companion record rejection; unknown header modifier rejection; licensed TOC-versioned ZIP. All pass focused tests.

M0 regression after fixes: 38 Python tests and 13 Lua scripts passed before the subsequent engine/data work. Final regression results are recorded in VALIDATION_REPORT.md.

Next executable slice: complete periodic/channel snapshot rules for temporary power, then spell/aura charges and channel interruption required by the pinned class policies. Extend sourced talent/proc/item handlers through those contracts, build learned-rank profiles and validate them against upstream. Keep client-effective stats separate to avoid double application. Do not wire numeric game jobs until a profile's complete mechanics, gear legality and APL are verified.

Pending independent blocks: legal equipment resolver/optimizer, game stat dependencies, weapon/pet/healing/mitigation models, real APL/rank selection, class profiles, complete effect datasets. External evidence gates: real Forever API/visual/frame-budget validation, low-level observations, and equivalent level-60 upstream parity. These gates do not imply the independent blocks are complete.

No push, publication, game installation or live-client validation performed. No milestone implies production readiness.

## Saved Handoff

Local changes remain uncommitted on main; initial worktree was clean. Latest tests: 42 Python methods and 20 Lua scripts, all pass. All addon modules syntax-load with Lua 5.1. Development ZIP path: dist/GearForge-0.1.18-alpha.zip, ignored by Git. Source talent JSON and the pinned upstream reference checkout live only in ignored .gearforge/. Requirements-dev pins Lupa 2.6; the player package does not contain it.

Focused continuation command: `python scripts/test_lua.py tests/test_resource_model.lua tests/test_talent_effects.lua tests/test_combat_kernel.lua tests/test_apl.lua`. Follow the independent work and evidence gates; do not restart the audit or relabel this checkpoint as a finished simulator. No character name is part of the engine/profile rules.