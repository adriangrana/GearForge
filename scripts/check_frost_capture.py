"""Run the full pinned Frost APL in WoWSims from capture-shaped reference inputs."""

import argparse
import json
from pathlib import Path
import subprocess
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
    return {"metrics": metrics, "actions": active_actions, "resources": player["resources"],
            "playerAuras": player["auras"], "targetAuras":
            [target["auras"] for target in result["encounterMetrics"]["targets"]]}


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
    args = parser.parse_args()
    version = check_version(args.engine)
    catalog, rotation = Catalog.load(args.catalog), load_rotation(args.apl)
    if args.capture:
        captures = {"export": json.loads(args.capture.read_text(encoding="utf-8-sig"))}
    else:
        preset = json.loads((ROOT / "tests/fixtures/engine/frost-baseline.json").read_text(encoding="utf-8"))
        talents = preset["raid"]["parties"][0]["players"][0]["talentsString"]
        captures = {"public_preset": reference_capture(talents),
                    "one_point_unspent": reference_capture(talents.replace("--05", "--04", 1))}
    rows = []
    for scenario, capture in captures.items():
        for duration in DURATIONS:
            pair = build_pair(capture, catalog, rotation, tuple(args.bag_slot), duration=duration, target_level=63)
            baseline, alternative = (prepare(request, 60, args.iterations, SEED) for request in pair)
            if context(baseline) != context(alternative):
                raise ValueError("Comparison requests differ beyond equipment")
            before, after = (execute(args.engine, request, args.iterations) for request in (baseline, alternative))
            rows.append({"scenario": scenario, "durationSeconds": duration, "baseline": before,
                         "alternative": after, "deltaDps": after["metrics"]["dps"]["mean"] - before["metrics"]["dps"]["mean"]})
    result = {"scope": "external_frost_reference_only", "version": version, "level": 60, "targetLevel": 63,
              "iterations": args.iterations, "seed": SEED, "rows": rows}
    if args.output:
        args.output.write_text(json.dumps(result, indent=2, allow_nan=False), encoding="utf-8")
        print(json.dumps([{key: row[key] for key in ("scenario", "durationSeconds", "deltaDps")} for row in rows]))
    else:
        print(json.dumps(result, indent=2, allow_nan=False))


if __name__ == "__main__":
    main()