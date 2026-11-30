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
- Kernel channels, shared cooldowns and mana five-second/tick rules now have component tests. Ability charges, channel interruption, resource-rate changes, energy/rage generation/refunds and real combat profiles remain absent. Mana rates must be provided explicitly; effective client rates cannot be assumed to describe an unequipped baseline.
- Runner checks its CPU budget between events. Preparation, one event, result copy, garbage collection or a callback may overrun it. Windows/Lupa measurement is not a WoW frame-time guarantee. Tooltip analytical candidate enumeration is still synchronous and does not use the simulation cache.
- Talent-point distribution infers dominant/tied/unspent trees without validating prerequisites, level budgets or role. Fifteen mage handlers apply their supported static effects; threat, intellect dependencies, range and proc portions can remain unresolved within those handlers. Other classes have identity mapping only. Every real profile remains uncertified.
- Captures cannot distinguish every successful-but-empty API response from an incomplete client load; real-client observations are needed. Buff lists, pets, racials, professions, full weapon skills and equip effect decomposition remain incomplete.
- APL imports a strict subset of upstream structured tables. Full Frost and other class policies still require prepull, reaction time, extra action types, target auras, channel interruption and learned rank arbitration. Unknown operations block import rather than disappearing. Synthetic target count does not mean multiple-target damage.
- Temporary spell/healing power currently applies to direct actions only and rejects profiles with channels/periodics until snapshot rules exist. The 18820 on-use handler is catalog-base only, level 60+, and does not resolve variants, enchants, sets, other item procs, legality or equipment capture. It must not imply that an unknown effect is zero.

Keep confirmed fixes out of this unresolved list after tests pass; record them in PROGRESS.md. No private fixtures or credentials should be included in evidence.