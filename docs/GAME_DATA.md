# Native Talent Identity Index (0.1.18-alpha)

Talent categories use the pinned `sim/core/dbcenums/spellmods.go` and the generated effect, aura and class-mask rows. Arctic Reach and Permafrost semantics come from `sim/mage/talents_frost.go`; Shadow Bolt cast-time dispatch for Bane follows `sim/warlock/talents_destruction.go`. Test-only race pairs come from `ClassRaceCapabilities` in `sim/core/character_constants.go` (Undead is represented as Scourge). Missing semantic evidence is not inferred from effect amounts.

Leveling talent scope follows pinned `sim/mage/talents_frost.go`: Winter's Chill stacks are for Cone of Cold; Frostbite grants Fingers of Frost charges at cast result and reduces the impact roll so the combined chance is preserved. The partial trial uses the root-immune assumption, not a general freeze model. The [GetSpellHitModifier API contract](https://warcraft.wiki.gg/wiki/API_GetSpellHitModifier) documents non-rating spell hit and lists Forever. When the observed modifier and rating bonus are both captured, global spell hit effects use that effective sum without reapplication. The custom server's talent-specific contribution still needs live confirmation.

Starter rank ladders: `sim/{mage,druid,priest,shaman,warlock}/spell_data_auto_gen.go` at Forever revision `933a712647a31ac12184a430ad664a904ec385f6`. The generated direct data supplies minimum level, base scaling and coefficients. All 11 Frostbolt rows in the pinned `sim/core/spelldata/spells_auto_gen.go` specify 28 yd/s. The leveling trial uses captured effective cast timing and cost without reapplying talents or racials; this is not a reconstruction of level-based conversions or evidence of live outcome parity.

`python scripts/generate_talent_data.py --download` fetches nine JSON talent trees from revision `933a712647a31ac12184a430ad664a904ec385f6` into ignored `.gearforge/upstream-talents/` and generates `addon/GearForge/TalentData.lua`. `--check` regenerates in memory and compares with the committed output. Existing Python definition IDs/ranks must match the downloaded pinned trees or generation fails. Each source SHA-256, revision and version is embedded. The compact output contains 467 definitions, internal field names, associated spell IDs, maximum ranks and tree identity. Source licenses are retained in the addon notice.

`TalentResolver.inspect` validates class, level, captured IDs, duplicate entries and ranks, reporting tree point totals and unresolved effects. It also infers dominant/tied/unspent trees. Mapping is not talent build legality, spell-rank selection or implemented mechanics. The identity resolver leaves every selected effect unresolved; the separate `TalentEffects` component applies supported effects and reports its own coverage. Full combat certification remains false, including empty builds. Tests exercise all definitions and all nine classes at levels 1, 10, 46 and 60; this is index coverage, not all-level combat parity.

## Native Mechanic Data

Generate from the local pinned reference with:

```sh
python -B -m scripts.generate_spell_mechanics .gearforge/forever-933a712647a31ac12184a430ad664a904ec385f6/sim/core/spelldata/spells_auto_gen.go
python -B -m scripts.generate_spell_mechanics .gearforge/forever-933a712647a31ac12184a430ad664a904ec385f6/sim/core/spelldata/spells_auto_gen.go --check
```

The generator verifies spell Git blob `c531a945d950386bc3b1ff637e32c0a44b59b61c`, item Git blob `f9ed5ac208fd4563b9eafeb02cc8eb239015e293`, and the existing nine-tree identity projection. `SpellMechanicData.lua` contains raw masks, rank curves, full power rows and the base 18820 on-use record. Raw costs retain upstream units (including rage tenths), cost-per-level and periodic drain; their presence is not implemented resource semantics. Generated records are not hand-edited. Pinned-Go-format extraction reuses the existing strict-blob reader and numeric JSON parsing; it is not a general Go parser. Tests cover four-word masks, rank curves and preservation of the last/multiple power fields.

The runtime handler allowlist is deliberately separate from raw data. Static mage modifiers follow `parse_effects_table.go`, `ladder.go` and `spell.go`; some handlers retain unresolved subeffects. Source agreement and unit expectations are not executed Go parity. The complete Frost upstream APL requires mechanics beyond the strict native translator.

# Game data acquisition: upstream spell store

Pinned upstream: https://github.com/wowsims/forever/tree/933a712647a31ac12184a430ad664a904ec385f6 (v1.0.19). The upstream spelldata package preserves raw coefficients, level ranges, power costs, targets, cooldowns and effects. Its AverageAt/MinAt/MaxAt accessors support explicit levels even though the full upstream simulator fixes player level 60.

Development only: with a compatible Go toolchain and a clean source checkout at the pinned revision:

    python scripts/import_spell_data.py --source "PATH_TO_WOWSIMS_SOURCE"

The extractor runs upstream Go code, preserves every spell record and exports raw level ladders for explicitly stated direct damage/leech effects (not all effect kinds). This does not imply the spell store covers every learned ability or models every mechanic. Output is ignored locally; no user character data is used. It must not be bundled or treated as a combat model without validating coverage, size, mechanics, client version and distribution rights. Extraction has not yet been executed against the pinned source.

The addon uses Lua. Production data will need a compact, verified runtime representation; no player should need Go, Python or the web.

0.1.10: a compact generated subset of 511 direct single-enemy magical damage components has been extracted from the actual pinned 8,562-spell source blob c531a945d950386bc3b1ff637e32c0a44b59b61c. The raw subset preserves numeric coefficients and effect count; it does not certify complete spell behavior. Reproduce with scripts/generate_direct_spell_data.py using the exact Go source file. Upstream MIT notice included. Lua SpellModel computes raw mean with capped level scaling and school power; float32 intermediate rounding is not yet reproduced exactly. For level 46 spell 10179 at 134 spell power, raw mean 357.676, matching the midpoint 358 of the previously observed tooltip within rounding; this is one sanity check, not combat parity. Other effects, talents and character stat changes remain unmodeled. No live DPS displayed.
