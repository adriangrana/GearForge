# Coverage Matrix

Evidence levels: N = not implemented; I = implemented; U = unit tested; P = verified against pinned upstream; C = verified in client; V = production validated. A higher level is never inferred from a lower one.

## Character Profiles

| Class | Trees / Configurations | Levels 1-9 | Levels 10-59 | Level 60 | Full DPS/HPS/mitigation |
| --- | --- | --- | --- | --- | --- |
| Warrior | Arms / Fury / Protection / hybrids | N | N | N | Unsupported |
| Paladin | Holy / Protection / Retribution / hybrids | N | N | N | Unsupported |
| Hunter | Beast Mastery / Marksmanship / Survival / hybrids | N | N | N | Unsupported |
| Rogue | Assassination / Combat / Subtlety / hybrids | N | N | N | Unsupported |
| Priest | Discipline / Holy / Shadow / hybrids | N | N | N | Unsupported |
| Shaman | Elemental / Enhancement / Restoration / hybrids | N | N | N | Unsupported |
| Mage | Arcane / Fire / Frost / hybrids | N | N | N | Unsupported |
| Warlock | Affliction / Demonology / Destruction / hybrids | N | N | N | Unsupported |
| Druid | Balance / Feral / Restoration / hybrids | N | N | N | Unsupported |

Class-independent capture and item-stat UI do not change these statuses. Direct magical benchmarks are partial components, not supported combat profiles. No specialization, race or talent combination is certified.

## Components

| Component | Evidence | Boundary |
| --- | --- | --- |
| Direct spell data | I, U importer | 511 components, 8562 source records; not complete spell mechanics |
| Rating conversions | I, U | Pinned level 1-60 table; interactions not certified |
| Spell damage / magic outcomes | I, U | Ordinary outcomes and direct components only |
| Synthetic CombatKernel | I, U | Event queue, direct/raw healing, resource accounting, cost/cooldown timing, bounded execution; no game parity |
| Paired comparison | I, U | Synthetic profiles; no legal gear certification |
| Capture / tooltip hooks | I, U | Partial/API failures, resource provenance, settings and duplicate-line mocks; live coverage absent |
| Native gear window | I | No visual/live certification |
| Equipment candidates / swaps | I, U | Structural only; class/unique/proficiency restrictions unresolved |
| External engine bridge | I, U | Guarded level-60 requests; transport is not native parity |
| Talent data / native identity resolver | I, U | 467 pinned definitions; nine-class dominant/hybrid/unspent inference, no build legality |
| TalentEffects | I, U; sourced formulas | Supported static effects in 15 mage handlers, raw input provenance required; partial/unknown effects remain blockers; no executed upstream parity |
| ResourceModel / channels / shared cooldowns | I, U; sourced mana timing | Explicit mana rates, 100 ms credits, positive-cost five-second window/paid-channel extension; no stat derivation or interrupts |
| Conditional APL / auras / procs / periodic effects | I, U synthetic | Structured conditions, strict upstream subset translator, timing/stacks, explicit ICD; full class policies still blocked |
| ItemEffects / temporary power | I, U; pinned catalog | Base 18820 on-use, direct coefficient and talent interaction; no periodic snapshots, variant/equip certification, sets or enchants |
| SimulationRunner / cache | I, U | Complete-input keys, coalescing, LRU, cancellation, invalidation, cooperative budget; not live measured |
| Weapons / pets / incoming damage / effective healing | N | Required per profile |
| Full gear optimizer / bag indicators | N | Must wait for certified mechanics and legality |
| Production-ready profile | N | No P/C/V certification |