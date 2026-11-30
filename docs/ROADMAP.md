# GearForge roadmap

- P0: Forever 16001 client capture, JSON contract, package, CLI comparison scaffold.
- P0 acceptance: login, /gearforge, equipment/bag completeness, active talents, /reload persistence and no Lua errors on a real client.
- P1: map game inventory slots and item-link modifiers to the upstream EquipmentSpec, talent definitions to upstream tree order, validate level and supported spells. Pin upstream release and verify a known Mage fixture against it.
- P2: automatically import SavedVariables without executing Lua; enumerate legal combinations, enforce class/level, unique items, paired rings/trinkets and two-hand/off-hand rules. Compare baseline and alternatives in the same encounter, buffs, rotation, iterations and seed; reject unsupported items/levels.
- P3: local dashboard with Top Gear, Quick Sim and explicit uncertainty; Windows integration and automatic file watching.
- P4: CurseForge packaging and release review after real client tests. No API keys in the repo.
- Future: quest/loot upgrades, leveling-focused encounter profiles, in-game cached recommendations only if compatible with addon rules.

No CierzoAI dependency. No automatic gear changes, combat actions, game memory access, or transmission of personal data. Never present a static score as simulated DPS.

## P0 findings from the first live test

Client 1.60.1, build 71139, interface 16001: addon loaded, 16 occupied equipment slots, 61 bag entries, trait capture reports ok. No full correctness claim yet. Schema v1 copied hyperlinks as display labels. Schema v2 exports plain item payload, explicit modifier IDs and available item stats/metadata. Validate with a random-suffix item. Upstream CharacterLevel is fixed at 60; lower-level DPS integration is blocked until a level-aware engine is validated. Do not commit personal snapshots.

Schema v2 live capture confirmed for 77 items; an enchant ID is populated and item stats are available. Modern bonus fields can represent suffixes independently of classic randomSuffixId. v0.1.2 adds static Mage weapon comparison (not combat simulation), pending client validation.


## Live validation and companion preview

v0.1.2-alpha: player screenshots confirm the Mage weapon comparison, status and export commands work for the tested inventory. Local companion preview reads schema v2 SavedVariables without executing Lua; multiple characters and polling are supported. Actual on-disk format and runtime need verification on the user's Windows client. No lower-level DPS model has been validated yet.


Companion preview live screenshot confirms automatic SavedVariables discovery and comparison for the tested character. P1 leveling research: upstream Frostbolt combat code registers only trainer rank 10 and book rank 11, and core fixes character level at 60. v0.1.3 captures actual learned Frostbolt ranks and effective player stats to support a separately validated leveling model. No simulated DPS yet.


## Universal scope correction

The Mage is a validation fixture, not a product constraint. Generic spellbook capture and a configurable UI preview supersede the spell-specific engine plan. Neither lower-level nor max-level combat simulation is certified. Companion v0.1.4 UI is a draft configuration and static-results view, not an executable simulation. See SIMULATION_ARCHITECTURE.md.


v0.1.4 live client: general spellbook capture reports 124 entries on the tested Mage (including multiple ranks and passive spells). Other classes, pet abilities and flyouts remain unverified. Structural candidate enumeration now covers combat slots without a class-specific filter and bounds work; it rejects reusing a physical bag instance and ordinary two-hand/offhand conflicts. Full equip legality and simulation remain blocked. No personal snapshot committed.


User-reported test run after candidate enumeration: 10 tests passed (0.054 s). New engine bridge pins WoWSims Forever v1.0.19, supports only explicit level-60 individual APL requests and identical non-equipment comparison context. Real CLI validation, snapshot conversion and level-aware mechanics remain pending.

User reports all 16 automated tests passed (0.041 s). Added a real-executable smoke fixture using official upstream level-60 presets, with identical settings and only the head slot changed. Execution remains pending.

Real CLI smoke test reported successful by user: 100 iterations each, seed 12345, baseline 620.988494 DPS, no head 577.211321 DPS. This establishes transport and metric extraction, not parity. Added pinned talent definition/rank mapping for nine classes, race identity and canonical 17-slot equipment layout; raw item instances preserved until modifier mapping is verified. Normalization is not executable simulation input.

User reports 20/20 tests passed (0.039 s). Added verified local upstream catalog acquisition and conservative item mapping audit. Modern bonus-list suffixes are accepted only when listed for the item in the pinned catalog; unrecognized extra modifiers and scaling differences block translation. Live catalog download and real snapshot audit pending. Seven additional tests authored, not run.

Live catalog verified: 7423 items, 269 suffixes, 215 enchant effect IDs. Two readable snapshots rejected by the previous audit's coupled talent validation. Root cause not yet proven: logout recapture can potentially replace in-world data with incomplete traits. v0.1.5 avoids teardown recapture, adds trait failure diagnostics and decouples item audit from identity. Two regression tests added, not run.

Live audit recovered Mage talent string; Warrior snapshot remains empty. Both report addon 0.1.4. v0.1.6 gates capture to in-world events and rejects uninitialized spellbook/trait/container captures. UI warns about incomplete captures and aligns content to top. Pinned supplemental catalog is now fetched and verified: upstream loader merges both databases. Item-level mismatch reports actual levels; ordinary ItemSpec does not carry item level and upstream NewItem uses scaling option 0. No scaling workaround or leveling DPS claim. Tests and client verification pending.

## Addon-first product priority

0.1.7: standalone in-game comparison UI with all ordinary combat slots, search, item quality colors, actual item tooltip links, individual stat deltas and paired weapon swaps. No external dependency. Current goal is useful local comparison without claiming DPS. Web is optional developer/advanced companion. The generic candidate search is structural, not legal equip certification. Level-aware combat still requires substantial upstream work (base stats, ratings, spell ranks, item scaling, encounter mechanics). Do not require a browser or CLI for the addon comparison. Live UI and Lua regression validation pending.

0.1.7 native UI validated by player screenshots: two alternatives, weapon pairing and item icons rendered. 0.1.8 separates intrinsic weapon DPS per hand, uses neutral labels for it, replaces unsupported arrow glyph with columns, and fixes pagination selection. Native combat simulation still pending. Added Lua regression fixture; runtime validation pending.

0.1.8 client screenshots confirm native comparison columns, separated weapon DPS, non-weapon waist comparison and new bag candidates on refresh. 0.1.9 introduces a class-independent synthetic-only combat kernel with seeded stochastic direct actions, resource pools, cooldowns, GCD and batched aggregate results. No game mechanics coverage or DPS recommendations yet. Lua tests authored; real client and full data mapping pending.

Product acceptance clarified: native WoW already provides stat deltas. Primary deliverable is estimated combat DPS change in the item tooltip, with current and candidate simulated under the same scenario, and optional detailed window. No arbitrary stat score or invented result. Added paired synthetic comparison and a version-pinned upstream spell-data extraction utility (all spell IDs in upstream store, explicit level ladders for direct damage/leech effects). Runtime data conversion, actual mechanics, coverage and tooltip integration remain pending. New tests authored, not run; no new visible addon behavior.

0.1.10: actual upstream direct spell data subset bundled, generic school-power and level-aware raw component evaluator, learned-spell diagnostics. Verified extraction count 511 and arithmetic reference 357.676 for spell 10179 in development; Lua runtime tests and client verification pending. No player DPS or tooltip prediction yet.

0.1.10 real client reports 31 learned matching spell components, including Frostbolt rank 8 at 365.00 (different live stats from the previous 357.676 reference; reason unverified). 0.1.11 adds an explicit opt-in native tooltip benchmark for a selected learned cast-time direct magical spell and single-slot armor items. It reports idealized raw direct damage per second and spell-power-only delta, not full DPS. No arbitrary stat score; no class or item IDs in runtime logic. Actual tooltip and Lua tests pending. General rotations, effects, full attribute conversion, weapon/paired slots and real combat validation remain open.

0.1.11 live screenshot confirms native tooltip benchmark for a belt: 146.00 to 143.72 direct DPS, partial -2.28 (-1.56%), consistent with -7 generic spell power. 0.1.12 adds explicit replacement cases for ordinary weapons, paired slots, ranged and empty slots, removing both hands for a two-hand candidate. No best-item verdict or full DPS. Client tests and new Lua regression cases pending. Actual combat mechanics remain the main blocker.

0.1.12 client screenshot confirms positive direct-only belt swap +2.28 DPS (+1.62%) and replaced item label. 0.1.13 improves tooltip contrast and incorporates pinned spell rating conversions (constant values across levels 1–60 verified from upstream table), using haste rating in the partial fixed-cadence benchmark. Crit and hit conversions are preparatory only. No full combat DPS claim. Runtime and live gear haste validation pending.

0.1.14 removes mandatory slash activation, adds per-character persistent auto/manual/off state, automatic selection of a supported learned direct-spell reference and an in-game tooltip toggle. Selection uses raw direct damage per cast second with recorded cooldown filter; does not infer a specialization or real rotation. Unsupported profiles remain silent. Lua regression fixture added; client and runtime verification pending. Full combat DPS still not implemented.

0.1.15 introduces expected direct magic hit/crit outcomes with explicit same-level target default and native target level offset selector, source-backed rating deltas and ordinary 150% crit assumption. It is not a class/spec simulation and the spell-specific outcome mapping remains unresolved. No resistance, primary-stat conversion or mana model yet. Runtime/client tests pending.

0.1.15 live screenshot confirms automatic Frostbolt selection and expected direct tooltip (149.19 -> 148.52). Native comparison also included a bag off-hand while GearForge only tested main hand. 0.1.16 adds explicit hypothetical complementary bag weapon cases and a client API-based intellect-to-spell-crit projection with missing-data fallback. This still assumes raw item intellect delta equals effective delta; no proc or spec talent parity. Tests authored, live and runtime verification pending.

0.1.16 client screenshot confirms both weapon replacement cases but identical rounded DPS. Root cause found in the prior projection: GetSpellCritChanceFromStat returns a fraction, not whole percentage points (cross-checked against Camelot stat sheet API usage). 0.1.17 corrects units and adds a regression case for 4 intellect. Full combat requires versioned talent effect mapping and per-spec APLs (conditional action priority lists), resource mechanics, proc/aura state, melee/ranged and pets. No full combat DPS claim. Runtime and live verification pending.
