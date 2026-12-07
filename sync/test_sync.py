import logging
import os
from pathlib import Path
import subprocess
import tempfile
import unittest
from unittest.mock import Mock, patch

from sync import discover_wow_directory, find_saved_variables, read_registry_install_path, update_git


class SavedVariablesDiscoveryTests(unittest.TestCase):
    def test_registry_lookup_reads_and_normalizes_install_path(self):
        class RegistryKey:
            def __enter__(self):
                return self

            def __exit__(self, exception_type, exception, traceback):
                return False

        registry_api = Mock()
        registry_api.HKEY_LOCAL_MACHINE = object()
        registry_api.OpenKey.return_value = RegistryKey()
        registry_api.QueryValueEx.return_value = (r"C:\World of Warcraft\_retail_", 1)
        with patch("sync.winreg", registry_api):
            install_path = read_registry_install_path()
        self.assertEqual(install_path, Path(r"C:\World of Warcraft"))

    def test_discovery_prefers_argument_then_environment_then_registry_then_common_paths(self):
        with tempfile.TemporaryDirectory() as temporary_directory:
            root_path = Path(temporary_directory)
            argument_path = root_path / "argument"
            environment_path = root_path / "environment"
            registry_path = root_path / "registry" / "_retail_"
            common_path = root_path / "common"
            for directory in (argument_path, environment_path, registry_path, common_path):
                directory.mkdir(parents=True)
            registry_lookup = Mock(return_value=registry_path)
            selected_path = discover_wow_directory(
                argument_path,
                {"WOW_PATH": str(environment_path)},
                registry_lookup,
                (common_path,),
            )
            self.assertEqual(selected_path, argument_path)
            registry_lookup.assert_not_called()
            self.assertEqual(discover_wow_directory(None, {"WOW_PATH": str(environment_path)}, lambda: registry_path, (common_path,)), environment_path)
            self.assertEqual(discover_wow_directory(None, {}, lambda: registry_path, (common_path,)), registry_path.parent)
            self.assertEqual(discover_wow_directory(None, {}, lambda: None, (common_path,)), common_path)

    def test_searches_flavors_and_handles_hash_in_account_name(self):
        with tempfile.TemporaryDirectory() as temporary_directory:
            wow_directory = Path(temporary_directory) / "World of Warcraft"
            old_saved_variables = wow_directory / "_classic_era_" / "WTF" / "Account" / "123#1" / "SavedVariables" / "InventoryReporter.lua"
            new_saved_variables = wow_directory / "_forever_" / "WTF" / "Account" / "123#2" / "SavedVariables" / "InventoryReporter.lua"
            old_saved_variables.parent.mkdir(parents=True)
            new_saved_variables.parent.mkdir(parents=True)
            old_saved_variables.write_text("old", encoding="utf-8")
            new_saved_variables.write_text("new", encoding="utf-8")
            os.utime(old_saved_variables, (100, 100))
            os.utime(new_saved_variables, (200, 200))
            selected_path = find_saved_variables(wow_path=wow_directory, registry_lookup=lambda: None, common_paths=())
            self.assertEqual(selected_path, new_saved_variables)

    def test_direct_inventory_reporter_path_is_supported(self):
        with tempfile.TemporaryDirectory() as temporary_directory:
            saved_variables_path = Path(temporary_directory) / "InventoryReporter.lua"
            saved_variables_path.write_text("data", encoding="utf-8")
            self.assertEqual(find_saved_variables(environment={"INVENTORY_REPORTER_PATH": str(saved_variables_path)}), saved_variables_path)


class GitUpdateTests(unittest.TestCase):
    @patch("sync.subprocess.run")
    def test_pushes_current_branch_head(self, run_command):
        run_command.side_effect = [Mock(returncode=0), Mock(returncode=0), Mock(returncode=0), Mock(returncode=0)]
        update_git(logging.getLogger("test_sync"), "Plow")
        commands = [call.args[0] for call in run_command.call_args_list]
        self.assertEqual(commands[0][0:2], ["git", "add"])
        self.assertEqual(Path(commands[0][-1]).name, "data.json")
        self.assertIn(["git", "push", "origin", "HEAD"], commands)

    @patch("sync.subprocess.run")
    def test_nothing_to_commit_is_not_an_error_or_push(self, run_command):
        run_command.side_effect = [
            Mock(returncode=0),
            subprocess.CalledProcessError(1, ["git", "commit"], stderr="nothing to commit, working tree clean"),
        ]
        with patch("sync.logging.Logger.error") as log_error:
            update_git(logging.getLogger("test_sync"), "Plow")
        log_error.assert_not_called()
        self.assertEqual(run_command.call_count, 2)


if __name__ == "__main__":
    unittest.main()
