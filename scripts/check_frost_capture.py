"""Run the full pinned Frost APL in WoWSims from capture-shaped reference inputs."""

import argparse
import json
from pathlib import Path
import subprocess
from math import sqrt
from statistics import mean, stdev
from tempfile import TemporaryDirectory

from simulator.catalog import Catalog, DEFAULT_PATH, REVISION
from simulator.engine import check_version, context, metric_summary, prepare
from simulator.frost_capture import build_pair, load_rotation
from simulator.normalize import DATA


ROOT = Path(__file__).resolve().parents[1]
DURATIONS = (30, 60, 120, 300)
SEED = 12345


def reference_capture(talent_string):
    talents = [{"definitionId": definition, "rank": int(digit)}
               for ranks, tree in zip(talent_string.split("-"), DATA["classes"]["MAGE"])
               for digit, (definition, _) in zip(ranks, tree["talents"]) if digit != "0"]
    equipped, bags = [], []
    for item_id, item_level, destination, location in (
            (22403, 61, equipped, {"location": "equipped", "slot": 2}),
            (18814, 78, bags, {"location": "bag", "bag": 0, "slot": 1, "equippable": True})):
        destination.append(dict(id=item_id, itemLevel=item_level, modifierStatus="ok", enchantId=0,
                                randomSuffixId=0, itemString=f"item:{item_id}::::::::60::::0", **location))
    return {"schemaVersion": 2, "character": {"class": "MAGE", "race": "Human", "level": 60},
            "talentStatus": "ok", "talents": talents, "equipped": equipped, "bags": bags}


def execute(engine, request, iterations):
    with TemporaryDirectory(prefix="gearforge-frost-") as temporary:
        path = Path(temporary) / "request.json"
        path.write_text(json.dumps(request, allow_nan=False), encoding="utf-8")
        run = subprocess.run([str(engine.resolve()), "sim", "--infile", str(path)],
                             check=True, capture_output=True, text=True, timeout=600)
    result = json.loads(run.stdout)
    metrics = metric_summary(result, iterations)
    player = result["raidMetrics"]["parties"][0]["players"][0]
    active_actions = [action for action in player["actions"] if any(
        any(target.get(key, 0) for key in ("casts", "manualCasts", "damage", "critDamage", "tickDamage", "misses"))
        for target in action["targets"])]
    output = {"metrics": metrics, "actions": active_actions, "resources": player["resources"],
            "playerAuras": player["auras"], "targetAuras":
            [target["auras"] for target in result["encounterMetrics"]["targets"]]}
    if request["simOptions"].get("saveAllValues"):
        samples = player["dps"].get("allValues", [])
        if len(samples) != iterations:
            raise ValueError("WoWSims did not return the paired sample vector")
        output["samples"] = samples
    return output


def native_runner(rotation, target_count=1, paired=False, isolated=False):
    from lupa.lua51 import LuaRuntime

    runtime = LuaRuntime()
    namespace = runtime.table()
    load = runtime.eval('function(path, ns) assert(loadfile(path))("GearForge", ns) end')
    for module in ("SpellMechanicData", "BuffModel", "EquipmentModel", "MagicOutcome", "EventQueue",
                   "ResourceModel", "APL", "TalentData", "TalentResolver", "TalentEffects", "CombatKernel",
                   "DirectSpellData", "SpellModel", "CharacterStats", "FrostReference", "PerformanceCompare"):
        load((ROOT / "addon" / "GearForge" / f"{module}.lua").as_posix(), namespace)
    policy = runtime.table_from(rotation, recursive=True)
    run = runtime.eval('''function(ns, capture, rotation, duration, bag, slot, iterations, seed, targetCount, paired, isolated)
        local encounter={durationMs=duration*1000,
            targetLevel=63,distanceYards=28,reactionMs=100,buffPolicy="self",frostPolicy="frost_movement_reference",
            oracleRotation=rotation,targetCount=targetCount}
        if isolated then encounter.frostPolicy=nil;encounter.oracleRotation=nil end
        local pair,reason,coverage=ns.FrostReference.buildCapturePair(capture,bag,slot,encounter)
        if not pair and coverage then
            for _,missing in ipairs(coverage.unresolved) do reason=reason.." "..missing.definitionId end
        end
        assert(pair,reason)
        if paired then
            local job=ns.PerformanceCompare.newJob(pair.baseline,pair.alternative,iterations,seed)
            while not job:step(25) do end
            return job:result().metrics.dps
        end
        local function simulate(profile)
            local job=ns.CombatKernel.newJob(profile,iterations,seed)
            while not job:step(10) do end
            local result=job:result()
            local actions={}
            for _,action in ipairs(profile.actions) do
                local key=action.spellId or action.itemId
                local row=result.actions[action.id]
                if key and row then actions[key]=row end
            end
            return {dps=result.metrics.dps,actions=actions}
        end
        return simulate(pair.baseline),simulate(pair.alternative)
    end''')

    def compare(capture, bag_slot, duration, iterations, upstream):
        capture = {**capture, "spellbook": {"status": "captured", "entries": [
            {"id": spell, "passive": False} for spell in (10157, 10181, 10161, 1240047, 12472, 1953, 13033, 12051, 10187)]}}
        values = run(namespace, runtime.table_from(capture, recursive=True), policy, duration, *bag_slot, iterations,
                 SEED, target_count, paired, isolated)
        if paired:
            output = dict(values.items())
            output["deltaCI95"] = dict(output["deltaCI95"].items())
            return output
        output = []
        for value, reference in zip(values, upstream):
            actions = {key: dict(row.items()) for key, row in value["actions"].items()}
            output.append({"dps": dict(value["dps"].items()), "actions": actions,
                           "minusWoWSims": value["dps"]["mean"] - reference["metrics"]["dps"]["mean"]})
        return output

    return compare


def paired_delta(before, after):
    values = [right-left for left, right in zip(before, after, strict=True)]
    degrees = len(values)-1
    if degrees < 30:
        raise ValueError("Paired intervals require at least 31 trials")
    delta, se = mean(values), stdev(values)/sqrt(len(values))
    half = (1.96+2.373/degrees+2.836/(degrees*degrees))*se
    return {"baseline": mean(before), "alternative": mean(after), "delta": delta, "deltaSE": se,
            "deltaCI95": {"low": delta-half, "high": delta+half}}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--engine", required=True, type=Path)
    parser.add_argument("--catalog", default=DEFAULT_PATH, type=Path)
    parser.add_argument("--apl", default=ROOT / ".gearforge" / f"forever-{REVISION}" /
                        "ui/specs/mage/dps/apls/frost.apl.json", type=Path)
    parser.add_argument("--capture", type=Path)
    parser.add_argument("--bag-slot", type=int, nargs=2, default=(0, 1), metavar=("BAG", "SLOT"))
    parser.add_argument("--iterations", type=int, default=100)
    parser.add_argument("--output", type=Path)
    parser.add_argument("--compare-native", action="store_true", help="compare the public reference captures in Lua")
    parser.add_argument("--targets", type=int, choices=(1, 3), default=1)
    parser.add_argument("--paired", action="store_true", help="compare trial-level DPS deltas and two extra slot controls")
    args = parser.parse_args()
    if args.paired and (args.capture or args.targets != 1 or args.iterations < 31):
        parser.error("--paired requires public single-target fixtures and at least 31 iterations")
    if args.compare_native and args.capture:
        parser.error("--compare-native only supports the public reference captures")
    version = check_version(args.engine)
    catalog, rotation = Catalog.load(args.catalog), load_rotation(args.apl)
    compare_native = native_runner(rotation, args.targets, args.paired) if args.compare_native or args.paired else None
    if args.capture:
        captures = {"export": json.loads(args.capture.read_text(encoding="utf-8-sig"))}
    else:
        preset = json.loads((ROOT / "tests/fixtures/engine/frost-baseline.json").read_text(encoding="utf-8"))
        talents = preset["raid"]["parties"][0]["players"][0]["talentsString"]
        captures = {"public_preset": reference_capture(talents),
                    "one_point_unspent": reference_capture(talents.replace("--05", "--04", 1))}
        if args.paired:
            for name, old, new, destination in (("chest_power_loss", (10021, 45), (2034, 25), 5),
                                                 ("waist_crit_gain", None, (18405, 62), 6)):
                capture = reference_capture(talents)
                if old:
                    capture["equipped"].append(dict(capture["equipped"][0], id=old[0], itemLevel=old[1],
                                                   itemString=f"item:{old[0]}::::::::60::::0", slot=destination))
                capture["bags"][0].update(id=new[0], itemLevel=new[1], itemString=f"item:{new[0]}::::::::60::::0")
                captures[name] = capture
    rows = []
    for scenario, capture in captures.items():
        for duration in ((30,) if scenario in ("chest_power_loss", "waist_crit_gain") else DURATIONS):
            pair = build_pair(capture, catalog, rotation, tuple(args.bag_slot), duration=duration, target_level=63)
            if args.targets != 1:
                for request in pair:
                    targets = request["encounter"]["targets"]
                    targets.extend(dict(targets[0]) for _ in range(args.targets-1))
            baseline, alternative = (prepare(request, 60, args.iterations, SEED) for request in pair)
            if context(baseline) != context(alternative):
                raise ValueError("Comparison requests differ beyond equipment")
            if args.paired:
                for request in (baseline, alternative):
                    request["simOptions"]["saveAllValues"] = True
            before, after = (execute(args.engine, request, args.iterations) for request in (baseline, alternative))
            rows.append({"scenario": scenario, "durationSeconds": duration, "baseline": before,
                         "alternative": after, "deltaDps": after["metrics"]["dps"]["mean"] - before["metrics"]["dps"]["mean"]})
            if compare_native:
                rows[-1]["native"] = compare_native(capture, args.bag_slot, duration, args.iterations, (before, after))
            if args.paired:
                rows[-1]["wowsimsPaired"] = paired_delta(before.pop("samples"), after.pop("samples"))
    if args.paired:
        isolated = {"type": "TypeAPL", "priorityList": [
            {"action": {"castSpell": {"spellId": {"spellId": 10181}}}}]}
        run_isolated = native_runner(isolated, paired=True, isolated=True)
        for name in ("public_preset", "chest_power_loss", "waist_crit_gain"):
            capture = {**captures[name], "talents": [{"definitionId": 135309, "rank": 5}]}
            pair = build_pair(capture, catalog, isolated, tuple(args.bag_slot), duration=30, target_level=63)
            results = []
            for entry in pair:
                request = prepare(entry, 60, args.iterations, SEED)
                request["simOptions"]["saveAllValues"] = True
                results.append(execute(args.engine, request, args.iterations))
            before, after = results
            native = run_isolated(capture, args.bag_slot, 30, args.iterations, results)
            oracle = paired_delta(before["samples"], after["samples"])
            rows.append({"scenario": "isolated_" + name, "durationSeconds": 30, "deltaDps": oracle["delta"],
                         "native": native, "wowsimsPaired": oracle})
    scope = "frost_oracle_diagnostic" if compare_native else "external_frost_reference_only"
    result = {"scope": scope, "version": version, "level": 60, "targetLevel": 63,
              "iterations": args.iterations, "seed": SEED, "targets": args.targets, "rows": rows}
    if args.output:
        args.output.write_text(json.dumps(result, indent=2, allow_nan=False), encoding="utf-8")
        print(json.dumps([{key: row[key] for key in ("scenario", "durationSeconds", "deltaDps")} for row in rows]))
    else:
        print(json.dumps(result, indent=2, allow_nan=False))


if __name__ == "__main__":
    main()