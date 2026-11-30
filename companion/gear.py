"""Static comparison of candidate Mage weapon combinations, not combat DPS."""
import math

STATS = {
    "ITEM_MOD_SPELL_POWER_SHORT": "Spell power",
    "ITEM_MOD_INTELLECT_SHORT": "Intellect",
    "ITEM_MOD_STAMINA_SHORT": "Stamina",
    "ITEM_MOD_SPIRIT_SHORT": "Spirit",
    "ITEM_MOD_MANA_REGENERATION_SHORT": "Mana regeneration",
    "ITEM_MOD_SPELL_CRIT_RATING_SHORT": "Spell crit rating",
    "ITEM_MOD_CRIT_RATING_SHORT": "Crit rating",
    "ITEM_MOD_SPELL_HIT_RATING_SHORT": "Spell hit rating",
    "ITEM_MOD_HIT_RATING_SHORT": "Hit rating",
    "ITEM_MOD_HASTE_RATING_SHORT": "Haste rating",
    "ITEM_MOD_SPELL_HASTE_RATING_SHORT": "Spell haste rating",
}


def eligible(item, level):
    if not item or item.get("equippable") is not True or item.get("modifierStatus") != "ok":
        return False
    required = item.get("minLevel")
    stats = item.get("stats")
    return (isinstance(required, int) and required <= level and isinstance(stats, dict)
            and all(type(v) in (int, float) and math.isfinite(v) for v in stats.values()))


def mainhand(item, level):
    if not eligible(item, level) or item.get("classId") != 2:
        return False
    loc, sub = item.get("equipLoc"), item.get("subclassId")
    return ((loc == "INVTYPE_2HWEAPON" and sub == 10)
            or (loc in ("INVTYPE_WEAPON", "INVTYPE_WEAPONMAINHAND") and sub in (7, 15)))


def offhand(item, level):
    return eligible(item, level) and item.get("classId") == 4 and item.get("equipLoc") == "INVTYPE_HOLDABLE"


def compare(snapshot):
    char = snapshot["character"]
    if char.get("class") != "MAGE":
        return {"rows": [], "warning": "Static weapon comparison currently supports Mage only."}
    level = char["level"]
    equipped = {i.get("slot"): i for i in snapshot["equipped"]}
    current, current_off = equipped.get(16), equipped.get(17)
    if not mainhand(current, level) or (current_off and not offhand(current_off, level)):
        return {"rows": [], "warning": "Current weapon metadata unavailable or unsupported."}
    if current_off and current["equipLoc"] == "INVTYPE_2HWEAPON":
        return {"rows": [], "warning": "Inconsistent equipped weapon slots."}
    mains = [current] + [i for i in snapshot["bags"] if mainhand(i, level)]
    offs = ([current_off] if current_off else []) + [i for i in snapshot["bags"] if offhand(i, level)]

    def totals(a, b):
        return {k: a["stats"].get(k, 0) + (b["stats"].get(k, 0) if b else 0) for k in STATS}

    baseline = totals(current, current_off)
    rows, seen = [], set()

    def add(a, b):
        key = (a.get("itemString", str(a.get("id"))), b.get("itemString", str(b.get("id"))) if b else None)
        if key in seen:
            return
        seen.add(key)
        values = totals(a, b)
        rows.append({"name": " + ".join(i.get("name") or str(i.get("id")) for i in (a, b) if i),
                     "baseline": a is current and b is current_off,
                     "stats": values, "delta": {k: values[k] - baseline[k] for k in STATS}})

    add(current, current_off)
    for a in mains:
        add(a, None)
        if a["equipLoc"] != "INVTYPE_2HWEAPON":
            for off in offs:
                add(a, off)
    return {"rows": rows, "labels": STATS,
            "warning": "Static item stats only. Effects, enchant differences, sets, proficiency and actual equip restrictions not modeled. No DPS estimate."}
