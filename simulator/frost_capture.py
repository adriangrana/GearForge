"""Translate schema-2 captures into experimental external Frost comparisons."""

from copy import deepcopy
from hashlib import sha256
import json

from .catalog import field
from .item_mapping import map_item
from .normalize import equipment_layout, identity


APL_SHA256 = "97b3c19c8e9c8effc9ac1178d5d10a2d5e9cafd3127eec03ed1b19833a37788a"
SINGLE_TYPES = ("Head", "Neck", "Shoulder", "Back", "Chest", "Wrist", "Hands", "Waist", "Legs", "Feet")


def load_rotation(path):
    data = path.read_bytes()
    if sha256(data).hexdigest() != APL_SHA256:
        raise ValueError("Frost policy does not match the pinned WoWSims APL")
    return json.loads(data)


def build_pair(snapshot, catalog, rotation, bag_slot, *, duration, target_level):
    if snapshot.get("schemaVersion") != 2 or snapshot["character"]["class"] != "MAGE":
        raise ValueError("Expected a schema-2 Mage capture")
    if snapshot.get("warnings"):
        raise ValueError("Capture contains unresolved warnings")
    if snapshot["character"]["level"] != 60:
        raise ValueError("WoWSims only models player level 60")
    if duration not in (30, 60, 120, 300) or type(target_level) is not int or not 60 <= target_level <= 63:
        raise ValueError("Unsupported reference encounter")
    player = identity(snapshot)
    del player["level"]
    selected = [item for item in snapshot["bags"] if (item.get("bag"), item.get("slot")) == bag_slot]
    if len(selected) != 1 or selected[0].get("equippable") is not True:
        raise ValueError("Expected one equippable physical bag item")
    candidate = selected[0]
    raw = catalog.items.get(candidate.get("id"), {})
    item_type = raw.get("type")
    if isinstance(item_type, str) and item_type in ("ItemType" + name for name in SINGLE_TYPES):
        item_type = SINGLE_TYPES.index(item_type.removeprefix("ItemType")) + 1
    if type(item_type) is not int or not 1 <= item_type <= len(SINGLE_TYPES):
        raise ValueError("Only ordinary single-slot alternatives are supported by this reference")
    if item_type != 2 and raw.get("armorType") not in (1, "ArmorTypeCloth"):
        raise ValueError("Expected cloth for this Mage reference")
    if any(raw.get(key) for key in ("unique", "limitCategory", "requiredProfession", "factionRestriction")):
        raise ValueError("Restricted alternatives are unsupported")
    if (field(raw, "reqLvl", "req_lvl") or 0) > 60 or field(raw, "classAllowlist", "class_allowlist"):
        raise ValueError("Restricted alternatives are unsupported")
    specs = [map_item(item, catalog) if item is not None else {} for item in equipment_layout(snapshot)]
    player.update(mage={"options": {}}, equipment={"items": specs}, rotation=deepcopy(rotation),
                  distanceFromTarget=28)
    baseline = {"type": "SimTypeIndividual", "raid": {"parties": [{"players": [player]}]},
                "encounter": {"duration": duration, "targets": [{"level": target_level,
                                                               "mobType": "MobTypeHumanoid"}]}}
    alternative = deepcopy(baseline)
    alternative["raid"]["parties"][0]["players"][0]["equipment"]["items"][item_type - 1] = map_item(candidate, catalog)
    return baseline, alternative