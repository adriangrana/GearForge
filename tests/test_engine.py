import copy
import json
import unittest
from pathlib import Path
from tempfile import TemporaryDirectory
from types import SimpleNamespace
from unittest.mock import patch

from simulator.engine import prepare, context, metric_summary, compare_requests, check_version


def request():
    return {"raid": {"parties": [{"players": [{"class": "ClassMage", "race": "RaceUndead",
            "equipment": {"items": []}, "rotation": {"type": "TypeAPL", "priorityList": [
            {"action": {"castSpell": {"spellId": {"spellId": 10181}}}}]}}]}]},
            "encounter": {"duration": 60, "targets": [{"level": 60}]}}


class EngineTests(unittest.TestCase):
    def test_level_guard_and_seed(self):
        with self.assertRaises(ValueError):
            prepare(request(), 46, 100, 10)
        result = prepare(request(), 60, 100, 10)
        self.assertEqual(result["simOptions"], {"iterations": 100, "randomSeed": "10"})

    def test_context_only_equipment(self):
        a = prepare(request(), 60, 100, 10)
        b = copy.deepcopy(a)
        b["raid"]["parties"][0]["players"][0]["equipment"]["items"] = [{"id": 1}]
        self.assertEqual(context(a), context(b))
        b["encounter"]["duration"] = 61
        self.assertNotEqual(context(a), context(b))

    def test_missing_rotation_rejected(self):
        r = request()
        r["raid"]["parties"][0]["players"][0]["rotation"] = {"type": "TypeSimple"}
        with self.assertRaises(ValueError):
            prepare(r, 60, 100, 10)

    def test_incomplete_engine_result(self):
        with self.assertRaises(ValueError):
            metric_summary({"iterationsDone": 1}, 100)

    def test_wrong_engine_version(self):
        with patch("simulator.engine.subprocess.run", return_value=SimpleNamespace(stdout="v1.0.18")):
            with self.assertRaises(ValueError):
                check_version(Path("wowsimcli"))

    def test_mock_cli_result(self):
        def output(dps):
            return SimpleNamespace(stdout=json.dumps({"iterationsDone": 100,
                "raidMetrics": {"parties": [{"players": [{"dps": {"avg": dps, "stdev": 5}}]}]}}))
        with TemporaryDirectory() as d:
            a, b = Path(d)/"base.json", Path(d)/"alternative.json"
            a.write_text(json.dumps(request()))
            alternative = request()
            alternative["raid"]["parties"][0]["players"][0]["equipment"]["items"] = [{"id": 1}]
            b.write_text(json.dumps(alternative))
            with patch("simulator.engine.subprocess.run", side_effect=[
                SimpleNamespace(stdout="v1.0.19"), output(100), output(110)]):
                rows = compare_requests(Path("wowsimcli"), [a, b], 60, 100, 10)["rows"]
            self.assertEqual(rows[1]["delta"]["dps"], 10)


if __name__ == "__main__":
    unittest.main()
