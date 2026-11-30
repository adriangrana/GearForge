import unittest
import json
from scripts.generate_talent_data import CLASSES, render
from simulator.normalize import DATA, SLOT_ORDER, talents, normalize


def sample(cls="MAGE", race="Scourge", level=46):
    return {"character": {"class":cls,"race":race,"level":level},
            "talentStatus":"ok","talents":[],"equipped":[]}


class NormalizeTests(unittest.TestCase):
    def test_all_nine_classes(self):
        self.assertEqual(len(DATA["classes"]), 9)
        for cls, trees in DATA["classes"].items():
            with self.subTest(cls=cls):
                s = sample(cls)
                d, maximum = trees[2]["talents"][0]
                s["talents"] = [{"definitionId":d,"rank":maximum}]
                self.assertEqual(talents(s), "--" + str(maximum))

    def test_reject_unknown_and_excess_rank(self):
        s = sample()
        s["talents"] = [{"definitionId":-1,"rank":1}]
        with self.assertRaises(ValueError):
            talents(s)
        d, maximum = DATA["classes"]["MAGE"][0]["talents"][0]
        s["talents"] = [{"definitionId":d,"rank":maximum+1}]
        with self.assertRaises(ValueError):
            talents(s)

    def test_slot_order_and_preservation(self):
        s = sample()
        cloak = {"slot":15,"id":42,"itemString":"item:42::::::::46:1482:::1:12746"}
        s["equipped"] = [cloak, {"slot":4,"id":2}]
        result = normalize(s)
        self.assertEqual(len(result["equipmentLayout"]),17)
        self.assertEqual(result["equipmentLayout"][3],cloak)
        self.assertEqual(SLOT_ORDER[3],15)
        self.assertIn("upstream player level fixed at 60", result["blockers"])

    def test_incomplete_talents(self):
        s = sample()
        s["talentStatus"] = "partial"
        with self.assertRaises(ValueError):
            normalize(s)

    def test_native_generator_rejects_source_disagreement(self):
        sources = {}
        for cls in CLASSES:
            sources[cls] = json.dumps([
                {"name": "Fixture", "talents": [{"definitionId": 1, "maxPoints": 1,
                    "spellId": 1, "fieldName": "fixture"}]} for _ in range(3)
            ]).encode()
        with self.assertRaisesRegex(ValueError, "disagrees"):
            render(sources, DATA)


if __name__ == "__main__":
    unittest.main()
