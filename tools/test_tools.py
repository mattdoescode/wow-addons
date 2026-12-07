import tempfile
import unittest
import json
from contextlib import redirect_stderr
from io import StringIO
from pathlib import Path
from unittest.mock import patch

import build_addons_manifest
import build_party_index
import check_addons


class AddonToolTests(unittest.TestCase):
    def setUp(self):
        self.temporary_directory = tempfile.TemporaryDirectory()
        self.root = Path(self.temporary_directory.name)
        self.addons_directory = self.root / "addons"
        self.addon_directory = self.addons_directory / "ExampleAddon"
        self.addon_directory.mkdir(parents=True)
        (self.root / "docs" / "addons").mkdir(parents=True)

    def tearDown(self):
        self.temporary_directory.cleanup()

    def write_addon(self, toc_text=None, readme_text=None):
        toc_content = toc_text or "## Interface: 16001\n## Title: Example\n## Notes: Example addon\n## Version: 1.2\n## X-Website: https://example.test/\nExampleAddon.lua\n"
        readme_content = readme_text or "---\ntitle: Example\nsummary: An example addon.\ncommand: /example | Do the example action\n---\n# Example\n"
        (self.addon_directory / "ExampleAddon.toc").write_text(toc_content, encoding="utf-8")
        (self.addon_directory / "ExampleAddon.lua").write_text("print('example')\n", encoding="utf-8")
        (self.addon_directory / "README.md").write_text(readme_content, encoding="utf-8")

    def test_builds_manifest_from_temporary_addon_layout(self):
        self.write_addon()
        manifest = build_addons_manifest.build_manifest(self.addons_directory, "person/project")
        addon = manifest["addons"][0]
        self.assertEqual(addon["folder"], "ExampleAddon")
        self.assertEqual(addon["title"], "Example")
        self.assertEqual(addon["version"], "1.2")
        self.assertEqual(addon["downloadUrl"], "https://github.com/person/project/releases/latest/download/ExampleAddon.zip")
        self.assertEqual(addon["commands"], [{"command": "/example", "description": "Do the example action"}])

    def test_parses_repeated_commands_on_first_separator(self):
        metadata, commands = build_addons_manifest.parse_readme(
            "---\ntitle: Commands\nsummary: Test\ncommand: /one | First | detail\ncommand: /two | Second\n---\n"
        )
        self.assertEqual(metadata["title"], "Commands")
        self.assertEqual(commands, [
            {"command": "/one", "description": "First | detail"},
            {"command": "/two", "description": "Second"},
        ])

    def test_check_mode_detects_stale_manifest(self):
        self.write_addon()
        manifest_path = self.root / "docs" / "addons" / "addons.json"
        manifest_path.write_text("{}\n", encoding="utf-8")
        with patch.object(build_addons_manifest, "MANIFEST_PATH", manifest_path), patch.object(
            build_addons_manifest, "ADDONS_DIRECTORY", self.addons_directory
        ), patch.object(build_addons_manifest, "get_repository_slug", return_value="person/project"), patch(
            "sys.argv", ["build_addons_manifest.py", "--check"]
        ):
            error_output = StringIO()
            with redirect_stderr(error_output):
                self.assertEqual(build_addons_manifest.main(), 1)
            self.assertIn("Stale addon manifest", error_output.getvalue())
            manifest_path.write_text(
                build_addons_manifest.serialize_manifest(build_addons_manifest.build_manifest(self.addons_directory, "person/project")),
                encoding="utf-8",
            )
            with redirect_stderr(StringIO()):
                self.assertEqual(build_addons_manifest.main(), 0)

    def test_checker_reports_missing_readme_and_toc_field(self):
        self.write_addon(toc_text="## Title: Example\n## Notes: Example addon\n## Version: 1.2\n## X-Website: https://example.test/\nExampleAddon.lua\n")
        (self.addon_directory / "README.md").unlink()
        problems = check_addons.check_addon_layout(self.addons_directory)
        self.assertTrue(any("missing README.md" in problem for problem in problems))
        self.assertTrue(any("missing ## Interface" in problem for problem in problems))

    def test_party_index_sorts_players_and_characters_and_skips_bad_files(self):
        players_directory = self.root / "data" / "players"
        players_directory.mkdir(parents=True)
        (players_directory / "zoe.json").write_text(json.dumps({
            "player": "zoe",
            "generatedAt": "2026-12-07T23:00:00+00:00",
            "characters": {
                "Realm-Zulu": {"identity": {"name": "Zulu", "level": 12, "class": "Mage"}, "savedAt": "late"},
                "Realm-Alice": {"identity": {"name": "Alice", "level": 18, "class": "Rogue"}, "savedAt": "early"},
            },
        }), encoding="utf-8")
        (players_directory / "matt.json").write_text(json.dumps({
            "player": "matt",
            "generatedAt": "2026-12-07T22:00:00+00:00",
            "characters": {"Realm-Plow Cushion": {"identity": {"name": "Plow Cushion", "level": 18, "class": "Rogue"}, "savedAt": "2026-12-07 22:59:00"}},
        }), encoding="utf-8")
        (players_directory / "bad.json").write_text("{broken", encoding="utf-8")
        with redirect_stderr(StringIO()) as warning_output:
            index = build_party_index.build_index(self.root / "data")
        self.assertEqual([player["player"] for player in index["players"]], ["matt", "zoe"])
        self.assertEqual(index["players"][0]["file"], "players/matt.json")
        self.assertEqual(index["players"][0]["characters"], [{
            "key": "Realm-Plow Cushion", "name": "Plow Cushion", "level": 18, "class": "Rogue", "savedAt": "2026-12-07 22:59:00",
        }])
        self.assertEqual([character["name"] for character in index["players"][1]["characters"]], ["Alice", "Zulu"])
        self.assertIn("Warning: skipping", warning_output.getvalue())


if __name__ == "__main__":
    unittest.main()
