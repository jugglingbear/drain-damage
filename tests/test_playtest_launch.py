"""Validate Make selector forwarding without opening a game window."""

from __future__ import annotations

import importlib.util
import plistlib
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SPEC = importlib.util.spec_from_file_location("run_game", ROOT / "tools/run_game.py")
assert SPEC is not None and SPEC.loader is not None
launch = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(launch)


class PlaytestLaunchTests(unittest.TestCase):
    """Keep launch selection explicit, registered and safely forwarded as argument arrays."""

    def test_ordinary_launch_is_unchanged(self) -> None:
        self.assertEqual(launch.launch_arguments({}), [])
        self.assertEqual(launch.command({"GODOT": "/path with spaces/Godot"}),
                         ["/path with spaces/Godot", "--path", str(ROOT)])

    def test_target_defaults_and_overrides(self) -> None:
        self.assertEqual(launch.launch_arguments({"LEVEL": "1"}),
                         ["--level=1", "--hero=tony", "--difficulty=normal", "--seed=42"])
        self.assertEqual(launch.launch_arguments({"MINIBOSS": "skitterling", "HERO": "sean",
                                                 "DIFFICULTY": "hard", "SEED": "913"}),
                         ["--miniboss=skitterling", "--hero=sean", "--difficulty=hard", "--seed=913"])

    def test_city_preview(self) -> None:
        for target in ("city", "3", "3-city", "3-residential"):
            self.assertEqual(launch.launch_arguments({"LEVEL": target})[0], f"--level={target}")
        self.assertEqual(
            launch.launch_arguments({"LEVEL": "3-residential", "HERO": "sean", "SEED": "0"}),
            ["--level=3-residential", "--hero=sean", "--difficulty=normal", "--seed=0"],
        )

    def test_clogfather_final_hit_shortcut(self) -> None:
        self.assertEqual(
            launch.launch_arguments({"BOSS": "clogfather-finale", "HERO": "sean", "DIFFICULTY": "hard"}),
            ["--boss=clogfather-finale", "--hero=sean", "--difficulty=hard", "--seed=42"],
        )

    def test_numbered_boss_shortcuts(self) -> None:
        for target in ("1-boss", "2-boss"):
            with self.subTest(target=target):
                options = {"LEVEL": target, "HERO": "sean", "DIFFICULTY": "hard", "SEED": "0"}
                self.assertEqual(
                    launch.launch_arguments(options),
                    [f"--level={target}", "--hero=sean", "--difficulty=hard", "--seed=0"],
                )
        with self.assertRaisesRegex(ValueError, "City boss.*LEVEL=city"):
            launch.command({"LEVEL": "3-boss"})
        with self.assertRaisesRegex(ValueError, "exactly one"):
            launch.command({"LEVEL": "1-boss", "BOSS": "clogfather-finale"})

    def test_distinct_flush_and_landing_entries(self) -> None:
        for target in ("2", "2.1", "2-course", "2-checkpoint", "2-wave1", "2-wave2", "2-wave3",
                       "2-wave3-ramp", "2-boss-entrance", "2-last-supper"):
            options = {"LEVEL": target, "HERO": "sean", "DIFFICULTY": "hard", "SEED": "42"}
            self.assertEqual(launch.launch_arguments(options),
                             [f"--level={target}", "--hero=sean", "--difficulty=hard", "--seed=42"])

    def test_numbered_level_one_sections(self) -> None:
        for target in ("1-trial", "1.1", "1.2"):
            with self.subTest(target=target):
                self.assertEqual(launch.launch_arguments({"LEVEL": target}),
                                 [f"--level={target}", "--hero=tony", "--difficulty=normal", "--seed=42"])

    def test_invalid_unimplemented_and_conflicting_selectors(self) -> None:
        for values in [{"LEVEL": "2-01"}, {"LEVEL": "99"}, {"BOSS": "clogfather"}, {"MINIBOSS": "unknown"},
                       {"LEVEL": "1", "MINIBOSS": "skitterling"}, {"HERO": "sean"},
                       {"LEVEL": "1", "HERO": "someone"}, {"LEVEL": "1", "DIFFICULTY": "extreme"},
                       {"LEVEL": "1", "SEED": "-1"}, {"LEVEL": "1", "SEED": "2147483648"},
                       {"LEVEL": "1; echo unwanted"}, {"LEVEL": "1", "SEED": "12.5"}]:
            with self.subTest(values=values), self.assertRaises(ValueError):
                launch.launch_arguments(values)
        with self.assertRaises(ValueError):
            launch.command({}, check=True)

    def test_screenshot_mode(self) -> None:
        self.assertEqual(launch.launch_arguments({"SCREENSHOT_MODE": "1"}), ["--screenshot-mode=1"])
        self.assertEqual(launch.launch_arguments({"SCREENSHOT_MODE": "0"}), [])
        self.assertIn("--screenshot-mode=1", launch.command({"LEVEL": "2.1", "SCREENSHOT_MODE": "1"}))
        for value in ("true", "yes", "2", "1;echo nope"):
            with self.subTest(value=value), self.assertRaises(ValueError):
                launch.launch_arguments({"SCREENSHOT_MODE": value})
        with self.assertRaises(ValueError):
            launch.command({"SCREENSHOT_MODE": "1"}, check=True)

    def test_packaged_path_and_headless_arguments(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            app = Path(directory) / "Example Game.app"
            (app / "Contents").mkdir(parents=True)
            (app / "Contents/Info.plist").write_bytes(plistlib.dumps({"CFBundleExecutable": "Drain Damage"}))
            argv = launch.command({"APP": str(app), "MINIBOSS": "skitterling"}, preview=True, check=True)
            self.assertEqual(argv[0], str(app.resolve() / "Contents/MacOS/Drain Damage"))
            self.assertIn("--headless", argv)
            self.assertIn("--verify-playtest-launch", argv)
            self.assertIn("--agent-test", argv)
            self.assertNotIn("--path", argv)
            self.assertEqual(argv.count("--"), 1)


if __name__ == "__main__":
    unittest.main()
