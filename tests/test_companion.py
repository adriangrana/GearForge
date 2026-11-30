import json
import unittest
from pathlib import Path
from tempfile import TemporaryDirectory

from companion.snapshots import load_snapshot, discover, read_all, validate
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

    def test_malformed_items_are_rejected(self):
        for field, value in (("slot", []), ("slot", True), ("itemString", []),
                             ("name", {}), ("stats", {"power": float("nan")})):
            with self.subTest(field=field, value=value):
                snapshot = fixture()
                snapshot["equipped"][0][field] = value
                with self.assertRaises(ValueError):
                    validate(snapshot)
        snapshot = fixture()
        snapshot["character"]["level"] = True
        with self.assertRaises(ValueError):
            validate(snapshot)

    def test_bad_record_does_not_hide_healthy_record(self):
        with TemporaryDirectory() as directory:
            bad, good = Path(directory) / "bad.json", Path(directory) / "good.json"
            snapshot = fixture()
            snapshot["equipped"][0]["slot"] = []
            bad.write_text(json.dumps(snapshot), encoding="utf-8")
            good.write_text(json.dumps(fixture()), encoding="utf-8")
            records, errors = read_all([bad, good])
            self.assertEqual(len(errors), 1)
            self.assertEqual(len(records), 1)
            self.assertEqual(len(compare(records[0]["snapshot"])["rows"]), 3)


if __name__ == "__main__":
    unittest.main()
