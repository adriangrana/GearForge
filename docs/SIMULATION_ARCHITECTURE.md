# Universal simulator requirements

All playable Forever classes, races, levels 1–60, roles, valid builds, learned abilities and gear slots. No character-specific hardcoding or translated tooltip parsing. No CierzoAI. This is target scope, not current coverage.

- Capture: versioned snapshots with item instances, trait IDs, spell IDs, resources, player stats; extend to pets, professions, buffs, weapon skill and hidden ranks. Explicit missing-data status.
- Game data: build-versioned, reproducible import of permitted upstream game data for spells, items, enchants, sets and effects. Pin upstream revision and record provenance.
- Engine: assess WoWSims Forever reuse for validated scenarios; extend level-aware mechanics instead of duplicating one engine per ability. Shared event timeline, resource model, damage/healing/mitigation, cooldowns, procs and rotations, with class-specific mechanics implemented as modules. Upstream currently fixes level 60; no lower-level prediction until validated.
- Gear search: candidate generation with legal slots, class, level, weapon proficiency, unique restrictions, paired slots and two-handed exclusions; baseline and alternatives share identical encounter inputs, rotation and random seeds. Limit combinatorial explosion with staged evaluation; do not imply exhaustive search if pruned.
- UI: character overview, Quick Sim, Top Gear, encounter profiles, configurable goals by role, candidate selection, progress, cancellation, result ranking with deltas, uncertainty and assumptions. The preview must not show mock DPS or run fake simulations.
- Validation: unit and regression tests, parity against upstream for supported level-60 scenarios, real-client evidence for lower levels, explicit coverage matrix across every class/role/level and unsupported-effects gating. Never silently approximate unknown mechanics.
- Release: real client testing, automatic packaging and review for CurseForge. No public exposure of local character data by default.

Current: standalone generic native gear-stat UI and optional direct-spell diagnostic; optional Mage-oriented companion; defensive snapshot capture; shared component engine with channels, mana five-second/tick rules, strict APL subset translation, temporary direct power, sourced static mage talent effects and one catalog-base item on-use. Nine-class talent-tree inference does not certify a role or build. The incremental paired runner preserves talent/rank/resource contracts. No native complete game combat profile or universal simulator is validated. See COVERAGE_MATRIX.md.

## Product deployment decision

The public CurseForge addon is the primary product: standalone read-only comparison in the client, with no external service or Python dependency. Companion is optional advanced/developer analysis. Native addon runtime cannot execute the Go CLI; actual DPS inside the addon would require a separately validated Lua-compatible model or compatible imported results. Do not claim external simulation is native or live. Prioritize generic equipment comparisons and explicit scope before exposing a simulated performance score.

Native engine stage 1: see COMBAT_KERNEL.md. Pure Lua event kernel is the foundation, not a universal validated WoW simulator. Game data and mechanic providers must be separately validated before enabling live character profiles.

Primary UX acceptance: hover an inventory/equipment candidate, show baseline and candidate combat DPS and absolute/percent delta only when a validated profile exists. Use cached results keyed by build, full gear instances, talents, level, rotation, encounter and buffs; invalidate on changes. Never perform long simulations synchronously inside a tooltip hook. Unvalidated profiles must not report a numerical DPS estimate. Static attribute comparisons are secondary because the client already shows them.

## Required talent and rotation contract

The same scenario and action-priority policy must be applied to both gear variants; actual cast sequences may diverge due to procs, resources and cooldowns. Resolve raw trait definition IDs/ranks to verified effects for the client build; apply damage, crit, cost, cast-time and cooldown modifiers at their proper calculation stages. APL conditions must support resources, cooldowns, auras, stacks, target state, encounter timing and target count; select spec profiles from verified talent mapping rather than highest raw damage per cast. Unknown active effects must prevent a certified full-DPS result. Until then, label single-spell output partial. Support for physical classes and leveling ranks remains a required deliverable.
