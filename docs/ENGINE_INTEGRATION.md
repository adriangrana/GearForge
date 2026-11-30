# Engine integration: stage 1

Pinned upstream WoWSims Forever v1.0.19: https://github.com/wowsims/forever/releases/tag/v1.0.19

The release CLI accepts RaidSimRequest JSON via sim --infile and outputs RaidSimResult JSON. Its Player schema has no level field and core.CharacterLevel is 60. GearForge therefore rejects levels 1–59 at this adapter boundary; this is not a change to the target scope.

Experimental bridge accepts fully constructed single-character requests with explicit APL, not a GearForge addon export. It verifies CLI version, fixes seed and iterations, rejects differing encounter/rotation/etc. across comparisons, and extracts reported player metrics. The output is not certified simulation coverage. No invented estimates or use of level-60 results for leveling characters.

Next: automate acquisition of build-versioned game data, map snapshots to upstream player requests, resolve rotations per spec, verify item restrictions/effects, then perform real CLI parity tests and design the level-aware extension. Class and ability behavior must be modeled from verified mechanics. Do not just change the constant to 46.

Windows: download wowsimcli_windows_amd64.zip from the pinned release if using x64 Windows, verify the archive against the release checksums.txt, extract the executable outside the repository. Run:

    python -m simulator.engine --engine "C:/path/to/wowsimcli.exe" --check

For development only, with valid upstream RaidSimRequest JSON files:

    python -m simulator.engine --engine "C:/path/to/wowsimcli.exe" --level 60 baseline.json alternative.json

The existing legacy compare.py remains a low-level CLI experiment and does not apply these guards. Prefer engine.py for new work. UI simulation stays disabled until validated.

## Real CLI smoke test

Run from GearForge root after installing the pinned binary:

    python -m simulator.engine --engine "C:/path/to/wowsimcli.exe" --level 60 --iterations 100 tests/fixtures/engine/frost-baseline.json tests/fixtures/engine/frost-no-head.json

This tests actual CLI transport and metric extraction with upstream presets, not the user's level-46 Mage. Do not claim parity based on this test.
