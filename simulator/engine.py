"""Pinned external combat engine bridge. Experimental, no snapshot conversion yet."""
import argparse
import copy
import json
import math
import subprocess
from pathlib import Path
from tempfile import TemporaryDirectory

ENGINE_VERSION = "1.0.19"
MAX_ITERATIONS = 50000
MAX_REQUESTS = 20
METRICS = ("dps", "hps", "dtps", "tmi", "threat", "tto")


def check_version(engine):
    run = subprocess.run([str(engine.resolve()), "version"], capture_output=True,
                         text=True, check=True, timeout=15)
    version = run.stdout.strip().removeprefix("v")
    if version != ENGINE_VERSION:
        raise ValueError(f"Expected WoWSims Forever {ENGINE_VERSION}, got {version!r}")
    return version


def prepare(request, level, iterations, seed):
    if type(level) is not int or level != 60:
        raise ValueError("Pinned upstream engine only models player level 60")
    if type(iterations) is not int or not 1 <= iterations <= MAX_ITERATIONS:
        raise ValueError("Invalid iteration count")
    if type(seed) is not int or not 1 <= seed < 2**63:
        raise ValueError("A positive 64-bit seed is required")
    if not isinstance(request, dict) or "sim_options" in request:
        raise ValueError("Expected camelCase RaidSimRequest JSON")
    data = copy.deepcopy(request)
    parties = data.get("raid", {}).get("parties", [])
    players = [p for party in parties for p in party.get("players", []) if p]
    if len(players) != 1:
        raise ValueError("Only individual single-player requests supported in this bridge")
    player = players[0]
    if "level" in player or "characterLevel" in player:
        raise ValueError("Unexpected level override; upstream does not support it")
    if not player.get("class") or not player.get("race"):
        raise ValueError("Request needs class and race")
    if not player.get("rotation", {}).get("priorityList"):
        raise ValueError("Request needs an explicit executable APL rotation")
    if player["rotation"].get("type") != "TypeAPL":
        raise ValueError("Auto/simple rotations must be resolved by the upstream UI first")
    encounter = data.get("encounter", {})
    duration = encounter.get("duration")
    if type(duration) not in (int, float) or not math.isfinite(duration) or not 0 < duration <= 3600:
        raise ValueError("Invalid encounter duration")
    if not 1 <= len(encounter.get("targets", [])) <= 40:
        raise ValueError("Request needs explicit encounter targets")
    if data.get("type") not in (None, "SimTypeIndividual", 1):
        raise ValueError("Expected individual simulation type")
    data["type"] = "SimTypeIndividual"
    data["simOptions"] = {"iterations": iterations, "randomSeed": str(seed)}
    data.pop("requestId", None)
    return data


def context(request):
    """Strip only equipment; everything else must match across alternatives."""
    data = copy.deepcopy(request)
    for party in data["raid"]["parties"]:
        for player in party.get("players", []):
            if player:
                player.pop("equipment", None)
    return data


def metric_summary(result, iterations):
    if result.get("error"):
        raise ValueError(f"Engine error: {result['error']}")
    if result.get("iterationsDone") != iterations:
        raise ValueError("Engine did not report the requested iteration count")
    parties = result.get("raidMetrics", {}).get("parties", [])
    players = [p for party in parties for p in party.get("players", []) if p]
    if len(players) != 1:
        raise ValueError("Expected one player metrics record")
    out = {}
    for key in METRICS:
        obj = players[0].get(key)
        if not isinstance(obj, dict):
            continue
        avg, stdev = obj.get("avg"), obj.get("stdev")
        if not all(type(v) in (int, float) and math.isfinite(v) and v >= 0 for v in (avg, stdev)):
            continue
        out[key] = {"mean": avg, "stdev": stdev}
    if not out:
        raise ValueError("No finite player metrics returned")
    return out


def compare_requests(engine, paths, level, iterations=1000, seed=12345):
    if not 1 <= len(paths) <= MAX_REQUESTS:
        raise ValueError("Expected 1–20 requests")
    requests = [prepare(json.loads(path.read_text(encoding="utf-8-sig")), level,
                        iterations, seed) for path in paths]
    if any(context(req) != context(requests[0]) for req in requests[1:]):
        raise ValueError("Alternatives must differ only in equipment")
    version = check_version(engine)
    rows = []
    with TemporaryDirectory(prefix="gearforge-") as directory:
        for index, request in enumerate(requests):
            source = Path(directory) / f"request-{index}.json"
            source.write_text(json.dumps(request, allow_nan=False), encoding="utf-8")
            run = subprocess.run([str(engine.resolve()), "sim", "--infile", str(source)],
                                 capture_output=True, text=True, check=True, timeout=600)
            rows.append({"file": paths[index].name, "baseline": index == 0,
                         "metrics": metric_summary(json.loads(run.stdout), iterations)})
    base = rows[0]["metrics"]
    for row in rows:
        row["delta"] = {k: v["mean"] - base[k]["mean"]
                        for k, v in row["metrics"].items() if k in base}
    return {"status": "experimental_external_results", "engine": f"WoWSims Forever {version}",
            "playerLevel": level, "iterations": iterations, "seed": seed,
            "warning": "Caller-supplied requests; item legality and combat-model parity not yet certified.",
            "rows": rows}


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--engine", type=Path, required=True)
    p.add_argument("--check", action="store_true")
    p.add_argument("--level", type=int)
    p.add_argument("--iterations", type=int, default=1000)
    p.add_argument("--seed", type=int, default=12345)
    p.add_argument("requests", type=Path, nargs="*")
    a = p.parse_args()
    try:
        if a.check:
            print(f"WoWSims Forever {check_version(a.engine)}: CLI version OK")
        else:
            print(json.dumps(compare_requests(a.engine, a.requests, a.level, a.iterations, a.seed), indent=2))
    except (OSError, ValueError, TypeError, KeyError, AttributeError, subprocess.SubprocessError) as exc:
        p.exit(1, f"GearForge: {exc}\n")


if __name__ == "__main__":
    main()
