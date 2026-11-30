# Known Limitations

## Product Gates

- No complete native game profile, Top Gear optimizer, certified class APL, weapon/pet model or effective healing/mitigation model exists. Some sourced talent and item effects now execute in component tests, not complete profiles.
- The optional diagnostic tooltip chooses a single-spell analytical reference. New settings default to off; explicit existing preferences are preserved. It does not use the new engine modifiers and is not full character DPS. Missing effects, legality and talent interactions prevent trustworthy whole-character recommendations.
- Full source datasets are not sufficient mechanic implementations. Lower-level base stats and game rules need independent evidence; upstream CharacterLevel=60 cannot certify leveling.
- No live-client verification during this work. The local game path supplied by the user is not evidence of accessible APIs or a running character.

## Audit Findings To Resolve

- Capture protection, tooltip rating math, settings preservation, malformed companion records, unknown header upgrades and package license have focused regression fixes. Client semantics remain unverified live.
- Tooltip haste projection now requires rating-only haste from GetCombatRatingBonus; hit requires both rating and modifier APIs. Missing components suppress numerical output. This may reduce coverage on clients with unavailable APIs.
- Item context 0/1 remains the observed ordinary-layout assumption; no certification of all suffix/context semantics exists.
- Incoming rage requires resolved inputs; it is not incoming combat or mitigation. The pinned assumed armor curve includes estimates, not measured parity at every level. Combo is single-target with explicit builders and finishers; target changes, combo-dependent damage and talent procs are not modeled. Miss refunds require explicit per-action fractions. Mana rates must be provided explicitly; lag, fractional energy resets and rate changes remain unsupported.
- Runner checks its CPU budget between events. Preparation, one event, result copy, garbage collection or a callback may overrun it. Windows/Lupa measurement is not a WoW frame-time guarantee. Tooltip analytical candidate enumeration is still synchronous and does not use the simulation cache.
- Talent-point distribution infers dominant/tied/unspent trees without validating prerequisites, level budgets or role. Fifteen Mage, two Warlock and one Priest handler apply supported static effects; other classes still have identity mapping only. Every real profile remains uncertified.
- Captures cannot distinguish every successful-but-empty API response from an incomplete client load; real-client observations are needed. Buff lists, pets, racials, professions, full weapon skills and equip effect decomposition remain incomplete.
- APL imports a strict subset of upstream structured tables. Channel cuts are evaluated after ticks with GCD ready and no latency model. Full class policies still require prepull, reaction time, extra action types, target auras and learned rank arbitration. Unknown operations block import rather than disappearing. Synthetic target count does not mean multiple-target damage.
- Temporary power requires explicit per-tick coefficients and a dynamic or application policy; this does not snapshot other modifiers. Base 18820 on-use does not resolve variants, enchants, sets, other item procs, legality or equipment capture. Unknown effects are not zero.
- White and basic special outcomes use explicit probabilities. The kernel supports explicit hardcast resets, not interrupted casts, dynamic haste, weapon skill, dual-wield miss, armor derivation or all variants of physical specials.
- The Frostbolt control models mean direct damage against one target with supplied hit, crit and mana inputs. It does not derive outcomes from target level, model slow or Frost proc ordering, resolve equipment, or consume real captures. The WoWSims v1.0.19 CLI compares level-60 action damage only; the level-4 fixture does not establish client parity. Full Frost uses a distinct policy with prepull, reactive cooldowns and target auras, and remains blocked from the tooltip.
- The pinned WoWSims Ice Lance implementation (1240047) does not model server-scripted effects 1238153 and 1238154. Matching the CLI cannot by itself prove these effects immaterial to a live Frost profile. Client observations or a sourced description of the effects are required before certification.

Keep confirmed fixes out of this unresolved list after tests pass; record them in PROGRESS.md. No private fixtures or credentials should be included in evidence.