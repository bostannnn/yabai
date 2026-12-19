#!/usr/bin/env python3
"""Independent XML-to-Swift provenance and generator failure tests."""
import importlib.util
import json
from pathlib import Path
import tempfile
import sys
sys.dont_write_bytecode = True
import unittest
import xml.etree.ElementTree as ET

SPEC = importlib.util.spec_from_file_location('icons', Path(__file__).with_name('gen-icons.py'))
icons = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(icons)

class IconGeneratorTests(unittest.TestCase):
    def test_inventory(self):
        paths = list((icons.ROOT / 'res/drawable').glob('ic_*.xml'))
        self.assertEqual(len(paths), 66)
        result = icons.generate()
        self.assertEqual(sum(line.startswith('    case ') for line in result.splitlines()), 67)
        for path in paths:
            self.assertIn(f'name: "{path.stem}"', result)
            for node in ET.parse(path).iter('path'):
                self.assertIn(json.dumps(node.attrib[icons.NS+'pathData']), result)
    def test_reproducible_and_current(self):
        self.assertEqual(icons.generate(), icons.generate())
        self.assertEqual(icons.OUTPUT.read_text(), icons.generate())
    def read(self, body):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / 'icon.xml'
            path.write_text(body)
            return icons.read_icon(path)
    def vector(self, child, width='24'):
        return f'<vector xmlns:android="http://schemas.android.com/apk/res/android" android:viewportWidth="{width}" android:viewportHeight="24">{child}</vector>'
    def test_nested_translation_and_fill(self):
        viewport, parts = self.read(self.vector('<group android:translateX="2" android:translateY="-3"><group android:translateX="4"><path android:fillType="evenOdd" android:pathData="M 0,0 L 1,1 Z"/></group></group>'))
        self.assertEqual(viewport, [24, 24])
        self.assertEqual(parts, [(6, -3, True, 'M 0,0 L 1,1 Z')])
    def test_unknown_transform_fails(self):
        with self.assertRaises(ValueError):
            self.read(self.vector('<group android:rotation="45"><path android:pathData="M0,0Z"/></group>'))
    def test_unknown_fill_fails(self):
        with self.assertRaises(ValueError):
            self.read(self.vector('<path android:fillType="bogus" android:pathData="M0,0Z"/>'))
    def test_stroke_fails(self):
        with self.assertRaises(ValueError):
            self.read(self.vector('<path android:strokeWidth="2" android:pathData="M0,0Z"/>'))
    def test_empty_fails(self):
        with self.assertRaises(ValueError): self.read(self.vector(''))
    def test_invalid_viewport_fails(self):
        with self.assertRaises(ValueError): self.read(self.vector('<path android:pathData="M0,0Z"/>', width='0'))

if __name__ == '__main__': unittest.main()
