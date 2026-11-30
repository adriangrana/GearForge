# GearForge

Gear optimization and combat simulation for World of Warcraft: Forever.

**0.1.1-alpha — P0, not yet a complete Top Gear simulator.** Target client interface 16001. Real client testing pending.

## Install the addon

Download this repository as ZIP, or clone it. Copy the entire `addon/GearForge` folder to your Forever installation's `Interface/AddOns/` directory, so it contains `GearForge/GearForge.toc`. Restart WoW, enable GearForge on the AddOns screen and log in. Type `/gearforgesim` or `/gearforge` to open the JSON export window; Ctrl+C copies its selected contents. `/gearforge status` reports the latest capture counts.

The addon captures equipped item IDs, plain item strings, enchant IDs, random suffix IDs, item metadata and available item stats, backpack and equipped bag entries, character level/class/race, build, and active trait definition IDs/ranks. Captures are refreshed on login, bag/equipment/talent changes and level changes. `/reload` or logout flushes the per-character SavedVariables file to disk (normally under WTF/Account/.../realm/character/SavedVariables/GearForge.lua). Capture is read-only and nothing is transmitted. The export includes character name and realm: redact if sharing publicly.

## Local simulator experiment

Install Python 3.10+ and obtain a matching WoWSims Forever `wowsimcli` binary from https://github.com/wowsims/forever/releases or build it following upstream docs. Prepare two real RaidSimRequest JSON files for the same single-character encounter with different gear. Run:

    python simulator/compare.py --engine PATH_TO_WOWSIMCLI baseline.json alternative.json

The tool ranks actual engine results against the first request. It does not yet convert the addon snapshot to RaidSimRequest or generate gear combinations. Keep encounter, rotation, buffs, seeds and iterations consistent. Do not use unvalidated results for unsupported character levels.

## Development

    python -m unittest discover -s tests -v
    python scripts/package.py

The latter generates a ZIP containing GearForge/ at its root. No external Python dependencies. Tests mock the engine, and do not establish combat-model or in-client correctness.

## Upstream references

- https://github.com/wowsims/forever (combat simulation)
- https://github.com/wowsims/forever/blob/main/docs/commands.md (CLI contract)
- https://github.com/wowsims/exporter (Forever API reference and talent mapping approach)
- https://github.com/Thunderz96/forever-addon-kit (client interface reference)

See [roadmap](docs/ROADMAP.md). MIT license. Independent community project, not affiliated with Blizzard or WoWSims.

## Leveling limitation

The upstream simulator currently fixes CharacterLevel to 60 (sim/core/constants.go). The Player request has no level field. Do not use its DPS output as a level-46 prediction. Level-aware combat simulation requires a separately validated engine. Schema v2 exports item metadata when available and records missing modifier data explicitly. Real-client verification is pending.
