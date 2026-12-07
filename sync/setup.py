import argparse
import base64
from datetime import datetime
import json
import os
from pathlib import Path
import subprocess
import sys
from typing import Any
from urllib.parse import urlsplit

sys.path.insert(0, str(Path(__file__).resolve().parent))
from sync import discover_wow_directory, normalize_player_slug


REPOSITORY_ROOT = Path(__file__).resolve().parent.parent
ORIGINAL_REPOSITORY = "mattdoescode/wow-addons"


def get_origin_url(repository_root: Path, run: Any = subprocess.run) -> str:
    remote_result = run(
        ["git", "remote", "get-url", "origin"],
        cwd=repository_root,
        capture_output=True,
        text=True,
        check=False,
    )
    if remote_result.returncode:
        return ""
    return remote_result.stdout.strip()


def get_github_repository(origin_url: str) -> str:
    remote_url = origin_url.rstrip("/").removesuffix(".git")
    parsed_url = urlsplit(remote_url)
    if parsed_url.netloc:
        return parsed_url.path.lstrip("/")
    return remote_url.split(":")[-1].split("@")[-1]


def find_default_flavor(wow_directory: Path) -> str:
    flavor_directories = [
        path for path in wow_directory.iterdir()
        if path.is_dir()
        and path.name.startswith("_")
        and path.name.endswith("_")
        and (path / "Interface" / "AddOns").is_dir()
    ]
    if not flavor_directories:
        raise FileNotFoundError(f"No WoW flavor with Interface\\AddOns found in {wow_directory}")
    preferred_flavor = next((path for path in flavor_directories if path.name == "_forever_"), None)
    if preferred_flavor:
        return preferred_flavor.name
    return sorted(path.name for path in flavor_directories)[0]


def find_addons(repository_root: Path) -> list[Path]:
    addon_root = repository_root / "addons"
    return sorted(
        addon_directory
        for addon_directory in addon_root.iterdir()
        if addon_directory.is_dir() and any(addon_directory.glob("*.toc"))
    )


def is_repository_junction(addon_target: Path, repository_addon: Path) -> bool:
    if not addon_target.is_dir():
        return False
    is_junction = getattr(addon_target, "is_junction", lambda: False)()
    if not is_junction and not addon_target.is_symlink():
        return False
    try:
        return addon_target.resolve() == repository_addon.resolve()
    except OSError:
        return False


def install_addons(
    repository_root: Path,
    wow_directory: Path,
    flavor: str,
    dry_run: bool,
    run: Any = subprocess.run,
    now: datetime | None = None,
) -> list[str]:
    addon_root = wow_directory / flavor / "Interface" / "AddOns"
    if not dry_run:
        addon_root.mkdir(parents=True, exist_ok=True)
    actions = []
    timestamp = (now or datetime.now()).strftime("%Y%m%d-%H%M%S")
    for repository_addon in find_addons(repository_root):
        addon_target = addon_root / repository_addon.name
        if is_repository_junction(addon_target, repository_addon):
            actions.append(f"{repository_addon.name}: SKIP, junction already points to this repo")
            continue
        if addon_target.exists():
            backup_path = addon_target.with_name(f"{repository_addon.name}.backup-{timestamp}")
            actions.append(f"{repository_addon.name}: {'WOULD' if dry_run else 'OK'}, preserve existing folder as {backup_path.name}")
            if dry_run:
                continue
            addon_target.rename(backup_path)
        actions.append(f"{repository_addon.name}: {'WOULD' if dry_run else 'OK'}, create junction")
        if dry_run:
            continue
        run(["cmd", "/c", "mklink", "/J", str(addon_target), str(repository_addon)], check=True, capture_output=True, text=True)
    return actions


def reset_fork_data(players_path: Path, dry_run: bool, repository_name: str, player_name: str, is_first_setup: bool) -> str:
    if repository_name == ORIGINAL_REPOSITORY:
        return f"SKIP, keep player files for the party repository {ORIGINAL_REPOSITORY}"
    if not is_first_setup:
        return "SKIP, this PC already has a player, keep existing player files"
    other_player_files = [path for path in players_path.glob("*.json") if path.name != f"{player_name}.json"]
    if not other_player_files:
        return "SKIP, no other player files to reset"
    if dry_run:
        return f"WOULD, reset character data for fork {repository_name or 'with no origin'}"
    for player_file in other_player_files:
        player_file.unlink()
    return f"OK, reset character data for fork {repository_name or 'with no origin'}"


def get_startup_directory() -> Path:
    if os.name == "nt":
        return Path(os.environ.get("APPDATA", Path.home())) / "Microsoft" / "Windows" / "Start Menu" / "Programs" / "Startup"
    return Path.home() / ".config" / "autostart"


def encode_powershell(script: str) -> list[str]:
    encoded_script = base64.b64encode(script.encode("utf-16le")).decode("ascii")
    return ["powershell", "-NoProfile", "-EncodedCommand", encoded_script]


def powershell_literal(value: str) -> str:
    return "'" + value.replace("'", "''") + "'"


def shortcut_matches(shortcut_path: Path, target_path: Path, run: Any = subprocess.run) -> bool:
    if not shortcut_path.is_file():
        return False
    script = f"$shell = New-Object -ComObject WScript.Shell; $shortcut = $shell.CreateShortcut({powershell_literal(str(shortcut_path))}); if ($shortcut.TargetPath -eq {powershell_literal(str(target_path))}) {{ exit 0 }}; exit 1"
    inspection = run(encode_powershell(script), capture_output=True, text=True, check=False)
    return inspection.returncode == 0


def create_startup_shortcut(
    repository_root: Path,
    startup_directory: Path,
    dry_run: bool,
    run: Any = subprocess.run,
    executable_path: Path | None = None,
) -> str:
    pythonw_path = (executable_path or Path(sys.executable)).with_name("pythonw.exe")
    shortcut_path = startup_directory / "WoW character site sync.lnk"
    if shortcut_matches(shortcut_path, pythonw_path, run):
        return f"SKIP, startup shortcut already targets {pythonw_path}"
    if dry_run:
        return f"WOULD, create {shortcut_path} targeting {pythonw_path}"
    startup_directory.mkdir(parents=True, exist_ok=True)
    script = f"$shell = New-Object -ComObject WScript.Shell; $shortcut = $shell.CreateShortcut({powershell_literal(str(shortcut_path))}); $shortcut.TargetPath = {powershell_literal(str(pythonw_path))}; $shortcut.Arguments = 'sync\\sync.py'; $shortcut.WorkingDirectory = {powershell_literal(str(repository_root))}; $shortcut.WindowStyle = 7; $shortcut.Save()"
    run(encode_powershell(script), check=True, capture_output=True, text=True)
    return f"OK, created startup shortcut {shortcut_path}"


def get_current_branch(repository_root: Path, run: Any = subprocess.run) -> str:
    branch_result = run(["git", "branch", "--show-current"], cwd=repository_root, capture_output=True, text=True, check=False)
    return branch_result.stdout.strip() if branch_result.returncode == 0 else ""


def print_step(step_number: int, message: str) -> None:
    print(f"{step_number}. {message}")


def run_setup(
    wow_path: str | None = None,
    flavor: str | None = None,
    dry_run: bool = False,
    repository_root: Path = REPOSITORY_ROOT,
    startup_directory: Path | None = None,
    run: Any = subprocess.run,
    environment: dict[str, str] | None = None,
    player_name: str | None = None,
) -> None:
    selected_player = normalize_player_name(player_name)
    origin_url = get_origin_url(repository_root, run)
    repository_name = get_github_repository(origin_url)
    wow_directory = discover_wow_directory(wow_path, environment)
    print_step(1, f"OK found WoW folder {wow_directory}")

    selected_flavor = flavor or find_default_flavor(wow_directory)
    print_step(2, f"OK selected flavor {selected_flavor}")
    addon_actions = install_addons(repository_root, wow_directory, selected_flavor, dry_run, run)
    for addon_action in addon_actions:
        print(f"   {addon_action}")

    player_config_path = repository_root / "sync" / "player.json"
    is_first_setup = not player_config_path.exists()
    data_action = reset_fork_data(repository_root / "docs" / "data" / "players", dry_run, repository_name, selected_player, is_first_setup)
    print_step(3, data_action)
    if not dry_run:
        player_config_path.parent.mkdir(parents=True, exist_ok=True)
        player_config_path.write_text(json.dumps({"player": selected_player}, indent=2) + "\n", encoding="utf-8")
    print_step(4, f"{'WOULD write' if dry_run else 'OK wrote'} sync/player.json for {selected_player}")
    if repository_name == ORIGINAL_REPOSITORY:
        print(f"Joined the party repo as {selected_player}")

    shortcut_action = create_startup_shortcut(repository_root, startup_directory or get_startup_directory(), dry_run, run)
    print_step(5, shortcut_action)

    current_branch = get_current_branch(repository_root, run)
    if repository_name == ORIGINAL_REPOSITORY:
        print_step(6, "Party site: https://mattdoescode.github.io/wow-addons/party/")
    if repository_name != ORIGINAL_REPOSITORY and repository_name and "/" in repository_name:
        owner, repository = repository_name.split("/", 1)
        pages_settings = f"https://github.com/{owner}/{repository}/settings/pages"
        site_url = f"https://{owner}.github.io/{repository}/"
        print_step(6, f"GitHub Pages: {pages_settings}, Deploy from a branch, branch {current_branch}, folder /docs, site {site_url}")
    if repository_name != ORIGINAL_REPOSITORY and (not repository_name or "/" not in repository_name):
        print_step(6, f"GitHub Pages: origin URL unavailable ({origin_url or 'no origin'}), current branch {current_branch}, folder /docs")
    print_step(7, "Next steps: restart WoW fully, log in, then run /reload")


def normalize_player_name(player_name: str | None) -> str:
    normalized_player = normalize_player_slug(player_name)
    if normalized_player is None:
        raise ValueError("Player name must match [a-z0-9-]{1,32}")
    return normalized_player


def main() -> int:
    argument_parser = argparse.ArgumentParser(description="Set up the WoW character site sync for this fork.")
    argument_parser.add_argument("--dry-run", action="store_true", help="Print the setup plan without changing files")
    argument_parser.add_argument("--wow-path", help="Path to the World of Warcraft folder")
    argument_parser.add_argument("--flavor", help="WoW flavor folder name, such as _forever_")
    argument_parser.add_argument("--player", help="Player slug, such as matt")
    arguments = argument_parser.parse_args()
    player_name = arguments.player
    if player_name is None and sys.stdin.isatty():
        player_name = input("Player name: ")
    try:
        normalized_player = normalize_player_name(player_name)
    except ValueError as error:
        argument_parser.error(str(error))
    run_setup(arguments.wow_path, arguments.flavor, arguments.dry_run, player_name=normalized_player)
    return 0


if __name__ == "__main__":
    sys.exit(main())
