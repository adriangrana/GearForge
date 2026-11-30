"""Read GearForge SavedVariables as data, never execute Lua."""
import json
import math
import re
from pathlib import Path

MAX_BYTES = 8 * 1024 * 1024
FIELD = re.compile(rb'(?m)^[ \t]*(?:\["snapshotJSON"\]|snapshotJSON)[ \t]*=[ \t]*"')


def decode_lua_string(data, start):
    out = bytearray()
    i = start
    escapes = {ord("a"): 7, ord("b"): 8, ord("f"): 12, ord("n"): 10,
               ord("r"): 13, ord("t"): 9, ord("v"): 11,
               ord('"'): 34, ord("'"): 39, ord("\\"): 92}
    while i < len(data):
        c = data[i]
        i += 1
        if c == 34:
            return out.decode("utf-8")
        if c != 92:
            out.append(c)
            continue
        if i >= len(data):
            break
        c = data[i]
        i += 1
        if c in escapes:
            out.append(escapes[c])
        elif 48 <= c <= 57:
            start_digit = i - 1
            while i < len(data) and i - start_digit < 3 and 48 <= data[i] <= 57:
                i += 1
            out.append(int(data[start_digit:i]))
        elif c == 10:
            out.append(10)
        elif c == 13:
            if i < len(data) and data[i] == 10:
                i += 1
            out.append(10)
        else:
            raise ValueError("Unsupported Lua escape in SavedVariables")
    raise ValueError("Unterminated SavedVariables string")


def validate(snapshot):
    if not isinstance(snapshot, dict) or snapshot.get("schemaVersion") != 2:
        raise ValueError("Expected GearForge schemaVersion 2")
    char = snapshot.get("character")
    if not isinstance(char, dict) or type(char.get("level")) is not int or not 1 <= char["level"] <= 60:
        raise ValueError("Missing character data")
    for key in ("name", "realm", "class", "race"):
        if key in char and not isinstance(char[key], str):
            raise ValueError(f"Invalid character {key}")
    for key in ("equipped", "bags", "talents"):
        if not isinstance(snapshot.get(key), list) or not all(isinstance(v, dict) for v in snapshot[key]):
            raise ValueError(f"Invalid {key}")
    seen_slots = set()
    for entry in snapshot["equipped"]:
        slot = entry.get("slot")
        if type(slot) is not int or not 1 <= slot <= 19 or slot in seen_slots:
            raise ValueError("Invalid or duplicate equipped slot")
        seen_slots.add(slot)
    for entry in snapshot["equipped"] + snapshot["bags"]:
        if type(entry.get("id")) is not int or entry["id"] <= 0:
            raise ValueError("Invalid item ID")
        for key in ("name", "itemString", "equipLoc", "modifierStatus", "location"):
            if key in entry and not isinstance(entry[key], str):
                raise ValueError(f"Invalid item {key}")
        for key in ("slot", "bag", "minLevel", "classId", "subclassId"):
            if key in entry and (type(entry[key]) is not int or entry[key] < 0):
                raise ValueError(f"Invalid item {key}")
        if "stats" in entry:
            stats = entry["stats"]
            if not isinstance(stats, dict) or not all(
                isinstance(key, str) and type(value) in (int, float) and math.isfinite(value)
                for key, value in stats.items()
            ):
                raise ValueError("Invalid item stats")
    return snapshot


def load_snapshot(path):
    with path.open("rb") as f:
        data = f.read(MAX_BYTES + 1)
    if len(data) > MAX_BYTES:
        raise ValueError("Snapshot exceeds size limit")
    if path.suffix.lower() == ".json":
        return validate(json.loads(data.decode("utf-8-sig")))
    match = FIELD.search(data)
    if not match:
        raise ValueError("snapshotJSON not found")
    return validate(json.loads(decode_lua_string(data, match.end())))


def discover(wow_dir):
    return sorted(wow_dir.glob("WTF/Account/*/*/*/SavedVariables/GearForge.lua"))


def read_all(paths):
    records, errors = [], []
    for index, path in enumerate(paths):
        try:
            snapshot = load_snapshot(path)
            records.append({"id": str(index), "savedAt": path.stat().st_mtime, "snapshot": snapshot})
        except (OSError, ValueError, RecursionError) as exc:
            errors.append(f"Snapshot {index + 1}: {exc}")
    records.sort(key=lambda record: record["savedAt"], reverse=True)
    return records, errors
