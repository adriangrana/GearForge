import unittest
from simulator.audit import audit_character
from simulator.catalog import Catalog


class AuditTests(unittest.TestCase):
    def test_incomplete_talents_do_not_hide_equipment(self):
        s = {"character":{"class":"MAGE","race":"Scourge","level":46},
             "talentStatus":"partial","talentReason":"missing_active_config",
             "talents":[],"equipped":[{"slot":1,"id":42,"location":"equipped",
             "itemString":"item:42::::::::46:1482::1:::::::","itemLevel":45,
             "modifierStatus":"ok","enchantId":0,"randomSuffixId":0}],"bags":[]}
        c = Catalog({"items":[{"id":42,"ilvl":45}]})
        r = audit_character(s,c,True)
        self.assertEqual(r["identityError"],"Incomplete talent capture")
        self.assertEqual(r["mapped"],1)
        self.assertEqual(r["blockedItems"],[])
        self.assertFalse(r["simulationReady"])
        self.assertEqual(r["talentReason"],"missing_active_config")

    def test_unknown_race_does_not_hide_gear(self):
        s = {"character":{"class":"MAGE","race":"unknown","level":46},
             "talentStatus":"ok","talents":[],"equipped":[],"bags":[]}
        r = audit_character(s,Catalog({"items":[]}))
        self.assertIsNotNone(r["identityError"])
        self.assertEqual(r["mapped"],0)


if __name__ == "__main__":
    unittest.main()
