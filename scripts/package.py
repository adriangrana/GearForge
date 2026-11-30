from pathlib import Path
import re
from zipfile import ZipFile, ZIP_DEFLATED

root = Path(__file__).resolve().parents[1]
source = root / "addon" / "GearForge"

def build_package(output_dir=None):
    metadata = dict(line[3:].partition(": ")[::2]
                    for line in (source / "GearForge.toc").read_text(encoding="utf-8").splitlines()
                    if line.startswith("## ") and ": " in line)
    version = metadata["Version"]
    if not re.fullmatch(r"[0-9]+\.[0-9]+\.[0-9]+(?:-[A-Za-z0-9.]+)?", version):
        raise ValueError("Invalid addon version")
    dist = Path(output_dir) if output_dir is not None else root / "dist"
    dist.mkdir(parents=True, exist_ok=True)
    target = dist / f"GearForge-{version}.zip"
    with ZipFile(target, "w", ZIP_DEFLATED) as archive:
        for path in sorted(source.rglob("*")):
            if path.is_file() and path.suffix in (".lua", ".toc", ".txt"):
                archive.write(path, Path("GearForge") / path.relative_to(source))
        archive.write(root / "LICENSE", "GearForge/LICENSE")
    return target


if __name__ == "__main__":
    print(build_package())
