import contextlib
from datetime import datetime
import io
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import Mock

from setup import reset_fork_data, run_setup


class SetupWizardTests(unittest.TestCase):
    def create_repository(self, repository_root: Path) -> Path:
        (repository_root / "addons" / "SampleAddon").mkdir(parents=True)
        (repository_root / "addons" / "SampleAddon" / "SampleAddon.toc").write_text("## Interface: 1", encoding="utf-8")
        (repository_root / "docs").mkdir()
        data_path = repository_root / "docs" / "data.json"
        data_path.write_text(json.dumps({"characters": {"Realm-Hero": {}}, "generatedAt": "old"}), encoding="utf-8")
        return data_path

    def command_runner(self, origin_url: str):
        def run_command(command, **kwargs):
            if command[:3] == ["git", "remote", "get-url"]:
                return Mock(returncode=0, stdout=origin_url)
            if command[:3] == ["git", "branch", "--show-current"]:
                return Mock(returncode=0, stdout="develop")
            if command[0] == "powershell":
                return Mock(returncode=1, stdout="")
            raise AssertionError(command)
        return run_command

    def test_dry_run_changes_nothing(self):
        with tempfile.TemporaryDirectory() as temporary_directory:
            root_path = Path(temporary_directory)
            repository_root = root_path / "repo"
            data_path = self.create_repository(repository_root)
            original_data = data_path.read_bytes()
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
                )
            self.assertEqual(data_path.read_bytes(), original_data)
            self.assertTrue(existing_addon.is_dir())
            self.assertFalse((addon_directory / "SampleAddon.backup-").exists())
            self.assertFalse(startup_directory.exists())
            self.assertIn("WOULD, preserve existing folder", output.getvalue())
            self.assertIn("branch develop", output.getvalue())

    def test_fork_data_reset_rule(self):
        with tempfile.TemporaryDirectory() as temporary_directory:
            repository_root = Path(temporary_directory)
            data_path = repository_root / "data.json"
            data_path.write_text(json.dumps({"characters": {"Realm-Hero": {}}, "generatedAt": "old"}), encoding="utf-8")
            fork_runner = self.command_runner("https://github.com/friend/wow-addons.git")
            fork_action = reset_fork_data(repository_root, data_path, False, fork_runner)
            self.assertIn("reset character data", fork_action)
            self.assertEqual(json.loads(data_path.read_text(encoding="utf-8")), {"characters": {}, "generatedAt": None})
            data_path.write_text(json.dumps({"characters": {"Realm-Hero": {}}, "generatedAt": "old"}), encoding="utf-8")
            original_runner = self.command_runner("https://github.com/mattdoescode/wow-addons.git")
            original_action = reset_fork_data(repository_root, data_path, False, original_runner)
            self.assertIn("original repository", original_action)
            self.assertEqual(json.loads(data_path.read_text(encoding="utf-8"))["characters"], {"Realm-Hero": {}})


if __name__ == "__main__":
    unittest.main()
