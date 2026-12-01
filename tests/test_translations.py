import re
import unittest
from pathlib import Path

CONTENTS = Path(__file__).resolve().parents[1] / "package/contents"
STRING = r'"((?:[^"\\]|\\.)*)"'


class TranslationTest(unittest.TestCase):
    def test_every_string_is_translated_and_none_is_left_over(self):
        used = set()
        for path in CONTENTS.rglob("*"):
            if path.suffix in (".qml", ".js") and path.name != "i18n.js":
                used.update(re.findall(r"I18n\.tr\(" + STRING, path.read_text(encoding="utf-8")))
        table = (CONTENTS / "ui/i18n.js").read_text(encoding="utf-8")
        translated = set(re.findall(r"^\s*" + STRING + ":", table, re.MULTILINE))
        self.assertTrue(used)
        self.assertEqual(used - translated, set(), "sem tradução")
        self.assertEqual(translated - used, set(), "tradução que ninguém usa")


if __name__ == "__main__":
    unittest.main()
