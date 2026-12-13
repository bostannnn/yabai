"""Build the complete offline prototype with python3 -I screens.py out."""
from pathlib import Path
import sys
import shutil

ROOT = Path(__file__).resolve().parent
sys.path.insert(0,str(ROOT))
from bold import (BOOKS, STYLES, FIN, NOW, ic, cover, title, page, header, hm, journals, bookref)

LISTS = [('Want to read',[8,9,10,7,11,12,13]), ('After dark',[4,1,11,0]), ('Short reads',[5,6,9])]
LOCAL = {4,6,7,5}
BLURBS = [
    'Three keepers, one failing light, and a winter that will not end. When the supply boat stops coming, Maren has to decide who is still out there to see the lamp.',
    'A trail of yellow wings leads a retired investigator through the shuttered rooms of a Lisbon hotel.',
    'Two sisters return to the family orchard as the tide creeps higher each spring.',
    'В старом доме на берегу реки Анна находит письма, которые отец писал ей каждый день.',
    'Every night the stars move a little further off the map. A cartographer aboard the last observatory ship is the only one who remembers where they used to be.',
    'A delivery to the far side of the sun turns into an unexpected rescue. The second issue in the Star Courier series.',
    'A folding journal in six parts, with drawings and field notes from a season in Hokkaido.',
    'Inside the machines that run a city while its residents sleep.',
    'A pocket atlas of coastal weather, with notes on navigating by ear.',
    'Экспедиция возвращается на полярную станцию через двадцать лет после её закрытия.',
    'An antique dealer must find the one clock in the collection that tells the truth.',
    'An illustrated crossing of the strait before dawn.',
    'Poems written along the Atlantic coast, from the estuary to the open sea.',
    'Something is moving beneath the roots of the oldest tree in town.',
]

def status(i):
    p=BOOKS[i][5]
    return 'Finished' if p==100 else f'{p}% read' if p else 'Unread'

def card(i):
    _,author,bg,fg,ink,p,fmt,_ = BOOKS[i]
    kind = 'finished' if p==100 else 'started' if p else 'unread'
    mark = ic("check",16,3) if p==100 else ''
    return f'''<a href="{bookref(i)}" class="item {kind} {"saved" if i in LOCAL else ""}" style="--ink:{ink}">
    {cover(i)}<strong>{title(i)}</strong><span class="byline">{author}</span>
    <div class="foot">{mark}{status(i)}<span>{fmt}</span></div></a>'''

def resume(d):
    bits = ''.join(f'<i style="--fill:{100 if j<8 else 0}%"></i>' for j in range(24))
    inner = f'''<a class="front" href="#book" aria-label="About Glass Meridian">{cover(4)}</a>
    <div class="description"><div class="kicker">Continue reading</div><h2><a href="#book">Glass Meridian</a></h2>
    <p>J. R. Okafor</p><p class="chapter">Chapter 9 · The Long Dark</p></div>'''
    button = f'<a class="primary" href="{d}4.html">{ic("book",20)} Continue</a>'
    if d=='a':
        return f'''<div class="panel resume">{inner}
        <div class="progress"><div class="segments">{bits}</div><b>33%</b><span>About 12 h left</span></div>{button}</div>'''
    return f'''<div class="feature"><div class="panel resume">{inner}{button}</div>
    <a class="panel blue metric" href="#book"><div class="row">Progress {ic('arrow',18)}</div><strong>33<small>%</small></strong>About 12 h left</a>
    <a class="panel coral metric" href="{d}2.html#books"><div class="row">Finished {ic('arrow',18)}</div><strong>4</strong>In October</a></div>'''

def library(d):
    filters=[('all','All'),('reading','Reading'),('unread','Unread'),('done','Finished'),('offline','Downloaded')]
    controls=''.join(f'<input class="sr" type="radio" name="filter" id="{key}" {"checked" if key=="all" else ""}><label for="{key}">{label}</label>' for key,label in filters)
    idx=''.join(f'<a href="{bookref(i)}">{title(i)} {ic("next",18)}</a>' for i in sorted(range(len(BOOKS)),key=title))
    return f'''<section id="index" class="state"><div class="row"><h1>Titles A–Z</h1><a class="square" href="{d}3.html" aria-label="Close">{ic("close")}</a></div><div class="panel">{idx}</div></section><section class="default">
    <div class="row heading"><div><h1>Grimmory</h1><p class="meta">2,200 books · Synced at 23:10</p></div>
    <div class="tools"><a class="square" href="#index" aria-label="Title index">{ic("list")}</a>
    <a class="square" href="#settings" aria-label="Manage servers">{ic('cloud')}</a></div></div>
    {resume(d)}
    <div class="browse"><h2>Recently added</h2><div class="filters">{controls}</div></div>
    <div class="grid">{"".join(card(i) for i in (0,1,2,3,4,5,6,8,7,11,10,9,12,13))}</div></section>'''

def lists(d):
    items=''
    for j,(name,ids) in enumerate(LISTS):
        previews = ''.join(cover(i) for i in ids[:3])
        rows=''.join(f'<a class="reading" href="{bookref(i)}">{cover(i)}<div class="grow"><h3>{title(i)}</h3><p class="meta">{status(i)} · {BOOKS[i][6]}</p></div>{ic("next",18)}</a>' for i in ids)
        items+=f'''<details class="panel collection" style="--ink:{BOOKS[ids[0]][4]}" {"open" if j==0 else ""}>
        <summary><span class="mini">{previews}</span><span class="grow">{name}</span><b>{len(ids)}</b>{ic("down",18)}</summary>{rows}</details>'''
    return f'''<section id="lists" class="state"><h1>Lists</h1><p class="meta">3 collections · Grimmory</p>
    <div class="collections">{items}</div></section>'''

def book(d,i):
    _,author,bg,fg,ink,p,fmt,genre=BOOKS[i]
    info = f'{author} · {fmt} · {genre}'
    back = f'<a class="back" href="{d}3.html">{ic("prev",20)} Library</a>'
    action = f'<a class="primary" href="{d}4.html">{ic("book",22)} Continue reading</a>' if i==4 else ''
    if i in FIN:
        days,minutes,score=FIN[i]
        facts=[(hm(minutes),'Reading time','amber'),(str(days),'Reading days','mint'),(f'{score}/10' if score else 'Unrated','Rating','')]
    elif i==4:
        facts=[('6 h','Reading time','amber'),('14','Days read','mint'),('38','Pages / h','violet')]
    else:
        facts=[]
    stats=''.join(f'<div class="panel {color}"><strong>{num}</strong>{label}</div>' for num,label,color in facts)
    saved = 'Downloaded' if i in LOCAL else 'On server'
    lists_in=', '.join(name for name,ids in LISTS if i in ids)
    chapter = 'Chapter 9 · The Long Dark' if i==4 else ''
    level = f'<div class="track"><i style="width:{p}%"></i></div>' if p else ''
    detail = NOW.get(i, 'Read in October' if i in FIN else 'Ready to start')
    return f'''<section id="{bookref(i)[1:]}" class="state detail" style="--ink:{ink};--book:{ink}">
    {back}<div class="spread"><div class="jacket">{cover(i)}</div>
    <div><h1>{title(i)}</h1><p class="meta">{info}</p>
    <div class="panel blue position"><strong>{status(i)}</strong><p>{chapter}</p><p>{detail}</p>{level}</div>
    {action}<div class="stats">{stats}</div>
    <h3>About the book</h3><p class="blurb">{BLURBS[i]}</p>
    <div class="links"><a href="#lists">{ic("list",20)}{lists_in or "View lists"} {ic("next",18)}</a>
    <a href="#settings">{ic("cloud",20)}Grimmory · {saved}</a><a href="{d}2.html">{ic("journal",20)}Reading journal</a></div>
    </div></div></section>'''

def settings(d):
    servers=''
    for name,count,when,host,downloaded in [('Grimmory','2,200','yesterday at 23:10','books.example.net','61'),('Kavita','1,140','today at 09:12','shelf.example.net','12')]:
        servers+=f'''<details class="panel server" {"open" if name=="Grimmory" else ""}>
        <summary>{ic("cloud")}<span class="grow">{name}</span>{ic("down",18)}</summary>
        <p class="meta">reader · {host}</p><div class="row"><div><strong>{count}</strong>Books</div><div><strong>{downloaded}</strong>Downloaded</div></div>
        <div class="line">{ic("check",20)} Synced {when}</div></details>'''
    return f'''<section id="settings" class="state"><h1>Settings</h1><div class="pair preferences">
    <div><h2>Servers</h2>{servers}<div class="panel line">{ic("folder")} Local files · 24 books</div></div>
    <div><h2>Reading</h2><a class="panel line" href="{d}4.html">{ic("palette")}<div class="grow"><h3>Reader appearance</h3><p class="meta">Paper, night and text size</p></div>{ic("next",20)}</a>
    <div class="panel"><div class="line">{ic('sync')}<h3>Progress sync</h3></div><p class="meta">Up to date · Nothing waiting to upload</p></div>
    <div class="panel"><div class="line">{ic("download")}<h3>Downloads</h3></div><p class="meta">73 books · 1.2 GB on this device</p>
    <label class="line">Keep the next 3 books offline<input type="checkbox" checked></label></div>
    <details class="panel"><summary>{ic("tag")}<span class="grow">Library filters</span>{ic("down",18)}</summary>
    <p class="meta">Reading status and downloads apply to the recent shelf. All clears the filter.</p></details>
    <p class="meta">yabai · 0.50.0 · {STYLES[d]}</p></div></div></section>'''

TEXT = [
    ('At midnight the brass bell sounded twice. Nobody came to the bridge. The watch had gone below, and the ship had been navigating by the old glass for three days.',
     'Sera lifted the chart from its bed of felt. She knew the names of all the lights marked on it. She had drawn most of them herself.'),
    ('The first star went out while Sera was making tea. She saw the little hole it left in the glass and thought, for a moment, that she had dropped a grain of sugar on the chart.',
     'She brushed it with her sleeve. A second star disappeared, then a third. The kettle began to sing.',
     'Beyond the round window the sky was perfectly clear. The stars were still there, all of them, but the glass no longer knew where to look.'),
    ('“Show me where we are,” she said. The glass answered with a thin green line that ran from the edge of the chart to the place where her hand rested.',
     'She moved her hand. The line followed.',
     'By morning, she thought, this would be somebody else’s problem. For now she put the tea aside and went to wake the captain.'),
]

def reader(d):
    leaves=''
    for n in (227,229,228):
        left = f'<a href="#p{n-1}" aria-label="Previous page" class="square">{ic("prev")}</a>' if n>227 else '<span class="square disabled"></span>'
        right = f'<a href="#p{n+1}" aria-label="Next page" class="square">{ic("next")}</a>' if n<229 else '<span class="square disabled"></span>'
        paragraphs=''.join(f'<p>{p}</p>' for p in TEXT[n-227])
        leaves+=f'''<article class="leaf {"default" if n==228 else "state"}" id="p{n}">
        <div class="prose"><div class="kicker">Chapter 9</div><h1>The Long Dark</h1>{paragraphs}</div>
        <footer><div class="track"><i style="width:{100*n/684:.2f}%"></i></div>
        <div class="row">{left}<span>Page {n} of 684 · 33%</span>{right}</div></footer></article>'''
    return f'''<div class="reader">
    <input class="sr" id="paper" type="checkbox" checked><input class="sr" id="size" type="checkbox"><input class="sr" id="mark" type="checkbox">
    <div class="sheet"><div class="row toolbar"><a href="{d}3.html#book" class="square" aria-label="Back to book">{ic("prev")}</a>
    <b>Glass Meridian</b><label class="square" for="paper" title="Paper or night">{ic("moon",20)}<span class="sr">Paper theme</span></label>
    <label class="square" for="size">Aa<span class="sr"> Larger text</span></label>
    <label class="square" for="mark">{ic("bookmark",20)}<span class="sr">Bookmark chapter</span></label></div>
    {leaves}</div></div>'''

def preview(out):
    panes=''.join(f'<div><h2>{d.upper()} · {name}</h2><iframe title="{name} phone" src="{d}2.html"></iframe></div>' for d,name in STYLES.items())
    css=(ROOT/'base.css').read_text(encoding="utf-8")+'''
    .phones{display:flex;justify-content:center;gap:32px;flex-wrap:wrap}
    .phones>div{width:min(393px,100%)}iframe{width:100%;height:852px;border-radius:26px;border:1px solid #ffffff36;background:#0d0e13}
    .phones h2{margin-bottom:14px}.sections,.switch,.compare{display:none}
    '''
    (out/'preview.html').write_text(f'''<!doctype html><html lang="en"><head><meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1"><title>Phones · yabai</title><style>{css}</style></head>
    <body class="c">{header('a',2)}<main class="wrap phones">{panes}</main></body></html>''',encoding='utf-8')

def build(out):
    journals(out)
    font=ROOT.parents[2]/'app/src/main/res/font/manrope.ttf'
    if (out/'manrope.ttf').resolve()!=font.resolve():
        shutil.copyfile(font,out/'manrope.ttf')
    for d in STYLES:
        details=''.join(book(d,i) for i in range(len(BOOKS)))
        page(out,d,3,settings(d)+lists(d)+details+library(d),4)
        page(out,d,4,reader(d),4)
    preview(out)
    print(f'Generated Shelf, Blocks and phone comparison in {out}')

if __name__=='__main__':
    build(Path(sys.argv[1]))
