import math
import os
from pathlib import Path
import unittest

from scripts.check_frost_reference import DURATION, external, native
from simulator.catalog import Catalog
from simulator.engine import check_version, context
from simulator.frost_capture import build_pair


def neck(item_id, item_level, **location):
    return dict(id=item_id, itemLevel=item_level, itemString=f"item:{item_id}::::::::60::::0",
                modifierStatus="ok", enchantId=0, randomSuffixId=0, **location)


class FrostCaptureTests(unittest.TestCase):
    def setUp(self):
        self.snapshot = dict(schemaVersion=2, character={"class": "MAGE", "race": "Human", "level": 60},
                             talentStatus="ok", talents=[dict(definitionId=135309, rank=5)],
                             equipped=[neck(42, 70, slot=2)],
                             bags=[neck(43, 78, bag=0, slot=1, equippable=True)])
        self.catalog = Catalog({"items": [
            {"id": 42, "type": 2, "scalingOptions": {"0": {"ilvl": 70}}},
            {"id": 43, "type": 2, "reqLvl": 60, "scalingOptions": {"0": {"ilvl": 78}}},
        ]})
        self.rotation = {"type": "TypeAPL", "prepullActions": [{"action": {}}],
                         "priorityList": [{"action": {"castSpell": {"spellId": {"spellId": 10181}}}}]}

    def pair(self):
        return build_pair(self.snapshot, self.catalog, self.rotation, (0, 1), duration=30, target_level=63)

    def test_only_equipment_differs(self):
        baseline, alternative = self.pair()
        self.assertEqual(context(baseline), context(alternative))
        for request, item_id in ((baseline, 42), (alternative, 43)):
            player = request["raid"]["parties"][0]["players"][0]
            self.assertEqual(player["equipment"]["items"], [{}, {"id": item_id}] + [{}] * 15)
            self.assertEqual(player["rotation"], self.rotation)
            self.assertEqual(player["talentsString"], "--05")
            self.assertNotIn("bonusStats", player)
        self.assertEqual(self.snapshot["equipped"][0]["id"], 42)

    def test_unknown_scaling_and_level_are_blocked(self):
        self.snapshot["bags"][0]["itemLevel"] = 79
        with self.assertRaisesRegex(ValueError, "Item level differs"):
            self.pair()
        self.snapshot["character"]["level"] = 46
        with self.assertRaisesRegex(ValueError, "level 60"):
            self.pair()

    def test_incomplete_capture_is_blocked(self):
        self.snapshot["warnings"] = ["item_unavailable:equipped:2"]
        with self.assertRaisesRegex(ValueError, "unresolved warnings"):
            self.pair()


class FrostboltRegressionTests(unittest.TestCase):
    cases = ((0, None, 132.5333334604899), (40, None, 143.38666693369547), (34, 18814, 141.75866691271463))

    def test_native_action_control(self):
        for power, item, expected in self.cases:
            with self.subTest(power=power, item=item):
                result = native(power)
                self.assertAlmostEqual(result["action_dps"], expected, places=8)
                self.assertEqual((result["casts"], result["hits"], result["crits"], result["mana_spent"]), (4, 4, 0, 1040))

    @unittest.skipUnless(os.environ.get("GEARFORGE_WOWSIMCLI"), "pinned WoWSims CLI not configured")
    def test_executable_upstream_control(self):
        engine = Path(os.environ["GEARFORGE_WOWSIMCLI"])
        check_version(engine)
        for power, item, expected in self.cases:
            with self.subTest(power=power, item=item):
                result = external(engine, power if item is None else 0, item)
                tolerance = 3 * result["damage_mean_se"] * result["hits"] / DURATION
                self.assertTrue(math.isclose(result["action_dps"], expected, rel_tol=0, abs_tol=tolerance))
                self.assertEqual((result["casts"], result["hits"], result["crits"], result["mana_spent"]), (4, 4, 0, 1040))