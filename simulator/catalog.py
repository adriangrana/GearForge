"""Version-pinned local upstream database, with Git blob integrity verification."""
import argparse
import hashlib
import json
import os
from pathlib import Path
from urllib.request import urlopen

REVISION = "933a712647a31ac12184a430ad664a904ec385f6"
BLOB_SHA = "f9ed5ac208fd4563b9eafeb02cc8eb239015e293"
URL = f"https://raw.githubusercontent.com/wowsims/forever/{REVISION}/assets/database/db.json"
DEFAULT_PATH = Path(__file__).resolve().parent.parent / ".gearforge" / "db-v1.0.19.json"
MAX_BYTES = 8 * 1024 * 1024
EXTRA_SHA = "91ff9aa45b7deb517e7bbc67bc325a35c45b58c3"
EXTRA_URL = f"https://raw.githubusercontent.com/wowsims/forever/{REVISION}/assets/database/leftover_db.json"


def verify(data, expected=BLOB_SHA):
    digest = hashlib.sha1(f"blob {len(data)}\0".encode() + data).hexdigest()
    if digest != expected:
        raise ValueError("Catalog does not match pinned upstream Git blob")
    return data


def field(row, camel, snake):
    return row.get(camel, row.get(snake))


class Catalog:
    def __init__(self, data, extra=None):
        self.items = {i["id"]: i for i in data["items"]}
        self.suffixes = {i["id"]: i for i in field(data, "randomSuffixes", "random_suffixes") or []}
        self.enchants = {}
        for i in data.get("enchants", []):
            key = field(i, "effectId", "effect_id")
            self.enchants.setdefault(key, []).append(i)

        self.extra_items = {}
        if extra is not None:
            for i in extra.get("items", []):
                if i["id"] not in self.items:
                    self.extra_items[i["id"]] = i
            self.items.update(self.extra_items)
            for i in field(extra, "randomSuffixes", "random_suffixes") or []:
                self.suffixes.setdefault(i["id"], i)
            for i in extra.get("enchants", []):
                key = field(i, "effectId", "effect_id")
                rows = self.enchants.setdefault(key, [])
                if i not in rows:
                    rows.append(i)

    @classmethod
    def load(cls, path=DEFAULT_PATH):
        with path.open("rb") as f:
            data = f.read(MAX_BYTES+1)
        if len(data)>MAX_BYTES:
            raise ValueError("Catalog too large")
        extra_path = path.with_name(path.stem + "-extra.json")
        extra = None
        if extra_path.is_file():
            with extra_path.open("rb") as f:
                extra_data = f.read(MAX_BYTES+1)
            extra = json.loads(verify(extra_data, EXTRA_SHA))
        return cls(json.loads(verify(data)), extra)

    def summary(self):
        return {"items": len(self.items), "supplementalItems": len(self.extra_items), "suffixes": len(self.suffixes),
                "enchantEffectIds": len(self.enchants)}


def download(path=DEFAULT_PATH):
    with urlopen(URL, timeout=60) as response:
        data = response.read(MAX_BYTES+1)
    if len(data)>MAX_BYTES:
        raise ValueError("Catalog too large")
    verify(data)
    with urlopen(EXTRA_URL, timeout=60) as response:
        extra = response.read(MAX_BYTES+1)
    if len(extra)>MAX_BYTES:
        raise ValueError("Supplemental catalog too large")
    verify(extra, EXTRA_SHA)
    catalog = Catalog(json.loads(data), json.loads(extra))
    path.parent.mkdir(parents=True, exist_ok=True)
    temp = path.with_suffix(".tmp")
    temp.write_bytes(data)
    os.replace(temp, path)
    extra_path = path.with_name(path.stem + "-extra.json")
    temp = extra_path.with_suffix(".tmp")
    temp.write_bytes(extra)
    os.replace(temp, extra_path)
    return catalog


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--download", action="store_true")
    p.add_argument("--path", type=Path, default=DEFAULT_PATH)
    a = p.parse_args()
    try:
        c = download(a.path) if a.download else Catalog.load(a.path)
        print(json.dumps({"revision": REVISION, "verified": True, **c.summary()}, indent=2))
    except (OSError, ValueError, KeyError, TypeError) as exc:
        p.exit(1, f"GearForge: {exc}\n")


if __name__ == "__main__":
    main()
