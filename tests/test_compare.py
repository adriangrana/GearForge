import unittest
from pathlib import Path
from unittest.mock import patch
from tempfile import TemporaryDirectory
from types import SimpleNamespace
from simulator.compare import compare, read_dps


class CompareTests(unittest.TestCase):
    def test_dps(self):
        self.assertEqual(read_dps({"raidMetrics": {"dps": {"avg": 120}}}), 120)
        self.assertEqual(read_dps({"raid_metrics": {"dps": {"avg": 0}}}), 0)

    def test_rejects_error_and_missing_metrics(self):
        for result in [{"error": {"message": "bad"}}, {}, {"raidMetrics": {"dps": {"avg": -1}}}]:
            with self.subTest(result=result), self.assertRaises(ValueError):
                read_dps(result)

    def test_rank_and_baseline(self):
        with TemporaryDirectory() as root:
            a, b = (Path(root) / name for name in ("a.json", "b.json"))
            for p in (a, b):
                p.write_text('{"raid": {}}', encoding="utf-8")
            responses = [SimpleNamespace(stdout='{"raidMetrics":{"dps":{"avg":100}}}'),
                         SimpleNamespace(stdout='{"raidMetrics":{"dps":{"avg":120}}}')]
            with patch("simulator.compare.subprocess.run", side_effect=responses):
                rows = compare(Path("wowsimcli"), [a, b])
            self.assertEqual(rows[0]["file"], str(b))
            self.assertEqual(rows[0]["delta_pct"], 20)
            self.assertEqual(rows[1]["delta_pct"], 0)

    def test_snapshot_not_a_sim_request(self):
        with TemporaryDirectory() as root:
            p = Path(root) / "snapshot.json"
            p.write_text('{"schemaVersion":1}', encoding="utf-8")
            with self.assertRaises(ValueError):
                compare(Path("wowsimcli"), [p])


if __name__ == "__main__":
    unittest.main()
