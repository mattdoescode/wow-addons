"""Parse the Lua table syntax used by World of Warcraft SavedVariables."""

import re
from typing import Any


LONG_BRACKET_OPEN_PATTERN = re.compile(r"--\[(=*)\[")
TOKEN_PATTERN = re.compile(
    r"(?P<space>\s+)|(?P<number>-?(?:\d+\.\d*|\.\d+|\d+)(?:[eE][+-]?\d+)?)|"
    r"(?P<identifier>[A-Za-z_][A-Za-z0-9_]*)|(?P<string>\"(?:\\.|[^\"\\])*\"|'(?:\\.|[^'\\])*')|"
    r"(?P<symbol>[{}\[\]=,;])|(?P<invalid>.)",
    re.DOTALL,
)


def tokenize(text: str) -> list[tuple[str, Any]]:
    tokens: list[tuple[str, Any]] = []
    position = 0
    while position < len(text):
        long_comment_open = LONG_BRACKET_OPEN_PATTERN.match(text, position)
        if long_comment_open:
            closing_bracket = "]" + long_comment_open.group(1) + "]"
            comment_end = text.find(closing_bracket, long_comment_open.end())
            if comment_end < 0:
                raise ValueError(f"Unclosed Lua block comment at character {position}")
            position = comment_end + len(closing_bracket)
            continue
        if text.startswith("--", position):
            comment_end = text.find("\n", position)
            position = len(text) if comment_end < 0 else comment_end + 1
            continue
        match = TOKEN_PATTERN.match(text, position)
        if match is None:
            raise ValueError(f"Invalid Lua syntax at character {position}")
        position = match.end()
        kind = match.lastgroup
        value = match.group()
        if kind == "space":
            continue
        if kind == "invalid":
            raise ValueError(f"Unexpected character {value!r} at character {match.start()}")
        if kind == "string":
            tokens.append((kind, decode_lua_string(value[1:-1])))
            continue
        if kind == "number":
            numeric_value = float(value) if any(character in value for character in ".eE") else int(value)
            tokens.append((kind, numeric_value))
            continue
        if kind == "identifier" and value in {"true", "false", "nil"}:
            tokens.append(("literal", {"true": True, "false": False, "nil": None}[value]))
            continue
        tokens.append((kind, value))
    return tokens


def decode_lua_string(value: str) -> str:
    output: list[str] = []
    index = 0
    while index < len(value):
        if value[index] != "\\":
            output.append(value[index])
            index += 1
            continue
        index += 1
        if index >= len(value):
            raise ValueError("String ends with an incomplete escape")
        escape_character = value[index]
        simple_escapes = {"a": "\a", "b": "\b", "f": "\f", "n": "\n", "r": "\r", "t": "\t", "v": "\v", "\\": "\\", '"': '"', "'": "'"}
        if escape_character in simple_escapes:
            output.append(simple_escapes[escape_character])
            index += 1
            continue
        if escape_character.isdigit():
            digits = value[index:index + 3]
            decimal_match = re.match(r"\d{1,3}", digits)
            output.append(chr(int(decimal_match.group())))
            index += len(decimal_match.group())
            continue
        output.append(escape_character)
        index += 1
    return "".join(output)


class LuaTableParser:
    def __init__(self, tokens: list[tuple[str, Any]]):
        self.tokens = tokens
        self.position = 0

    def parse_assignments(self) -> dict[str, Any]:
        assignments: dict[str, Any] = {}
        while self.position < len(self.tokens):
            name = self.expect("identifier")
            self.expect_value("=")
            assignments[name] = self.parse_value()
        return assignments

    def parse_value(self) -> Any:
        kind, value = self.peek()
        if kind == "symbol" and value == "{":
            return self.parse_table()
        if kind in {"string", "number", "literal"}:
            self.position += 1
            return value
        raise ValueError(f"Expected a Lua value at token {self.position}")

    def parse_table(self) -> Any:
        self.expect_value("{")
        entries: list[tuple[Any, Any]] = []
        next_position = 1
        while not self.matches("}"):
            if self.position >= len(self.tokens):
                raise ValueError("Unclosed Lua table")
            next_position = self.parse_table_entry(entries, next_position)
            if self.matches(",") or self.matches(";"):
                self.position += 1
                continue
            if not self.matches("}"):
                raise ValueError(f"Expected a table separator at token {self.position}")
        self.position += 1
        if not entries:
            return {}
        keys = [key for key, _ in entries]
        if all(isinstance(key, int) and not isinstance(key, bool) for key in keys) and sorted(keys) == list(range(1, len(keys) + 1)):
            return [value for _, value in sorted(entries)]
        table: dict[Any, Any] = {}
        for key, value in entries:
            table[key] = value
        return table

    def parse_table_entry(self, entries: list[tuple[Any, Any]], next_position: int) -> int:
        if self.matches("["):
            self.position += 1
            key = self.parse_value()
            self.expect_value("]")
            self.expect_value("=")
            entries.append((key, self.parse_value()))
            return next_position
        if self.is_key_assignment():
            key = self.expect("string")
            self.expect_value("=")
            entries.append((key, self.parse_value()))
            return next_position
        entries.append((next_position, self.parse_value()))
        return next_position + 1

    def is_key_assignment(self) -> bool:
        return self.peek()[0] == "string" and self.position + 1 < len(self.tokens) and self.tokens[self.position + 1] == ("symbol", "=")

    def matches(self, value: str) -> bool:
        return self.position < len(self.tokens) and self.tokens[self.position] == ("symbol", value)

    def peek(self) -> tuple[str, Any]:
        if self.position >= len(self.tokens):
            raise ValueError("Unexpected end of Lua input")
        return self.tokens[self.position]

    def expect(self, kind: str) -> Any:
        token_kind, value = self.peek()
        if token_kind != kind:
            raise ValueError(f"Expected {kind} at token {self.position}")
        self.position += 1
        return value

    def expect_value(self, value: str) -> None:
        if not self.matches(value):
            raise ValueError(f"Expected {value!r} at token {self.position}")
        self.position += 1


def parse_saved_variables(text: str) -> dict[str, Any]:
    return LuaTableParser(tokenize(text)).parse_assignments()
