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
| TalentEffects | I, U; sourced formulas | Static effects in 15 Mage, 2 Warlock and 1 Priest handler; raw inputs required; unsupported effects remain blockers; no executable upstream parity |
| ResourceModel / channels / shared cooldowns | I, U; sourced timing | Mana, base energy, outgoing and explicit resolved incoming rage, single-target combo, miss refunds, limited channel interrupts and sequential charges |
| Conditional APL / auras / procs / periodic effects | I, U synthetic | Strict upstream subset with single-target periodic activity/duration, timing/stack consumption and explicit ICD; full class policies still blocked |
| ItemEffects / temporary power | I, U; pinned catalog | Base 18820 on-use; direct power and explicit dynamic/application tick power; no variant/equip certification, sets or enchants |
| SimulationRunner / cache | I, U | Complete-input keys, coalescing, LRU, cancellation, invalidation, cooperative budget; not live measured |
| Melee outcomes | I, U; sourced order and formulas | Weapon AP, off-hand penalty, cast resets, white table and basic special table; no gear/level probability derivation or armor |
| Learned ranks | I, U | Highest active ID from complete book and explicit ordered ladder; no automatic APL ID replacement or profile certification |
| Frostbolt control | I, U; isolated CLI parity | Exact trained rank, supported static talents, completion cost and projectile travel; three level-60 action comparisons, plus source-backed level-4 fixture |
| Frost capture bridge | I, U; external executable matrix | Schema-2 Mage, level 60, pinned full APL in CLI, physical neck alternative and catalog mapping; no native gear reconstruction or confirmed live export |
| Capture-based Frost reference | I, U; scoped comparison only | Physical static neck pair; separate base, gear, talents and own/external Arcane Intellect family; Winter's Chill impact and Cone consumption; reaction-aware aura conditions and independent kernel procs. Full policy, remaining spells, non-reference equipment and client certification absent. |
| Full Frost vertical | N | Static prepull timing tested in Lua; actual reactive APL, Frost procs, comparable native stats and legal equipment, live leveling evidence, and certified tooltip results remain open |
| Pets / incoming damage / effective healing | N | Required per profile |
| Full gear optimizer / bag indicators | N | Must wait for certified mechanics and legality |
| Production-ready profile | N | No P/C/V certification |