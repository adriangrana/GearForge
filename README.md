# GearForge

Gear optimization and combat simulation for World of Warcraft: Forever.

**0.1.24-experimental: hybrid item stat comparisons, not a complete Top Gear simulator.** Target client interface 16001. Live verification of this release is pending.

Current engineering status: [progress](docs/PROGRESS.md), [implementation plan](docs/IMPLEMENTATION_PLAN.md), [coverage](docs/COVERAGE_MATRIX.md), [validation](docs/VALIDATION_REPORT.md), [limitations](docs/KNOWN_LIMITATIONS.md). Sections below retain historical milestone notes.

## Install the addon

Use the development ZIP produced by `python scripts/package.py`, or clone the repository and copy `addon/GearForge` to the client's `Interface/AddOns/` directory. Restart WoW, enable GearForge and log in. The partial diagnostic is off for new settings; activate it with `/gearforge preview auto` or the native toggle. Existing explicit preferences are preserved. `/gearforge` opens the native equipment window; `/gearforge export` opens JSON, and `/gearforge status` reports capture/profile status. This alpha is not certified for publication.

The addon captures equipped item IDs, plain item strings, enchant IDs, random suffix IDs, item metadata and available item stats, backpack and equipped bag entries, character level/class/race, build, and active trait definition IDs/ranks. Captures are refreshed on login, bag/equipment/talent changes and level changes. `/reload` or logout flushes the per-character SavedVariables file to disk (normally under WTF/Account/.../realm/character/SavedVariables/GearForge.lua). Capture is read-only and nothing is transmitted. The export includes character name and realm: redact if sharing publicly.

Use `/gearforge diagnose` out of combat for a fresh read-only report of equipped and bag items. It reports client API responses, exact instance payloads and coverage blockers without writing a snapshot. Client-observed tooltip deltas can include items outside the pinned catalog; they are not equip-legality checks or DPS estimates.

## Local simulator experiment

The optional external engine is not used by the native tooltip or the Lua test kernel.

Install Python 3.10+ and obtain a matching WoWSims Forever `wowsimcli` binary from https://github.com/wowsims/forever/releases or build it following upstream docs. Prepare two real RaidSimRequest JSON files for the same single-character encounter with different gear. Run:

    python simulator/compare.py --engine PATH_TO_WOWSIMCLI baseline.json alternative.json

The tool ranks actual engine results against the first request. It does not yet convert the addon snapshot to RaidSimRequest or generate gear combinations. Keep encounter, rotation, buffs, seeds and iterations consistent. Do not use unvalidated results for unsupported character levels.

## Development

    python -m unittest discover -s tests -v
    python -m pip install -r requirements-dev.txt
    python scripts/test_lua.py
    python scripts/package.py

The latter generates a ZIP containing GearForge/ at its root. Lupa is used only for development tests with Lua 5.1; the addon and optional companion do not depend on it. Tests mock the engine, and do not establish combat-model or in-client correctness.

## Upstream references

- https://github.com/wowsims/forever (combat simulation)
- https://github.com/wowsims/forever/blob/main/docs/commands.md (CLI contract)
- https://github.com/wowsims/exporter (Forever API reference and talent mapping approach)
- https://github.com/Thunderz96/forever-addon-kit (client interface reference)

See [roadmap](docs/ROADMAP.md). MIT license. Independent community project, not affiliated with Blizzard or WoWSims.

## Leveling limitation

The upstream simulator currently fixes CharacterLevel to 60 (sim/core/constants.go). The Player request has no level field. Do not use its DPS output as a level-46 prediction. Level-aware combat simulation requires a separately validated engine. Schema v2 exports item metadata when available and records missing modifier data explicitly. Real-client verification is pending.

## In-game weapon comparison (Mage alpha)

`/gearforge` or `/gearforge compare` lists current weapon stats and alternatives from bags, including a dagger or sword plus a held offhand. It compares reported item stats, not DPS. It excludes fishing poles and items above the character level; actual equip restrictions, weapon proficiency, effects, enchants and set bonuses are not modeled. `/gearforge export` still opens JSON. The full itemString is preserved; the classic suffix field may be zero for items with additional bonus fields.

## Local companion (P0 integration preview)

No new addon version needed: use 0.1.2-alpha and type /reload once to write SavedVariables. From the repository root with Python 3.10+:

    py -m companion --wow-dir "C:\\path\\to\\ForeverClient" --port 3210

Use the actual client directory containing both WTF and Interface, not the AddOns folder. On Linux/macOS use python3 instead of py. Visit http://127.0.0.1:3210. The companion reads per-character GearForge.lua files, refreshes every five seconds, and never executes Lua. For test JSON use --snapshot PATH instead of --wow-dir. Data updates on game /reload or logout, not continuously during gameplay. Bind is loopback only; do not expose the service through public tunnels. Current view is static item comparison, not simulated DPS. Run python -m unittest discover -s tests -v to test the importer and comparison.

## Combat diagnostics (0.1.3-alpha)

Type `/gearforge spells` out of combat to display Frostbolt learned ranks, client-reported cast times, mana costs, descriptions and current character combat stats, when available. The optional `combat` field in the existing schema v2 is saved automatically. This is data acquisition, not a DPS simulator. Rank IDs follow the upstream Forever spell list. Unknown client API values remain unknown. Validate on a real client before using the data for any combat calculation.

## Universal scope and UI preview (0.1.4-alpha)

The local companion has character overview, gear selection, encounter configuration and results views. It saves only encounter preferences in browser memory and exports a local draft JSON on request; simulation execution is disabled until a validated engine is available. Candidate selection is not a guarantee of equip legality. Update the addon and type /gearforge spellbook to test dynamic C_SpellBook capture across classes. The optional schema v2 spellbook field preserves spell IDs, resource costs and available combat stats; pet spells, hidden ranks and flyouts are not yet guaranteed. No DPS is fabricated. See docs/SIMULATION_ARCHITECTURE.md.

## Gear search foundation

The generic candidate generator supports ordinary combat slots and bounded structural enumeration for every class. Top Gear shows a raw upper bound for all bag candidates, not a verified legal combination count. It does not yet certify dual-wield, special two-hand talents, unique restrictions or class proficiency. Run `python -m unittest discover -s tests -v` to exercise the regression fixtures.

## Pinned combat engine bridge (experimental)

See [engine integration](docs/ENGINE_INTEGRATION.md). This is a guarded bridge for fully formed level-60 upstream requests, not an automated simulator for addon snapshots. All levels remain a product requirement.

## Versioned item catalog and mapping audit

Run `python -m simulator.catalog --download` once to fetch the pinned official database into ignored local `.gearforge/`. The raw bytes are verified against the pinned Git blob SHA. Then run `python -m simulator.audit --wow-dir "PATH_TO_CLIENT"` to inspect item mapping. Unknown bonus lists, extra modifiers, scaling mismatches, ambiguous enchants and absent items are blocked rather than discarded. Mapping success is not legality, effect parity or simulation readiness. The audit does not upload snapshots or execute the combat engine.

### Talent capture diagnostics (0.1.5-alpha)

The addon no longer refreshes character data during PLAYER_LOGOUT, when trait APIs may be unavailable. It persists the last in-world capture; a delayed login refresh and PLAYER_ENTERING_WORLD help initialization. Use /gearforge status before /reload to inspect talent status and reason. Audit --summary now reports gear independently of talent failures; no simulation is enabled by incomplete talent data. Live confirmation required.

## Standalone addon-first preview (0.1.7-alpha)

`/gearforge` opens a native equipment comparison window for all classes, with searchable bag alternatives, paired weapon swaps, per-slot replacements, item quality colors and tooltips, and positive/negative captured-stat deltas. No companion installation is required. This is an unweighted item-stat comparison, not a DPS recommendation. Class/proficiency, uniqueness, set bonuses, effects, enchant differences and exceptional weapon rules are not fully validated. The previous Mage-only text diagnostic remains at `/gearforge weapons`; `/gearforge export` still supports the optional local companion. Run `lua tests/test_gear_options.lua` when a Lua interpreter is installed. Native UI requires live validation.

### 0.1.8-alpha

Native comparison table separates current, alternative and delta columns. Weapon DPS is shown per weapon in neutral color, not summed into character DPS or mixed with additive stats. Paging selects a visible option. Live-client UI confirmation pending.

### 0.1.9-alpha: native simulation kernel

The standalone addon now includes a pure Lua experimental discrete-event kernel. It accepts synthetic test profiles only; the UI does not yet expose simulated performance. See [native kernel](docs/COMBAT_KERNEL.md).

### 0.1.10-alpha

`/gearforge model` shows raw direct magical damage components for matching learned spells, using the bundled versioned 511-record subset. It is not a rotation simulation or a DPS prediction. See docs/GAME_DATA.md. Run `lua tests/test_spell_model.lua` for regression checks.

### 0.1.11-alpha: opt-in native tooltip benchmark

Use `/gearforge preview SPELL_ID` with a supported learned cast-time direct magical damage spell from `/gearforge model`. Hover a different single-slot armor item. GearForge reads live spell power and cast time, compares the generic spell-power difference, and shows the idealized direct-only DPS (raw expected damage / fixed cast cadence), absolute and percentage change. No overall performance verdict. This deliberately excludes crits, misses, resource constraints, other stat changes, buffs/talent modifiers not present in the input, rotations and effects. Weapon pairs, rings, trinkets and unsupported instant/short casts are excluded for now. `/gearforge preview off` disables it; reload also clears the opt-in. Client hook needs validation. No automatic equip or cast actions. Run `lua tests/test_direct_preview.lua`.

### 0.1.12-alpha

The opt-in direct-only tooltip benchmark now supports ordinary weapons, rings, trinkets, ranged slots and empty slots. It lists hypothetical replacement cases separately and subtracts both equipped weapons for a two-handed candidate. Off-hand-only candidates are not evaluated with an equipped two-hander, because a compatible main-hand replacement would be required. No equip legality, exceptional weapon rules, item procs or full combat DPS are certified. Manual preview activation remains required.

### 0.1.13-alpha

Higher-contrast item tooltip labels and shorter bright warnings. Added spell rating conversions from the pinned upstream `assets/db_inputs/basestats-forever/CombatRatings.txt` (all levels 1–60: crit 14, hit 10, haste 10 per percentage point). The direct-only benchmark now models generic spell haste rating changes through the current live cast time and haste percent, provided the resulting cast remains >=1500 ms. It refuses ambiguous rating aliases and unresolved haste cases. Crit/hit conversions exist but are not yet included in damage; intellect, talents, procs, mana, encounter and full rotation remain unmodeled. Haste interactions require live validation. Run `lua tests/test_rating_model.lua`.

### 0.1.14-alpha

The partial native tooltip benchmark is enabled automatically by default after a valid in-world capture, with per-character settings persisted separately from the export. It chooses the supported learned cast-time direct spell with highest raw damage per cast second among candidates without a recorded individual cooldown. This is a generic fallback reference, not a detected spec or real rotation. Unsupported characters receive no numeric estimate. A toggle in `/gearforge` disables/enables the tooltip; `/gearforge preview SPELL_ID` remains an optional manual override, `/gearforge preview auto` resets it. Spell, talent, gear and level changes invalidate the old profile before recapture. Live validation and Lua tests pending.

### 0.1.15-alpha

The automatic single-spell benchmark includes expected ordinary magical hit and crit outcomes using the current school crit and character spell hit, plus item rating deltas. Target defaults to same level; the native window target button cycles +0/+1/+2/+3 and saves the choice. The level-relative hit table and ordinary 150% magic crit assumption derive from pinned upstream tests and formulas. Zero resistance assumed. This remains a partial model: not every raw direct spell necessarily uses ordinary magical outcomes; talent-specific damage/crit modifiers, intellect changes, mana, effects and rotations are not modeled. No melee simulation or gear legality claim. New Lua tests authored; client validation pending.

### 0.1.16-alpha

When replacing a two-hander, native tooltips now evaluate the hovered one-hand candidate alone and alongside structurally compatible complementary items captured in bags. Hovering a held off-hand can likewise consider a main-hand partner. At most four partial results are shown, with explicit companion names; class/unique/proficiency and special effects remain unverified. Item intellect deltas are projected into spell crit through the client `GetSpellCritChanceFromStat(4, value)` when available, using live effective intellect plus raw item delta. Missing API or invalid response is explicitly marked as intellect not calculated. Attribute multipliers, talents and item effects remain unmodeled. No automatic equip or full DPS claim. Run `lua tests/test_swap_model.lua`.

### 0.1.17-alpha

Correct intellect-to-spell-crit conversion: the client API returns a fraction, while the outcome model uses percentage points. Multiply the difference by 100. This matches the API usage in Narcissus's Camelot stat sheet (https://github.com/Peterodox/Narcissus/blob/master/Narcissus/Modules/CharacterFrame/StatSheet/Data_Camelot.lua); Forever live verification remains necessary. The tooltip explicitly identifies projected intellect crit when present. Full talent and rotation modeling remain required.

### 0.1.18-alpha: Reliability And Shared Engine Contracts

Partial captures now preserve SavedVariables on observed API failures. Tooltip hit includes rating bonus; haste projects rating independently of multiplicative buffs. Settings survive reactivation, unsupported benchmark profiles show a coverage notice, and missing live equipment prevents numerical comparisons.

The synthetic-only engine now uses a deterministic event queue, incremental trials, conditional APL, periodic replacement, timed stacking auras and bounded explicit procs. Paired jobs enforce the same APL/context and support cancellation. A native frame runner provides bounded queued work, complete-input cache keys, LRU eviction and event-driven invalidation. No synthetic job is submitted as player DPS.

The generated native talent index maps 467 definitions across nine classes. Tree-point inference distinguishes dominant, hybrid and unspent builds without claiming legality. Separate sourced handlers now apply supported static effects from 15 mage talents to unmodified component profiles, including critical bonus, damage, cast time and mana cost. Unknown effect parts remain explicit.

The shared engine includes channels, shared cooldowns, 100 ms mana credits with five-second suppression, temporary direct spell/healing power, and strict translation of a subset of upstream APL tables. The base Talisman of Ephemeral Power on-use effect executes from verified catalog data. Complete class rotations, remaining talents/procs/sets/enchants, stat reconstruction and legal Top Gear are still implementation work; these mechanics are not wired as whole-character tooltip DPS.

Capture adds current resources and attribute provenance. Development CI runs Python and Lua 5.1 tests; ZIPs include both licenses. Current local verification: 42 Python tests and 20 Lua scripts pass. See the current coverage and validation reports before interpreting results.
