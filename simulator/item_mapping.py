"""Conservative item translation. A mapping is not an equip-legality certificate."""
from .catalog import field
from .normalize import equipment_layout


def parse_link(item):
    if item.get("modifierStatus") != "ok" or not isinstance(item.get("itemString"), str):
        raise ValueError("Missing complete item payload")
    fields = item["itemString"].split(":")
    if len(fields) < 14 or fields[0] != "item":
        raise ValueError("Unsupported item link layout")
    def number(index):
        return int(fields[index] or 0)
    if number(1) != item["id"] or number(2) != item.get("enchantId") or number(7) != item.get("randomSuffixId"):
        raise ValueError("Item link disagrees with captured IDs")
    if any(number(i) for i in (3,4,5,6,8)):
        raise ValueError("Unmapped gem or instance fields")
    if number(11) != 0 or number(12) not in (0, 1):
        raise ValueError("Unmapped upgrade or difficulty context")
    if not 0 <= number(9) <= 60 or number(10) < 0:
        raise ValueError("Invalid link level or specialization context")
    count = number(13)
    if not 0 <= count <= 64 or len(fields) < 14+count:
        raise ValueError("Invalid bonus list length")
    bonus = [number(i) for i in range(14,14+count)]
    if any(int(v or 0) for v in fields[14+count:]):
        raise ValueError("Unmapped additional item modifiers")
    return number(2), number(7), bonus


def map_item(item, catalog):
    raw = catalog.items.get(item.get("id"))
    if raw is None:
        raise ValueError("Item absent from loaded upstream catalogs")
    enchant, legacy, bonuses = parse_link(item)
    scaling = field(raw, "scalingOptions", "scaling_options")
    base_level = scaling.get("0", {}).get("ilvl") if scaling is not None else raw.get("ilvl")
    if type(item.get("itemLevel")) is not int or item["itemLevel"] != base_level:
        raise ValueError(f"Item level differs: client={item.get('itemLevel')}, catalog={base_level}; scaling not resolved")
    allowed = set(field(raw,"randomSuffixOptions","random_suffix_options") or [])
    suffixes = ([legacy] if legacy else []) + bonuses
    if len(suffixes)>1 or any(s not in allowed or s not in catalog.suffixes for s in suffixes):
        raise ValueError("Bonus list cannot be translated losslessly to randomSuffix")
    if allowed and not suffixes:
        raise ValueError("Random suffix required but not identified")
    if enchant:
        matches = [e for e in catalog.enchants.get(enchant, [])
                   if raw.get("type") in [e.get("type"), *(field(e,"extraTypes","extra_types") or [])]]
        if len(matches)!=1:
            raise ValueError("Unknown or ambiguous enchant for item type")
    spec = {"id": item["id"]}
    if suffixes:
        spec["randomSuffix"] = suffixes[0]
    if enchant:
        spec["enchant"] = enchant
    return spec


def audit(snapshot, catalog):
    rows = []
    for item in [i for i in equipment_layout(snapshot) if i is not None] + snapshot["bags"]:
        if item.get("location") == "bag" and (item.get("equippable") is not True or (item.get("classId"), item.get("subclassId")) == (2,20)):
            continue
        try:
            spec = map_item(item,catalog)
            rows.append({"id":item["id"],"name":item.get("name"),"location":item.get("location"),
                         "slot":item.get("slot"),"bag":item.get("bag"),"status":"mapped","itemSpec":spec})
        except (ValueError, TypeError, KeyError, IndexError) as exc:
            rows.append({"id":item.get("id"),"name":item.get("name"),"location":item.get("location"),
                         "slot":item.get("slot"),"bag":item.get("bag"),"status":"blocked","reason":str(exc)})
    return {"status":"mapping_audit_only","simulationReady":False,"rows":rows,
            "mapped":sum(r["status"]=="mapped" for r in rows),
            "blocked":sum(r["status"]=="blocked" for r in rows)}
