"""Generate the native talent identity index, never infer combat effects."""
import argparse
import hashlib
import json
from pathlib import Path
from urllib.request import urlopen

ROOT = Path(__file__).resolve().parents[1]
REVISION = "933a712647a31ac12184a430ad664a904ec385f6"
CLASSES = ("DRUID", "HUNTER", "MAGE", "PALADIN", "PRIEST", "ROGUE", "SHAMAN", "WARLOCK", "WARRIOR")
SOURCE = "ui/sim/talents/trees"


def quote(value):
    if not isinstance(value, str) or not value.isascii():
        raise ValueError("Expected ASCII upstream identifier")
    return json.dumps(value)


def render(sources, reference):
    if set(sources) != set(CLASSES):
        raise ValueError("Expected all nine classes")
    lines = ["local _,ns=...", "ns.TalentData={", '    version="v1.0.19",',
             f'    revision="{REVISION}",', '    coverage="identity_only",', "    classes={"]
    count = 0
    for cls in CLASSES:
        raw = sources[cls]
        trees = json.loads(raw)
        if not isinstance(trees, list) or len(trees) != 3:
            raise ValueError(f"Invalid talent trees for {cls}")
        projection = [{"name": tree["name"], "talents": [
            [talent["definitionId"], talent["maxPoints"]] for talent in tree["talents"]
        ]} for tree in trees]
        if projection != reference["classes"][cls]:
            raise ValueError(f"Pinned upstream disagrees with existing talent IDs/ranks: {cls}")
        lines.extend([f"        {cls}={{", f'            sha256="{hashlib.sha256(raw).hexdigest()}",',
                      "            trees={" + ",".join(quote(tree["name"]) for tree in trees) + "},",
                      "            definitions={"])
        seen = set()
        for tree_index, tree in enumerate(trees, 1):
            for talent in tree["talents"]:
                definition = talent["definitionId"]
                maximum = talent["maxPoints"]
                spell = talent["spellId"]
                if (type(definition) is not int or definition <= 0 or definition in seen
                        or type(maximum) is not int or not 1 <= maximum <= 5
                        or type(spell) is not int or spell <= 0):
                    raise ValueError(f"Invalid talent record for {cls}")
                seen.add(definition)
                count += 1
                lines.append(f"                [{definition}]={{field={quote(talent['fieldName'])},"
                             f"maxRank={maximum},tree={tree_index},spellId={spell}}},")
        lines.extend(["            },", "        },"])
    lines.extend(["    },", f"    count={count},", "}", ""])
    return "\n".join(lines)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source-dir", type=Path, default=ROOT / ".gearforge/upstream-talents")
    parser.add_argument("--output", type=Path, default=ROOT / "addon/GearForge/TalentData.lua")
    parser.add_argument("--download", action="store_true")
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    sources = {}
    for cls in CLASSES:
        path = args.source_dir / (cls.lower() + ".json")
        if args.download:
            url = f"https://raw.githubusercontent.com/wowsims/forever/{REVISION}/{SOURCE}/{path.name}"
            with urlopen(url, timeout=30) as response:
                raw = response.read(1024 * 1024 + 1)
            if len(raw) > 1024 * 1024:
                raise ValueError("Upstream talent source exceeds size limit")
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(raw)
        sources[cls] = path.read_bytes()
    reference = json.loads((ROOT / "simulator/data/talents_v1_0_19.json").read_text(encoding="utf-8"))
    output = render(sources, reference)
    if args.check:
        if args.output.read_text(encoding="utf-8") != output:
            raise ValueError("Generated native talent index is stale")
    else:
        args.output.write_text(output, encoding="utf-8", newline="\n")
    print(f"Verified nine pinned talent trees: {args.output}")


if __name__ == "__main__":
    main()