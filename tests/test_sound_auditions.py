"""Regression checks for permanent audio identities and audition validation."""

import base64
import copy
import importlib.util
import io
import json
import re
import struct
import unittest
import wave
from html.parser import HTMLParser
from pathlib import Path

SPEC = importlib.util.spec_from_file_location(
    "sound_auditions", Path(__file__).resolve().parents[1] / "tools/build_sound_auditions.py"
)
MODULE = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(MODULE)


class SoundAuditionsTests(unittest.TestCase):
    """Protect identities when the catalog changes."""

    def test_preview_boost_preserves_samples_and_rejects_clipping(self) -> None:
        """Positive runtime gain is previewed exactly while unsafe levels fail explicitly."""
        source = io.BytesIO()
        with wave.open(source, "wb") as output:
            output.setparams((1, 2, 32000, 0, "NONE", "not compressed"))
            output.writeframes(struct.pack("<3h", -10000, 0, 10000))
        payload = MODULE.gain_adjusted_wav(source.getvalue(), 1.5)
        with wave.open(io.BytesIO(payload), "rb") as result:
            self.assertEqual(struct.unpack("<3h", result.readframes(3)), (-15000, 0, 15000))
            self.assertEqual(result.getframerate(), 32000)
        with self.assertRaisesRegex(ValueError, "clip"):
            MODULE.gain_adjusted_wav(source.getvalue(), 4.0)

    def setUp(self) -> None:
        self.slots = {"hero/jump": dict(section=MODULE.SECTIONS[0], name="Jump", paths=[], source="test")}
        self.registry = {"sounds": []}
        MODULE.refresh(self.registry, self.slots)

    def test_replacement_insertion_and_retirement_preserve_identity(self) -> None:
        original = copy.deepcopy(self.registry["sounds"][0])
        self.slots["hero/jump"]["name"] = "New jump"
        self.slots["hero/hurt"] = dict(self.slots["hero/jump"])
        MODULE.refresh(self.registry, self.slots)
        self.assertEqual(self.registry["sounds"][0]["id"], original["id"])
        self.assertEqual(self.registry["sounds"][0]["uuid"], original["uuid"])
        del self.slots["hero/jump"]
        MODULE.refresh(self.registry, self.slots)
        self.assertEqual(self.registry["sounds"][0]["status"], "retired")
        MODULE.validate(self.registry, self.slots)

    def test_duplicate_ids_and_stale_mapping_rejected(self) -> None:
        self.registry["sounds"].append(copy.deepcopy(self.registry["sounds"][0]))
        with self.assertRaises(ValueError):
            MODULE.validate(self.registry, self.slots)
        self.registry["sounds"].pop()
        self.registry["sounds"][0]["name"] = "Stale"
        with self.assertRaises(ValueError):
            MODULE.validate(self.registry, self.slots)

    def test_missing_alternative_and_invalid_suffix_rejected(self) -> None:
        record = self.registry["sounds"][0]
        for identity in (record["id"] + ".1", record["id"] + ".0", "another.1"):
            record["alternatives"] = [dict(id=identity, path="audio/missing.wav")]
            with self.assertRaises(ValueError):
                MODULE.validate(self.registry, self.slots)

    def test_proposed_retained_rendered_and_promoted_without_id_change(self) -> None:
        proposed = copy.deepcopy(self.registry["sounds"][0])
        proposed.update(key="proposed/effort", id="DD-S0092", status="proposed",
                        uuid="c672832c-5a50-4261-9ee3-e5195c91c353")
        proposed["alternatives"] = [dict(id="DD-S0092.1", name="Synthetic effort",
                                       path="audio/sources/bowl-ambience-auditions-v1/DD-S0092.1.wav")]
        self.registry["sounds"].append(proposed)
        MODULE.refresh(self.registry, self.slots)
        MODULE.validate(self.registry, self.slots)
        self.assertEqual(proposed["status"], "proposed")
        page = MODULE.render({"sounds": [proposed]})
        self.assertIn("PROPOSED — NOT IN GAME", page)
        self.assertIn("DD-S0092.1", page)
        self.assertNotIn('<span class="in-game">IN GAME</span>', page)
        self.slots[proposed["key"]] = dict(section=MODULE.SECTIONS[0], name="Effort",
                                          paths=[proposed["alternatives"][0]["path"]], source="test")
        MODULE.refresh(self.registry, self.slots)
        MODULE.validate(self.registry, self.slots)
        self.assertEqual(proposed["id"], "DD-S0092")
        self.assertEqual(proposed["status"], "current")
        self.assertIn('<span class="in-game">IN GAME</span>', MODULE.render(self.registry))
        proposed["status"] = "proposed"
        with self.assertRaises(ValueError):
            MODULE.validate(self.registry, self.slots)

    def test_current_weapon_gain_embedded_without_altering_alternatives(self) -> None:
        registry = json.loads(MODULE.REGISTRY.read_text())
        records = [r for r in registry["sounds"] if r["key"] in ["weapon/tony/shot", "weapon/sean/shot"]]
        for record in records:
            page = MODULE.render({"sounds": [record]})
            payloads = re.findall(r'src="data:audio/wav;base64,([^"]+)"', page)
            original = (MODULE.ROOT / record["paths"][0]).read_bytes()
            current = base64.b64decode(payloads[0])
            if record["key"] == "weapon/tony/shot":
                self.assertIn("runtime gain 50%", page)
                with wave.open(io.BytesIO(original)) as source, wave.open(io.BytesIO(current)) as preview:
                    self.assertEqual(source.getparams(), preview.getparams())
                    a = source.readframes(source.getnframes())
                    b = preview.readframes(preview.getnframes())
                samples = struct.unpack("<" + "h" * (len(a) // 2), a)
                scaled = struct.unpack("<" + "h" * (len(b) // 2), b)
                self.assertEqual(scaled, tuple(round(value * .5) for value in samples))
            else:
                self.assertEqual(current, original)
            if record["alternatives"]:
                self.assertEqual(base64.b64decode(payloads[1]),
                                 (MODULE.ROOT / record["alternatives"][0]["path"]).read_bytes())

    def test_live_catalog_and_tone_preview(self) -> None:
        registry = json.loads(MODULE.REGISTRY.read_text())
        MODULE.validate(registry, MODULE.discover())
        self.assertTrue(MODULE.tone_bytes(360, 0.08).startswith(b"RIFF"))

    def test_groups_start_collapsed_and_preserve_weapon_candidates(self) -> None:
        class PageAudit(HTMLParser):
            def __init__(self) -> None:
                super().__init__()
                self.groups = 0
                self.slots = 0
                self.players = 0
                self.expanded = 0

            def handle_starttag(self, tag: str, attrs: list[tuple[str, str | None]]) -> None:
                values = dict(attrs)
                if tag == "details":
                    self.groups += values.get("class") == "sound-group"
                    self.slots += values.get("class") == "sound-slot"
                    self.expanded += "open" in values
                self.players += tag == "audio"

        registry = json.loads(MODULE.REGISTRY.read_text())
        page = MODULE.render(registry)
        audit = PageAudit()
        audit.feed(page)
        self.assertEqual(audit.expanded, 0)
        self.assertEqual(audit.slots, sum(r["status"] in ("current", "proposed") for r in registry["sounds"]))
        self.assertGreater(audit.groups, 5)
        self.assertIn("Gnatastrophe", page)
        weapons = [r for r in registry["sounds"] if r["key"].startswith("weapon/")]
        self.assertEqual(sum(len(r["alternatives"]) for r in weapons), 17)
        self.assertGreaterEqual(audit.players, 124)


if __name__ == "__main__":
    unittest.main()
