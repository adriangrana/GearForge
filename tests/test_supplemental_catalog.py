import unittest
from simulator.catalog import Catalog

class SupplementalCatalogTests(unittest.TestCase):
    def test_merge_preserves_main_and_adds_extra(self):
        main = {"items":[{"id":1,"ilvl":60}]}
        extra = {"items":[{"id":1,"ilvl":40},{"id":2,"ilvl":30}]}
        c = Catalog(main,extra)
        self.assertEqual(c.items[1]["ilvl"],60)
        self.assertEqual(c.items[2]["ilvl"],30)
        self.assertEqual(c.summary()["supplementalItems"],1)
