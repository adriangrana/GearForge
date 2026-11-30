# Game data acquisition: upstream spell store

Pinned upstream: https://github.com/wowsims/forever/tree/933a712647a31ac12184a430ad664a904ec385f6 (v1.0.19). The upstream spelldata package preserves raw coefficients, level ranges, power costs, targets, cooldowns and effects. Its AverageAt/MinAt/MaxAt accessors support explicit levels even though the full upstream simulator fixes player level 60.

Development only: with a compatible Go toolchain and a clean source checkout at the pinned revision:

    python scripts/import_spell_data.py --source "PATH_TO_WOWSIMS_SOURCE"

The extractor runs upstream Go code, preserves every spell record and exports raw level ladders for explicitly stated direct damage/leech effects (not all effect kinds). This does not imply the spell store covers every learned ability or models every mechanic. Output is ignored locally; no user character data is used. It must not be bundled or treated as a combat model without validating coverage, size, mechanics, client version and distribution rights. Extraction has not yet been executed against the pinned source.

The addon uses Lua. Production data will need a compact, verified runtime representation; no player should need Go, Python or the web.

0.1.10: a compact generated subset of 511 direct single-enemy magical damage components has been extracted from the actual pinned 8,562-spell source blob c531a945d950386bc3b1ff637e32c0a44b59b61c. The raw subset preserves numeric coefficients and effect count; it does not certify complete spell behavior. Reproduce with scripts/generate_direct_spell_data.py using the exact Go source file. Upstream MIT notice included. Lua SpellModel computes raw mean with capped level scaling and school power; float32 intermediate rounding is not yet reproduced exactly. For level 46 spell 10179 at 134 spell power, raw mean 357.676, matching the midpoint 358 of the previously observed tooltip within rounding; this is one sanity check, not combat parity. Other effects, talents and character stat changes remain unmodeled. No live DPS displayed.
