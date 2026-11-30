# GearForge Engineering Rules

- The Lua addon is the product. Python, Go and Lupa are optional development tools, never player dependencies.
- Read docs/PROGRESS.md, docs/KNOWN_LIMITATIONS.md and the relevant nearby tests before continuing. Keep the implementation plan, coverage and validation reports current.
- Do not report full character DPS from the partial tooltip benchmark or synthetic CombatKernel. Unsupported mechanics must block certification, not silently become zero effects.
- Support all Forever classes, talent configurations and levels 1-60 eventually; no level-60 constants at lower levels without evidence. No invented coefficients or attribute weights.
- Use pinned, attributed data. Do not hand-edit generated spell records. Database presence does not prove implemented mechanics or equip legality.
- Lua modules use `local _, ns = ...` and explicit TOC load order. Keep combat rules pure and WoW API adapters defensive. Use Lua 5.1-compatible syntax and APIs.
- State units explicitly: milliseconds, probabilities in [0,1], client percentages in percentage points. The client intellect-to-crit API returns a fraction.
- Preserve full item strings, physical instance identity, good SavedVariables on incomplete capture, and character/encounter identity in comparisons.
- Never equip, cast, automate gameplay, execute SavedVariables, read private captures except read-only, or commit personal data.
- Keep edits focused, add a reproducer before fixing observed behavior, and validate each slice. Do not overwrite pre-existing changes.
- Tests: `python -B -m unittest discover -s tests -v`; `python -m pip install -r requirements-dev.txt`; `python scripts/test_lua.py`. Individual Lua scripts can be supplied as arguments or run with native Lua 5.1.
- Package: `python scripts/package.py`. Only addon runtime files and required license notices belong in the ZIP. No captures, tools, tests or Python.
- Unit tests, upstream parity, live-client verification and production validation are distinct evidence levels. Record exact commands and unverified gates.
- Do not push or publish without explicit authorization. No installation into the game directory is required for development tests.