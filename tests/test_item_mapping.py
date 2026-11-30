import unittest
from simulator.catalog import Catalog, verify
from simulator.item_mapping import map_item


def item(payload="item:42::::::::46:1482::1:::::::"):
    return dict(id=42, itemLevel=45, itemString=payload, modifierStatus="ok",
                enchantId=0, randomSuffixId=0)


class ItemMappingTests(unittest.TestCase):
    def setUp(self):
        self.catalog=Catalog({"items":[{"id":42,"ilvl":45,"type":"ItemTypeHead"}],
                              "randomSuffixes":[{"id":12746}],
                              "enchants":[{"effectId":8487,"type":"ItemTypeHead"}]})

    def test_base_item(self):
        self.assertEqual(map_item(item(),self.catalog),{"id":42})

    def test_enchant(self):
        x=item("item:42:8487:::::::46:1482::1:::::::")
        x["enchantId"]=8487
        self.assertEqual(map_item(x,self.catalog)["enchant"],8487)

    def test_modern_suffix(self):
        self.catalog.items[42]["randomSuffixOptions"]=[12746]
        x=item("item:42::::::::46:1482:::1:12746::::::")
        self.assertEqual(map_item(x,self.catalog)["randomSuffix"],12746)

    def test_unknown_bonus_blocked(self):
        with self.assertRaises(ValueError):
            map_item(item("item:42::::::::46:1482:::1:99999::::::"),self.catalog)

    def test_extra_modifier_blocked(self):
        with self.assertRaises(ValueError):
            map_item(item("item:42::::::::46:1482::1::1:28:6326:::::"),self.catalog)

    def test_level_mismatch_blocked(self):
        x=item()
        x["itemLevel"]=46
        with self.assertRaises(ValueError):
            map_item(x,self.catalog)

    def test_unresolved_header_modifiers_blocked(self):
        for index, value in ((11, "4"), (12, "99"), (9, "61"), (10, "-1")):
            with self.subTest(index=index):
                entry = item()
                fields = entry["itemString"].split(":")
                fields[index] = value
                entry["itemString"] = ":".join(fields)
                with self.assertRaises(ValueError):
                    map_item(entry, self.catalog)

    def test_integrity_rejects_wrong_blob(self):
        with self.assertRaises(ValueError):
            verify(b"{}")


if __name__ == "__main__":
    unittest.main()
