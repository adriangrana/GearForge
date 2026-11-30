import unittest
from scripts.import_spell_data import validate_rows

class SpellImportTests(unittest.TestCase):
    def test_valid(self):
        self.assertEqual(validate_rows([{"spell":{"ID":1},"effects":[{"raw":{"SpellID":1}}]}]),1)
    def test_duplicate(self):
        row={"spell":{"ID":1},"effects":[]}
        with self.assertRaises(ValueError):
            validate_rows([row,row])
    def test_wrong_owner(self):
        with self.assertRaises(ValueError):
            validate_rows([{"spell":{"ID":1},"effects":[{"raw":{"SpellID":2}}]}])
    def test_incomplete_levels(self):
        with self.assertRaises(ValueError):
            validate_rows([{"spell":{"ID":1},"effects":[{"raw":{"SpellID":1},"amounts":[{"level":1}]}]}])
