import argparse
import glob
import json
import logging
from logging.handlers import RotatingFileHandler
import os
from pathlib import Path
import subprocess
import sys
import time
from datetime import datetime, timezone
from typing import Any

from lua_table import parse_saved_variables

try:
    import winreg
except ImportError:
    winreg = None


REPOSITORY_ROOT = Path(__file__).resolve().parent.parent
OUTPUT_PATH = REPOSITORY_ROOT / "docs" / "data.json"
COMMON_WOW_PATHS = (
    Path(r"C:\Program Files (x86)\World of Warcraft"),
    Path(r"C:\Program Files\World of Warcraft"),
    Path(r"D:\World of Warcraft"),
    Path(r"D:\Games\World of Warcraft"),
)
WOW_REGISTRY_KEY = r"SOFTWARE\WOW6432Node\Blizzard Entertainment\World of Warcraft"
INVENTORY_REPORTER_NAME = "InventoryReporter.lua"
POLL_SECONDS = 5


def configure_logging() -> logging.Logger:
    log_path = Path(__file__).resolve().parent / "sync.log"
    handler = RotatingFileHandler(log_path, maxBytes=1_000_000, backupCount=2, encoding="utf-8")
    handler.setFormatter(logging.Formatter("%(asctime)s %(levelname)s %(message)s"))
    logger = logging.getLogger("inventory_sync")
    logger.setLevel(logging.INFO)
    logger.addHandler(handler)
    return logger


def normalize_wow_directory(install_path: Path) -> Path:
    if install_path.name.startswith("_") and install_path.name.endswith("_"):
        return install_path.parent
    return install_path


def read_registry_install_path() -> Path | None:
    if winreg is None:
        return None
    try:
        with winreg.OpenKey(winreg.HKEY_LOCAL_MACHINE, WOW_REGISTRY_KEY) as registry_key:
            install_path, _ = winreg.QueryValueEx(registry_key, "InstallPath")
    except OSError:
        return None
    return normalize_wow_directory(Path(install_path))


def discover_wow_directory(
    wow_path: str | Path | None = None,
    environment: dict[str, str] | None = None,
    registry_lookup: Any = read_registry_install_path,
    common_paths: tuple[Path, ...] = COMMON_WOW_PATHS,
) -> Path:
    environment = os.environ if environment is None else environment
    if wow_path:
        configured_wow_path = normalize_wow_directory(Path(wow_path))
        if configured_wow_path.is_dir():
            return configured_wow_path
    if environment.get("WOW_PATH"):
        environment_wow_path = normalize_wow_directory(Path(environment["WOW_PATH"]))
        if environment_wow_path.is_dir():
            return environment_wow_path
    registry_path = registry_lookup()
    if registry_path:
        normalized_registry_path = normalize_wow_directory(Path(registry_path))
        if normalized_registry_path.is_dir():
            return normalized_registry_path
    for common_path in common_paths:
        normalized_common_path = normalize_wow_directory(common_path)
        if normalized_common_path.is_dir():
            return normalized_common_path
    raise FileNotFoundError("Could not find the World of Warcraft folder")


def find_saved_variables(
    saved_variables_path: str | None = None,
    wow_path: str | Path | None = None,
    environment: dict[str, str] | None = None,
    registry_lookup: Any = read_registry_install_path,
    common_paths: tuple[Path, ...] = COMMON_WOW_PATHS,
) -> Path:
    environment = os.environ if environment is None else environment
    direct_path = saved_variables_path or environment.get("INVENTORY_REPORTER_PATH")
    if direct_path:
        matching_paths = [Path(direct_path)]
    if not direct_path:
        wow_directory = discover_wow_directory(wow_path, environment, registry_lookup, common_paths)
        flavor_directories = [
            path for path in wow_directory.iterdir()
            if path.is_dir() and path.name.startswith("_") and path.name.endswith("_")
        ]
        matching_paths = []
        for flavor_directory in flavor_directories:
            account_pattern = glob.escape(str(flavor_directory / "WTF" / "Account")) + "\\*\\SavedVariables\\" + INVENTORY_REPORTER_NAME
            matching_paths.extend(Path(path) for path in glob.glob(account_pattern))
    valid_paths = [path for path in matching_paths if path.is_file()]
    if not valid_paths:
        raise FileNotFoundError(f"No {INVENTORY_REPORTER_NAME} file found")
    return max(valid_paths, key=lambda path: path.stat().st_mtime)


def unwrap_database(assignments: dict[str, Any]) -> dict[str, Any]:
    for assigned_value in assignments.values():
        if isinstance(assigned_value, dict):
            return assigned_value
    raise ValueError("No top-level Lua table assignment was found")


def normalize_database(database: dict[str, Any]) -> dict[str, Any]:
    characters = database.get("characters")
    if isinstance(characters, dict):
        return {"characters": characters}
    legacy_fields = dict(database)
    character_name = str(legacy_fields.pop("character", "Unknown"))
    realm_name = str(legacy_fields.pop("realm", "Unknown") or "Unknown")
    identity = legacy_fields.pop("identity", {})
    if not isinstance(identity, dict):
        identity = {}
    identity = dict(identity)
    identity.setdefault("name", character_name)
    identity.setdefault("realm", realm_name)
    for field_name in ("class", "race", "faction", "guild", "guildRank", "level", "sex"):
        if field_name in legacy_fields:
            identity.setdefault(field_name, legacy_fields.pop(field_name))
    if "money" not in legacy_fields and "moneyInCopper" in legacy_fields:
        legacy_fields["money"] = legacy_fields.pop("moneyInCopper")
    if "zone" in legacy_fields:
        legacy_zone = legacy_fields.pop("zone")
        location = legacy_fields.get("location", {})
        if not isinstance(location, dict):
            location = {}
        legacy_fields["location"] = {"zone": legacy_zone, **location}
    character_record = {"identity": identity, **legacy_fields}
    character_key = f"{identity.get('realm') or realm_name}-{identity.get('name') or character_name}"
    return {"characters": {character_key: character_record}}


def read_data_file() -> dict[str, Any] | None:
    if not OUTPUT_PATH.is_file():
        return None
    try:
        with OUTPUT_PATH.open("r", encoding="utf-8") as data_file:
            existing_data = json.load(data_file)
    except (OSError, json.JSONDecodeError):
        return None
    return existing_data if isinstance(existing_data, dict) else None


def comparable_content(data: dict[str, Any]) -> str:
    return json.dumps({key: value for key, value in data.items() if key != "generatedAt"}, sort_keys=True, ensure_ascii=False, separators=(",", ":"))


def character_names(data: dict[str, Any]) -> str:
    characters = data.get("characters", {})
    names = []
    if not isinstance(characters, dict):
        return "Unknown"
    for character_key, character_record in characters.items():
        identity = character_record.get("identity", {}) if isinstance(character_record, dict) else {}
        names.append(str(identity.get("name") or character_key))
    return ", ".join(names) or "Unknown"


def update_git(logger: logging.Logger, character_list: str) -> None:
    try:
        subprocess.run(["git", "add", str(OUTPUT_PATH)], cwd=REPOSITORY_ROOT, check=True, capture_output=True, text=True)
        try:
            subprocess.run(["git", "commit", "-m", f"data: update {character_list}"], cwd=REPOSITORY_ROOT, check=True, capture_output=True, text=True)
        except subprocess.CalledProcessError as error:
            if "nothing to commit" in (error.stdout or "") + (error.stderr or ""):
                logger.info("No data changes to commit")
                return
            raise
        remote_check = subprocess.run(["git", "remote", "get-url", "origin"], cwd=REPOSITORY_ROOT, check=False, capture_output=True, text=True)
        if remote_check.returncode != 0:
            logger.info("No origin remote configured, skipping push")
            return
        subprocess.run(["git", "push", "origin", "HEAD"], cwd=REPOSITORY_ROOT, check=True, capture_output=True, text=True)
        logger.info("Committed and pushed data for %s", character_list)
    except (OSError, subprocess.CalledProcessError) as error:
        logger.error("Git update failed: %s", error)


def sync_once(saved_variables_path: str | None, logger: logging.Logger, should_push: bool, wow_path: str | None = None) -> bool:
    try:
        source_path = find_saved_variables(saved_variables_path, wow_path)
        assignments = parse_saved_variables(source_path.read_text(encoding="utf-8-sig"))
        parsed_database = normalize_database(unwrap_database(assignments))
    except (OSError, ValueError, UnicodeError) as error:
        logger.error("Could not parse saved variables: %s", error)
        return False
    existing_data = read_data_file()
    if existing_data is not None and comparable_content(existing_data) == comparable_content(parsed_database):
        logger.info("No character data changes in %s", source_path)
        return False
    output_data = dict(parsed_database)
    output_data["generatedAt"] = datetime.now(timezone.utc).isoformat(timespec="seconds")
    OUTPUT_PATH.parent.mkdir(parents=True, exist_ok=True)
    OUTPUT_PATH.write_text(json.dumps(output_data, indent=2, sort_keys=True, ensure_ascii=False) + "\n", encoding="utf-8")
    logger.info("Wrote %s from %s", OUTPUT_PATH, source_path)
    if should_push:
        update_git(logger, character_names(output_data))
    return True


def main() -> int:
    argument_parser = argparse.ArgumentParser(description="Sync WoW Inventory Reporter SavedVariables to the static site.")
    argument_parser.add_argument("--once", action="store_true", help="Run one sync pass and exit")
    argument_parser.add_argument("--push", action="store_true", help="Commit changed data and push when origin exists")
    argument_parser.add_argument("--saved-variables", help="Path to InventoryReporter.lua")
    argument_parser.add_argument("--wow-path", help="Path to the World of Warcraft folder")
    arguments = argument_parser.parse_args()
    logger = configure_logging()
    if arguments.once:
        sync_once(arguments.saved_variables, logger, arguments.push, arguments.wow_path)
        return 0
    previous_signature: tuple[str, int] | None = None
    while True:
        try:
            source_path = find_saved_variables(arguments.saved_variables, arguments.wow_path)
            signature = (str(source_path.resolve()), source_path.stat().st_mtime_ns)
            if signature != previous_signature:
                sync_once(arguments.saved_variables, logger, True, arguments.wow_path)
                previous_signature = signature
        except (OSError, FileNotFoundError) as error:
            logger.error("Sync source unavailable: %s", error)
        time.sleep(POLL_SECONDS)


if __name__ == "__main__":
    sys.exit(main())
