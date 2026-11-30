"""Inspect local snapshots against a verified catalog without executing a sim."""
import argparse
import json
from pathlib import Path
from companion.snapshots import discover, read_all
from .catalog import Catalog
from .normalize import normalize
from .item_mapping import audit


def main():
    p = argparse.ArgumentParser(description=__doc__)
    sources = p.add_mutually_exclusive_group(required=True)
    sources.add_argument("--wow-dir", type=Path)
    sources.add_argument("--snapshot", type=Path)
    a = p.parse_args()
    try:
        catalog = Catalog.load()
        records, errors = read_all([a.snapshot] if a.snapshot else discover(a.wow_dir))
        if not records:
            raise ValueError("No readable snapshots: " + "; ".join(errors))
        output = []
        for record in records:
            snapshot = record["snapshot"]
            try:
                identity = normalize(snapshot)["identity"]
                output.append({"identity":identity,**audit(snapshot,catalog)})
            except (ValueError, KeyError, TypeError) as exc:
                errors.append(str(exc))
        print(json.dumps({"catalog":catalog.summary(),"characters":output,"errors":errors},ensure_ascii=False,indent=2))
    except (OSError, ValueError, KeyError, TypeError) as exc:
        p.exit(1, f"GearForge: {exc}\n")


if __name__ == "__main__":
    main()
