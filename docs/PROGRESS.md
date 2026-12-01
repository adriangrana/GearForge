# Progress

## Hybrid Equipment Resolution (0.1.24-experimental)

Capture and item hover query the full instance link through modern or legacy client APIs. The pinned WoWSims index remains the source for known effects and the conservative static simulation path. An uncatalogued, crafted, enchanted or variant item with readable client stats can show a hypothetical attribute delta, including jewelry slots and compatible hand combinations. Client and catalog stats are never added together. Effects, legality and simulation coverage are separate from stat availability.

`/gearforge diagnose` scans all equipped and bag positions out of combat without writing SavedVariables. It reports API availability and actual response source, full item payload, enchant and suffix fields, catalog/effect evidence and blockers. For modified links, it can also identify which raw attributes differ from a base API query. Equal responses do not prove modifier coverage. Live validation in Forever is pending.

## Complete Equipment Index (0.1.23-experimental)

The [generated coverage report](EQUIPMENT_CATALOG_COVERAGE.md) accounts for all 7,423 pinned item IDs, independently of equip requirements and effect implementation. Jademoon Orb was excluded because its source record omits the required character level. Static records with the same omission can now use a verified client requirement; absent or excessive levels still block. Unsupported effects and restrictions do not erase item identity.

## Leveling Equipment (0.1.22-experimental)

In Forever 0.1.21, the Shadowlight Athame showed the generic unavailable message. Its pinned record was excluded by the cloth/neck-only generator. The revised generator imports checked static hand items generally; the automatic tooltip resolves the hovered item alone and with compatible bag partners, checks both equipped slots and reports specific rejection reasons. The four displayed options can reuse the cooperative paired runner where their partial Mage profile and projected inputs qualify.

Primary-stat estimates now expose base dependencies for all nine classes, the pinned Human spirit and Gnome mana modifiers, and the client's character-specific intellect-to-crit conversion when available. They are not a full reconstruction of effective stats, an equip action, or a full DPS recommendation.

## Automatic Partial Performance (0.1.21-experimental)

Forever integration report: the level-48 Scourge Mage completed the partial Frostbolt trial with no talent blockers and six casts in 15 seconds. This verifies client integration and observed cast count, not damage accuracy. The diagnostic window is unchanged in this release.

Normal item hover can now compare observed and projected stats for a supported static single-slot swap. It runs 96 paired trials in the cooperative runner and shows damage, DPS by ability and the paired 95% delta interval. When Fire Blast is supported it takes priority when ready and affordable; otherwise the tooltip identifies the Frostbolt-only result. The interval quantifies sampling error, not model accuracy. A changed unsupported stat or item effect gives no performance number. See [limitations](KNOWN_LIMITATIONS.md).

## Native Leveling Foundation (0.1.20-experimental)

The talent inventory now classifies all available source rows or marks them for specific logic, independently of implementation. The fixed Frostbolt trial explains Arctic Reach and Permafrost relevance using geometry and Chill semantics rather than treating learned talents as universally required. Unsupported relevant rows still block. Automatic item hover remains a static catalog comparison; no new performance claims were enabled.

Second Forever report: Winter's Chill was rejected by the captured Frostbolt profile. It now shares Winter's Chill, Fingers of Frost and Clearcasting action bindings with the Frost reference, resolves Shatter and the root-immune Frostbite interaction, and reports all unresolved talent names together. The level matrix exercises ranks and talent combinations with the same kernel at levels 4, 10, 20, 30, 40, 50 and 60 across four races. Level 1 checks spell priority and the absence of an unlearned Frostbolt, not a Frostbolt trial.

First reported Forever run: a level-48 Scourge Mage correctly resolved Frostbolt 10179 and Fireball 10149, but showed a stale window title and rejected Ice Barrier. Runtime titles and export metadata now use the TOC version. The shared talent resolver distinguishes effects outside the partial encounter, observed values, applied modifiers and unresolved effects.

Normal item hover compares pinned catalog attributes for supported single slots without enabling the spell benchmark. `/gearforge leveling` shows starter priorities for five caster classes and a bounded Frostbolt trial for Mage when observed stats and learned rank are usable. The trial is partial; it has no race allowlist and uses no level-60 starting stats. `/gearforge lab` opens the separate level-60 validation control.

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

APL.fromUpstream translates a strict subset of structured priority/group/condition inputs, including seconds-to-milliseconds conversion. Unknown actions and unsupported reaction reads reject the rotation. The pinned full Frost APL is not executable in Lua yet. ItemEffects builds the catalog-base on-use action for Talisman of Ephemeral Power (18820): generated 15-second buff, 90-second own cooldown and 15-second shared category lock. Coefficient/talent interaction is tested; item variants and equip legality remain unimplemented. No real capture is relabeled synthetic to produce player numbers.

The partial tooltip diagnostic is opt-in for new settings. Existing explicit auto/manual/off preferences and unrelated settings survive. Commands and the native toggle still activate it; it remains separate from the new mechanics.

## Continuation

Current checkpoint after `c29aaa5`: ticks can read temporary power dynamically or snapshot it at application; spell charges recharge sequentially, actions can consume aura stacks, and translated channel interruptions are evaluated after eligible ticks. Stale channel events cannot affect a recast. The pinned Warlock Improved Corruption and Shadow Mastery handlers now use the same talent resolver as Mage, including periodic power coefficients. The kernel supports base energy credits (1 per 100 ms) and a single-roll white melee outcome table with explicit probabilities, range and block values. Paired comparisons preserve the attack model and position.

Completed reliability fixes: queued profile isolation; partial capture preservation; inventory/bag API failure detection; hit rating inclusion; multiplicative haste projection; settings preservation; malformed companion record rejection; unknown header modifier rejection; licensed TOC-versioned ZIP. All pass focused tests.

M0 regression after fixes: 38 Python tests and 13 Lua scripts passed before the subsequent engine/data work. Final regression results are recorded in VALIDATION_REPORT.md.

Fixed auto-swing clocks now run independently of the APL. Explicit weapon inputs add base-speed attack power scaling, off-hand damage reduction and normalized outgoing rage on landed hits. None of these inputs are inferred from capture yet.

Hardcasts marked `resetsSwing` now restart both clocks. The kernel supports explicit melee-special outcome tables, normalized incoming rage from resolved damage events, single-target combo builders/finishers and explicit miss refunds. The APL importer reads energy, rage and current-target combo points. Priest Shadow Focus now applies its pinned mask, and SpellModel can select the highest active learned ID from an explicit ordered ladder and complete book without altering APL references.

Single-target APL policies can query periodic activity and remaining time, waking at a refresh threshold without polling. A refresh replaces the previous tick instance. Explicit target selectors remain unsupported.

The first Frost vertical starts with `FrostReference`: a synthetic single-action profile from ranked Frostbolt, supported static talents, explicit pre-talent stats, mana payment at cast completion and projectile damage at impact. The pinned WoWSims CLI matches Frostbolt action damage at level 60 for baseline, injected spell power and one static neck item; the native side takes explicit power and does not resolve equipment. The level-4 fixture verifies rank, cost and cast time, not live parity.

The original 16 single-target Frost cases run in Lua and against the pinned CLI using the same APL file and capture-shaped fixtures. Lua resolves seven static items across six slots and builds level-60 Human and Gnome Mage diagnostic profiles, plus a bounded Dwarf stat reference for humanoid targets outside the original APL. Base, race, gear, talents and buffs remain separate. See [validation](VALIDATION_REPORT.md) for the matrices and their scope.

The original opener uses timed Blink, launch-distance travel, and Ice Barrier/Frigid Power for a target that deals no damage. The policy includes Evocation, four configured mana gems, Arcane Meditation, Clearcasting and Arcane Subtlety piercing. Read Leyline is unavailable to Human. A separate three-target matrix exercises the original AoE group with fixed colocated bosses, Blizzard channels, and per-target Winter's Chill consumption. Clearcasting attempts are limited to one eligible roll per spell and timestamp. Neither matrix certifies client DPS or qualifies for the automatic tooltip.

Pending independent blocks: legal equipment resolver/optimizer, game stat dependencies, weapon/pet/healing/mitigation models, real APL/rank selection, class profiles, complete effect datasets. External evidence gates: real Forever API/visual/frame-budget validation, low-level observations, and equivalent level-60 upstream parity. These gates do not imply the independent blocks are complete.

No push, publication, game installation or live-client validation performed. No milestone implies production readiness.

## Saved Handoff

0.1.19-experimental adds an explicit Frostbolt Lab button to the gear window. Paired 95% delta intervals, elapsed time, cache hits, cancellation and rejection reasons are visible. Only equivalent tested Frostbolt stat vectors can receive a control verdict; automatic character DPS remains unimplemented. See [client procedure](FOREVER_EXPERIMENT.md) and [validation](VALIDATION_REPORT.md). Stat lookup uses exact class, level and race records; missing source rows are not interpolated.

The pinned catalog now generates 319 static records for ten single slots, replacing the seven-ID allowlist. It separates set and special-effect records; unsupported effects block the capture-based performance comparison. Dual slots, weapons, restrictions and unsupported attributes remain outside this import. `CharacterStats` owns the level-60 Human/Gnome/Dwarf derivation, sourced from the pinned `sim/core/base_stats.go`, `racials.go` and `mana.go`; it rejects missing race/level inputs instead of using level-60 defaults. The single-target residual check now isolates cast-count differences (see [validation](VALIDATION_REPORT.md)). M7 remains incomplete: the tooltip and gear window show an explicit no-validated-profile status, not certified DPS.

Latest tests: 47 Python methods with the optional CLI regression enabled and 21 Lua scripts, all pass. All addon modules syntax-load with Lua 5.1. Development ZIP path: dist/GearForge-0.1.18-alpha.zip, ignored by Git. Source talent JSON, the pinned upstream checkout and the verified CLI live only in ignored .gearforge/. Requirements-dev pins Lupa 2.6; the player package does not contain it.

Focused continuation command: `python scripts/test_lua.py tests/test_resource_model.lua tests/test_talent_effects.lua tests/test_combat_kernel.lua tests/test_apl.lua`. Follow the independent work and evidence gates; do not restart the audit or relabel this checkpoint as a finished simulator. No character name is part of the engine/profile rules.