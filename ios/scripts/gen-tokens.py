#!/usr/bin/env python3
"""Generate plain Swift token data. No dependencies; paths are independent of cwd."""

import argparse
import hashlib
import json
import math
from pathlib import Path
import re
import sys
import textwrap

IOS = Path(__file__).resolve().parent.parent
SOURCE = IOS.parent / 'docs/design/system/project/tokens.json'
OUTPUT = IOS / 'YabaiKit/Sources/YabaiUI/Generated/DesignTokens.swift'
NUMBER = r'(?:0|[1-9][0-9]*)(?:\.[0-9]+)?'
NAME = r'[a-z][a-z0-9]*(?:-[a-z0-9]+)*'
RESERVED = set('all case default enum struct class protocol extension import let var static public private internal func return switch self Self Type associatedtype deinit fileprivate init inout operator precedencegroup rethrows subscript typealias break continue defer do else fallthrough for guard if in repeat throw throws try where while as Any catch false is nil super true'.split())


class TokenError(ValueError):
    pass


def require(condition, message):
    if not condition:
        raise TokenError(message)


def fields(value, required, optional=()):
    require(isinstance(value, dict), f'Expected object, got {value!r}')
    missing = set(required) - value.keys()
    extra = value.keys() - set(required) - set(optional)
    require(not missing and not extra,
            f'Unknown object shape: missing {sorted(missing)}, unknown {sorted(extra)}')


def string(value):
    require(isinstance(value, str), f'Expected string, got {value!r}')
    return value


def array(value):
    require(isinstance(value, list) and value, 'Expected nonempty array')
    return value


def camel(value):
    require(isinstance(value, str) and re.fullmatch(NAME, value), f'Unknown token name: {value!r}')
    head, *tail = value.split('-')
    result = head + ''.join(part.title() for part in tail)
    require(result not in RESERVED, f'Unsupported Swift identifier: {value!r}')
    return result


def names(items, key='name'):
    seen = set()
    for item in array(items):
        require(isinstance(item, dict) and key in item, f'Missing {key} in named item: {item!r}')
        name = camel(item[key])
        require(name not in seen, f'Duplicate Swift name: {name}')
        seen.add(name)


def number(value, lower=None, upper=None):
    require(type(value) in (int, float) and math.isfinite(value), f'Invalid number: {value!r}')
    require(lower is None or value >= lower, f'Number below {lower}: {value}')
    require(upper is None or value <= upper, f'Number above {upper}: {value}')
    return value


def unit(value, suffix, signed=False):
    match = re.fullmatch(('[-]?' if signed else '') + NUMBER + re.escape(suffix), string(value))
    require(match is not None, f'Unknown {suffix} value: {value!r}')
    return number(float(value[:-len(suffix)]))


def quoted(value):
    # JSON's control-character escapes are not all Swift escapes.
    result = '"'
    for char in string(value):
        if char in ('"', '\\'):
            result += '\\' + char
        elif ord(char) < 32 or ord(char) == 127:
            result += '\\u{' + format(ord(char), 'x') + '}'
        else:
            result += char
    return result + '"'


def literal(value):
    return repr(float(value))


def color(value, lookup, chain=()):
    value = string(value)
    if re.fullmatch(r'#[0-9a-fA-F]{6}(?:[0-9a-fA-F]{2})?', value):
        channels = [int(value[i:i + 2], 16) / 255 for i in range(1, len(value), 2)]
        return tuple(channels if len(channels) == 4 else channels + [1.0])
    alias = re.fullmatch(r'\{(' + NAME + r')\}(?: at (' + NUMBER + r')%)?', value)
    if alias:
        name, percent = alias.groups()
        require(name not in chain, f'Alias cycle: {" -> ".join((*chain, name))}')
        resolved = color(lookup(name), lookup, (*chain, name))
        factor = number(float(percent), 0, 100) / 100 if percent is not None else 1
        return (*resolved[:3], resolved[3] * factor)
    rgba = re.fullmatch(r'rgba\(\s*(' + NUMBER + r')\s*,\s*(' + NUMBER + r')\s*,\s*('
                        + NUMBER + r')\s*,\s*(' + NUMBER + r')\s*\)', value)
    if rgba:
        r, g, b, a = map(float, rgba.groups())
        return (number(r, 0, 255) / 255, number(g, 0, 255) / 255,
                number(b, 0, 255) / 255, number(a, 0, 1))
    raise TokenError(f'Unknown colour value: {value!r}')


def swift_color(channels):
    return 'AppRGBA(' + ', '.join(f'{key}: {literal(val)}'
                                for key, val in zip(('red', 'green', 'blue', 'alpha'), channels)) + ')'


def pattern(value):
    if value == 'none':
        return '.none'
    colour = r', (#[0-9a-fA-F]{6}) at (' + NUMBER + r')%'
    forms = {
        'grid': r'grid (' + NUMBER + r'), (' + NUMBER + r')px lines' + colour,
        'grain': r'grain, specks (' + NUMBER + r')-(' + NUMBER + r') in a (' + NUMBER + r') tile' + colour,
        'dots': r'dots (' + NUMBER + r'), (' + NUMBER + r') radius' + colour,
        'scanlines': r'scanlines (' + NUMBER + r'), (' + NUMBER + r')px lines' + colour,
    }
    matches = [(kind, re.fullmatch(form, string(value))) for kind, form in forms.items()]
    kind, match = next(((kind, match) for kind, match in matches if match), (None, None))
    require(match is not None, f'Unknown ground pattern: {value!r}')
    parts = match.groups()
    rgba = color(parts[-2], lambda name: None)
    rgba = (*rgba[:3], number(float(parts[-1]), 0, 100) / 100)
    dimensions = [float(part) for part in parts[:-2]]
    require(all(v > 0 and math.isfinite(v) for v in dimensions), f'Invalid pattern dimensions: {value}')
    if kind == 'grid':
        spacing, width = dimensions
        return f'.grid(spacing: {literal(spacing)}, lineWidth: {literal(width)}, color: {swift_color(rgba)})'
    if kind == 'dots':
        spacing, radius = dimensions
        require(radius * 2 <= spacing, f'Dots wider than their spacing: {value}')
        return f'.dots(spacing: {literal(spacing)}, radius: {literal(radius)}, color: {swift_color(rgba)})'
    if kind == 'scanlines':
        spacing, width = dimensions
        require(width < spacing, f'Scanlines as wide as their spacing: {value}')
        return f'.scanlines(spacing: {literal(spacing)}, lineWidth: {literal(width)}, color: {swift_color(rgba)})'
    low, high, tile = dimensions
    require(low <= high, f'Reversed speck range: {value}')
    return (f'.grain(speckSize: {literal(low)}...{literal(high)}, tile: {literal(tile)}, '
            f'color: {swift_color(rgba)})')


def unique_object(pairs):
    result = {}
    for key, value in pairs:
        require(key not in result, f'Duplicate JSON key: {key}')
        result[key] = value
    return result


def generate(data, source_bytes=None):
    if source_bytes is None:
        source_bytes = json.dumps(data, ensure_ascii=False).encode('utf-8')
    # `coverTones` stays out of the Swift: the colours behind a pile are computed per cover (LIBRARY_BUILD.md, slice 2)
    # and compared with Android by the fixture LoopCoverTones.json. `libraryFold` stays out too: LibraryFoldMetrics.swift
    # computes the header from the window, as LibraryFoldMetrics.kt does.
    # `coverPile`, `librarySlide` and `listFolder` likewise: the pile's values stand in AppCoverPileTurns.swift, the slide,
    # the folders, the book that opens (`bookFilm`) and the covers that travel (`coverTravel`) are Android's so far, and so are
    # the frame, the Library's sheet and the Read pill of 0.56.0 (`appFrame`, `librarySheet`, `readPill`).
    fields(data, ('name', 'version', 'meta', 'color', 'type', 'spacing', 'radius'), optional=(
        'coverTones', 'libraryFold', 'coverPile', 'librarySlide', 'listFolder', 'bookFilm', 'coverTravel',
        'appFrame', 'librarySheet', 'readPill'))
    require(data['name'] == 'yabai' and type(data['version']) is int and data['version'] == 1,
            'Unknown token document name/version')
    fields(data['type'], ('fonts', 'families', 'groups'))
    families = data['type']['families']
    require(isinstance(families, dict) and families, 'Expected nonempty font families object')
    names([{'name': name} for name in families])
    for stack in families.values():
        string(stack)
    fields(data['color'], ('themes', 'tokens'))
    themes, tokens = data['color']['themes'], data['color']['tokens']
    names(themes, 'id')
    names(tokens)
    theme_ids = [theme['id'] for theme in themes]
    require(not {'themes', 'colorTokenNames', 'fontFaces', 'sourceSHA256'} & {camel(name) for name in theme_ids},
            'Theme name conflicts with the generated DesignTokens API')
    for theme in themes:
        fields(theme, ('id', 'name', 'kind'))
        string(theme['name'])
        require(theme['kind'] in ('quiet', 'character'), f'Unknown theme kind: {theme["kind"]!r}')
    for token in tokens:
        fields(token, ('name', 'value', 'usage'))
        string(token['usage'])
        value = token['value']
        if isinstance(value, dict):
            require(set(value) == set(theme_ids),
                    f'{token["name"]}: themes missing {sorted(set(theme_ids) - value.keys())}; '
                    f'unknown {sorted(value.keys() - set(theme_ids))}')
            for item in value.values():
                string(item)
        else:
            string(value)
    by_name = {token['name']: token for token in tokens}
    require('ground-pattern' in by_name, 'Missing ground-pattern token')
    colors = [token for token in tokens if token['name'] != 'ground-pattern']

    lines = ['// Generated, do not edit. Regenerate with: python3 -I ios/scripts/gen-tokens.py',
             '// Source: docs/design/system/project/tokens.json', '', 'import Foundation', '']

    def emit(line=''):
        lines.append(line)

    def doc(text, indent='    '):
        for paragraph in string(text).splitlines():
            for line in textwrap.wrap(paragraph, width=100 - len(indent) - 4) or ['']:
                emit(indent + '/// ' + line)

    def raw_enum(name, entries):
        emit(f'public enum {name}: String, CaseIterable, Sendable {{')
        for raw in entries:
            emit(f'    case {camel(raw)} = {quoted(raw)}')
        emit('}')
        emit()

    raw_enum('AppThemeID', theme_ids)
    raw_enum('AppColorToken', [token['name'] for token in colors])
    raw_enum('AppFontFamily', data['type']['families'].keys())
    emit('extension AppFontFamily {')
    emit('    public var cssStack: String {')
    emit('        switch self {')
    for family, stack in data['type']['families'].items():
        emit(f'        case .{camel(family)}: {quoted(stack)}')
    emit('        }')
    emit('    }')
    emit('}')
    emit()
    emit('public struct AppColors: Equatable, Hashable, Sendable {')
    for token in colors:
        doc(token['usage'])
        emit(f'    public let {camel(token["name"])}: AppRGBA')
    emit()
    emit('    public var all: [AppNamedToken<AppRGBA>] {')
    emit('        [')
    for token in colors:
        emit(f'            AppNamedToken(name: {quoted(token["name"])}, value: {camel(token["name"])}),')
    emit('        ]')
    emit('    }')
    emit()
    emit('    public subscript(token: AppColorToken) -> AppRGBA {')
    emit('        switch token {')
    for token in colors:
        emit(f'        case .{camel(token["name"])}: {camel(token["name"])}')
    emit('        }')
    emit('    }')
    emit('}')
    emit()
    emit('public struct AppTheme: Equatable, Hashable, Sendable {')
    emit('    public let id: AppThemeID')
    emit('    public let name: String')
    emit('    public let kind: AppThemeKind')
    emit('    public let colors: AppColors')
    doc(by_name['ground-pattern']['usage'])
    emit('    public let groundPattern: AppGroundPattern')
    emit('}')
    emit()
    emit('public enum DesignTokens {')
    emit('    // Provenance for the independent source test, including prose and schema changes.')
    emit(f'    static let sourceSHA256 = {quoted(hashlib.sha256(source_bytes).hexdigest())}')
    emit()
    emit('    /// All source colour-section names, including the separately typed ground pattern.')
    emit('    public static let colorTokenNames: [String] = [')
    for token in tokens:
        emit(f'        {quoted(token["name"])},')
    emit('    ]')
    emit()
    for theme in themes:
        def theme_value(name):
            require(name in by_name and name != 'ground-pattern', f'Unknown colour alias: {name}')
            val = by_name[name]['value']
            return val[theme['id']] if isinstance(val, dict) else val

        emit(f'    public static let {camel(theme["id"])} = AppTheme(')
        emit(f'        id: .{camel(theme["id"])}, name: {quoted(theme["name"])}, kind: .{theme["kind"]},')
        emit('        colors: AppColors(')
        for token in colors:
            try:
                resolved = color(theme_value(token['name']), theme_value, (token['name'],))
            except TokenError as error:
                raise TokenError(f'{theme["id"]}/{token["name"]}: {error}') from error
            emit(f'            {camel(token["name"])}: AppRGBA(')
            for index, (channel, value) in enumerate(zip(('red', 'green', 'blue', 'alpha'), resolved)):
                emit(f'                {channel}: {literal(value)}' + (',' if index < 3 else ''))
            emit('            )' + (',' if token != colors[-1] else ''))
        emit('        ),')
        val = by_name['ground-pattern']['value']
        emit(f'        groundPattern: {pattern(val[theme["id"]] if isinstance(val, dict) else val)}')
        emit('    )')
        emit()
    emit('    public static let themes: [AppTheme] = [')
    for theme in themes:
        emit(f'        {camel(theme["id"])},')
    emit('    ]')
    emit()
    for key in ('spacing', 'radius'):
        fields(data[key], ('tokens', 'note') if key == 'spacing' else ('tokens',))
        items = data[key]['tokens']
        names(items)
        if key == 'spacing':
            doc(data[key]['note'])
        emit(f'    public enum {key.title()} {{')
        for token in items:
            fields(token, ('name', 'value', 'usage'))
            doc(token['usage'], '        ')
            emit(f'        public static let {camel(token["name"])}: CGFloat = {literal(unit(token["value"], "px"))}')
        emit()
        emit('        public static let all: [AppNamedToken<CGFloat>] = [')
        for token in items:
            emit(f'            AppNamedToken(name: {quoted(token["name"])}, value: {camel(token["name"])}),')
        emit('        ]')
        emit('    }')
        emit()
    typography = data['type']
    fields(typography, ('fonts', 'families', 'groups'))
    require(isinstance(typography['families'], dict) and typography['families'], 'Missing font families')
    emit('    public static let fontFaces: [AppFontFace] = [')
    for face in array(typography['fonts']):
        fields(face, ('family', 'file', 'weight', 'style'))
        match = re.fullmatch(r'([1-9][0-9]*) ([1-9][0-9]*)', string(face['weight']))
        require(match is not None, f'Unknown font weight range: {face["weight"]!r}')
        low, high = map(int, match.groups())
        require(1 <= low <= high <= 1000, f'Invalid font weight range: {face["weight"]}')
        require(face['style'] == 'normal', f'Unknown font style: {face["style"]!r}')
        emit(f'        AppFontFace(family: {quoted(face["family"])}, file: {quoted(face["file"])},')
        emit(f'                    weight: {low}...{high}, style: {quoted(face["style"])}),')
    emit('    ]')
    emit()
    styles = []
    group_names = set()
    emit('    public enum Typography {')
    for group in array(typography['groups']):
        fields(group, ('name', 'family', 'styles'))
        require(string(group['name']) not in group_names, f'Duplicate group: {group["name"]}')
        group_names.add(group['name'])
        require(group['family'] in typography['families'], f'Unknown font family: {group["family"]}')
        for style in array(group['styles']):
            fields(style, ('name', 'fontSize', 'lineHeight', 'fontWeight', 'sample', 'usage'), ('letterSpacing',))
            string(style['sample'])
            weight = number(style['fontWeight'], 1, 1000)
            require(type(weight) is int, f'Expected integer font weight: {weight}')
            spacing = literal(unit(style['letterSpacing'], 'em', signed=True)) if 'letterSpacing' in style else 'nil'
            doc(style['usage'], '        ')
            emit(f'        public static let {camel(style["name"])} = AppTextStyle(')
            emit(f'            size: {literal(unit(style["fontSize"], "px"))}, '
                 f'lineHeight: {literal(unit(style["lineHeight"], "px"))}, weight: {weight},')
            emit(f'            letterSpacingEm: {spacing}, family: .{camel(group["family"])}, group: {quoted(group["name"])}')
            emit('        )')
            styles.append(style)
    names(styles)
    emit()
    emit('        public static let all: [AppNamedToken<AppTextStyle>] = [')
    for style in styles:
        emit(f'            AppNamedToken(name: {quoted(style["name"])}, value: {camel(style["name"])}),')
    emit('        ]')
    emit('    }')
    emit('}')
    return '\n'.join(lines) + '\n'


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--check', action='store_true', help='Check without writing; exit 1 if stale or absent')
    args = parser.parse_args()
    try:
        source_bytes = SOURCE.read_bytes()
        data = json.loads(source_bytes, object_pairs_hook=unique_object)
        expected = generate(data, source_bytes).encode('utf-8')
        if args.check:
            if not OUTPUT.exists() or OUTPUT.read_bytes() != expected:
                print('DesignTokens.swift is stale or missing; run python3 -I ios/scripts/gen-tokens.py', file=sys.stderr)
                return 1
            print('DesignTokens.swift is up to date.')
        else:
            OUTPUT.parent.mkdir(parents=True, exist_ok=True)
            OUTPUT.write_bytes(expected)
            print('Generated YabaiKit/Sources/YabaiUI/Generated/DesignTokens.swift')
        return 0
    except (OSError, ValueError, KeyError, TypeError, RecursionError) as error:
        print(f'gen-tokens: {error}', file=sys.stderr)
        return 1


if __name__ == '__main__':
    sys.exit(main())
