"""Extract pinned spell masks, costs and raw talent effects for native mechanic handlers."""
import argparse
import hashlib
import json
import re
from pathlib import Path

from scripts.generate_direct_spell_data import BLOB, extract, num
from scripts.generate_talent_data import CLASSES, REVISION, ROOT, render as render_talents

ITEM_BLOB = "f9ed5ac208fd4563b9eafeb02cc8eb239015e293"
STATIC_SLOTS = {1: 1, 2: 2, 3: 3, 4: 15, 5: 5, 6: 9, 7: 10, 8: 6, 9: 7, 10: 8}
STATIC_STATS = {"0", "1", "2", "3", "4", "5", "13", "17", "18", "27"}


def static_equipment(rows):
    static, special = {}, {}
    for row in rows:
        item_id = row["id"]
        if row.get("itemEffects") or row.get("pseudoStats") or row.get("setId") or row.get("setName"):
            special[item_id] = True
            continue
        item_type = row.get("type")
        slot = STATIC_SLOTS.get(item_type)
        weapon = item_type == 13 and row.get("weaponType") in {1, 2, 3, 4, 6, 8, 9} and row.get("handType") in {1, 2, 3, 4}
        shield = item_type == 13 and row.get("weaponType") in {5, 7} and row.get("handType") == 3
        if weapon or shield:
            slot = 17 if row["handType"] == 3 else 16
        scaling = row["scalingOptions"]
        if (slot is None or not (weapon or shield) and row.get("armorType") != (None if item_type == 2 else 1)
                or set(scaling) != {"0"} or "reqLvl" not in row
                or any(row.get(field) for field in ("randomSuffixOptions", "classAllowlist", "unique",
                       "factionRestriction", "limitCategory", "requiredProfession", "qualityModifier",
                       "procRate", "mobTypes", "spellSchool", "areaTypes", "creatureFamilies"))):
            continue
        base = scaling["0"]
        stats = base.get("stats", {})
        fields = {"ilvl", "randPropPoints", "stats"}
        if weapon or shield:
            fields |= {"weaponDamageMin", "weaponDamageMax", "unroundedDps"}
        if set(base) <= fields and set(stats) <= STATIC_STATS:
            record = {"requiredLevel": row["reqLvl"], "itemLevel": base["ilvl"], "slot": slot, "stats": stats}
            if weapon or shield:
                record.update(weaponType=row["weaponType"], handType=row["handType"])
            static[item_id] = record
    return static, special


def item_effects(raw):
    digest = hashlib.sha1(f"blob {len(raw)}\0".encode() + raw).hexdigest()
    if digest != ITEM_BLOB:
        raise ValueError("Unexpected upstream item blob")
    catalog = json.loads(raw)
    item = next(item for item in catalog["items"] if item["id"] == 18820)
    effect, = item["itemEffects"]
    if effect["buffId"] != 23271 or set(effect["scalingOptions"]) != {"0"}:
        raise ValueError("Unexpected on-use effect")
    static, special = static_equipment(catalog["items"])
    return {18820: {"requiredLevel": item["reqLvl"], "effect": effect}}, static, special


def class_flags(line):
    match = re.search(r"ClassFlags: core.ClassFlags\{Family: (\d+)(?:, Mask: \[4\]uint32\{([^}]*)\})?\}", line)
    mask = [0, 0, 0, 0]
    if not match:
        return {"family": 0, "mask": mask}
    if match[2]:
        for entry in match[2].split(","):
            index, value = entry.split(":")
            mask[int(index)] = int(value.strip(), 0)
    return {"family": int(match[1]), "mask": mask}


def curve_rows(text):
    if not re.fullmatch(r"[\s{},.\d+eE-]+", text):
        raise ValueError("Invalid numeric talent curve")
    return json.loads(text.replace("{", "[").replace("}", "]"))


def power_rows(line):
    if not line:
        return []
    rows = re.findall(r"\{([^{}]*)\}", line.split("Powers: []Power{", 1)[1])
    return [{key: float(num("{" + row + "}", field)) for key, field in
             (("type", "Type"), ("cost", "Cost"), ("costPerLevel", "CostPerLevel"),
              ("costPct", "CostPct"), ("perSecond", "PerSecond"))} for row in rows]


def lua(value):
    if isinstance(value, dict):
        return "{" + ",".join(f"[{lua(key)}]={lua(item)}" for key, item in value.items()) + "}"
    if isinstance(value, list):
        return "{" + ",".join(lua(item) for item in value) + "}"
    return json.dumps(value, ensure_ascii=True, allow_nan=False)


def render(raw, sources, reference, items):
    direct = extract(raw)
    render_talents(sources, reference)
    spell_ids = {int(re.search(r"\[(\d+)\]", line)[1]) for line in direct}
    text = raw.decode()
    rows = re.split(r"\n\t(?=\{ID: \d+, Name: )", text.split("var generatedCurves")[0])[1:]
    rows = {int(num(row.splitlines()[0], "ID")): row.splitlines() for row in rows}
    spell_ids.update(spell for spell, lines in rows.items()
                     if class_flags(lines[0])["family"] == 3
                     and any("Type: dbcenums.E_SCHOOL_DAMAGE," in line for line in lines))
    spell_ids.update((172, 6222, 6223, 7648, 10187, 11671, 11672, 25311))
    curves = {int(spell): curve_rows(values) for spell, values in
              re.findall(r"^\s*(\d+):\s*(\{\{[^\n]+\}\}),", text.split("var generatedCurves")[1], re.MULTILINE)}
    talents = {}
    for cls in CLASSES:
        for tree in json.loads(sources[cls]):
            for talent in tree["talents"]:
                spell = talent["spellId"]
                if spell not in rows:
                    continue
                effects = []
                lines = [line for line in rows[spell] if re.match(r"^\t\t\t\{ID: \d+, SpellID: ", line)]
                for position, line in enumerate(lines):
                    curve = curves.get(spell, [])
                    values = curve[position] if position < len(curve) else [float(num(line, "BasePoints"))] * talent["maxPoints"]
                    if len(values) != talent["maxPoints"]:
                        raise ValueError(f"Curve rank mismatch: {spell}")
                    aura = re.search(r"Aura: dbcenums\.(\w+)", line)
                    kind = re.search(r"Type: dbcenums\.(\w+)", line)
                    effects.append({"id": int(num(line, "ID")), "type": kind[1],
                                    "aura": aura[1] if aura else "", "misc": int(num(line, "Misc")),
                                    "flags": class_flags(line), "values": values})
                talents[spell] = effects
    spells = {}
    for spell in sorted(spell_ids):
        lines = rows[spell]
        head = lines[0]
        power = next((line for line in lines if "Powers: []Power{" in line), "")
        spells[spell] = {"flags": class_flags(head), "powers": power_rows(power),
                         "category": int(num(head, "Category")),
                         "categoryCooldownMs": int(num(head, "CategoryCooldownMs"))}
    lines = ["local _,ns=...", "ns.SpellMechanicData={", f"revision={lua(REVISION)},",
             f"blob={lua(BLOB)},", 'coverage="raw_effects_not_combat_certified",', "spells={"]
    lines.extend(f"[{spell}]={lua(row)}," for spell, row in spells.items())
    lines.append("},talents={")
    lines.extend(f"[{spell}]={lua(effects)}," for spell, effects in sorted(talents.items()))
    cone_head = rows[10161][0]
    cone_effect = next(line for line in rows[10161] if "E_SCHOOL_DAMAGE," in line)
    frost = {"cone": {"level": int(num(cone_head, "SpellLevel")), "gcdMs": int(num(cone_head, "GCDMs")),
                     "range": float(num(cone_effect, "RadiusMax")), "base": float(num(cone_effect, "BasePoints")),
                     "baseLevel": int(num(cone_effect, "BaseLevel")), "cap": int(num(cone_effect, "MaxLevel")),
                     "perLevel": float(num(cone_effect, "PPL")), "coefficient": float(num(cone_effect, "SPCoef"))},
             "chill": {"durationMs": int(num(rows[12579][0], "DurationMs")),
                       "damagePctPerStack": float(num(next(line for line in rows[12579] if "ID: 688253," in line), "BasePoints")),
                       "coefficientPctPerStack": float(num(next(line for line in rows[12579] if "ID: 1364854," in line), "BasePoints"))}}
    buffs = {}
    frost["fingers"] = {"auraId": 400669, "durationMs": int(num(rows[400669][0], "DurationMs"))}
    frost["coldSnapCooldownMs"] = int(num(rows[12472][0], "CooldownMs"))
    blink = rows[1953]
    frost["blink"] = {key: int(num(blink[0], field)) for key, field in
                      (("durationMs", "DurationMs"), ("gcdMs", "GCDMs"), ("cooldownMs", "CategoryCooldownMs"))}
    frost["blink"]["leapYards"] = float(num(next(line for line in blink if "E_LEAP," in line), "RadiusMax"))
    frost["blink"]["baseManaPct"] = int(num(next(line for line in blink if "Powers: []Power{" in line), "CostPct"))
    barrier = rows[13033]
    frost["barrier"] = {key: int(num(barrier[0], field)) for key, field in
                         (("durationMs", "DurationMs"), ("gcdMs", "GCDMs"), ("cooldownMs", "CategoryCooldownMs"))}
    frost["barrier"]["mana"] = int(num(next(line for line in barrier if "Powers: []Power{" in line), "Cost"))
    frost["barrier"]["damageMultiplier"] = 1.0
    for source, effect in ((barrier, 1365009), (rows[1326891], 1365007)):
        value = int(num(next(line for line in source if f"ID: {effect}," in line), "BasePoints"))
        frost["barrier"]["damageMultiplier"] *= 1 + value/100
    frost["directVariance"] = {spell: float(num(next(line for line in rows[spell] if "E_SCHOOL_DAMAGE," in line), "Variance"))
                               for spell in (10181, 10161, 1240047)}
    blizzard, tick = rows[10187], rows[1279949]
    tick_effect = next(line for line in tick if "E_SCHOOL_DAMAGE," in line)
    frost["blizzard"] = {key: int(num(blizzard[0], field)) for key, field in
                          (("durationMs", "DurationMs"), ("gcdMs", "GCDMs"), ("range", "MaxRange"))}
    frost["blizzard"].update(intervalMs=int(num(next(line for line in blizzard if "A_PERIODIC_DUMMY," in line), "PeriodMs")),
                              mana=int(num(next(line for line in blizzard if "Powers: []Power{" in line), "Cost")),
                              base=int(num(tick_effect, "BasePoints")), coefficient=float(num(tick_effect, "SPCoef")))
    evocation = rows[12051]
    frost["evocation"] = {key: int(num(evocation[0], field)) for key, field in
                           (("durationMs", "DurationMs"), ("gcdMs", "GCDMs"), ("cooldownMs", "CooldownMs"))}
    frost["evocation"]["intervalMs"] = int(num(next(line for line in evocation if "A_PERIODIC_DUMMY," in line), "PeriodMs"))
    frost["evocation"]["multiplier"] = 1 + int(num(next(line for line in evocation if "A_MOD_POWER_REGEN_PERCENT," in line), "BasePoints")) / 100
    frost["manaGems"] = []
    frost["clearcasting"] = {"durationMs": int(num(rows[12536][0], "DurationMs")),
                             "icdMs": int(num(rows[11213][0], "ICDMs"))}
    for item, spell in ((8008, 10058), (8007, 10057), (5513, 10052), (5514, 5405)):
        energize = next(line for line in rows[spell] if "E_ENERGIZE," in line)
        base = int(num(energize, "BasePoints"))
        spread = base*float(num(energize, "Variance"))/2
        frost["manaGems"].append({"item": item, "min": round(base-spread), "max": round(base+spread)})
    lance = rows[1240047]
    frost["iceLance"] = {"speed": int(num(lance[0], "Speed")),
                        "frozenMultiplier": 1 + float(num(next(line for line in lance if "ID: 1238152," in line), "BasePoints")) / 100}
    for spell in (1459, 1460, 1461, 10156, 10157, 23028):
        effect, = (line for line in rows[spell] if "Aura: dbcenums.A_MOD_STAT," in line
                   and int(num(line, "Misc")) == 3)
        buffs[spell] = {"class": "MAGE", "group": "arcaneIntellect", "stat": "intellect",
                        "level": int(num(rows[spell][0], "SpellLevel")),
                        "value": int(num(effect, "BasePoints"))}
    effects, static, special = items
    lines.extend(["},", f"frost={lua(frost)},", f"buffs={lua(buffs)},",
                  f"itemBlob={lua(ITEM_BLOB)},", f"items={lua(effects)},", "staticItems={"])
    lines.extend(f"[{item}]={lua(row)}," for item, row in sorted(static.items()))
    lines.extend(["},", "specialItems={"])
    ids = sorted(special)
    lines.extend(",".join(f"[{item}]=true" for item in ids[start:start + 12]) + ","
                 for start in range(0, len(ids), 12))
    lines.extend(["},", "}", ""])
    return "\n".join(lines)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path)
    parser.add_argument("--talents", type=Path, default=ROOT / ".gearforge/upstream-talents")
    parser.add_argument("--output", type=Path, default=ROOT / "addon/GearForge/SpellMechanicData.lua")
    parser.add_argument("--items", type=Path, default=ROOT / ".gearforge/db-v1.0.19.json")
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    sources = {cls: (args.talents / (cls.lower() + ".json")).read_bytes() for cls in CLASSES}
    reference = json.loads((ROOT / "simulator/data/talents_v1_0_19.json").read_text(encoding="utf-8"))
    output = render(args.source.read_bytes(), sources, reference, item_effects(args.items.read_bytes()))
    if args.check:
        if args.output.read_text(encoding="utf-8") != output:
            raise ValueError("Generated spell mechanics are stale")
    else:
        args.output.write_text(output, encoding="utf-8", newline="\n")
    print(f"Verified pinned spell mechanics: {args.output}")


if __name__ == "__main__":
    main()