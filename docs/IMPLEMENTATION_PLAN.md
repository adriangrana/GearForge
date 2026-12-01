# Native Simulator Implementation Plan

## Leveling

Keep client-effective stats separate from base stats and alternate equipment projections. Bind sourced rank ladders to the actual spellbook; never compile an action without a mechanic handler. Next evidence gates: level-specific base and conversion rules; supported gear transforms; lower-level client cast, resource and outcome observations. Extend talent handlers and adaptive action policies on the same path. Use the existing WoWSims controls at 60 only.

Acceptance: automatic, standalone, mechanically justified gear comparisons. No synthetic output may be presented as player performance. Final acceptance is not yet met.

The hybrid resolver now separates observed instance stats, pinned evidence and simulation eligibility. The next equipment gate is live full-link/base API verification via `/gearforge diagnose`, followed by individually sourced modifier and effect handlers; an empty or unchanged client response is not a pass.

| Block | Work / Dependencies | State |
| --- | --- | --- |
| M0 | Audit all tracked sources, baseline Python/Lua, capture and math regressions, reproducible CI | Local audit/fixes complete; live API verification remains |
| M1 | Versioned spells/items/talents with repeatable generation, mechanic contracts and source integrity | Reproducible talent identities, raw effects/curves/masks/costs and one pinned item on-use record |
| M2 | Bounded discrete-event execution, resources, auras, periodic effects, procs, cooldowns, channels | White/special outcomes, cast swing resets, fixed energy, outgoing/resolved incoming rage, single-target combo and refunds tested; stat derivation and full encounter rules pending |
| M3 | Talent ID resolution, effective/base stat provenance, attribute/buff interactions | Nine-class tree inference; static effects from 15 Mage, 2 Warlock and 1 Priest handler execute; full build legality/effects pending |
| M4 | Conditional APL, learned-rank resolution, invariant policy across variants | Strict subset with physical resources and single-target periodic activity/duration; explicit learned-rank ladders; no complete class policy or production profile builder |
| M5 | All class/tree/level profiles, weapons, pets, racials, healing and mitigation | Not implemented |
| M6 | Legal equipment resolver, paired seeds, combinations, optimizer, uncertainty | Catalog-derived static cloth and neck items in single slots; special effects fail closed; legal optimizer absent |
| M7 | Automatic tooltip integration, frame budget, queue, cancellation, bounded complete-key cache | **Not complete:** character performance is not integrated into the tooltip or equipment comparison. The frame runner and opt-in partial diagnostic do not fulfill this milestone. |
| M8 | Native encounter/profile config, Quick Sim, Top Gear, progress, results and coverage | Static gear UI and opt-in Frostbolt-only paired experiment; no general Quick Sim or Top Gear |
| M9 | Parity, performance, API mocks, all-level observations, coverage certification | Unit regression baseline only |
| M10 | Clean licensed ZIP, migration/localization, live install and release review | Licensed TOC-versioned ZIP tested; not release-ready |

Execution order: complete the Mage Frost vertical before expanding other specs. Start with the validated Frostbolt control; implement only the mechanics and APL branches needed by the pinned Frost policy. Build a capture-backed profile with explicit stat and item provenance and legal alternatives, compare equivalent level-60 profiles with WoWSims, and validate level-dependent behavior separately before connecting results to the native tooltip. Keep the certification gate closed on unsupported rules or missing evidence.

Each block requires focused tests, regression checks, documentation and accurate coverage. Never wait for unavailable client evidence to improve independent pure components. Do not broaden a supported profile by suppressing warnings.

Required unresolved domains: mana/energy/rage/combo rules, regeneration states, casts/channels/shared cooldowns/charges, weapon outcomes, damage/healing/overheal, auras/procs/stacks/periodics, mitigation/threat/absorbs/incoming damage, pets/summons, multiple targets/death, talents/racials/item effects/enchants/sets, advanced APL, every legal equipment combination, exhaustive-versus-heuristic search reporting, cancellation/invalidation, localization and real-client automation-free QA.