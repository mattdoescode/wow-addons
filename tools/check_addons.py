import argparse
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

from build_addons_manifest import is_manifest_current, parse_readme, parse_toc


ROOT = Path(__file__).resolve().parents[1]
ADDONS_DIRECTORY = ROOT / "addons"


def check_addon_layout(addons_directory):
    problems = []
    for addon_directory in sorted(path for path in addons_directory.iterdir() if path.is_dir()):
        addon_name = addon_directory.name
        toc_path = addon_directory / f"{addon_name}.toc"
        readme_path = addon_directory / "README.md"
        if not toc_path.is_file():
            problems.append(f"{addon_directory}: missing {addon_name}.toc")
        if not readme_path.is_file():
            problems.append(f"{addon_directory}: missing README.md")
        if not toc_path.is_file():
            continue
        toc_metadata, toc_files = parse_toc(toc_path.read_text(encoding="utf-8-sig"))
        for required_field in ("Interface", "Title", "Notes", "Version", "X-Website"):
            if not toc_metadata.get(required_field):
                problems.append(f"{toc_path}: missing ## {required_field}")
        for file_entry in toc_files:
            listed_path = addon_directory / file_entry.replace("\\", "/")
            if not listed_path.is_file():
                problems.append(f"{toc_path}: listed file does not exist: {file_entry}")
        if not readme_path.is_file():
            continue
        try:
            readme_metadata, commands = parse_readme(readme_path.read_text(encoding="utf-8-sig"))
        except ValueError as error:
            problems.append(f"{readme_path}: {error}")
            continue
        for required_field in ("title", "summary"):
            if not readme_metadata.get(required_field):
                problems.append(f"{readme_path}: front matter missing {required_field}")
        if not commands:
            problems.append(f"{readme_path}: front matter needs at least one command")
    return problems


def find_lua_style_tokens(lua_text):
    tokens = []
    index = 0
    while index < len(lua_text):
        character = lua_text[index]
        if character.isspace():
            index += 1
            continue
        if lua_text.startswith("--", index):
            long_comment_end = find_long_bracket_end(lua_text, index + 2)
            if long_comment_end is not None:
                index = long_comment_end
                continue
            newline_index = lua_text.find("\n", index + 2)
            index = len(lua_text) if newline_index < 0 else newline_index + 1
            continue
        if character in "'\"":
            index = skip_short_string(lua_text, index, character)
            continue
        long_string_end = find_long_bracket_end(lua_text, index)
        if long_string_end is not None:
            index = long_string_end
            continue
        if character.isalpha() or character == "_":
            token_start = index
            index += 1
            while index < len(lua_text) and (lua_text[index].isalnum() or lua_text[index] == "_"):
                index += 1
            token = lua_text[token_start:index]
            if token in {"else", "elseif", "goto"}:
                tokens.append((token, lua_text.count("\n", 0, token_start) + 1))
            continue
        index += 1
    return tokens


def find_long_bracket_end(lua_text, start_index):
    opening_match = re.match(r"\[(=*)\[", lua_text[start_index:])
    if not opening_match:
        return None
    closing_marker = "]" + opening_match.group(1) + "]"
    closing_index = lua_text.find(closing_marker, start_index + len(opening_match.group(0)))
    return len(lua_text) if closing_index < 0 else closing_index + len(closing_marker)


def skip_short_string(lua_text, start_index, quote):
    index = start_index + 1
    while index < len(lua_text):
        if lua_text[index] == "\\":
            index += 2
            continue
        if lua_text[index] == quote:
            return index + 1
        index += 1
    return len(lua_text)


def get_lua_parser(lua_files):
    temporary_directory = tempfile.TemporaryDirectory(prefix="wow-addons-luaparse-")
    npm_executable = shutil.which("npm.cmd") or shutil.which("npm")
    if not npm_executable:
        temporary_directory.cleanup()
        return None, None, "Unable to find npm to install luaparse@0.3.1"
    install_command = [
        npm_executable, "install", "--prefix", temporary_directory.name, "--no-save", "--no-package-lock", "luaparse@0.3.1"
    ]
    try:
        installation = subprocess.run(install_command, capture_output=True, text=True)
    except OSError as error:
        temporary_directory.cleanup()
        return None, None, f"Unable to run npm for luaparse@0.3.1: {error}"
    if installation.returncode:
        temporary_directory.cleanup()
        detail = installation.stderr.strip() or installation.stdout.strip()
        return None, None, f"Unable to install luaparse@0.3.1: {detail}"
    parser_script = "const fs = require('fs'); const luaparse = require(process.argv[1]); for (const file of process.argv.slice(2)) { try { luaparse.parse(fs.readFileSync(file, 'utf8'), { luaVersion: '5.1' }); } catch (error) { console.error(`${file}:${error.line}:${error.column}: ${error.message}`); process.exitCode = 1; } }"
    return temporary_directory, parser_script, None


def check_lua(addons_directory):
    lua_files = sorted(addons_directory.rglob("*.lua"))
    problems = []
    for lua_path in lua_files:
        try:
            lua_text = lua_path.read_text(encoding="utf-8-sig")
        except OSError as error:
            problems.append(f"{lua_path}: unable to read Lua file: {error}")
            continue
        for token, line_number in find_lua_style_tokens(lua_text):
            problems.append(f"{lua_path}:{line_number}: forbidden Lua token {token}")
    if not lua_files:
        return problems
    temporary_directory, parser_script, install_error = get_lua_parser(lua_files)
    if install_error:
        problems.append(install_error)
        return problems
    parser_module = Path(temporary_directory.name) / "node_modules" / "luaparse"
    parse_run = subprocess.run(
        ["node", "-e", parser_script, str(parser_module), *(str(lua_path) for lua_path in lua_files)],
        capture_output=True,
        text=True,
    )
    problems.extend(line for line in parse_run.stderr.splitlines() if line)
    if parse_run.returncode and not parse_run.stderr.strip():
        problems.append("Lua parser exited with an error")
    temporary_directory.cleanup()
    return problems


def check_repository(root=ROOT):
    addons_directory = root / "addons"
    problems = check_addon_layout(addons_directory)
    try:
        manifest_path = root / "docs" / "addons" / "addons.json"
        if not is_manifest_current(manifest_path, addons_directory):
            problems.append(f"Stale addon manifest: run tools/build_addons_manifest.py to regenerate docs/addons/addons.json.")
    except (OSError, ValueError) as error:
        problems.append(f"Unable to build addon manifest: {error}")
    problems.extend(check_lua(addons_directory))
    return problems


def main():
    parser = argparse.ArgumentParser()
    parser.parse_args()
    problems = check_repository()
    if problems:
        print("Addon checks failed:", file=sys.stderr)
        for problem in problems:
            print(f"- {problem}", file=sys.stderr)
        return 1
    print("Addon checks passed.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
