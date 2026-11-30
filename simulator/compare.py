"""Compare actual WoWSims Forever RaidSimRequest JSON files via its local CLI.

This is not a character-snapshot converter or automatic gear optimizer yet.
"""
import argparse
import json
import math
import subprocess
from pathlib import Path


def read_dps(result):
    if result.get("error"):
        raise ValueError(f"Simulator error: {result['error']}")
    raid = result.get("raidMetrics", result.get("raid_metrics", {}))
    dps = raid.get("dps", {}).get("avg")
    if isinstance(dps, bool) or not isinstance(dps, (int, float)) or not math.isfinite(dps) or dps < 0:
        raise ValueError("Missing or invalid raid DPS")
    return float(dps)


def compare(engine, paths):
    rows = []
    for path in paths:
        request = json.loads(path.read_text(encoding="utf-8"))
        if not isinstance(request, dict) or "raid" not in request:
            raise ValueError(f"{path}: expected RaidSimRequest, not an addon snapshot")
        command = [str(engine), "sim", "--infile", str(path.resolve())]
        run = subprocess.run(command, capture_output=True, text=True, timeout=600, check=True)
        result = json.loads(run.stdout)
        rows.append({"file": str(path), "dps": read_dps(result)})
    baseline = rows[0]["dps"]
    for row in rows:
        row["delta_dps"] = round(row["dps"] - baseline, 4)
        row["delta_pct"] = round(100 * (row["dps"] - baseline) / baseline, 4) if baseline else None
    return sorted(rows, key=lambda row: -row["dps"])


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--engine", required=True, type=Path, help="Path to WoWSims Forever wowsimcli executable")
    parser.add_argument("requests", nargs="+", type=Path, help="Baseline request, then alternatives")
    args = parser.parse_args()
    try:
        print(json.dumps(compare(args.engine.resolve(), args.requests), indent=2))
    except (OSError, ValueError, subprocess.SubprocessError) as exc:
        parser.exit(1, f"GearForge: {exc}\n")


if __name__ == "__main__":
    main()
