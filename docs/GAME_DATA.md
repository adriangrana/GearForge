# Game data acquisition: upstream spell store

Pinned upstream: https://github.com/wowsims/forever/tree/933a712647a31ac12184a430ad664a904ec385f6 (v1.0.19). The upstream spelldata package preserves raw coefficients, level ranges, power costs, targets, cooldowns and effects. Its AverageAt/MinAt/MaxAt accessors support explicit levels even though the full upstream simulator fixes player level 60.

Development only: with a compatible Go toolchain and a clean source checkout at the pinned revision:

    python scripts/import_spell_data.py --source "PATH_TO_WOWSIMS_SOURCE"

The extractor runs upstream Go code, preserves every spell record and exports raw level ladders for explicitly stated direct damage/leech effects (not all effect kinds). This does not imply the spell store covers every learned ability or models every mechanic. Output is ignored locally; no user character data is used. It must not be bundled or treated as a combat model without validating coverage, size, mechanics, client version and distribution rights. Extraction has not yet been executed against the pinned source.

The addon uses Lua. Production data will need a compact, verified runtime representation; no player should need Go, Python or the web.
