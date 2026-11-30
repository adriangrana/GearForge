from pathlib import Path
from zipfile import ZipFile, ZIP_DEFLATED

root = Path(__file__).resolve().parents[1]
source = root / "addon" / "GearForge"
dist = root / "dist"
dist.mkdir(exist_ok=True)
target = dist / "GearForge-0.1.12-alpha.zip"
with ZipFile(target, "w", ZIP_DEFLATED) as z:
    for path in sorted(source.rglob("*")):
        if path.is_file():
            z.write(path, Path("GearForge") / path.relative_to(source))
print(target)
