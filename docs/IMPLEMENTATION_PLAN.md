# Native Simulator Implementation Plan

Acceptance: automatic, standalone, mechanically justified gear comparisons. No synthetic output may be presented as player performance. Final acceptance is not yet met.

| Block | Work / Dependencies | State |
| --- | --- | --- |
| M0 | Audit all tracked sources, baseline Python/Lua, capture and math regressions, reproducible CI | Local audit/fixes complete; live API verification remains |
| M1 | Versioned spells/items/talents with repeatable generation, mechanic contracts and source integrity | Reproducible talent identities, raw effects/curves/masks/costs and one pinned item on-use record |
| M2 | Bounded discrete-event execution, resources, auras, periodic effects, procs, cooldowns, channels | Channels/shared cooldowns, mana five-second/tick rules, utility and direct power auras tested; charges/interrupts/snapshots pending |
| M3 | Talent ID resolution, effective/base stat provenance, attribute/buff interactions | Nine-class tree inference; supported static effects from 15 mage handlers execute; full build legality/effects pending |
| M4 | Conditional APL, learned-rank resolution, invariant policy across variants | Strict upstream subset translation; complete class policies/rank selection pending |
| M5 | All class/tree/level profiles, weapons, pets, racials, healing and mitigation | Not implemented |
| M6 | Legal equipment resolver, paired seeds, combinations, optimizer, uncertainty | Paired component comparisons preserve talents/ranks/resource models; one on-use item component; legal optimizer absent |
| M7 | Automatic tooltip integration, frame budget, queue, cancellation, bounded complete-key cache | Native runner/cache wired to frames/invalidation; partial diagnostic opt-in; no certified game jobs submitted |
| M8 | Native encounter/profile config, Quick Sim, Top Gear, progress, results and coverage | Native static gear UI only |
| M9 | Parity, performance, API mocks, all-level observations, coverage certification | Unit regression baseline only |
| M10 | Clean licensed ZIP, migration/localization, live install and release review | Licensed TOC-versioned ZIP tested; not release-ready |

Execution order: fix demonstrated reliability defects; implement/test shared scheduling and APL contracts without claiming game rules; add versioned mechanic resolvers and gated profiles; connect certified profiles to native UI; measure and certify before enabling recommendations/optional bag indicators.

Each block requires focused tests, regression checks, documentation and accurate coverage. Never wait for unavailable client evidence to improve independent pure components. Do not broaden a supported profile by suppressing warnings.

Required unresolved domains: mana/energy/rage/combo rules, regeneration states, casts/channels/shared cooldowns/charges, weapon outcomes, damage/healing/overheal, auras/procs/stacks/periodics, mitigation/threat/absorbs/incoming damage, pets/summons, multiple targets/death, talents/racials/item effects/enchants/sets, advanced APL, every legal equipment combination, exhaustive-versus-heuristic search reporting, cancellation/invalidation, localization and real-client automation-free QA.