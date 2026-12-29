"""Rebuild the embedded index from coverage.csv and review.csv with no server or JS dependencies."""
import csv
import json
import os
from pathlib import Path
from primary_images import APP_LEVELS as app_levels, check_primary_images

here = Path(__file__).resolve().parent
repo = here.parents[5]
system = here.parents[2]
assert (repo / 'docs/design/loop-system').resolve() == system

def rows(path):
    with path.open(encoding='utf-8-sig', newline='') as source:
        entries = list(csv.DictReader(source))
    indexed = {row['Scene']: row for row in entries}
    assert len(entries) == len(indexed), f'Duplicate scenario in {path}'
    return indexed

def link(path):
    path = path.resolve()
    assert path.is_relative_to(repo) and path.exists(), path
    return os.path.relpath(path, here)

coverage = rows(system / 'implementation/coverage.csv')
findings = rows(here / 'review.csv')
assert coverage.keys() == findings.keys(), coverage.keys() ^ findings.keys()
batch = rows(here / 'review-84.csv')
assert len(batch) == 84 and batch.keys() <= findings.keys()
runtime = {}
with (here / 'runtime.csv').open(encoding='utf-8', newline='') as source:
    for frame in csv.DictReader(source):
        scene, platform = frame['Scene'], frame['Platform']
        assert scene in coverage and platform in ('Android', 'iOS')
        assert findings[scene][platform + ' evidence'] != 'N/A'
        runtime.setdefault(scene, {}).setdefault(platform, []).append((frame['Caption'], frame['Image']))
data = []
for scene, plan in coverage.items():
    record = findings[scene]
    assert record['Step'] == plan['Step'] and record['Label'] == plan['Label']
    prototype, query = plan['Design'].split('?')
    row = dict(id=scene, batch=scene in batch, step=plan['Step'], name=plan['Step title'], label=plan['Label'],
               design=link(system / 'implementation' / prototype) + '?' + query,
               reference=link(here / 'reference' / (scene + '.jpg')), check=plan['Acceptance check'])
    if scene in {'book', 'library', 'filters', 'lists', 'journal'}:
        # Only expose matching tablet renders. The year chart is not a month reference.
        proofs = system / 'checks/screenshots' if scene == 'book' else system.parent.parent / 'archive/design/loop-full/proofs'
        row['tablet'] = [(label, link(proofs / f'{scene}-{size}-0.jpg'))
                         for size, label in [(1, 'Tablet · Portrait'), (2, 'Tablet · Landscape')]]
    for platform, source in [('Android', plan['Android entry']), ('iOS', plan['iOS entry relative to Sources'])]:
        if source and platform == 'iOS':
            source = 'ios/YabaiKit/Sources/' + source
        image = record[platform + ' image']
        level = record[platform + ' evidence']
        assert bool(image) == (level not in ['N/A', 'No capture']), scene
        assert (level == 'N/A') == (platform == 'iOS' and plan['Step'] == '7.3')
        row[platform] = dict(level=level, image=link(repo / image) if image else '',
                             text=record[platform + ' finding'], source=link(repo / source) if source else '')
    if plan['Step'] == '7.3':
        row['design'] += '&os=Android'
    secondary = {
        'end': {'iOS': [('Series completion on Mac', 'swiftui/series-end.png')]},
        'share': {'iOS': [('Translation before opening the sheet', 'iphone/share-panel.png')]},
        'quiet': {'Android': [('After jumping to the active year', 'android/active-year.png')]},
        'scroll': {
            'Android': [('Scroll selected', 'android/review-layout.png')],
            'iOS': [('Scroll selected', 'iphone/scroll-layout.png'), ('Before drag', 'iphone/scroll-start.png')],
        },
        'selection': {'iOS': [('Before spacing fix', 'iphone/selection-before.png')]},
        'endnote': {
            'Android': [('Before opening the note', 'android/note-origin.png')],
            'iOS': [('Opening Tide Log', 'iphone/second-soundings-start.png'), ('After Back', 'iphone/second-note-return.png')],
        },
        'epub': {'iOS': [('With controls', 'iphone/second-epub.png'), ('Contents', 'iphone/second-epub-contents.png')]},
        'zoomed': {'iOS': [('After reset', 'iphone/second-comic-reset.png'), ('First pass', 'iphone/second-comic-zoom.png')]},
        'comicprefs': {'iOS': [('First pass', 'iphone/second-comic-settings.png')]},
        'rtl': {'iOS': [('First pass', 'iphone/second-comic-rtl.png')]},
        'options': {'Android': [('Local library', 'android/local-options.png')]},
        'language': {
            'Android': [('Controlled list', 'android/translation-picker.png')],
            'iOS': [('Controlled list on Mac', 'swiftui/review-language.png')],
        },
        'importcbl': {'Android': [('Android file picker', 'android/cbl-picker.png')]},
        'lists': {
            'iOS': [('Before on iPad', 'ipad/lists-before.png'), ('Previous iPhone', '../loop-fixes/iphone-lists.png'),
                    ('Compact on Mac', 'swiftui/lists-compact.png'), ('Wide on Mac', 'swiftui/lists-wide.png'),
                    ('Larger covers on Mac', 'swiftui/lists-wide-large.png')],
        },
        'library': {
            'Android': [('Tablet', 'android/home-wide.png'), ('Loop landscape', '../design/tablet.png'),
                        ('Motion off', 'android/home-reduced.png')],
            'iOS': [('iPad', 'ipad/library.png'), ('After reading the PDF', 'iphone/second-reading.png'),
                    ('Motion 1', 'ipad/light-a.png'), ('Motion 2', 'ipad/light-b.png'),
                    ('Eight books on Mac', 'swiftui/tablet-shelf.png')],
        },
        'filters': {
            'Android': [('Tablet', 'android/filters-wide.png')],
            'iOS': [('iPad', 'ipad/filters.png')],
        },
        'search': {
            'Android': [('Prior rows', 'android/search.png')],
            'iOS': [('Reopened on iPhone', 'iphone/check-search-reopened.png'),
                    ('Six recent books on Mac', 'swiftui/search-recent.png'),
                    ('Prior iPhone rows', 'iphone/search.png')],
        },
        'clear': {
            'Android': [('Expanded offline list', 'android/clear-offline.png')],
            'iOS': [('Retained books on Mac', 'swiftui/clear.png'),
                    ('First use on Mac', 'swiftui/clear-first.png')],
        },
        'empty': {'iOS': [('Isolated body on Mac', 'swiftui/library-empty.png')]},
    }
    if scene == 'pdf':
        secondary[scene] = {'iOS': [('Field Notes', 'iphone/second-pdf.png'), ('Landscape', 'iphone/second-pdf-wide.png')]}
    for platform, captures in runtime.get(scene, {}).items():
        secondary.setdefault(scene, {}).setdefault(platform, []).extend(captures)
    for platform, extras in secondary.get(scene, {}).items():
        row[platform]['extras'] = [[caption, link(here / path)] for caption, path in extras]
    if scene == 'library':
        row['later'] = link(here / 'android/walk83-later.png')
    if scene == 'themes':
        row['palettes'] = []
        for line in (system / 'foundations/THEMES.md').read_text().splitlines():
            if not line.startswith('| ') or '?view=book&mode=' not in line:
                continue
            _, key, _, swift, preview, _ = [cell.strip() for cell in line.split('|')]
            row['palettes'].append(dict(
                name=preview[1:preview.index(']')], key=key,
                reference=link(here / 'themes' / (key + '.jpg')),
                android=link(here / 'android' / ('palette-' + key + '.png')),
                swift=link(here / 'swiftui' / ('loop-' + swift + '.png'))))
        assert len(row['palettes']) == 11
    data.append(row)
# Keep a review queue separate from the complete image inventory.
check_primary_images(findings.values(), repo)
with (here / 'remaining.csv').open('w', encoding='utf-8', newline='') as target:
    writer = csv.writer(target, lineterminator='\n')
    writer.writerow(['Step', 'Scene', 'Title', 'Needs Android', 'Needs iOS', 'Compare'])
    for row in data:
        needs = [row[p]['level'] not in app_levels | {'N/A'} for p in ('Android', 'iOS')]
        if any(needs):
            writer.writerow([row['step'], row['id'], row['label'], *('yes' if n else '' for n in needs),
                             'index.html#' + row['id']])

index = here / 'index.html'
start = '<script id="data" type="application/json">'
before, rest = index.read_text().split(start)
end = rest[rest.index('</script>'):]
encoded = json.dumps(data, ensure_ascii=False, separators=(',', ':')).replace('<', r'\u003c')
index.write_text(before + start + encoded + end)
print(f'Validated {len(data)} scenario records and {len(batch)} review entries')

shared = [r for r in data if r['iOS']['level'] != 'N/A']
paired_count = sum(all(r[p]['level'] in app_levels for p in ('Android', 'iOS')) for r in shared)
for p in ('Android', 'iOS'):
    print(p, sum(r[p]['level'] in app_levels for r in data), 'installed-app primary images')
print(f'{paired_count}/{len(shared)} shared scenarios captured in both apps, {len(shared)-paired_count} pending')
print(sum(r['Android']['level'] not in app_levels for r in data if r['iOS']['level'] == 'N/A'), 'Android-only pending')
