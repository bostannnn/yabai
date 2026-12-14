#!/usr/bin/env python3
"""Focused schema/format and no-write regression tests for gen-tokens.py."""

import contextlib
import copy
import importlib.util
import io
import json
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import patch

sys.dont_write_bytecode = True
spec = importlib.util.spec_from_file_location('gen_tokens', Path(__file__).with_name('gen-tokens.py'))
gen = importlib.util.module_from_spec(spec)
spec.loader.exec_module(gen)


class GeneratorTests(unittest.TestCase):
    def setUp(self):
        self.data = json.loads(gen.SOURCE.read_text())

    def token(self, name):
        return next(t for t in self.data['color']['tokens'] if t['name'] == name)

    def rejects(self, message):
        with self.assertRaisesRegex(gen.TokenError, message):
            gen.generate(self.data)

    def test_deterministic(self):
        self.assertEqual(gen.generate(self.data), gen.generate(copy.deepcopy(self.data)))

    def test_hex_alpha_and_chained_global_alias_multiply_alpha(self):
        self.token('background')['value']['graphite'] = '#10203080'
        self.token('app-background')['value'] = '{background} at 50%'
        self.token('surface-raised')['value'] = '{app-background} at 25%'
        lookup = {t['name']: t['value'] if isinstance(t['value'], str) else t['value']['graphite']
                  for t in self.data['color']['tokens']}
        self.assertEqual(gen.color('{surface-raised}', lookup.__getitem__),
                         (16 / 255, 32 / 255, 48 / 255, (128 / 255) * 0.5 * 0.25))
        self.assertIn('alpha: ' + repr((128 / 255) * 0.5 * 0.25), gen.generate(self.data))

    def test_rgba(self):
        self.assertEqual(gen.color('rgba(155, 231, 255, 0.35)', {}.__getitem__),
                         (155 / 255, 231 / 255, 1, 0.35))

    def test_missing_and_extra_themes(self):
        del self.token('background')['value']['paper']
        self.rejects('background: themes missing.*paper')
        self.token('background')['value']['paper'] = '#000000'
        self.token('background')['value']['future-theme'] = '#000000'
        self.rejects('unknown.*future-theme')

    def test_unknown_alias(self):
        self.token('background')['value']['paper'] = '{future-color}'
        self.rejects('paper/background: Unknown colour alias: future-color')

    def test_alias_cycle(self):
        self.token('background')['value']['paper'] = '{app-background}'
        self.rejects('Alias cycle')

    def test_pattern_is_not_a_color(self):
        self.token('background')['value']['paper'] = '{ground-pattern}'
        self.rejects('Unknown colour alias: ground-pattern')

    def test_unknown_colors_and_bounds(self):
        for value in ('red', '#fff', 'hsl(0,0%,0%)', 'rgba(256,0,0,1)',
                      'rgba(0,0,0,1.1)', '{background} at 101%'):
            with self.subTest(value=value):
                self.token('bar-edge')['value']['paper'] = value
                self.rejects('Unknown colour|Number above')

    def test_unknown_patterns_and_ranges(self):
        for value in ('dots 24', 'grid 24, 1px lines, red at 8%',
                      'grain, specks 0.8-0.5 in a 20 tile, #5c3e14 at 13%',
                      'dots 16, 1px radius, #7cff8a at 11%', 'dots 16, 9 radius, #7cff8a at 11%',
                      'dots 0, 1 radius, #7cff8a at 11%', 'scanlines 2, 1 lines, #ffffff at 4%',
                      'scanlines 2, 2px lines, #ffffff at 4%', 'scanlines 2, 1px lines, #ffffff at 101%'):
            with self.subTest(value=value):
                self.token('ground-pattern')['value']['paper'] = value
                self.rejects('Unknown ground pattern|Reversed speck range|Invalid pattern dimensions'
                             '|wider than|as wide as|Number above')

    def test_all_four_patterns(self):
        cases = {
            'grid 24, 1px lines, #9be7ff at 8%': '.grid(spacing: 24.0, lineWidth: 1.0, color: AppRGBA(red: '
            + repr(0x9b / 255) + ', green: ' + repr(0xe7 / 255) + ', blue: 1.0, alpha: 0.08))',
            'grain, specks 0.5-0.8 in a 20 tile, #5c3e14 at 13%': '.grain(speckSize: 0.5...0.8, tile: 20.0, ',
            'dots 16, 1 radius, #7cff8a at 11%': '.dots(spacing: 16.0, radius: 1.0, color: AppRGBA(red: '
            + repr(0x7c / 255) + ', green: 1.0, blue: ' + repr(0x8a / 255) + ', alpha: 0.11))',
            'scanlines 2, 1px lines, #ffffff at 4%': '.scanlines(spacing: 2.0, lineWidth: 1.0, color: '
            'AppRGBA(red: 1.0, green: 1.0, blue: 1.0, alpha: 0.04))',
            'none': '.none',
        }
        for value, swift in cases.items():
            with self.subTest(value=value):
                self.assertTrue(gen.pattern(value).startswith(swift), gen.pattern(value))

    def test_source_patterns_per_theme(self):
        output = gen.generate(self.data)
        self.assertIn('groundPattern: .dots(spacing: 16.0, radius: 1.0', output)
        self.assertIn('groundPattern: .scanlines(spacing: 2.0, lineWidth: 1.0', output)

    def test_unknown_units(self):
        self.data['spacing']['tokens'][0]['value'] = '24dp'
        self.rejects('Unknown px value')

    def test_unknown_theme_kind(self):
        self.data['color']['themes'][0]['kind'] = 'future'
        self.rejects('Unknown theme kind')

    def test_unknown_font_family_and_weight(self):
        self.data['type']['groups'][0]['family'] = 'future'
        self.rejects('Unknown font family')
        self.data['type']['groups'][0]['family'] = 'sans'
        self.data['type']['fonts'][0]['weight'] = 'bold'
        self.rejects('Unknown font weight range')

    def test_unknown_field(self):
        self.data['type']['groups'][0]['styles'][0]['future'] = 1
        self.rejects('unknown.*future')

    def test_duplicate_names_and_keys(self):
        self.data['spacing']['tokens'].append(copy.deepcopy(self.data['spacing']['tokens'][0]))
        self.rejects('Duplicate Swift name')
        with self.assertRaisesRegex(gen.TokenError, 'Duplicate JSON key'):
            json.loads('{"x": 1, "x": 2}', object_pairs_hook=gen.unique_object)

    def test_check_never_writes_current_stale_or_missing_output(self):
        with tempfile.TemporaryDirectory(dir=gen.IOS) as temp:
            output = Path(temp) / 'DesignTokens.swift'
            with patch.object(gen, 'OUTPUT', output), patch.object(sys, 'argv', ['gen-tokens.py', '--check']), \
                    contextlib.redirect_stdout(io.StringIO()), contextlib.redirect_stderr(io.StringIO()):
                self.assertEqual(gen.main(), 1)
                self.assertFalse(output.exists())
                output.write_bytes(b'stale\r\n')
                before = output.stat().st_mtime_ns
                self.assertEqual(gen.main(), 1)
                self.assertEqual(output.read_bytes(), b'stale\r\n')
                self.assertEqual(output.stat().st_mtime_ns, before)
                output.write_bytes(gen.generate(self.data, gen.SOURCE.read_bytes()).encode())
                before = output.stat().st_mtime_ns
                self.assertEqual(gen.main(), 0)
                self.assertEqual(output.stat().st_mtime_ns, before)


if __name__ == '__main__':
    unittest.main()
