"""Inspect local snapshots against a verified catalog without executing a sim."""
import argparse
import json
from pathlib import Path
from companion.snapshots import discover, read_all
from .catalog import Catalog
from .normalize import normalize
from .item_mapping import audit


def audit_character(snapshot, catalog, summary=False):
    # A failed talent conversion must not suppress independently captured gear.
    character = snapshot["character"]
    out = {"character": {k: character.get(k) for k in ("class", "race", "level")},
           "addonVersion": snapshot.get("addonVersion"),
           "capturedAt": snapshot.get("capturedAt"),
           "talentStatus": snapshot.get("talentStatus"),
           "talentReason": snapshot.get("talentReason"),
           "talentEntries": len(snapshot["talents"]),
           "identity": None, "identityError": None}
    try:
        out["identity"] = normalize(snapshot)["identity"]
    except (ValueError, KeyError, TypeError) as exc:
        out["identityError"] = str(exc)
    try:
        result = audit(snapshot, catalog)
        if summary:
            result["blockedItems"] = [r for r in result.pop("rows") if r["status"] == "blocked"]
        out.update(result)
    except (ValueError, KeyError, TypeError) as exc:
        out.update({"status":"mapping_audit_failed","simulationReady":False,"gearError":str(exc)})
    return out


def main():
    p = argparse.ArgumentParser(description=__doc__)
    sources = p.add_mutually_exclusive_group(required=True)
    sources.add_argument("--wow-dir", type=Path)
    sources.add_argument("--snapshot", type=Path)
    p.add_argument("--summary", action="store_true", help="Show counts and blocked items only")
    a = p.parse_args()
    try:
        catalog = Catalog.load()
        records, errors = read_all([a.snapshot] if a.snapshot else discover(a.wow_dir))
        if not records:
            raise ValueError("No readable snapshots: " + "; ".join(errors))
        output = [audit_character(record["snapshot"], catalog, a.summary) for record in records]
        print(json.dumps({"catalog":catalog.summary(),"characters":output,"errors":errors},ensure_ascii=False,indent=2))
    except (OSError, ValueError, KeyError, TypeError) as exc:
        p.exit(1, f"GearForge: {exc}\n")


if __name__ == "__main__":
    main()
