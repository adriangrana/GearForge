# Validation Report

## Hybrid Equipment Resolution

- `python -B scripts/test_lua.py`: 28 scripts passed on Lua 5.1. The new synthetic fixtures cover modern/legacy lookup, a full crafted-style link with an enchant, suffix and variant fields, missing vs empty stats, client/catalog disagreement, typed effects, ring slots, and a bag hand partner. Tooltip tests verify numeric fallback, stale/canceled results and the unchanged-equipment effect gate. The slash command reports repeated links at distinct positions without replacing SavedVariables.
- `GEARFORGE_WOWSIMCLI="$PWD/.gearforge/wowsim-cli/wowsimcli.exe" python -B -m unittest discover -s tests`: 47 passed with no skips. `python -B scripts/package.py`, `python -B -m zipfile -t dist/GearForge-0.1.24-experimental.zip`, and `git diff --check` passed. No generated data changed.
- Forever API behavior, per-modifier attribution, addon rendering in the live client and damage accuracy remain unverified. These mocks establish integration behavior only.

## Complete Equipment Index

`python -B scripts/test_lua.py` passed 27 scripts, including a walk of all 7,423 indexed IDs and the mocked Jademoon Orb hover with a usable, missing and excessive required level. `python -B -m unittest discover -s tests` passed 47 tests with `GEARFORGE_WOWSIMCLI` configured. The pinned generator's `--check` reproduced the mechanics, catalog and [coverage report](EQUIPMENT_CATALOG_COVERAGE.md). `python -B scripts/package.py` and `python -B -m zipfile -t dist/GearForge-0.1.23-experimental.zip` passed; the archive includes the generated catalog. The corrected hover has not been retested in Forever.

## Leveling Equipment

`test_leveling_equipment.lua` exercises base dependencies in nine classes at levels 1, 20, 40 and 60, human Spirit, gnome mana, incomplete proficiency, and two-hand versus a main-hand and bag off-hand pair in both directions. `test_preview_tooltip.lua` reproduces the reported catalog miss with a generic unsupported ID, then exercises the pinned dagger through the automatic hover with a synthetic inventory, stale capture suppression, intellect conversion, cancellation, and paired output for two compatible options. These tests are not a live retest or a measurement of damage accuracy.

## Automatic Partial Performance

- Forever, user-reported on the previous build: level-48 Scourge Mage, no talent blockers, six Frostbolt casts in 15 seconds. Integration accepted; no measured damage validation.
- `python -B scripts/test_lua.py tests/test_preview_tooltip.lua tests/test_leveling_policy.lua tests/test_performance_compare.lua tests/test_talent_inventory.lua`: end-to-end mocked hover with the native runner, catalog projection, action breakdown, cached results, cancellation and intellect rejection. Synthetic Mage inputs cover every level 1-60: executable Frostbolt at 4-60 and Fire Blast priority at 6-60 when captured and supported. This does not observe HP, resources or damage on a live target.
- The shared dispatcher now has 29 candidate effect rows, up from 23. Five new component tests verify source masks and numeric cast or mana cost changes for Divine Fury, Starlight Wrath, Convection, Efficiency and Benediction. These tests are not full class profiles.
- Release checks: `python -B scripts/test_lua.py` (25 scripts); `python -B -m unittest discover -s tests -v` with `GEARFORGE_WOWSIMCLI` set to the pinned CLI (47 tests, no skips); `python -B scripts/package.py`; `python -B -m zipfile -t dist/GearForge-0.1.21-experimental.zip`; `git diff --check`. The ZIP contains runtime and license files only.

## Talent Effect Inventory

`python -B scripts/test_lua.py tests/test_talent_inventory.lua tests/test_leveling_policy.lua` inventories 467 definitions across nine classes and 776 source effects. It classifies 401 effects by source semantics; 375 still need a category determined from specific logic. Classification is not execution coverage (23 rows map to the static dispatcher, separately from class/proc bindings). The fixture generates 11,928 synthetic identity, observed-stat and talent-resolver inputs for levels 1-60 and 56 pinned class/race pairs. It is not a legal-build or DPS matrix. The reported level-48 Frost build verifies range, radius and Chill exclusions separately, including negative cases. Bane exercises the shared static and observed dispatch paths outside Mage.

## Leveling Compatibility Matrix

The second live report identified Winter's Chill as the next blocker. `python -B scripts/test_lua.py tests/test_leveling_policy.lua` exercises the reported level-48 rank, 28 partial profiles at levels 4/10/20/30/40/50/60, and four level-one spellbook checks. It verifies successful Winter's Chill triggers, the two Frostbite/Fingers proc phases and probabilities, preserved observed spell hit and a report containing multiple unsupported talents. These are unit fixtures using pinned data, not live trials or legal-build certification. The level-60 oracle does not validate lower levels.

## First Forever Capture Follow-up

User-observed: level-48 Scourge Mage, 17 equipped pieces, 54 bag entries, captured talents, Frostbolt 10179 and Fireball 10149. The stale 0.1.19 title and Ice Barrier rejection were reproduced from the runtime paths. The synthetic regression uses the observed identity and spell IDs, not private captures or the player's complete build. It checks Ice Barrier exclusion, threat exclusion, preserved cast time and mana cost, Ice Shards application, and rejection of unmodeled Fingers of Frost at that checkpoint. The metadata test covers both client APIs using the TOC version. The later client retest confirms integration, not the modeled damage.

## Native Leveling Foundation

Focused Lua 5.1 scripts: `test_leveling_policy`, `test_spell_model`, `test_frost_reference`, `test_spellbook`, `test_equipment_model` and `test_preview_tooltip`. These test five level-one class/race fixtures, unavailable and ambiguous ranks, a rank upgrade, the level-four Frostbolt trial and automatic catalog tooltip behavior under mocked APIs. No live-client validation or full rotation certification was performed. The level-60 oracle paths and numerical acceptance criteria are unchanged.

Release checks: `python -B scripts/test_lua.py` (23 scripts); `python -B -m unittest discover -s tests` with `GEARFORGE_WOWSIMCLI` set to the pinned CLI (47 tests); `python -B scripts/package.py` and ZIP integrity/runtime-file checks (35 entries); `git diff --check`.

## Latest: Native Frost Chill and Buff Control

- WoWSims v1.0.19: `Mage.AddRaidBuffs` unconditionally sets `ArcaneIntellect`; `Raid.GetRaidBuffs` augments the requested table with member contributions before resolving buffs, and the engine applies spell `10157` as a permanent raid aura. Arcane Brilliance `23028` is a separate spellbook row with the same +31 intellect; it is not another automatic contribution. UI preset raid, party and individual defaults are not imported by the capture bridge. On this CLI, explicit `arcaneIntellect=false` and `true` both gave a Mage +31 intellect, +465 mana and +0.521 percentage points of spell crit; without a Mage, the DPS Priest received the change only with `true`.
- Lua policy `none` gives 133 intellect, 2,928 mana and 3.4344% theoretical crit for the baseline neck; `self` with learned `10157` gives 164 intellect, 3,393 mana and 3.9552%. Pinned `sim/core/racials.go` applies the Human +1 point independently of the 0.2 base and `CritPerIntMaxLevel` (0.0168 points per intellect). Winter's Chill modifies Cone, not Frostbolt crit; Improved Frostbolt modifies cast time. The equal external Brilliance does not stack. A Gnome using the same baseline neck and self buff has 3,609.900 mana and 2.125 mana per 100 ms idle tick, matching the CLI trace; Eureka is not active in this policy.
- Reproducible 30 s control: eight blocks of 1,000 trials per engine, seeds `12345, 23456789, 45897351, 68974403, 92157383, 115377379, 139547641, 163941149`; block-level t intervals (95%, 7 df). Before the racial fix, Lua minus CLI was -0.0916 Frostbolt crits per fight (CI -0.1104 to -0.0728); after, -0.0033 (CI -0.0260 to +0.0195). Corrected Lua crit probability conditional on landing: 3.993% (CI 3.771% to 4.214%); CLI 3.981% (CI 3.851% to 4.111%). CLI `hits` excludes crits and counts outcomes at cast result; Lua `hits` includes crits and counts completed impacts. Use `resolvedHits` and `resolvedCrits` for direct outcome comparisons, not damage from projectiles still in flight. Per-action errors use per-trial samples including zero-event trials.
- Scoped APL: Cone at five reacted Winter's Chill stacks, else rank-10 Frostbolt. Human Mage 60 vs. target 63, 10 yards, 100 ms reaction; Improved Frostbolt rank 5, Winter's Chill ranks 4 and 5, necks `22403` and `18814`, 30/60/120/300 s, 1,000 trials per engine and case, seed `12345`. First 30 s baseline: Lua 133.985 DPS vs. CLI 134.918. Across 16 cases, Lua minus CLI: total DPS -0.934 to +0.083; Frostbolt DPS -0.358 to +0.057, casts +0.002 to +0.032, mana spent +0.52 to +8.32; Cone DPS -0.842 to +0.424, casts -0.016 to -0.002, mana spent -8.88 to -1.11. This is not the full Frost matrix.
- Three-action oracle control with learned Ice Lance and its unlock, Fingers rank 2 and Shatter rank 3, otherwise the first case above: Lua 154.521 vs. CLI 155.304 DPS. Ice Lance averaged 0.684 vs. 0.687 casts, 14.435 vs. 14.185 action DPS and 0.303 vs. 0.298 resolved crits. Both models leave server effects `1238153` and `1238154` unresolved. Cold Snap (`12472`) uses the original Cone cooldown condition and has a deterministic reset test, not a full-policy parity result.
- `GEARFORGE_WOWSIMCLI=.gearforge/wowsim-cli/wowsimcli.exe python -B -m unittest discover -s tests -v`: 47 passed. `python -B scripts/test_lua.py`: 22 passed and all addon modules compiled on Lua 5.1. `python -B -m scripts.generate_spell_mechanics .gearforge/forever-933a712647a31ac12184a430ad664a904ec385f6/sim/core/spelldata/spells_auto_gen.go --check` and `python -B scripts/package.py` passed. No live-client check.

## Executed Baseline

Windows, Python terminal interpreter C:/Users/adria/miniconda3/python.exe (reported 3.14.7), Lupa 2.6 explicitly importing lupa.lua51; runtime reports Lua 5.1.

- `python -m unittest discover -s tests -v`: 34 tests pass before edits.
- All `tests/test_*.lua` in fresh Lua 5.1 runtimes: 11 scripts pass before edits.
- Mutation probe: queued 10-DPS profile returned 100 after caller modification. This was a reproduced failure, not a game result.
- `tests/test_combat_kernel.lua` after isolation fix: passes, including new mutation regression.

The initial VS Code package installer used the wrong interpreter path and failed. Explicit `C:/Users/adria/miniconda3/python.exe -m pip install lupa==2.6` succeeded. The dependency is development-only.

## Required Gates

After M0 reliability fixes: `python -B -m unittest discover -s tests -v` passes 38 tests; `python scripts/test_lua.py` passes 13 scripts. Added API-mock coverage for preservation on inventory/bag exceptions, partial spellbooks, empty slots, logout, tooltip duplicate lines, rating components, unknown APIs and settings. ZIP test checks all TOC files, both license notices and excludes development dependencies.

Haste arithmetic source consulted: pinned upstream `sim/core/unit.go`, `TotalSpellHasteMultiplier` multiplies rating and CastSpeedMultiplier. Spell-hit API reference consulted: Narcissus `Modules/CharacterFrame/StatSheet/API.lua`, `GetDisplayedHitChance(3)` adds rating bonus and GetSpellHitModifier. The Narcissus URL is unpinned and is reference evidence, not client certification.

The reproducible command is `python scripts/test_lua.py`; it syntax-loads all addon modules and runs each regression script in isolation. Python remains `python -B -m unittest discover -s tests -v`. CI is defined, not yet remotely verified.

No upstream parity, multi-class client trial, in-game frame-time measurement, CurseForge review or live install has been executed in this session. Historical external-engine numbers are not native parity evidence. Tolerances for future parity must derive from outcome distributions and model contracts, not be enlarged to hide discrepancies.

## 0.1.18-alpha Executed Results

- `python -B -m unittest discover -s tests -v`: 39 tests pass.
- `python scripts/test_lua.py`: 18 Lua regression scripts pass; every addon module compiles with Lua 5.1.
- Subsequent focused `test_capture.lua` and `test_simulation_runner.lua`: pass, adding native OnUpdate wiring, player-versus-other-unit aura filtering and engine error isolation.
- `python scripts/generate_talent_data.py --download`: all nine source trees fetched at pinned revision; 467 definition IDs/ranges match the existing Python catalog.
- `python scripts/generate_talent_data.py --check`: exact regenerated output matches.
- `python scripts/package.py`: produces ignored `dist/GearForge-0.1.18-alpha.zip`. Package regression verifies both licenses, all TOC modules, version naming and absence of Python/JSON development artifacts.
- Editor diagnostics for changed source paths report no errors. Lua correctness is established by executable tests, not editor diagnostics.

New engine regressions include stable event ordering, event batch determinism, profile mutation isolation, periodic boundary ticks and replacement, cost-at-completion, resource conservation across 50 seeds, no negative resources, controlled damage monotonicity, NaN rejection, event-limit termination, aura stacks/expiry, APL threshold wakeups without polling, missing actions/invalid AST rejection, proc hit/crit/ICD/no recursion, identical stochastic paired arms, APL/context matching, cancellation, LRU/full-input keys, bounded queues and callbacks invalidating their own result generation.

### Development Timing (Unverified)

The earlier exact timing figures are withdrawn: the associated command output was not preserved, so they are not auditable measurement evidence. A fresh recorded benchmark is required. Default runner limits remain 2 ms cooperative budget and 100 events per call; unit tests establish event/clock checks, not WoW frame latency or a hard deadline.

### Mechanics Continuation

Executed with `C:/Users/adria/miniconda3/python.exe`:

- `-B -m unittest discover -s tests -v`: 42 tests pass.
- `scripts/test_lua.py`: 20 scripts pass; every addon module compiles with Lua 5.1.
- `-B -m scripts.generate_spell_mechanics .gearforge/forever-933a712647a31ac12184a430ad664a904ec385f6/sim/core/spelldata/spells_auto_gen.go --check`: exact output and both source Git blobs verified.
- `scripts/generate_talent_data.py --check`: nine pinned trees reproduce the native index.
- `-B -m unittest discover -s tests -p test_package.py -v` and `scripts/package.py`: packaging regression passes and the updated `dist/GearForge-0.1.18-alpha.zip` is generated, including all current TOC modules and both licenses.

Focused tests establish tree inference across nine classes; channel endpoint ticks; own/shared cooldown exclusion and APL visibility; mana conservation, 100 ms credits, free spells not refreshing the five-second rule, completion payment, paid-channel suppression and sliced equivalence. Talent tests check sourced rank curves/masks, Ice Shards scaling only the critical bonus, multiplicative direct bonuses, cost/hit/crit/cast changes, immutable inputs and no reapplication. Paired tests preserve talents, rank and resource model and compute a known component delta. Item 18820 tests execute generated cooldown/buff data with coefficient/talent/crit interaction and reject low level/unknown item/missing instance identity.

New optional-diagnostic tests cover fresh settings default off and preservation of explicit preferences. Strict APL translation tests cover priority/group conditions, percent and time units, and rejection of unsupported prepull/reaction-time nodes. This is not execution of the complete pinned Frost policy. No current visual measurement of the native labels is available; the user-supplied earlier tooltip screenshot demonstrates rendering only.

Sources at 933a712647a31ac12184a430ad664a904ec385f6: `sim/core/mana.go`; `sim/core/spell.go`; `sim/core/spelldata/ladder.go`, `parse_effects_table.go`, `spells_auto_gen.go`; mage `talents_frost.go`, `talents_fire.go`, `talents_arcane.go`; `sim/common/shared/shared_utils.go` and the generated item on-use registration. Reading source and reproducing data are not executed Go parity.

### Tick, Talent and Physical Components

- `python -B -m unittest discover -s tests -q`: 42 passed. `python scripts/test_lua.py`: 20 passed on Lua 5.1 after each of the tick/channel, Warlock and physical increments.
- Fixtures distinguish dynamic temporary power from application snapshots, verify sequential charges and aura consumption, and exercise interrupt/recast, stale ticks and mana suppression. Energy tests distinguish availability at 199 ms and the credit at 200 ms.
- Warlock tests combine the two pinned periodic multipliers on both base damage and the power coefficient. The spell mechanic generator `--check` passed against the pinned spell blob after adding Corruption rank metadata.
- Physical fixtures verify single-roll priority, rear position rules and paired comparison identity. Source contracts: `sim/core/energy.go`, `sim/core/spell_outcome.go`, `sim/core/spell_mod.go` and `sim/warlock/talents_affliction.go` at the pinned revision. These checks are component tests, not executable upstream or live-client parity.
- Fixed swing tests cover overlap with casts, the encounter boundary and disabled swings. Weapon fixtures separate base speed from effective interval and check both hands. Outgoing rage fixtures cover off-hand, critical, missed and two-handed swings; source contracts are `sim/core/attack.go`, `sim/core/constants.go` and `sim/core/rage.go` at the same revision.

### Physical and Rank Continuation

- `python scripts/test_lua.py tests/test_combat_kernel.lua tests/test_resource_model.lua tests/test_performance_compare.lua` exercises hardcast resets at the old swing boundary, resolved incoming rage at an interpolated attacker level, separate critical and avoidance rolls, one-target combo spend on landing and miss refunds.
- `python scripts/test_lua.py tests/test_talent_effects.lua tests/test_talent_resolver.lua` checks Shadow Focus against both a matching and a nonmatching spell. `python scripts/test_lua.py tests/test_spell_model.lua tests/test_apl.lua` checks learned rank selection and rejects incomplete or ambiguous books.
- References at the pinned revision: `sim/core/{attack,cast,rage,energy,spell_outcome,apl_helpers}.go`, `sim/rogue/eviscerate.go`, `sim/priest/talents_shadow.go` and `proto/apl.proto`. These are source-informed component tests, not measured parity.
- `python scripts/test_lua.py tests/test_apl.lua tests/test_combat_kernel.lua` verifies periodic renewal at a remaining-time threshold, the last tick on expiry, and refusal of multi-target periodic queries.

### Frostbolt Reference

- `python -B -m scripts.check_frost_reference --engine .gearforge/wowsim-cli/wowsimcli.exe` passed with the checksum-verified Windows release v1.0.19 at the pinned revision. Level 60 versus level 60, 12 s, 28 yards, Improved Frostbolt rank 5, four completed casts and four hits per trial, no crits, 1,040 mana spent. WoWSims used 100 trials with seed 12345; Lua used mean damage. The gate compares action damage within three standard errors of the upstream mean, and requires exact counts and mana.

| Frostbolt scenario | WoWSims action DPS | Lua action DPS |
| --- | ---: | ---: |
| No gear, no added power | 132.538156 | 132.533333 |
| No gear, 40 added power | 143.391884 | 143.386667 |
| Neck item 18814 vs. its explicit 34 power in Lua | 141.763825 | 141.758667 |

- The WoWSims player aggregate also includes Undead Touch of the Grave (1260198; 5.018750 DPS without the neck). It is not compared as Frostbolt damage. WoWSims equips the pinned item; Lua does not yet resolve the item or derive base stats from gear. No gear legality claim follows from this control.
- `python -B -m simulator.engine --engine .gearforge/wowsim-cli/wowsimcli.exe --level 60 --iterations 1000 tests/fixtures/engine/frost-baseline.json tests/fixtures/engine/frost-no-head.json` returned an external-only comparison at seed 12345: 619.701538 baseline DPS, 577.099888 without the head slot, delta -42.601650. Neither result certifies native DPS.
- `python -B scripts/test_lua.py` passed 21 scripts, including missile boundary handling at 2,499 vs. 2,500 ms and the level-4 Frostbolt rank 1 contract (1,500 ms and 25 mana). `python -B -m unittest discover -s tests -q` passed 42 tests. The pinned spell mechanics generator `--check` and `python -B scripts/package.py` also passed. No live leveling, frame-time or tooltip verification was performed.
- `python -B scripts/test_lua.py tests/test_combat_kernel.lua` verifies a landed cast-result proc before the missile arrives, absence of the default impact proc at that point, no second proc on impact, and no proc on a miss. The full Lua suite and the Frostbolt CLI control passed again after this change. Source contracts: `sim/core/spell_result.go:DealDamageAfterTravel` and `sim/mage/talents_frost.go:registerWintersChill` at the pinned revision. This test does not grant Winter's Chill stacks or consume Fingers of Frost charges.

### Frost Capture Matrix

- `GEARFORGE_WOWSIMCLI=.gearforge/wowsim-cli/wowsimcli.exe python -B -m unittest discover -s tests -q`: 47 passed, including all three permanent native and executable Frostbolt controls. Without that variable, only the executable control is skipped.
- `python -B -m scripts.check_frost_capture --engine .gearforge/wowsim-cli/wowsimcli.exe --output .gearforge/frost-matrix.local.json`: 16 successful CLI executions (two builds, four paired gear tests per build, 100 trials each, seed 12345). Inputs use a Human Mage and published talent preset, or one fewer Improved Frostbolt rank; baseline neck 22403 vs. alternative 18814, target level 63. The output retains action counters and damage, resource metrics, player auras and target auras.

| Duration | Preset DPS, base / alt | Point unspent DPS, base / alt |
| --- | ---: | ---: |
| 30 s | 269.974 / 278.011 | 263.551 / 273.053 |
| 60 s | 235.212 / 243.518 | 226.203 / 232.186 |
| 120 s | 151.559 / 154.526 | 151.249 / 154.112 |
| 300 s | 87.261 / 88.818 | 87.118 / 88.733 |

- Adding `--compare-native --output .gearforge/frost-matrix-native.local.json` runs all 16 cases in Lua 5.1 and the CLI, 100 trials each, seed `12345`, initial distance 28 yards, one level-63 target, and no incoming damage. The APL is loaded by its pinned digest. Read Leyline `1259705` is unavailable to Human; the `>=3` AoE group is unreachable; neither is treated as an implemented effect. The JSON retains both engines' totals and action rows.

| Duration | Preset Lua, base / alt | Point unspent Lua, base / alt |
| --- | ---: | ---: |
| 30 s | 255.06 / 260.41 | 252.86 / 258.96 |
| 60 s | 232.94 / 239.70 | 226.81 / 231.06 |
| 120 s | 149.99 / 153.04 | 148.74 / 152.46 |
| 300 s | 85.63 / 87.22 | 85.32 / 87.51 |

- Lua minus WoWSims ranges from -17.60 to +0.61 DPS; the largest absolute difference is 1.62 combined standard errors, computed from the two engines' per-trial variances, not paired seeds or an equivalence margin. The implementation corrects Barrier's multiplicative aura factors, the direct damage spread, Arcane Subtlety's zero-resistance piercing and the continuous gem ranges. These data do not establish equivalence or client DPS, especially for Ice Lance (`1238153`, `1238154`).
- `python -B scripts/test_lua.py`: 21 passed. Prepull fixtures verify the zero-time missile impact, payment before pull, and timing resolved after Improved Frostbolt, without enabling the full Frost APL in Lua.

### Clustered Frost Control

- Repeat the original command with `--targets 3 --output .gearforge/frost-aoe-native.local.json` for a separate 16-case control. Both runs use 100 trials per case and seed `12345`. The three fixed colocated bosses exercise Blizzard and per-target Cone damage and Winter's Chill consumption. The original one-target control is unchanged to two decimals after the area changes.
- Clearcasting now records the first eligible roll even when it fails, matching the pinned per-spell/timestamp guard. A fixed-seed Lua regression distinguishes the guarded and unguarded outcomes. The three-target Lua-minus-WoWSims range moved from +3.81 to +19.84 DPS before the fix to -24.47 to +9.87 DPS after it (maximum 2.38 combined standard errors). This is not equivalence; the remaining differences are unresolved. The original one-target rerun spans -17.60 to +0.61 DPS, maximum 1.61 combined standard errors.
- Static gear checks cover Dreamweave Gloves and Vest, Arcanoweave Cloak, and Belt of the Archmage, including client slots and conversion of 14 crit rating to one percentage point at level 60. The Dwarf fixture checks base offsets and Artisan's Precision in a humanoid diagnostic only, not a racial cooldown or client control.

### Focused Single-Target Residual

- Reused only the public baseline (22403, 30 s, one level-63 target). At 3,000 trials per engine, seed `12345`, Lua minus WoWSims was +2.27 DPS (95% interval -1.40 to +5.94, independent standard errors). The engines do not share random streams.
- Eight blocks of 400 trials with seeds `12345 + 104729 * block`, blocks 0-7, gave these Lua-minus-WoWSims means and 95% Student intervals across blocks: DPS +1.89 [-2.44, +6.21]; casts per fight Frostbolt +0.108 [+0.057, +0.160], Ice Lance -0.064 [-0.116, -0.012], Cone +0.049 [+0.024, +0.074], Evocation -0.088 [-0.120, -0.057]. The cast counts differ even though the total DPS interval includes zero. This does not establish equivalence.
- The oracle trace (`simOptions.debug=true`, 1 trial, seed `12345`) begins Barrier at -5.00 s, Frostbolt at -3.50 s and Blink at -1.00 s, matching the native opener fixture. Its Evocation at exactly 30.00 s counts in the CLI even though it cannot affect this fight; Lua does not initiate a new action at the endpoint. This explains a possible contribution to the count difference, not the full residual. No tuning to match the aggregate was applied.

### Paired Frost Equipment Deltas

`python -B -m scripts.check_frost_capture --engine .gearforge/wowsim-cli/wowsimcli.exe --paired --iterations 1000 --output .gearforge/frost-paired.local.json` reused the original eight pairs plus two static slot changes and three short Frostbolt-only controls. Seed `12345`; each interval is within-engine, not a pairing of Lua with WoWSims. Full APL results (DPS, alternative minus baseline):

| Build / swap | Duration | Lua delta [95% CI] | WoWSims delta [95% CI] |
| --- | ---: | ---: | ---: |
| Preset collar | 30 s | +6.61 [5.12, 8.10] | +5.59 [4.02, 7.16] |
| Preset collar | 60 s | +8.09 [6.88, 9.29] | +7.41 [6.19, 8.62] |
| Preset collar | 120 s | +4.11 [3.41, 4.81] | +3.17 [2.44, 3.90] |
| Preset collar | 300 s | +2.43 [2.03, 2.84] | +2.03 [1.65, 2.42] |
| Point unspent collar | 30 s | +6.57 [5.13, 8.00] | +5.91 [4.48, 7.34] |
| Point unspent collar | 60 s | +7.06 [5.80, 8.33] | +7.07 [5.86, 8.28] |
| Point unspent collar | 120 s | +4.51 [3.83, 5.19] | +3.17 [2.43, 3.91] |
| Point unspent collar | 300 s | +2.70 [2.30, 3.10] | +1.87 [1.47, 2.27] |
| Preset chest | 30 s | -15.03 [-16.35, -13.71] | -14.44 [-15.89, -12.99] |
| Preset waist | 30 s | +24.70 [23.06, 26.34] | +24.05 [22.38, 25.72] |

The paired runs strengthen the direction evidence for the original collar, not the live validity of the full rotation. Chest and waist use the same item swaps as the isolated controls below.

### Experimental Acceptance

**Frostbolt Lab differential gate.** The eight historical collar means agree in direction, but those means alone cannot justify recommendations. Pair alternative minus baseline at the same seed index within each engine; WoWSims uses `saveAllValues`, with contiguous seed chunks concatenated in request order, and Lua reuses each trial seed across the pair. The 95% intervals are Student approximations on the paired differences, not differences of marginal intervals. Cross-engine acceptance is conservative: the entire interval `[Lua.low - CLI.high, Lua.high - CLI.low]` must lie within `±max(1 DPS, 1% of Lua baseline)`. Both individual intervals must lie beyond `max(1 DPS, 0.5% of Lua baseline)` in the same direction. These are engineering thresholds for the Frostbolt control, not a simultaneous confidence claim or live certification. No reference match, unresolved mechanics, or an interval crossing either gate means no recommendation.

For the in-client control (1,000 pairs, seed 12345, 30 s, Human Mage 60, Improved Frostbolt 5 only, self Arcane Intellect, target 63 at 28 yards):

| Change | Lua delta [95% CI] | WoWSims delta [95% CI] | Control verdict |
| --- | ---: | ---: | --- |
| 22403 to 18814 (neck, power/hit) | +4.87 [4.46, 5.27] | +4.83 [4.41, 5.24] | Improvement |
| 10021 to 2034 (chest, power loss) | -3.95 [-4.01, -3.88] | -3.93 [-3.99, -3.87] | Regression |
| Empty waist to 18405 (power/crit/intellect) | +6.03 [5.86, 6.19] | +5.90 [5.75, 6.06] | Improvement |

Chest and waist scenarios retain neck 22403. The Lua experiment matches the complete modeled combat stat vectors to this evidence; it does not extrapolate its verdicts to unmatched vectors. The full APL uses unknown server effects and does not qualify. See [Forever procedure](FOREVER_EXPERIMENT.md) for the in-client checks still unverified live.

No full game profile has P/C/V certification. The experimental window reports Frostbolt-only deltas, not character results. Completing talent/proc/item effects, legal Top Gear, real class rotations, weapon/pet combat, full healing/mitigation and encounter mechanics remains implementation work, not merely missing tests. Live API/visual validation and lower-level observations require running Forever with appropriate characters. No private SavedVariables were accessed; no game files, remote branches or published packages were changed.