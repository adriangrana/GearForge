# GearForge roadmap

- P0: Forever 16001 client capture, JSON contract, package, CLI comparison scaffold.
- P0 acceptance: login, /gearforge, equipment/bag completeness, active talents, /reload persistence and no Lua errors on a real client.
- P1: map game inventory slots and item-link modifiers to the upstream EquipmentSpec, talent definitions to upstream tree order, validate level and supported spells. Pin upstream release and verify a known Mage fixture against it.
- P2: automatically import SavedVariables without executing Lua; enumerate legal combinations, enforce class/level, unique items, paired rings/trinkets and two-hand/off-hand rules. Compare baseline and alternatives in the same encounter, buffs, rotation, iterations and seed; reject unsupported items/levels.
- P3: local dashboard with Top Gear, Quick Sim and explicit uncertainty; Windows integration and automatic file watching.
- P4: CurseForge packaging and release review after real client tests. No API keys in the repo.
- Future: quest/loot upgrades, leveling-focused encounter profiles, in-game cached recommendations only if compatible with addon rules.

No CierzoAI dependency. No automatic gear changes, combat actions, game memory access, or transmission of personal data. Never present a static score as simulated DPS.
