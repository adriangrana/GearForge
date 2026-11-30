import unittest
from scripts.import_spell_data import validate_rows
from scripts.generate_spell_mechanics import class_flags, curve_rows, power_rows

class SpellImportTests(unittest.TestCase):
    def test_raw_power_components(self):
        rows=power_rows("Powers: []Power{{Type: 1, Cost: 50, CostPerLevel: 2}, {Type: -2, CostPct: 10, PerSecond: 3}}}")
        self.assertEqual(rows,[{"type":1,"cost":50,"costPerLevel":2,"costPct":0,"perSecond":0},
                               {"type":-2,"cost":0,"costPerLevel":0,"costPct":10,"perSecond":3}])
        self.assertEqual(power_rows(""),[])

    def test_mechanic_flags(self):
        self.assertEqual(class_flags("ClassFlags: core.ClassFlags{Family: 3, Mask: [4]uint32{0: 32, 2: 4}}"),
                         {"family":3,"mask":[32,0,4,0]})
        self.assertEqual(class_flags("ClassFlags: core.ClassFlags{Family: 3}"),
                         {"family":3,"mask":[0,0,0,0]})

    def test_talent_curve(self):
        self.assertEqual(curve_rows("{{-100, -200, -300, -400, -500}}"),[[-100,-200,-300,-400,-500]])
        with self.assertRaises(ValueError):
            curve_rows("{{unknown}}")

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
