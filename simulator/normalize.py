"""Pure schema translation; does not certify combat coverage or equipment legality."""
import json
from pathlib import Path

DATA = json.loads((Path(__file__).parent / "data/talents_v1_0_19.json").read_text(encoding="utf-8"))
# Upstream equipment order, not WoW inventory-slot order.
SLOT_ORDER = (1, 2, 3, 15, 5, 9, 10, 6, 7, 8, 11, 12, 13, 14, 16, 17, 18)
RACES = {"BloodElf":"RaceBloodElf", "Dwarf":"RaceDwarf", "Gnome":"RaceGnome",
         "Human":"RaceHuman", "NightElf":"RaceNightElf", "Orc":"RaceOrc",
         "Tauren":"RaceTauren", "Troll":"RaceTroll", "Scourge":"RaceUndead",
         "Undead":"RaceUndead", "HighOrderSkyborne":"RaceHighOrderSkyborne",
         "WindshaperSkyborne":"RaceWindshaperSkyborne"}


def talents(snapshot):
    if snapshot.get("talentStatus") != "ok":
        raise ValueError("Incomplete talent capture")
    cls = snapshot["character"]["class"]
    trees = DATA["classes"].get(cls)
    if trees is None:
        raise ValueError(f"Unknown class {cls}")
    maxima = {definition: max_rank for tree in trees for definition, max_rank in tree["talents"]}
    ranks = {}
    for item in snapshot["talents"]:
        definition, rank = item.get("definitionId"), item.get("rank")
        if type(definition) is not int or definition not in maxima or definition in ranks:
            raise ValueError(f"Unknown or duplicate talent definition {definition}")
        if type(rank) is not int or not 1 <= rank <= maxima[definition]:
            raise ValueError(f"Invalid rank for talent {definition}")
        ranks[definition] = rank
    return "-".join("".join(str(ranks.get(d, 0)) for d, _ in tree["talents"]).rstrip("0")
                    for tree in trees).rstrip("-")


def identity(snapshot):
    c = snapshot["character"]
    cls, race, level = c["class"], c["race"], c["level"]
    if cls not in DATA["classes"] or race not in RACES:
        raise ValueError("Unknown class or race; do not guess")
    if type(level) is not int or not 1 <= level <= 60:
        raise ValueError("Invalid character level")
    return {"class": "Class" + cls.title(), "race": RACES[race], "level": level,
            "talentsString": talents(snapshot)}


def equipment_layout(snapshot):
    """Preserve full item instances and modifiers; do not collapse modern bonus fields."""
    slots = {}
    for item in snapshot["equipped"]:
        slot = item.get("slot")
        if slot not in SLOT_ORDER:
            continue
        if slot in slots:
            raise ValueError(f"Duplicate equipment slot {slot}")
        slots[slot] = item
    return [slots.get(slot) for slot in SLOT_ORDER]


def normalize(snapshot):
    return {"identity": identity(snapshot), "equipmentLayout": equipment_layout(snapshot),
            "status": "normalized_not_simulation_ready",
            "blockers": ["item modifier and effect mapping not verified",
                         "rotation, professions and encounter not resolved"] +
                        (["upstream player level fixed at 60"] if snapshot["character"]["level"] != 60 else [])}
