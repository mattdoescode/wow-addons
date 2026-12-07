import argparse
import json
import re
import subprocess
import sys
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
ADDONS_DIRECTORY = ROOT / "addons"
MANIFEST_PATH = ROOT / "docs" / "addons" / "addons.json"
FALLBACK_REPOSITORY = "mattdoescode/wow-addons"


def get_repository_slug():
    try:
        remote_url = subprocess.run(
            ["git", "remote", "get-url", "origin"],
            cwd=ROOT,
            check=True,
            capture_output=True,
            text=True,
        ).stdout.strip()
    except (OSError, subprocess.CalledProcessError):
        return FALLBACK_REPOSITORY
    match = re.search(r"(?:github\.com[:/])([^/]+/[^/.]+?)(?:\.git)?$", remote_url)
    return match.group(1) if match else FALLBACK_REPOSITORY


def parse_readme(readme_text):
    lines = readme_text.splitlines()
    if not lines or lines[0].strip() != "---":
        raise ValueError("README must begin with front matter")
    try:
        closing_index = next(index for index, line in enumerate(lines[1:], 1) if line.strip() == "---")
    except StopIteration as error:
        raise ValueError("README front matter is not closed") from error
    metadata = {}
    commands = []
    for line in lines[1:closing_index]:
        key, separator, value = line.partition(":")
        if not separator:
            continue
        value = value.strip()
        if key.strip() == "command":
            command, command_separator, description = value.partition(" | ")
            if command_separator:
                commands.append({"command": command.strip(), "description": description.strip()})
            continue
        metadata[key.strip()] = value
    return metadata, commands


def parse_toc(toc_text):
    metadata = {}
    files = []
    for line in toc_text.splitlines():
        if line.startswith("## "):
            key, separator, value = line[3:].partition(":")
            if separator:
                metadata[key.strip()] = value.strip()
            continue
        file_entry = line.strip()
        if file_entry:
            files.append(file_entry)
    return metadata, files


def build_manifest(addons_directory=ADDONS_DIRECTORY, repository_slug=None):
    repository_slug = repository_slug or get_repository_slug()
    addons = []
    if not addons_directory.exists():
        return {"addons": addons}
    for addon_directory in sorted(path for path in addons_directory.iterdir() if path.is_dir()):
        toc_path = addon_directory / f"{addon_directory.name}.toc"
        if not toc_path.is_file():
            continue
        toc_metadata, _ = parse_toc(toc_path.read_text(encoding="utf-8-sig"))
        readme_metadata, commands = parse_readme((addon_directory / "README.md").read_text(encoding="utf-8-sig"))
        addons.append({
            "folder": addon_directory.name,
            "title": readme_metadata.get("title", toc_metadata.get("Title", addon_directory.name)),
            "summary": readme_metadata.get("summary", toc_metadata.get("Notes", "")),
            "version": toc_metadata.get("Version", ""),
            "interface": toc_metadata.get("Interface", ""),
            "screenshot": readme_metadata.get("screenshot", ""),
            "commands": commands,
            "downloadUrl": f"https://github.com/{repository_slug}/releases/latest/download/{addon_directory.name}.zip",
            "readmeUrl": f"https://github.com/{repository_slug}/blob/develop/addons/{addon_directory.name}/README.md",
        })
    return {"addons": addons}


def serialize_manifest(manifest):
    return json.dumps(manifest, indent=2, ensure_ascii=False) + "\n"


def is_manifest_current(manifest_path=None, addons_directory=None, repository_slug=None):
    manifest_path = manifest_path or MANIFEST_PATH
    addons_directory = addons_directory or ADDONS_DIRECTORY
    if not manifest_path.is_file():
        return False
    expected_text = serialize_manifest(build_manifest(addons_directory, repository_slug))
    return manifest_path.read_text(encoding="utf-8") == expected_text


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--check", action="store_true", help="check whether the generated manifest is current")
    arguments = parser.parse_args()
    if arguments.check:
        if not is_manifest_current():
            print(f"Stale addon manifest: run {Path(__file__).name} to regenerate docs/addons/addons.json.", file=sys.stderr)
            return 1
        return 0
    expected_text = serialize_manifest(build_manifest())
    MANIFEST_PATH.parent.mkdir(parents=True, exist_ok=True)
    MANIFEST_PATH.write_text(expected_text, encoding="utf-8", newline="\n")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
