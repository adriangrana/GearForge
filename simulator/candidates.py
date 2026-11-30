"""Class-independent structural gear search, not an equip legality or DPS engine."""
from itertools import product
from math import prod

SLOTS = {
    "INVTYPE_HEAD": (1,), "INVTYPE_NECK": (2,), "INVTYPE_SHOULDER": (3,),
    "INVTYPE_CHEST": (5,), "INVTYPE_ROBE": (5,), "INVTYPE_WAIST": (6,),
    "INVTYPE_LEGS": (7,), "INVTYPE_FEET": (8,), "INVTYPE_WRIST": (9,),
    "INVTYPE_HAND": (10,), "INVTYPE_FINGER": (11, 12),
    "INVTYPE_TRINKET": (13, 14), "INVTYPE_CLOAK": (15,),
    "INVTYPE_WEAPON": (16, 17), "INVTYPE_WEAPONMAINHAND": (16,),
    "INVTYPE_WEAPONOFFHAND": (17,), "INVTYPE_2HWEAPON": (16,),
    "INVTYPE_SHIELD": (17,), "INVTYPE_HOLDABLE": (17,),
    "INVTYPE_RANGED": (18,), "INVTYPE_RANGEDRIGHT": (18,),
    "INVTYPE_THROWN": (18,), "INVTYPE_RELIC": (18,),
}
COMBAT_SLOTS = tuple(sorted({s for slots in SLOTS.values() for s in slots}))


def candidate_key(item):
    return f"{item.get('bag')}:{item.get('slot')}:{item.get('itemString') or item.get('id')}"


def pool(snapshot, selected=None):
    """Collect physical item instances. Bag eligibility is structural only."""
    level = snapshot["character"]["level"]
    equipped = {i["slot"]: i for i in snapshot["equipped"] if i.get("slot") in COMBAT_SLOTS}
    choices = {slot: [(("equipped", slot), equipped[slot]) if slot in equipped else (None, None)]
               for slot in COMBAT_SLOTS}
    # Permit clearing offhand when changing to a two-handed weapon.
    if 17 in equipped:
        choices[17].append((None, None))
    for i in snapshot["bags"]:
        required = i.get("minLevel")
        if (i.get("equippable") is not True or type(required) is not int or required > level
                or i.get("modifierStatus") != "ok" or not isinstance(i.get("stats"), dict)
                or (i.get("classId"), i.get("subclassId")) == (2, 20)):
            continue
        if selected is not None and candidate_key(i) not in selected:
            continue
        for slot in SLOTS.get(i.get("equipLoc"), ()):
            choices[slot].append((("bag", i.get("bag"), i.get("slot")), i))
    return choices


def structural_valid(entries):
    instances = [ref for ref, _ in entries.values() if ref is not None]
    if len(set(instances)) != len(instances):
        return False
    main, off = entries[16][1], entries[17][1]
    if off and (not main or main.get("equipLoc") == "INVTYPE_2HWEAPON"):
        return False
    return True


def generate(snapshot, selected=None, limit=10000):
    """Enumerate bounded structural combinations, baseline first.

    Does not certify class proficiency, uniqueness, talents or item effects.
    No automatic gear changes. No rankings.
    """
    if type(limit) is not int or not 1 <= limit <= 100000:
        raise ValueError("Invalid combination limit")
    choices = pool(snapshot, selected)
    estimate = prod(len(v) for v in choices.values())
    rows, examined = [], 0
    # Bound work even when many combinations are invalid.
    for combo in product(*(choices[s] for s in COMBAT_SLOTS)):
        if examined >= limit:
            break
        examined += 1
        entries = dict(zip(COMBAT_SLOTS, combo))
        if structural_valid(entries):
            rows.append({slot: item for slot, (_, item) in entries.items() if item is not None})
    return {"rows": rows, "examined": examined, "rawUpperBound": estimate,
            "truncated": examined < estimate, "legality": "unverified"}


def preflight(snapshot):
    choices = pool(snapshot)
    raw = prod(len(v) for v in choices.values())
    return {"rawUpperBound": str(raw), "slotsWithAlternatives": [s for s, v in choices.items()
            if any(ref and ref[0] == "bag" for ref, _ in v)],
            "status": "structural_only", "simulationReady": False,
            "reason": "Class restrictions, weapon proficiency, unique items and effects require validation. Combat engine not connected."}
