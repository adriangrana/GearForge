import json
import unittest
from pathlib import Path
from tempfile import TemporaryDirectory

from companion.snapshots import load_snapshot, discover
from companion.gear import compare


def item(id, loc, cls, sub, stats, level=1):
    return dict(id=id, name=f"Item {id}", equipLoc=loc, classId=cls, subclassId=sub,
                stats=stats, minLevel=level, modifierStatus="ok", equippable=True,
                itemString=f"item:{id}")


def fixture():
    sp = "ITEM_MOD_SPELL_POWER_SHORT"
    staff = item(1, "INVTYPE_2HWEAPON", 2, 10, {sp: 54})
    staff["slot"] = 16
    return dict(schemaVersion=2, character=dict(name='Test "é"', level=46, **{"class": "MAGE"}),
                equipped=[staff], talents=[], bags=[
                    item(2, "INVTYPE_WEAPONMAINHAND", 2, 15, {sp: 52}),
                    item(3, "INVTYPE_HOLDABLE", 4, 0, {}),
                    item(4, "INVTYPE_2HWEAPON", 2, 20, {}),
                    item(5, "INVTYPE_WEAPONMAINHAND", 2, 15, {sp: 99}, 60)])


class CompanionTests(unittest.TestCase):
    def test_savedvariables_round_trip(self):
        with TemporaryDirectory() as d:
            root = Path(d)
            p = root / "WTF/Account/account/realm/char/SavedVariables/GearForge.lua"
            p.parent.mkdir(parents=True)
            raw = json.dumps(fixture(), ensure_ascii=False)
            lua = raw.replace("\\", "\\\\").replace('"', '\\"')
            p.write_text('GearForgeDB = {\n["snapshotJSON"] = "' + lua + '",\n}\n', encoding="utf-8")
            self.assertEqual(discover(root), [p])
            self.assertEqual(load_snapshot(p), fixture())

    def test_rejects_bad_snapshot(self):
        with TemporaryDirectory() as d:
            p = Path(d) / "bad.lua"
            p.write_text('GearForgeDB = {}')
            with self.assertRaises(ValueError):
                load_snapshot(p)

    def test_weapon_alternatives(self):
        result = compare(fixture())
        self.assertEqual(len(result["rows"]), 3)
        self.assertTrue(result["rows"][0]["baseline"])
        self.assertEqual(result["rows"][2]["delta"]["ITEM_MOD_SPELL_POWER_SHORT"], -2)
        self.assertIn("No DPS", result["warning"])


if __name__ == "__main__":
    unittest.main()
