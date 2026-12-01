# Coverage Matrix

Evidence levels: N = not implemented; I = implemented; U = unit tested; P = verified against pinned upstream; C = verified in client; V = production validated. A higher level is never inferred from a lower one.

Hybrid hover and read-only inventory diagnostics: I/U for API selection and simulated instance responses, including items absent from the pinned index. No C/V for actual Forever modifier inclusion or legality. The [pinned equipment coverage](EQUIPMENT_CATALOG_COVERAGE.md) is a separate upstream data boundary.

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

Leveling components (U): class- and race-independent effective stat inputs, five caster starter priorities, a Frostbolt trial and a conditional Fire Blast priority. Synthetic Mage inputs cover levels 1-60 (no Frostbolt before level 4), with a separate Frostbolt talent matrix across four races. Client integration (C) applies only to the 15-second Frostbolt trial at level 48, not to damage accuracy. Full profile coverage above is unchanged.

| Component | Evidence | Boundary |
| --- | --- | --- |
| Direct spell data | I, U importer | 511 components, 8562 source records; not complete spell mechanics |
| Rating conversions | I, U | Pinned level 1-60 table; interactions not certified |
| Spell damage / magic outcomes | I, U | Ordinary outcomes and direct components only |
| Synthetic CombatKernel | I, U | Event queue, direct/raw healing, resource accounting, cost/cooldown timing, bounded execution; no game parity |
| Paired comparison | I, U | Synthetic profiles; no legal gear certification |
| Automatic partial gear performance | I, U | Supported static single slots; Mage observed-stat projection, paired per-ability damage/DPS and sampling interval; no measured combat accuracy |
| Capture / tooltip hooks | I, U | Partial/API failures, resource provenance, settings and duplicate-line mocks; live coverage absent |
| Native gear window | I | No visual/live certification |
| Equipment candidates / swaps | I, U | Structural only; class/unique/proficiency restrictions unresolved |
| External engine bridge | I, U | Guarded level-60 requests; transport is not native parity |
| Talent data / native identity resolver | I, U | 467 pinned definitions; nine-class dominant/hybrid/unspent inference, no build legality |
| TalentEffects | I, U; sourced formulas | 29 candidate static effect rows across seven classes; inputs and masks are checked, relevant unsupported effects still block |
| ResourceModel / channels / shared cooldowns | I, U; sourced timing | Mana, base energy, outgoing and explicit resolved incoming rage, single-target combo, miss refunds, limited channel interrupts and sequential charges |
| Conditional APL / auras / procs / periodic effects | I, U synthetic | Strict upstream subset with single-target periodic activity/duration, timing/stack consumption and explicit ICD; full class policies still blocked |
| ItemEffects / temporary power | I, U; pinned catalog | Base 18820 on-use; direct power and explicit dynamic/application tick power; no variant/equip certification, sets or enchants |
| SimulationRunner / cache | I, U | Complete-input keys, coalescing, LRU, cancellation, invalidation, cooperative budget; not live measured |
| Melee outcomes | I, U; sourced order and formulas | Weapon AP, off-hand penalty, cast resets, white table and basic special table; no gear/level probability derivation or armor |
| Learned ranks | I, U | Highest active ID from complete book and explicit ordered ladder; no automatic APL ID replacement or profile certification |
| Frostbolt control | I, U; isolated CLI parity | Exact trained rank, supported static talents, completion cost and projectile travel; three level-60 action comparisons, plus source-backed level-4 fixture |
| Frost capture bridge | I, U; external executable matrix | Schema-2 Mage 60, pinned full APL in CLI, physical single-slot cloth and neck alternatives; no confirmed live export |
| Capture-based Frost reference | I, U; scoped comparison only | 319 catalog-derived static items in ten single slots; Human/Gnome Mage 60 and Dwarf humanoid diagnostic. The original Human APL runs in Lua against one or three fixed bosses with scoped Blizzard and per-target Winter's Chill. No client certification. |
| Full Frost vertical | N | General gear legality, other racial effects, low-level stat dependencies, full encounter mechanics and certified tooltip results remain open |
| Pets / incoming damage / effective healing | N | Required per profile |
| Full gear optimizer / bag indicators | N | Must wait for certified mechanics and legality |
| Production-ready profile | N | No P/C/V certification |