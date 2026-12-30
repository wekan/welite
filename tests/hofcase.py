"""Verify that named policy examples exercise each independent policy condition."""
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
                            ('VisibilityBleed', 'ordersClear'), ('TemplatePointerBleed', 'laneBelongs'),
                            ('PortraitBleed', 'activeMember'), ('PortraitBleed', 'knownOwner'),
                            ('PortraitBleed', 'namedPublicBoard')]:
            with self.subTest(name=name):
                # Remove one condition's refusal witnesses while leaving both
                # positive and negative outcomes for unrelated conditions.
                allowed = [set(fields) for _, fields, result in CASES[name] if result != 'deny']
                rows = [row for row in CASES[name]
                        if row[2] != 'deny' or (set(row[1]) | {field}) not in allowed]
                self.assertIn('deny', [row[2] for row in rows])
                with self.assertRaisesRegex(ValueError, 'missing isolated decision pairs.*'+field):
                    POLICY['check_cases']([], {name: rows})

    def test_rule_permissions(self):
        rows = CASES['RuleBleed']
        for index, row in enumerate(rows):
            with self.subTest(row=row):
                with self.assertRaisesRegex(ValueError, 'missing rule cases'):
                    POLICY['check_cases']([], {'RuleBleed': rows[:index]+rows[index+1:]})
                flipped = row[:-1]+['deny' if row[-1] == 'allow' else 'allow']
                with self.assertRaises(AssertionError):
                    POLICY['check_cases']([], {'RuleBleed': rows[:index]+[flipped]+rows[index+1:]})

    def test_link_permissions(self):
        rows = CASES['LinkedWriteBleed']
        for index in (1, 2):
            invalid = rows[0].copy()
            invalid[index] = 'unknownRole'
            with self.assertRaises(ValueError):
                POLICY['check_cases']([], {'LinkedWriteBleed': rows+[invalid]})
        for index, row in enumerate(rows):
            with self.subTest(row=row):
                with self.assertRaisesRegex(ValueError, 'missing link cases'):
                    POLICY['check_cases']([], {'LinkedWriteBleed': rows[:index]+rows[index+1:]})
                flipped = row[:-1]+['deny' if row[-1] == 'allow' else 'allow']
                with self.assertRaises(AssertionError):
                    POLICY['check_cases']([], {'LinkedWriteBleed': rows[:index]+[flipped]+rows[index+1:]})

    def test_ownerless_avatar_requires_login(self):
        rows = [[op, fields, 'allow' if 'activeMember' in fields else result]
                for op, fields, result in CASES['RelicAvatarBleed']]
        with self.assertRaises(AssertionError):
            POLICY['check_cases']([], {'RelicAvatarBleed': rows})

    def test_raw_file_disposition(self):
        for name in ('AvatarMimeBleed', 'LegacyAttachBleed'):
            rows = CASES[name]
            for mime in ('image/png', 'image/svg+xml', 'application/javascript', 'text/html', 'application/xml'):
                with self.subTest(name=name, mime=mime):
                    others = [row for row in rows if row[1] != mime]
                    with self.assertRaisesRegex(ValueError, 'incomplete MIME cases'):
                        POLICY['check_cases']([], {name: others})
                    wrong = 'download' if mime == 'image/png' else 'inline'
                    with self.assertRaises(AssertionError):
                        POLICY['check_cases']([], {name: others + [[rows[0][0], mime, wrong]]})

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
