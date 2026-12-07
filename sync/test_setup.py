import contextlib
from datetime import datetime
import io
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import Mock

from setup import normalize_player_name, reset_fork_data, run_setup


class SetupWizardTests(unittest.TestCase):
    def create_repository(self, repository_root: Path) -> Path:
        (repository_root / "addons" / "SampleAddon").mkdir(parents=True)
        (repository_root / "addons" / "SampleAddon" / "SampleAddon.toc").write_text("## Interface: 1", encoding="utf-8")
        (repository_root / "docs").mkdir()
        players_path = repository_root / "docs" / "data" / "players"
        players_path.mkdir(parents=True)
        (players_path / "other.json").write_text("{}", encoding="utf-8")
        return players_path

    def command_runner(self, origin_url: str):
        def run_command(command, **kwargs):
            if command[:3] == ["git", "remote", "get-url"]:
                return Mock(returncode=0, stdout=origin_url)
            if command[:3] == ["git", "branch", "--show-current"]:
                return Mock(returncode=0, stdout="develop")
            if command[0] == "powershell":
                return Mock(returncode=1, stdout="")
            if command[:3] == ["cmd", "/c", "mklink"]:
                return Mock(returncode=0, stdout="")
            raise AssertionError(command)
        return run_command

    def test_dry_run_changes_nothing(self):
        with tempfile.TemporaryDirectory() as temporary_directory:
            root_path = Path(temporary_directory)
            repository_root = root_path / "repo"
            players_path = self.create_repository(repository_root)
            original_data = (players_path / "other.json").read_bytes()
            wow_directory = root_path / "wow"
            addon_directory = wow_directory / "_forever_" / "Interface" / "AddOns"
            addon_directory.mkdir(parents=True)
            existing_addon = addon_directory / "SampleAddon"
            existing_addon.mkdir()
            startup_directory = root_path / "Startup"
            output = io.StringIO()
            with contextlib.redirect_stdout(output):
                run_setup(
                    wow_path=str(wow_directory),
                    dry_run=True,
                    repository_root=repository_root,
                    startup_directory=startup_directory,
                    run=self.command_runner("https://github.com/friend/wow-addons.git"),
                    environment={},
                    player_name="Matt",
                )
            self.assertEqual((players_path / "other.json").read_bytes(), original_data)
            self.assertFalse((repository_root / "sync" / "player.json").exists())
            self.assertTrue(existing_addon.is_dir())
            self.assertFalse((addon_directory / "SampleAddon.backup-").exists())
            self.assertFalse(startup_directory.exists())
            self.assertIn("WOULD, preserve existing folder", output.getvalue())
            self.assertIn("branch develop", output.getvalue())

    def test_fork_reset_clears_other_players_and_keeps_own(self):
        with tempfile.TemporaryDirectory() as temporary_directory:
            repository_root = Path(temporary_directory)
            players_path = repository_root / "players"
            players_path.mkdir()
            (players_path / "matt.json").write_text("{}", encoding="utf-8")
            (players_path / "friend.json").write_text("{}", encoding="utf-8")
            fork_action = reset_fork_data(players_path, False, "friend/wow-addons", "matt", True)
            self.assertIn("reset character data", fork_action)
            self.assertTrue((players_path / "matt.json").exists())
            self.assertFalse((players_path / "friend.json").exists())

    def test_party_setup_skips_fork_reset_and_pages_instructions(self):
        with tempfile.TemporaryDirectory() as temporary_directory:
            root_path = Path(temporary_directory)
            repository_root = root_path / "repo"
            players_path = self.create_repository(repository_root)
            wow_directory = root_path / "wow"
            (wow_directory / "_forever_" / "Interface" / "AddOns").mkdir(parents=True)
            output = io.StringIO()
            with contextlib.redirect_stdout(output):
                run_setup(
                    wow_path=str(wow_directory),
                    repository_root=repository_root,
                    startup_directory=root_path / "Startup",
                    run=self.command_runner("https://github.com/mattdoescode/wow-addons.git"),
                    environment={},
                    player_name="matt",
                )
            output_text = output.getvalue()
            self.assertIn("Joined the party repo as matt", output_text)
            self.assertNotIn("GitHub Pages:", output_text)
            self.assertEqual(sorted(path.name for path in players_path.glob("*.json")), ["other.json"])
            self.assertEqual(json.loads((repository_root / "sync" / "player.json").read_text(encoding="utf-8")), {"player": "matt"})

    def test_fork_rerun_keeps_friend_player_files(self):
        with tempfile.TemporaryDirectory() as temporary_directory:
            players_path = Path(temporary_directory)
            (players_path / "friend.json").write_text("{}", encoding="utf-8")
            rerun_action = reset_fork_data(players_path, False, "friend/wow-addons", "matt", False)
            self.assertIn("already has a player", rerun_action)
            self.assertTrue((players_path / "friend.json").exists())

    def test_player_name_validation_normalizes_then_rejects_invalid_slugs(self):
        self.assertEqual(normalize_player_name("Matt-01"), "matt-01")
        for invalid_name in ("", "two words", "underscore_name", "a" * 33):
            with self.subTest(invalid_name=invalid_name), self.assertRaises(ValueError):
                normalize_player_name(invalid_name)

    def test_original_repository_reset_preserves_all_player_files(self):
        with tempfile.TemporaryDirectory() as temporary_directory:
            repository_root = Path(temporary_directory)
            players_path = repository_root / "players"
            players_path.mkdir()
            player_file = players_path / "matt.json"
            player_file.write_text("{}", encoding="utf-8")
            original_action = reset_fork_data(players_path, False, "mattdoescode/wow-addons", "other", True)
            self.assertIn("party repository", original_action)
            self.assertTrue(player_file.exists())


if __name__ == "__main__":
    unittest.main()
