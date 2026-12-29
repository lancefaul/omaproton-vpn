"""Bare `Color` is not ours to rely on: Qt 6.12's QtQuick has a Color of its
own, and which one the name means depends on how the file is loaded. The
theme's is always `Commons.Color`, from `import qs.Commons as Commons`."""
import os
import re
import unittest

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
BARE = re.compile(r"(?<![.\w$])Color\.|\btarget\s*:\s*Color\b")
ALIAS = re.compile(r"^import qs\.Commons as Commons$", re.M)


def code(text):
    """The source with comments and strings blanked, line numbers kept."""
    return re.sub(r'"(?:\\.|[^"\\\n])*"|\'(?:\\.|[^\'\\\n])*\'|//[^\n]*|/\*.*?\*/',
                  lambda m: "\n" * m.group().count("\n"), text, flags=re.S)


class ThemeColor(unittest.TestCase):
    def test_the_theme_is_always_named_through_commons(self):
        for name in sorted(f for f in os.listdir(ROOT) if f.endswith(".qml")):
            with open(os.path.join(ROOT, name), encoding="utf-8") as handle:
                source = code(handle.read())
            bare = [source.count("\n", 0, m.start()) + 1 for m in BARE.finditer(source)]
            self.assertEqual(bare, [], f"{name}: write Commons.Color on these lines")
            if "Commons.Color" in source:
                self.assertRegex(source, ALIAS, f"{name} uses Commons without importing it")


if __name__ == "__main__":
    unittest.main()
