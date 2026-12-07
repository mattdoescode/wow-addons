import json
from pathlib import Path
import unittest

from lua_table import parse_saved_variables
from sync import normalize_database, unwrap_database


REPOSITORY_ROOT = Path(__file__).resolve().parent.parent
OLD_SAMPLE_PATH = Path(__file__).resolve().parent / "fixtures" / "old_format.lua"


class LuaTableParserTests(unittest.TestCase):
    def test_parses_assignments_tables_comments_and_literals(self):
        source = r'''First = { ["quoted"] = "say \"hi\" \\ ok\n\065", [4] = -1.25e+2, ["enabled"] = true, ["disabled"] = false, ["missing"] = nil, }
Second = { [1] = "one", [2] = "two", }
Third = { "a", "b", -- [2]
}
Fourth = { [2] = "second", [5] = "fifth" }
Empty = {}
'''
        parsed = parse_saved_variables(source)
        self.assertEqual(parsed["First"]["quoted"], 'say "hi" \\ ok\nA')
        self.assertEqual(parsed["First"][4], -125.0)
        self.assertIs(parsed["First"]["enabled"], True)
        self.assertIs(parsed["First"]["disabled"], False)
        self.assertIsNone(parsed["First"]["missing"])
        self.assertEqual(parsed["Second"], ["one", "two"])
        self.assertEqual(parsed["Third"], ["a", "b"])
        self.assertEqual(parsed["Fourth"], {2: "second", 5: "fifth"})
        self.assertEqual(parsed["Empty"], {})

    def test_block_comments_after_values_keep_the_separator(self):
        source = 'Stats = { ["power"] = nil --[[ secret value ]], ["rangedAttackPower"] = 93, ["note"] = 1 --[==[ a ]] b ]==], }'
        parsed = parse_saved_variables(source)
        self.assertIsNone(parsed["Stats"]["power"])
        self.assertEqual(parsed["Stats"]["rangedAttackPower"], 93)
        self.assertEqual(parsed["Stats"]["note"], 1)

    def test_parses_old_format_sample_and_normalizes_it(self):
        assignments = parse_saved_variables(OLD_SAMPLE_PATH.read_text(encoding="utf-8"))
        normalized = normalize_database(unwrap_database(assignments))
        character = normalized["characters"]["Unknown-Plow"]
        self.assertEqual(character["identity"]["name"], "Plow")
        self.assertEqual(character["identity"]["class"], "Rogue")
        self.assertEqual(character["money"], 0)
        self.assertEqual(character["location"]["zone"], "Lakeshire Inn")
        self.assertEqual(character["bags"], {})

    def test_parses_realistic_new_format_fixture(self):
        fixture_path = Path(__file__).resolve().parent / "fixtures" / "new_format.lua"
        assignments = parse_saved_variables(fixture_path.read_text(encoding="utf-8"))
        normalized = normalize_database(unwrap_database(assignments))
        character = normalized["characters"]["Moon Guard-Plow"]
        self.assertEqual(character["identity"]["classFile"], "ROGUE")
        self.assertEqual(character["bags"][0]["items"][0]["id"], 2589)
        self.assertEqual(character["bags"][1]["items"], {})
        self.assertEqual(json.dumps(normalized, sort_keys=True)[0], "{")


if __name__ == "__main__":
    unittest.main()
