import unittest
from simulator.candidates import generate, preflight


def item(id, loc, slot, bag=None, **extra):
    result = dict(id=id, equipLoc=loc, slot=slot, equippable=True,
                  minLevel=1, modifierStatus="ok", stats={}, **extra)
    if bag is not None:
        result["bag"] = bag
    return result


class CandidateTests(unittest.TestCase):
    def test_two_hand_and_offhand(self):
        staff = item(1, "INVTYPE_2HWEAPON", 16)
        sword = item(2, "INVTYPE_WEAPONMAINHAND", 1, 0)
        shield = item(3, "INVTYPE_SHIELD", 2, 0)
        s = dict(character={"class": "WARRIOR", "level": 30},
                 equipped=[staff], bags=[sword, shield])
        rows = generate(s)["rows"]
        self.assertEqual(len(rows), 3)
        self.assertFalse(any(r.get(16) == staff and 17 in r for r in rows))
        self.assertTrue(any(r.get(16) == sword and r.get(17) == shield for r in rows))

    def test_ring_instance_not_reused(self):
        ring = item(4, "INVTYPE_FINGER", 1, 0)
        s = dict(character={"class": "PRIEST", "level": 20}, equipped=[], bags=[ring])
        rows = generate(s)["rows"]
        self.assertEqual(len(rows), 3)
        self.assertFalse(any(11 in r and 12 in r for r in rows))

    def test_armor_and_bound(self):
        hat = item(5, "INVTYPE_HEAD", 1, 0)
        cloak = item(6, "INVTYPE_CLOAK", 2, 0)
        s = dict(character={"class": "ROGUE", "level": 20}, equipped=[], bags=[hat, cloak])
        self.assertEqual(len(generate(s)["rows"]), 4)
        self.assertTrue(generate(s, limit=1)["truncated"])
        self.assertFalse(preflight(s)["simulationReady"])


if __name__ == "__main__":
    unittest.main()
