#!/usr/bin/env python3
"""Kotlin-to-Swift provenance and generator failure tests."""
import importlib.util
from pathlib import Path
import re
import sys
import tempfile
import unittest

sys.dont_write_bytecode = True
SPEC = importlib.util.spec_from_file_location('icons', Path(__file__).with_name('gen-icons.py'))
icons = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(icons)


class IconGeneratorTests(unittest.TestCase):
    def test_inventory(self):
        names = (icons.ROOT / 'AppIcons.kt').read_text()
        loop = (icons.ROOT / 'LoopIcons.kt').read_text()
        generated = icons.generate()
        cases = re.findall(r'^    case (\w+)$', generated, re.M)
        self.assertEqual(len(cases), 66)
        self.assertEqual(cases, re.findall(r'val (\w+): ImageVector', names) + ['PileN'])
        for name in cases:
            glyph = name if name == 'PileN' else names.split(f'val {name}:')[1].splitlines()[0].split('.')[-1]
            args = loop.split(f'val {glyph} by loopVector(')[1].split(')')[0].split(', ')
            data = loop.split(f'val {args[0]} = ')[1].splitlines()[0]
            self.assertIn(f'case .{name}: .init(data: {data}, stroke: {args[1][:-1]},', generated)

    def test_reproducible_and_current(self):
        self.assertEqual(icons.generate(), icons.generate())
        self.assertEqual(icons.OUTPUT.read_text(), icons.generate())

    def generate(self, vector, names='val A: ImageVector get() = LoopIcons.B'):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            (root / 'AppIcons.kt').write_text(names)
            (root / 'LoopIcons.kt').write_text('private const val CPath = "M0 0Z"\n' + vector)
            return icons.generate(root)

    def test_alias_and_fills(self):
        for fill, expected in [('', 'nil'), (', fill = CPath', '"M0 0Z"'), (', fill = "M2 3Z"', '"M2 3Z"')]:
            result = self.generate(f'val B by loopVector(CPath, 2f{fill})')
            self.assertIn(f'case .A: .init(data: "M0 0Z", stroke: 2, fill: {expected})', result)

    def test_invalid_vectors_fail(self):
        for args in ['CPath, 0f', 'MissingPath, 1f', 'CPath, 1f, fill = MissingPath', 'CPath, 1f, scale = 2']:
            with self.subTest(args=args), self.assertRaises(ValueError):
                self.generate(f'val B by loopVector({args})')

    def test_bad_inventory_fails(self):
        name = 'val A: ImageVector get() = LoopIcons.B'
        for names in ['', name + '\n' + name, name + '\nval Unsupported = 1', name + 'Unknown']:
            with self.subTest(names=names), self.assertRaises(ValueError):
                self.generate('val B by loopVector(CPath, 1f)', names)


if __name__ == '__main__':
    unittest.main()
