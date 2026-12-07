import argparse
from datetime import datetime, timezone
import json
from pathlib import Path
import sys
from typing import Any

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "sync"))
from sync import PLAYER_NAME_PATTERN


DEFAULT_ROOT = Path(__file__).resolve().parent.parent / "docs" / "data"


def read_player_file(player_path: Path) -> dict[str, Any] | None:
    try:
        player_data = json.loads(player_path.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError) as error:
        print(f"Warning: skipping {player_path}: {error}", file=sys.stderr)
        return None
    if not isinstance(player_data, dict):
        print(f"Warning: skipping {player_path}: expected a JSON object", file=sys.stderr)
        return None
    player_name = player_data.get("player")
    characters = player_data.get("characters")
    generated_at = player_data.get("generatedAt")
    if not isinstance(player_name, str) or not PLAYER_NAME_PATTERN.fullmatch(player_name):
        print(f"Warning: skipping {player_path}: invalid player name", file=sys.stderr)
        return None
    if player_path.stem != player_name:
        print(f"Warning: skipping {player_path}: filename does not match player name", file=sys.stderr)
        return None
    if not isinstance(generated_at, str):
        print(f"Warning: skipping {player_path}: generatedAt must be a string", file=sys.stderr)
        return None
    if not isinstance(characters, dict):
        print(f"Warning: skipping {player_path}: characters must be an object", file=sys.stderr)
        return None
    character_summaries = []
    for character_key, character_record in characters.items():
        if not isinstance(character_record, dict):
            continue
        identity = character_record.get("identity", {})
        if not isinstance(identity, dict):
            identity = {}
        character_summaries.append({
            "key": character_key,
            "name": identity.get("name") or character_key,
            "level": identity.get("level"),
            "class": identity.get("class"),
            "savedAt": character_record.get("savedAt"),
        })
    character_summaries.sort(key=lambda character: str(character["name"]).casefold())
    return {
        "player": player_name,
        "file": f"players/{player_path.name}",
        "generatedAt": generated_at,
        "characters": character_summaries,
    }


def build_index(root: Path) -> dict[str, Any]:
    players = []
    players_directory = root / "players"
    for player_path in sorted(players_directory.glob("*.json")):
        player_summary = read_player_file(player_path)
        if player_summary is not None:
            players.append(player_summary)
    players.sort(key=lambda player: player["player"].casefold())
    return {"generatedAt": datetime.now(timezone.utc).isoformat(timespec="seconds"), "players": players}


def main() -> int:
    argument_parser = argparse.ArgumentParser(description="Build the party player index.")
    argument_parser.add_argument("--root", type=Path, default=DEFAULT_ROOT, help="Data directory containing players/")
    arguments = argument_parser.parse_args()
    index = build_index(arguments.root)
    index_path = arguments.root / "index.json"
    arguments.root.mkdir(parents=True, exist_ok=True)
    index_path.write_text(json.dumps(index, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    return 0


if __name__ == "__main__":
    sys.exit(main())
