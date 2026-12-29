"""Generate the Shelf and Blocks journals and shared prototype shell."""
from pathlib import Path
import sys
import math
from collections import Counter
from calendar import month_abbr

ROOT = Path(__file__).resolve().parent
sys.path.insert(0, str(ROOT))  # also works with python -I
from icons import ic
from covers import BOOKS, DEFS, title, cover

STYLES = {'a': 'Shelf', 'c': 'Blocks'}
PAGES = {2: 'Journal', 3: 'Library', 4: 'Reader'}
DEST = [('library','Library','3.html'), ('list','Lists','3.html#lists'),
        ('journal','Journal','2.html'), ('settings','Settings','3.html#settings')]
# Each non-zero entry is one reading day with a single book, in local time.
LOG = [(1,[15,20,55,0,60,30]), (2,[0,20,45,50,0,0,35]),
       (0,[25,55,40,20,0,0,100]), (3,[45,40,0,35]), (5,[70]),
       (6,[20,30]), (4,[0,25,0,65])]
DAYS = [(i,m) for i,series in LOG for m in series]
TIME = [sum(m for k,m in DAYS if i==k) for i in range(7)]
TOTAL = sum(TIME)
ACTIVE = sum(bool(m) for _,m in DAYS)
PEAK = max(range(len(DAYS)),key=lambda n:DAYS[n][1])
FIN = {0:(19,665,9),1:(9,400,8),2:(6,250,8),5:(1,70,None)}
NOW = {4:'About 12 h left',3:'About 3 h left',6:'Just started'}
YEAR = [420,660,540,300,780,360,600,480,24,TOTAL,0]
HOURS = [0]*7+[1,2,1,1,0,2,1,2,1,1,1,2,6,9,13,7,2]
assert len(DAYS)==31 and TOTAL==900 and ACTIVE==22 and sum(HOURS)==52

def hm(minutes):
    h,m = divmod(minutes,60)
    return (f'{h} h ' if h else '') + (f'{m} min' if m or not h else '')

def routes(page):
    return {2:['year','sep','nov'],3:['lists','index','settings']+[bookref(i)[1:] for i in range(len(BOOKS))],
            4:['p227','p229']}[page]

def header(d, page):
    logo = '<span class="logo"><i></i><i></i><i></i></span>yabai'
    nav = ''.join(f'<a class="to-{icon}" href="{d}{path}">{ic(icon,20)}{name}</a>' for icon,name,path in DEST)
    # Keep the same screen when comparing directions, even in a file:// preview.
    switch=''
    for key,name in STYLES.items():
        state='selected' if key==d else ''
        for fragment in ['']+routes(page):
            suffix='#'+fragment if fragment else ''
            switch+=f'<a href="{key}{page}.html{suffix}" aria-label="{name}" class="{state} view-{fragment or "root"}">{key.upper()} <span>{name}</span></a>'
    links = ''.join(f'<div><h3>{k.upper()} · {name}</h3>' + ''.join(
        f'<a href="{k}{num}.html">{t}</a>' for num,t in PAGES.items()) +
        ''.join(f'<a href="{k}{path}">{label}</a>' for label,path in
                [('Year','2.html#year'),('Quiet month','2.html#sep'),('Empty month','2.html#nov'),('Book','3.html#book'),('Lists','3.html#lists'),('Settings','3.html#settings')])+'</div>'
        for k,name in STYLES.items())
    return f'''<header><div class="wrap mast">
    <a class="brand" href="{d}3.html">{logo}</a>
    <nav class="sections" aria-label="App">{nav}</nav>
    <div class="tools"><nav class="switch" aria-label="Design">{switch}</nav>
    <a href="preview.html" class="square compare" aria-label="Compare phone layouts" title="Compare phone layouts" target="_top">{ic('phone',20)}</a>
    <button class="square" popovertarget="menu" aria-label="All prototype screens" title="All prototype screens">{ic('grid',19)}</button></div>
    <nav id="menu" popover aria-label="All prototypes"><div class="row"><strong>All screens</strong><button class="square" popovertarget="menu">{ic('close',18)}<span class="sr">Close</span></button></div>
    <div class="pair">{links}</div><a href="preview.html" target="_top">{ic('phone',20)}Compare phones</a></nav>
    </div></header>'''

def page(out,d,num,body,focus=0):
    name = f'{d}{num}.html'
    colors = f'--focus:{BOOKS[focus][4]};--second:{BOOKS[2 if not focus else 0][4]}'
    css = (ROOT/'base.css').read_text(encoding='utf-8') + (ROOT/('journal.css' if num==2 else 'library.css')).read_text(encoding='utf-8')
    for fragment in routes(num):
        css+=f'body:has(#{fragment}:target) .switch .view-root{{display:none}}body:has(#{fragment}:target) .switch .view-{fragment}{{display:flex}}'
    if d=='a' and num==3:
        css+=''.join(f'.a:has({bookref(i)}:target){{--book:{b[4]}}}' for i,b in enumerate(BOOKS))
    if d=='a' and num==2:
        css+=f'.a:has(#sep:target){{--book:{BOOKS[4][4]}}}'
    html = f'''<!doctype html><html lang="en"><head><meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">
    <title>{PAGES[num]} · {STYLES[d]} · yabai</title><style>{css}</style></head>
    <body class="{d} p{num}" style="{colors}">{DEFS}{header(d,num)}<main class="wrap">{body}</main></body></html>'''
    (out/name).write_text(html,encoding='utf-8')

def bookref(i):
    return '#book' if i==4 else f'#book-{i}'

def current(i,d):
    acc,p = BOOKS[i][4:6]
    inner = f'''{cover(i)}<div class="grow"><h3>{title(i)}</h3><p class="meta">{NOW[i]}</p>
    <div class="track"><i style="width:{p}%"></i></div></div><strong>{p}%</strong>'''
    return f'<a href="{d}3.html{bookref(i)}" class="reading" style="--ink:{acc}">{inner}</a>'

def fan(group):
    return '<div class="fan">'+''.join(cover(i,False) for i in group)+'</div>'

def period(d,month='October'):
    year = month=='Year'
    prev,nxt = {'October':('#sep','#nov'),'September':(None,f'{d}2.html'),
                'November':(f'{d}2.html',None),'Year':(None,None)}[month]
    arrows = ''.join(f'<a class="square" href="{link}" aria-label="{label} month">{ic(icon,20)}</a>' if link else
                     f'<span class="square disabled">{ic(icon,20)}</span>' for label,link,icon in [('Previous',prev,'prev'),('Next',nxt,'next')])
    label = '2026' if year else f'{month} <span>2026</span>'
    return f'''<div class="row period"><div class="date"><h1>{label}</h1>{"" if year else arrows}</div>
    <nav class="segment" aria-label="Period"><a class="{"" if year else "selected"}" href="{d}2.html">Month</a>
    <a class="{"selected" if year else ""}" href="#year">Year</a></nav></div>'''

def daily():
    bars = ''
    for n,(i,m) in enumerate(DAYS,1):
        info = f'Oct {n} · {title(i)} · {hm(m)}' if m else f'Oct {n} · No reading'
        bars+=f'<div title="{info}"><i style="--ink:{BOOKS[i][4]};height:{m*100/DAYS[PEAK][1]}%"></i><span class="sr">{info}</span></div>'
    return f'<div class="bars">{bars}</div><div class="ticks"><span>1 Oct</span><span>8</span><span>16</span><span>24</span><span>31</span></div>'

def log_details():
    rows = ''.join(f'<div class="row"><span class="meta">Oct {day}</span><b class="grow">{title(i)}</b>{hm(m)}</div>'
                   for day,(i,m) in enumerate(DAYS,1) if m)
    return f'<details class="daylog"><summary>Reading log {ic("down",18)}</summary>{rows}</details>'

def shelf():
    spines = key = ''
    for i,m in enumerate(TIME):
        _,author,bg,fg,acc,*_ = BOOKS[i]
        h = [100,94,97,88,92,86,95][i]
        spines+=f'''<div class="spine" style="flex:{m} 1 0%;height:{h}%;--cloth:{bg};--foil:{fg};--ink:{acc}">
          <b>0{i+1}</b><span>{title(i)}</span><strong>{m // 60}:{m % 60:02}</strong></div>'''
        key+=f'<a href="a3.html{bookref(i)}" class="row"><i style="background:{acc}"></i><span class="meta">0{i+1}</span><b class="grow">{title(i)}</b>{hm(m)}</a>'
    return f'''<div class="shelf"><h2>October’s shelf</h2><p class="meta">Spine width shows reading time.</p>
    <div class="spines">{spines}</div><details class="key"><summary>Time by book {ic("down",18)}</summary>{key}</details></div>'''

def clock():
    marks=''
    for i,v in enumerate(HOURS):
        angle = math.radians(i*15-90)
        def xy(length):
            return (100+length*math.cos(angle),100+length*math.sin(angle))
        x,y = xy(58)
        a,b = xy(61+33*v/max(HOURS))
        marks+=f'<path d="M{x:.1f} {y:.1f}L{a:.1f} {b:.1f}" opacity="{1 if 19<=i<=22 else .36}" stroke-width="8" stroke-linecap="round"/>'
    return f'<div class="clock"><svg viewBox="0 0 200 200" stroke="currentColor" aria-hidden="true">{marks}</svg><strong>21:00</strong></div>'

def habits():
    dots = ''.join(f'<div><b>{v}</b><div style="height:{v*3}px"></div>{label}</div>' for v,label in [(9,'&lt;5'),(21,'5–14'),(14,'15–29'),(6,'30–59'),(2,'60+')])
    pace = ''.join(f'<div><b>{v}</b><div style="height:{(v-22)*4}px"></div>W{i}</div>' for i,v in enumerate([31,36,34,41,38],1))
    return f'''<div class="trio habits">
    <div class="panel amber" style="--ink:{BOOKS[0][4]}"><h3>Peak start time</h3>{clock()}<p>35 of 52 sessions began between 19:00 and 23:00.</p></div>
    <div class="panel amber" style="--ink:{BOOKS[1][4]}"><h3>Median session</h3><div class="digit">14<small> min</small></div>
    <div class="columns">{dots}</div><p>52 sessions by length in minutes</p></div>
    <div class="panel violet" style="--ink:{BOOKS[4][4]}"><h3>Reading pace</h3><div class="digit">38<small> pages/h</small></div>
    <div class="columns">{pace}</div><p>Weekly pace · EPUB only</p></div></div>'''

def books(d):
    items = ''
    for i,(days,m,rating) in FIN.items():
        score = f'<strong>{rating}<small>/10</small></strong>' if rating else '<b>Unrated</b>'
        items+=f'''<a href="{d}3.html{bookref(i)}" class="panel finished" style="--ink:{BOOKS[i][4]}">{cover(i)}
        <div class="grow"><h3>{title(i)}</h3><p class="meta">{BOOKS[i][1]}</p>
        <p>{days} day{"s" if days!=1 else ""} · {hm(m)}</p></div>{score}</a>'''
    return f'''<div class="section"><h2>Finished</h2><p class="meta">Reading days and time per book, including earlier months</p></div>
    <div class="pair">{items}</div><h2 class="section">Still reading</h2>
    <div class="trio">{"".join('<div class="panel">'+current(i,d)+'</div>' for i in NOW)}</div>'''

def taste():
    genres = Counter()
    for i,m in enumerate(TIME):
        genres[BOOKS[i][-1]]+=m
    rows=''
    for genre,m in genres.most_common():
        parts=''.join(f'<i style="--ink:{BOOKS[i][4]};width:{v*100/TOTAL:.4f}%" title="{title(i)}"></i>' for i,v in enumerate(TIME) if BOOKS[i][-1]==genre)
        rows+=f'<div class="row"><b>{genre}</b>{hm(m)}</div><div class="track">{parts}</div>'
    authors=''.join(f'<div class="row">{cover(i)}<b class="grow">{BOOKS[i][1]}</b>{hm(TIME[i])}</div>' for i in range(3))
    return f'''<div class="pair taste"><div class="panel"><h3>Time by genre</h3>{rows}</div>
    <div class="panel"><h3>Most read authors</h3>{authors}
    <div class="row score"><div><h3>Average rating</h3><p class="meta">3 of 4 books rated</p></div><strong>8.3<small>/10</small></strong></div></div></div>'''

def shelf_month():
    return f'''<section class="default">{period("a")}
    <div class="hero"><div><div class="kicker">{ic("book",20)} Reading time</div>
    <div class="total">{TOTAL//60}<span> hours</span></div>
    <div class="summary"><span><b>{ACTIVE}</b> days read</span><span><b>{len(FIN)}</b> finished</span><span><b>{len(NOW)}</b> in progress</span></div></div>
    {fan([5,2,1,0])}</div>
    <div class="shelfrow">{shelf()}<div class="panel peak"><h2>Daily reading</h2>
    <p class="meta">Longest day · {PEAK+1} October</p>
    <h3>{hm(DAYS[PEAK][1])} <span>with {title(DAYS[PEAK][0])}</span></h3>{daily()}{log_details()}</div></div>
    <h2 class="section">Reading habits</h2>{habits()}{books("a")}<h2 class="section">Taste</h2>{taste()}</section>'''

def calendar():
    cells='<i></i>'*3
    for n,(_,m) in enumerate(DAYS,1):
        cells+=f'<span class="level{0 if not m else 1 if m<30 else 2 if m<60 else 3}" title="{hm(m)}">{n}</span>'
    return '<div class="calendar">'+''.join(f'<b>{c}</b>' for c in 'MTWTFSS')+cells+'</div>'

def blocks_month():
    tabs=''.join(f'<a class="tab-{key}" href="{url}">{label}</a>' for key,url,label in
                 [('over','c2.html','Overview'),('habits','#habits','Habits'),('books','#books','Books'),('taste','#taste','Taste')])
    return f'''<section class="default">{period("c")}<nav class="tabs" aria-label="Journal sections">{tabs}</nav>
    <div id="habits" class="tab">{habits()}<div class="panel section"><h3>Daily reading · minutes</h3>
    <p>Longest day · {PEAK+1} October · {hm(DAYS[PEAK][1])}</p>{daily()}{log_details()}</div></div>
    <div id="books" class="tab">{books("c")}</div><div id="taste" class="tab">{taste()}</div>
    <div class="board">
    <div class="panel amber duration"><div class="row"><h3>Reading time</h3>{ic("clock")}</div>
    <div class="digit">{TOTAL//60}<small> h</small></div><p>{round(TOTAL/ACTIVE)} min per active day</p>{daily()}</div>
    <div class="panel mint"><div class="row"><h3>Days read</h3>{ic("calendar")}</div><div class="digit">{ACTIVE}<small> / 31</small></div><p>5 days in a row · 13–17 Oct</p></div>
    <a class="panel violet" href="#habits"><div class="row"><h3>Reading pace</h3>{ic('arrow')}</div><div class="digit">38</div><p>Pages per hour · EPUB</p></a>
    <a class="panel completed" href="#books"><div class="row"><h3>Books finished</h3>{ic('arrow')}</div>
    <div class="digit">{len(FIN)}</div><div class="jackets">{"".join(cover(i,False) for i in FIN)}</div></a>
    <div class="panel dates"><h3>Activity</h3>{calendar()}<p class="meta">Brighter teal means more time.</p></div>
    <div class="panel now"><h3>In progress</h3>{"".join(current(i,"c") for i in NOW)}</div>
    </div></section>'''

def states(d):
    columns = ''
    key = ''
    for j,m in enumerate(YEAR,1):
        lead=[2,1,4,0,3,6,2,1,4,0,0][j-1]
        color=BOOKS[lead][4]
        if d=='a' and m:
            key+=f'<div class="row"><i style="background:{color}"></i><b>{month_abbr[j]}</b><span class="grow">{title(lead)}</span>{hm(m)}</div>'
        url = {9:'#sep',10:f'{d}2.html',11:'#nov'}.get(j)
        tag = f'a href="{url}"' if url else 'div'
        columns+=f'<{tag} style="--ink:{color}"><b>{m//60 if m>=60 else str(m)+"m" if m else "0"}</b><i style="height:{m*180/max(YEAR):.3f}px"></i>{month_abbr[j]}</{tag.split()[0]}>'
    legend=f'<details class="key"><summary>Top book and total time by month {ic("down",18)}</summary>{key}</details>' if key else ''
    empty_art=fan([2,4,1,0]) if d=='a' else '<div class="jackets">' + ''.join(cover(i,False) for i in [3,4,6,7])+'</div>'
    return f'''<section id="year" class="state">{period(d,"Year")}
    <div class="pair annual"><div class="panel amber"><h3>Reading time · Jan–Nov</h3><div class="digit">{sum(YEAR)//60}<small> h {sum(YEAR)%60} min</small></div></div>
    <div class="panel"><h3>Most read in October</h3><div class="reading">{cover(0)}<div><h2>{title(0)}</h2><p>{hm(TIME[0])} in your busiest month</p></div></div></div></div>
    <div class="panel yearly"><h2>Hours by month</h2><div class="yearbars">{columns}</div>{legend}</div>
    <nav class="months"><a href="#sep">September {ic('arrow',18)}</a><a href="{d}2.html">October {ic('arrow',18)}</a><a href="#nov">November {ic('arrow',18)}</a></nav></section>
    <section id="sep" class="state" style="--book:{BOOKS[4][4]}">{period(d,'September')}
    <div class="pair annual"><div class="panel amber"><h3>Reading time</h3><div class="digit">24<small> min</small></div><p>One session · 28 September</p></div>
    <div class="panel quiet">{cover(4)}<div><h2>Glass Meridian</h2><p>J. R. Okafor</p><a class="primary" href="{d}4.html">Continue {ic("arrow",18)}</a></div></div></div>
    <p class="note">Reading patterns appear after five sessions.</p></section>
    <section id="nov" class="state">{period(d,'November')}
    <div class="empty">{empty_art}<h2>No reading yet in November</h2><p>Your first session will appear here.</p>
    <a class="primary" href="{d}3.html">Browse library {ic('arrow',20)}</a></div></section>'''

def journals(out):
    out.mkdir(exist_ok=True,parents=True)
    for d in STYLES:
        page(out,d,2,states(d)+(shelf_month() if d=='a' else blocks_month()))

if __name__=='__main__':
    journals(Path(sys.argv[1]))
