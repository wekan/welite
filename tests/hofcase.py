"""Verify that named board examples exercise each independent policy condition."""
import json
from pathlib import Path
import runpy
import unittest

ROOT = Path(__file__).resolve().parents[1]
POLICY = runpy.run_path(str(ROOT / 'comparisons/security-core/python/secvec.py'))
CASES = json.loads((ROOT / 'security/cases.json').read_text())


class BoardPolicyCases(unittest.TestCase):
    def test_isolated_pairs(self):
        for name, field in [('CreateBleed', 'creationOpen'), ('CloneBleed', 'liveBoard'),
                            ('VisibilityBleed', 'ordersClear'), ('TemplatePointerBleed', 'laneBelongs')]:
            with self.subTest(name=name):
                # Remove one condition's refusal witnesses while leaving both
                # positive and negative outcomes for unrelated conditions.
                allowed = [set(fields) for _, fields, result in CASES[name] if result != 'deny']
                rows = [row for row in CASES[name]
                        if row[2] != 'deny' or (set(row[1]) | {field}) not in allowed]
                self.assertIn('deny', [row[2] for row in rows])
                with self.assertRaisesRegex(ValueError, 'missing isolated decision pairs.*'+field):
                    POLICY['check_cases']([], {name: rows})

    def test_invalid_facts(self):
        cases = CASES['CreateBleed']
        for fields in (['enabled', 'enabled'], ['unknownFlag'], 'enabled'):
            with self.subTest(fields=fields), self.assertRaises(ValueError):
                POLICY['check_cases']([], {'CreateBleed': cases + [['createBoard', fields, 'deny']]})
        with self.assertRaisesRegex(ValueError, 'duplicate board case'):
            POLICY['check_cases']([], {'CreateBleed': cases + [cases[0]]})

    def test_forced_privacy_is_distinct(self):
        cases = CASES['CreateBleed']
        weakened = [[op, fields, 'allow' if answer == 'forcePrivate' else answer]
                    for op, fields, answer in cases]
        with self.assertRaises(AssertionError):
            POLICY['check_cases']([], {'CreateBleed': weakened})


if __name__ == '__main__':
    unittest.main()
