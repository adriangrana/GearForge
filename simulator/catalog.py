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


def verify(data):
    digest = hashlib.sha1(f"blob {len(data)}\0".encode() + data).hexdigest()
    if digest != BLOB_SHA:
        raise ValueError("Catalog does not match pinned upstream Git blob")
    return data


def field(row, camel, snake):
    return row.get(camel, row.get(snake))


class Catalog:
    def __init__(self, data):
        self.items = {i["id"]: i for i in data["items"]}
        self.suffixes = {i["id"]: i for i in field(data, "randomSuffixes", "random_suffixes") or []}
        self.enchants = {}
        for i in data.get("enchants", []):
            key = field(i, "effectId", "effect_id")
            self.enchants.setdefault(key, []).append(i)

    @classmethod
    def load(cls, path=DEFAULT_PATH):
        with path.open("rb") as f:
            data = f.read(MAX_BYTES+1)
        if len(data)>MAX_BYTES:
            raise ValueError("Catalog too large")
        return cls(json.loads(verify(data)))

    def summary(self):
        return {"items": len(self.items), "suffixes": len(self.suffixes),
                "enchantEffectIds": len(self.enchants)}


def download(path=DEFAULT_PATH):
    with urlopen(URL, timeout=60) as response:
        data = response.read(MAX_BYTES+1)
    if len(data)>MAX_BYTES:
        raise ValueError("Catalog too large")
    verify(data)
    catalog = Catalog(json.loads(data))
    path.parent.mkdir(parents=True, exist_ok=True)
    temp = path.with_suffix(".tmp")
    temp.write_bytes(data)
    os.replace(temp, path)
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
