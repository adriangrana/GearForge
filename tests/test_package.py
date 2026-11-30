from pathlib import Path
from tempfile import TemporaryDirectory
import unittest
from zipfile import ZipFile

from scripts.package import build_package


class PackageTests(unittest.TestCase):
    def test_addon_only_with_licenses_and_toc_version(self):
        root = Path(__file__).resolve().parents[1]
        with TemporaryDirectory() as directory:
            target = build_package(directory)
            with ZipFile(target) as archive:
                names = archive.namelist()
                self.assertEqual(archive.read("GearForge/LICENSE"), (root / "LICENSE").read_bytes())
                self.assertIn("GearForge/THIRD_PARTY_WOWSIMS.txt", names)
                self.assertTrue(all(name.startswith("GearForge/") for name in names))
                self.assertFalse(any(name.endswith((".py", ".json", ".pyc")) for name in names))
                toc = archive.read("GearForge/GearForge.toc").decode("utf-8")
                version = next(line.partition(": ")[2] for line in toc.splitlines()
                               if line.startswith("## Version: "))
                self.assertEqual(target.name, f"GearForge-{version}.zip")
                for line in toc.splitlines():
                    if line.endswith(".lua"):
                        self.assertIn("GearForge/" + line, names)