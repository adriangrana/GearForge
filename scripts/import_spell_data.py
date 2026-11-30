"""Generate an auditable local spell-data artifact from pinned upstream Go sources."""
import argparse
import hashlib
import json
import subprocess
from pathlib import Path
from tempfile import NamedTemporaryFile

REVISION = "933a712647a31ac12184a430ad664a904ec385f6"
ROOT = Path(__file__).resolve().parents[1]


def validate_rows(rows):
    if not isinstance(rows, list) or not rows:
        raise ValueError("Empty or invalid spell store")
    ids = set()
    for row in rows:
        spell = row["spell"]
        sid = spell["ID"]
        if type(sid) is not int or sid <= 0 or sid in ids:
            raise ValueError("Invalid or duplicate spell ID")
        ids.add(sid)
        for effect in row["effects"]:
            raw = effect["raw"]
            if raw["SpellID"] != sid:
                raise ValueError(f"Effect ownership mismatch for spell {sid}")
            amounts = effect.get("amounts")
            if amounts is not None and [a["level"] for a in amounts] != list(range(1, 61)):
                raise ValueError(f"Invalid level ladder for spell {sid}")
    return len(ids)


def run(source, output):
    source = source.resolve()
    revision = subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=source, text=True).strip()
    if revision != REVISION:
        raise ValueError(f"Expected upstream revision {REVISION}, got {revision}")
    if subprocess.check_output(["git", "status", "--porcelain", "--untracked-files=no"], cwd=source, text=True).strip():
        raise ValueError("Upstream tracked files must be clean")
    exporter = ROOT / "scripts" / "export_spelldata.go"
    with NamedTemporaryFile() as temp:
        subprocess.run(["go", "run", str(exporter)], cwd=source, stdout=temp, check=True, timeout=600)
        temp.seek(0)
        data = temp.read()
    rows = json.loads(data)
    count = validate_rows(rows)
    artifact = {"upstream": "wowsims/forever", "revision": REVISION, "status": "raw_game_data_not_combat_validated",
                "sourceSha256": hashlib.sha256(data).hexdigest(), "spellCount": count, "spells": rows}
    output.parent.mkdir(parents=True, exist_ok=True)
    output.write_text(json.dumps(artifact, ensure_ascii=False, separators=(",", ":"), allow_nan=False), encoding="utf-8")
    print(f"Exported {count} spell records to {output}")


if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--source", type=Path, required=True)
    p.add_argument("--output", type=Path, default=ROOT / ".gearforge" / "spell-data-v1.0.19.json")
    a = p.parse_args()
    run(a.source, a.output)
