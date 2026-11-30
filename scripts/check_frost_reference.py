"""Compare a deliberately isolated Frostbolt control with the pinned CLI."""

import argparse
import json
import math
from pathlib import Path
import subprocess
from tempfile import TemporaryDirectory

from lupa.lua51 import LuaRuntime

from simulator.engine import check_version, prepare


ROOT = Path(__file__).resolve().parents[1]
SPELL_ID = 10181
ITERATIONS = 100
DURATION = 12
SEED = 12345
NECK_ID = 18814
NECK_SPELL_POWER = 34


def request(spell_power, neck_id=None):
    stats = [0] * 6
    stats[5] = spell_power
    pseudo_stats = [0] * 39
    pseudo_stats[13] = 100
    pseudo_stats[15] = -100
    player = {
        "race": "RaceUndead", "class": "ClassMage", "mage": {"options": {}},
        "equipment": {"items": [{}, {"id": neck_id}] if neck_id else []},
        "bonusStats": {"apiVersion": 3, "stats": stats, "pseudoStats": pseudo_stats},
        "talentsString": "--05", "distanceFromTarget": 28,
        "rotation": {"type": "TypeAPL", "priorityList": [
            {"action": {"castSpell": {"spellId": {"spellId": SPELL_ID}}}},
        ]},
    }
    return prepare({
        "type": "SimTypeIndividual", "raid": {"parties": [{"players": [player]}]},
        "encounter": {"duration": DURATION, "targets": [{"level": 60, "mobType": "MobTypeHumanoid"}]},
    }, 60, ITERATIONS, SEED)


def external(engine, spell_power, neck_id=None):
    with TemporaryDirectory(prefix="gearforge-frost-") as temporary:
        path = Path(temporary) / "request.json"
        path.write_text(json.dumps(request(spell_power, neck_id)), encoding="utf-8")
        process = subprocess.run([str(engine.resolve()), "sim", "--infile", str(path)],
                                 check=True, capture_output=True, text=True, timeout=60)
    result = json.loads(process.stdout)
    if result.get("error") or result.get("iterationsDone") != ITERATIONS:
        raise ValueError(f"Invalid WoWSims result: {result.get('error')}")
    player = result["raidMetrics"]["parties"][0]["players"][0]
    frostbolt = next(action for action in player["actions"] if action["id"].get("spellId") == SPELL_ID)
    targets = frostbolt["targets"]
    damage = sum(target.get("damage", 0) for target in targets)
    ranges = [target["ranges"]["0"] for target in targets if target.get("hits")]
    if len(ranges) != 1 or ranges[0]["aggregatorData"]["n"] != ITERATIONS * 4:
        raise ValueError("Expected four unresisted Frostbolt hits per trial")
    mana = next(resource for resource in player["resources"]
                if resource["id"].get("spellId") == SPELL_ID and resource["type"] == "ResourceTypeMana")
    return {"action_dps": damage / (ITERATIONS * DURATION), "reported_player_dps": player["dps"]["avg"],
            "damage_mean_se": ranges[0]["stdev"] / math.sqrt(ITERATIONS * 4),
            "mana_spent": -mana["gain"] / ITERATIONS,
            "casts": sum(target.get("casts", 0) for target in targets) / ITERATIONS,
            "hits": sum(target.get("hits", 0) for target in targets) / ITERATIONS,
            "crits": sum(target.get("crits", 0) for target in targets) / ITERATIONS}


def native(spell_power):
    runtime = LuaRuntime()
    namespace = runtime.table()
    load = runtime.eval('function(path, ns) assert(loadfile(path))("GearForge", ns) end')
    for module in ("EventQueue", "ResourceModel", "TalentData", "TalentResolver", "SpellMechanicData",
                   "TalentEffects", "APL", "CombatKernel", "DirectSpellData", "SpellModel", "FrostReference"):
        load((ROOT / "addon" / "GearForge" / f"{module}.lua").as_posix(), namespace)
    run = runtime.eval('''function(ns, spellId, spellPower, duration, seed)
        local snapshot={character={class="MAGE",level=60},talentStatus="ok",talents={{definitionId=135309,rank=5}},
            spellbook={status="captured",entries={{id=spellId,passive=false}}}}
        local stats={provenance="base_without_talents",spellPower=spellPower,hit=1,crit=0,
            castHaste=1,mana=3000,castingRegen=0,idleRegen=0}
        local profile=assert(ns.FrostReference.build(snapshot,stats,{durationMs=duration*1000,targetLevel=60,distanceYards=28}))
        local result=ns.CombatKernel.simulate(profile,seed)
        local frostbolt=result.actions.frostbolt
        return {action_dps=result.dps,casts=frostbolt.casts,hits=frostbolt.hits,crits=frostbolt.crits,
            mana_spent=result.spent.mana}
    end''')
    return dict(run(namespace, SPELL_ID, spell_power, DURATION, SEED).items())


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--engine", required=True, type=Path)
    args = parser.parse_args()
    version = check_version(args.engine)
    rows = [{"spellPower": power, "wowsims": external(args.engine, power), "native": native(power)}
            for power in (0, 40)]
    rows.append({"neckItemId": NECK_ID, "spellPower": NECK_SPELL_POWER,
                 "wowsims": external(args.engine, 0, NECK_ID), "native": native(NECK_SPELL_POWER)})
    print(json.dumps({"scope": "frostbolt_control_only", "version": version, "level": 60,
                      "iterations": ITERATIONS, "seed": SEED, "rows": rows}, indent=2))
    for row in rows:
        upstream, local = row["wowsims"], row["native"]
        tolerance = 3 * upstream["damage_mean_se"] * upstream["hits"] / DURATION
        if (any(upstream[key] != local[key] for key in ("casts", "hits", "crits", "mana_spent"))
            or abs(upstream["action_dps"] - local["action_dps"]) > tolerance):
            raise SystemExit("Isolated Frostbolt control differs; full profile parity is not implied.")


if __name__ == "__main__":
    main()