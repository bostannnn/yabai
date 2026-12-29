#!/usr/bin/env python3
"""Writes the mockups for docs/plans/BOOKORBIT_IDEAS.md: python3 docs/design/bookorbit-ideas/build.py

Static pages on ../loop.css (the current look), with the fixture covers. Proposals: nothing here is decided.
The pieces marked NEW are not in docs/design/system/ yet; a piece the owner takes goes there first.
"""
from pathlib import Path

HERE = Path(__file__).parent
COVERS = "../loop-system/screens/base/covers/"

PAGES = [
    ("index", "Map"),
    ("dashboard", "Dashboard"),
    ("journal", "Journal"),
    ("book-log", "Reading log"),
    ("highlights", "Highlights"),
    ("series", "Series, what next"),
    ("listening", "Listening"),
    ("companion", "AI, Discover"),
    ("year", "Year"),
    ("lists", "Folders, authors"),
    ("moments", "Small moments"),
]

ICONS = {
    "library": '<path d="M5 4v16M9 4v16M13 5l5 15M4 20h16"/>',
    "lists": '<path d="M9 6h11M9 12h11M9 18h11M4.5 6h.01M4.5 12h.01M4.5 18h.01"/>',
    "journal": '<path d="M4 12a8 8 0 1 0 2.6-5.9M4 5v4h4M12 8v4l3 2"/>',
    "settings": '<circle cx="12" cy="12" r="3.2"/><path d="M12 3v2.5M12 18.5V21M3 12h2.5M18.5 12H21M5.6 5.6l1.8 1.8M16.6 16.6l1.8 1.8M5.6 18.4l1.8-1.8M16.6 7.4l1.8-1.8"/>',
    "home": '<path d="M4 11l8-7 8 7v9h-5v-6H9v6H4z"/>',
    "search": '<circle cx="11" cy="11" r="6.5"/><path d="M16 16l4.5 4.5"/>',
    "filter": '<path d="M4 6h16M7 12h10M10 18h4"/>',
    "sort": '<path d="M7 4v16M4 17l3 3 3-3M17 20V4M14 7l3-3 3 3"/>',
    "more": '<path d="M5 12h.01M12 12h.01M19 12h.01"/>',
    "down": '<path d="M12 4v12M7 11l5 5 5-5M5 20h14"/>',
    "back": '<path d="M15 5l-7 7 7 7"/>',
    "fwd": '<path d="M9 5l7 7-7 7"/>',
    "edit": '<path d="M4 20h4L19 9l-4-4L4 16zM13 7l4 4"/>',
    "play": '<path d="M7 4l13 8-13 8z"/>',
    "pause": '<path d="M7 4h4v16H7zM14 4h4v16h-4z"/>',
    "note": '<path d="M5 4h14v12l-5 4H5zM14 20v-4h5"/>',
    "mark": '<path d="M7 3h10v18l-5-4-5 4z"/>',
    "speak": '<path d="M4 9v6h4l5 4V5L8 9zM16 9a4 4 0 0 1 0 6M18.5 6.5a8 8 0 0 1 0 11"/>',
    "moon": '<path d="M20 14A8 8 0 0 1 10 4a8 8 0 1 0 10 10z"/>',
    "book": '<path d="M4 5h6a2 2 0 0 1 2 2v13a2 2 0 0 0-2-2H4zM20 5h-6a2 2 0 0 0-2 2v13a2 2 0 0 1 2-2h6z"/>',
    "spark": '<path d="M12 3l2 6 6 2-6 2-2 6-2-6-6-2 6-2z"/>',
    "plus": '<path d="M12 5v14M5 12h14"/>',
    "check": '<path d="M5 12.5l4.5 4.5L19 7.5"/>',
    "star": '<path d="M12 3.5l2.6 5.4 5.9.8-4.3 4.1 1 5.8-5.2-2.8-5.2 2.8 1-5.8L3.5 9.7l5.9-.8z"/>',
    "close": '<path d="M6 6l12 12M18 6L6 18"/>',
    "head": '<path d="M4 14v-2a8 8 0 0 1 16 0v2M4 14h3v6H5a1 1 0 0 1-1-1zM20 14h-3v6h2a1 1 0 0 0 1-1z"/>',
}


def ic(name, style=""):
    return '<svg class="i" viewBox="0 0 24 24"%s>%s</svg>' % (' style="%s"' % style if style else "", ICONS[name])


def cov(n, cls="", style=""):
    return '<img class="cover %s" src="%s%d.jpg" alt=""%s>' % (cls, COVERS, n, ' style="%s"' % style if style else "")


def tone(h):
    """coverTones: the deep colour, its glow and its night, from the cover's hue."""
    return "--deep:hsl(%d 46%% 22%%);--glow:hsl(%d 60%% 40%%);--night:hsl(%d 52%% 13%%)" % (h, (h + 14) % 360, (h - 19) % 360)


NEW = '<span class="new">new</span>'
STARS = lambda s: '<span style="color:var(--highlight);letter-spacing:1px">%s</span>' % s


def dock(cur, home=False):
    items = (["home"] if home else []) + ["library", "lists", "journal", "settings"]
    return '<div class="dockwrap"><div class="dock">%s</div></div>' % "".join(
        '<span%s>%s%s</span>' % (' aria-current="page"' if i == cur else "", ic(i), i.capitalize()) for i in items)


def rail(cur):
    def it(key, label, icon=None):
        return '<span%s>%s%s</span>' % (' aria-current="page"' if key == cur else "", ic(icon or key), label)
    return ('<div class="rail">' + it("library", "Grimmory", "book") + it("x0", "BookOrbit", "book") + it("x1", "Kavita", "library") + it("x2", "Local", "down")
            + '<div class="gap"></div>' + it("lists", "Lists") + it("journal", "Journal") + it("settings", "Settings") + "</div>")


def phone(body, h=None, clock="#fff", tall=False, d="library", home=False, extra=""):
    back = '<div class="back-layer" style="%s"></div>' % tone(h) if h is not None else ""
    return ('<div class="phone%s">%s<div class="clock" style="color:%s"><span>9:41</span><i></i></div>%s%s%s%s</div>'
            % (" tall" if tall else "", back, clock, body, dock(d, home) if d and not tall else "", '<div class="fold"></div>' if tall else "", extra))


def tablet(body, h, r="library"):
    return ('<div class="tablet"><div class="back-layer" style="%s"></div><div class="clock"><span>9:41</span><i></i></div>%s%s</div>'
            % (tone(h), rail(r), body))


def fig(inner, caption, cls=""):
    return '<figure class="%s">%s<figcaption>%s</figcaption></figure>' % (cls, inner, caption)


def bars(vals, peak=None, cls=""):
    m = max(vals)
    return '<div class="bars %s">%s</div>' % (cls, "".join(
        '<i%s style="height:%d%%"></i>' % (' class="peak"' if i == peak else "", max(2, round(v * 100 / m))) for i, v in enumerate(vals)))


def week(vals):
    m = max(vals)
    return ('<div class="wk">%s</div><div class="wkd"><span>M</span><span>T</span><span>W</span><span>T</span><span>F</span><span>S</span><span>S</span></div>'
            % "".join('<i%s style="height:%d%%"></i>' % (' class="off"' if v == 0 else "", max(6, round(v * 100 / m))) for v in vals))


def page(slug, title, lead, body):
    nav = "".join('<a href="%s.html"%s>%s</a>' % (s, ' aria-current="page"' if s == slug else "", n) for s, n in PAGES)
    html = """<!doctype html>
<html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>%s · ideas from BookOrbit</title>
<link rel="stylesheet" href="../loop.css"><link rel="stylesheet" href="ideas.css"></head>
<body class="loop" data-mode="graphite"><div class="doc">
<nav class="topnav">%s<span class="modes"><button data-m="graphite">Graphite</button><button data-m="paper">Paper</button></span></nav>
<h1>%s</h1>%s
%s
</div>
<script>
const m = new URLSearchParams(location.search).get('mode') || localStorage.getItem('bo-mode') || 'graphite';
document.body.dataset.mode = m;
document.querySelectorAll('.modes button').forEach(b => b.onclick = () => { document.body.dataset.mode = b.dataset.m; localStorage.setItem('bo-mode', b.dataset.m); });
</script></body></html>
""" % (title, nav, title, lead, body)
    (HERE / (slug + ".html")).write_text(html, encoding="utf-8")


# ------------------------------------------------------------------ shared screens

def lib_top():
    return ('<div class="row" style="padding:0 16px"><span class="gbtn glass">Grimmory ▾</span><span style="display:flex;gap:8px">'
            '<span class="gbtn glass">8</span><span class="gbtn glass">%s</span><span class="gbtn glass">%s</span></span></div>' % (ic("down"), ic("more")))


def lib_front(small=False):
    return ('<div class="front"><div class="pile%s">%s%s%s</div><h2 class="bk">The Lantern Road</h2><div class="by">Oona Fitch</div>'
            '<div class="line prog"><i style="width:33%%"></i></div><div class="nums"><span>33%%</span><span>Page 225 of 684</span><span>5 h 9 min left</span></div></div>'
            % (" s" if small else "", cov(5, "l"), cov(15), cov(23, "r")))


def lib_sheet(top=18, n=3):
    grid = "".join("<div>%s<b class='bk'>%s</b></div>" % (cov(c), t) for c, t in
                   [(3, "The Salt Orchard"), (9, "A Field Guide to Fog"), (20, "How to Lose a Moon")][:n])
    return ('<div class="sheet" style="margin-top:%dpx"><div class="grab"></div><div class="row" style="padding-top:26px"><span class="h2">All titles<small>28</small></span>'
            '<span class="joined"><button>%s</button><button>%s</button><button>%s</button></span></div><div class="grid" style="grid-template-columns:repeat(3,1fr)">%s</div></div>'
            % (top, ic("search", "color:var(--highlight)"), ic("filter", "color:var(--highlight)"), ic("sort", "color:var(--highlight)"), grid))


def tab_library(under=""):
    grid = "".join("<div>%s<b class='bk'>%s</b></div>" % (cov(c), t) for c, t in [
        (3, "The Salt Orchard"), (9, "A Field Guide to Fog"), (20, "How to Lose a Moon"), (11, "The Glass Hours"),
        (17, "Brass Equator"), (30, "Nine Rooms in the Dark"), (28, "Winter Arithmetic"), (19, "The Mapmaker’s Daughter"),
        (1, "The Lantern Keepers"), (21, "Bread and Static"), (29, "The Honey Thieves"), (33, "Hollow Mountain")])
    back = ('<div class="backpane" style="width:430px">%s<div class="front" style="margin-top:14px"><div class="pile s">%s%s%s</div>'
            '<h2 class="bk" style="font-size:27px">The Lantern Road</h2><div class="by">Oona Fitch</div><div class="line prog"><i style="width:33%%"></i></div>'
            '<div class="nums"><span>33%%</span><span>Page 225 of 684</span><span>5 h 9 min left</span></div>'
            '<div style="text-align:center;margin-top:16px"><span class="btn glass" style="height:46px;padding:0 30px">Continue</span></div></div>%s</div>'
            % ('<div class="row"><span class="gbtn glass">8</span><span style="display:flex;gap:8px"><span class="gbtn glass">%s</span><span class="gbtn glass">%s</span></span></div>' % (ic("down"), ic("more")),
               cov(5, "l"), cov(15), cov(23, "r"), under))
    sheet = ('<div class="sheet side" style="left:544px"><div class="row"><span class="h2">All titles<small>28</small></span>'
             '<span class="joined"><button>%s Search</button><button>%s Filter</button><button>%s Sort</button></span></div>'
             '<div class="grid" style="grid-template-columns:repeat(4,1fr);gap:22px">%s</div></div>'
             % (ic("search", "color:var(--highlight)"), ic("filter", "color:var(--highlight)"), ic("sort", "color:var(--highlight)"), grid))
    return tablet(back + sheet, 262)


def journal_head(view, period="December", size=26):
    seg = "".join('<span%s>%s</span>' % (' aria-current="true"' if v == view else "", v) for v in ["Overview", "Days", "Books"])
    return ('<div class="row"><span class="t-period" style="font-size:%dpx">%s <span class="muted" style="font-weight:600">%s</span></span>'
            '<span style="display:flex;gap:8px"><span class="round">%s</span><span class="round" style="opacity:.45">%s</span></span></div>'
            '<div class="seg" style="margin-top:14px">%s</div>' % (size, period, "" if period == "2026" else "2026", ic("back"), ic("fwd"), seg))


HOURS = [38, 52, 84, 6, 2, 2, 3, 4, 3, 5, 4, 14, 22, 9, 3, 2, 3, 24, 20, 30, 6, 4, 46, 62]


def jc_hours(says=True):
    return ('<section class="jc hours"><div class="row"><div><h3>Reading time</h3><div class="sum">18<small>h</small> 3<small>m</small></div></div>'
            '<span class="small" style="text-align:right">98 min per<br>reading day</span></div>%s%s<div class="axis"><span>00</span><span>06</span><span>12</span><span>18</span><span>24</span></div>'
            '<footer><span>Peak · 02:00–03:00</span><b>217 min</b></footer></section>'
            % ('<div class="says">Two thirds of it after ten in the evening. %s</div>' % NEW if says else "", bars(HOURS, 2)))


def jc_goal():
    return ('<section class="jc done"><div class="row"><div><h3>2026 goal %s</h3><div class="sum">21<small>of 24 books</small></div></div>'
            '<span class="ring" style="--v:.875;--ringbg:#1b2f66;--ringfg:#fff;color:#b7ccff"><b>88%%</b></span></div>'
            '<div class="says">Three to go in three days: 22 is likely. Last year 17.</div>'
            '<footer><span>Kept on the server</span><span>Change</span></footer></section>' % NEW)


def jc_days():
    cells = ""
    read = {1: 2, 2: 2, 3: 2, 4: 2, 5: 3, 6: 3, 7: 2, 9: 1, 10: 2, 13: 2, 26: 2, 27: 3, 28: 2, 29: 3}
    for d in range(1, 32):
        v = read.get(d, 0)
        bg = ["#ffffff14", "#6ff3dc55", "#6ff3dc99", "#6ff3dcdd"][v]
        cells += '<i style="height:34px;border-radius:10px;display:grid;place-items:center;font:700 12px Manrope;font-style:normal;background:%s;color:%s">%d</i>' % (bg, "#062b28" if v > 1 else "#ffffffc0", d)
    return ('<section class="jc days"><div class="row"><div class="sum">14<small>days read</small></div></div>'
            '<div style="display:grid;grid-template-columns:repeat(7,1fr);gap:5px;margin-top:14px"><i></i>%s</div>'
            '<footer><span>In a row now %s</span><b>4 days · best 12</b></footer></section>' % (cells, NEW))


def jc_rhythm():
    import math
    rows = ""
    for r, d in enumerate("MTWTFSS"):
        rows += "<b>%s</b>" % d
        for hcol in range(24):
            base = HOURS[hcol] / 84
            v = base * (1.25 if r >= 5 else .8) * (.55 + .45 * abs(math.sin(r * 2.1 + hcol * 1.7)))
            a = min(1, v * 1.25)
            rows += '<i style="background:rgb(255 192 216 / %.2f)"></i>' % (a if a > .07 else .06)
    return ('<section class="jc daily"><h3>Your rhythm %s</h3><div class="sum" style="font-size:34px;letter-spacing:-.05em">Saturday nights</div>'
            '<div class="heat">%s</div><div class="axis" style="padding-left:18px"><span>00</span><span>06</span><span>12</span><span>18</span><span>24</span></div>'
            '<div class="says">You almost never read on weekday mornings.</div></section>' % (NEW, rows))


def jc_sittings():
    rows = "".join('<div><span>%s</span><em><i style="width:%d%%"></i></em><span>%d</span></div>' % (l, w, n) for l, w, n in
                   [("Under 15 min", 38, 9), ("15–30 min", 100, 24), ("30–60 min", 58, 14), ("Over an hour", 21, 5)])
    return ('<section class="jc most"><h3>Sittings %s</h3><div class="sum">22<small>min, a typical one</small></div><div class="bkt">%s</div>'
            '<div class="says">52 sittings. The longest: 2 h 40 on Sunday the 27th.</div></section>' % (NEW, rows))


def jc_stop():
    return ('<section class="jc rated"><h3>Where books stop %s</h3><div class="sum">4<small>put down this year</small></div>%s'
            '<div class="axis even"><span>0–25%%</span><span>25–50</span><span>50–75</span><span>75–99</span></div>'
            '<div class="says">Three of four before a quarter: you decide fast.</div></section>' % (NEW, bars([3, 1, 0.05, 0.05], cls="gold")))


def sit(t, c, title, sub, dur, comic=False):
    return ('<div class="sit"><time>%s</time>%s<div><b%s>%s</b><span class="small">%s</span></div><span class="r">%s</span></div>'
            % (t, cov(c, "comic" if comic else ""), ' class="c"' if comic else "", title, sub, dur))


def days_list():
    return (
        '<div class="dayh">Today, Tuesday 29<span>1 h 52 min</span></div>'
        + sit("23:10", 15, "The Lantern Road", "31% to 34% · this phone", "41 min")
        + sit("13:05", 26, "Star Courier #3", "Pages 1 to 24 · finished", "18 min", True)
        + '<div class="mark">%s Finished Star Courier #3 · %s</div>' % (ic("check", "color:var(--positive)"), STARS("★★★★"))
        + sit("08:20", 15, "The Lantern Road", "27% to 31% · tablet", "53 min")
        + '<div class="dayh">Monday 28<span>46 min</span></div>'
        + sit("22:40", 15, "The Lantern Road", "24% to 27% · this phone", "38 min")
        + sit("19:02", 9, "A Field Guide to Fog", "Opened briefly", "8 min")
        + '<div class="dayh">Sunday 27<span>2 h 40 min</span></div>'
        + sit("14:15", 15, "The Lantern Road", "8% to 24% · tablet", "2 h 40")
        + '<div class="mark">%s Started The Lantern Road</div>' % ic("book")
        + '<div class="gapline">12 days without reading</div>'
        + '<div class="dayh">Sunday 13<span>1 h 5 min</span></div>'
        + sit("21:30", 1, "The Lantern Keepers", "88% to 100% · 2nd read", "1 h 5")
        + '<div class="mark">%s Finished The Lantern Keepers · 2nd read · %s</div>' % (ic("check", "color:var(--positive)"), STARS("★★★★★")))


def brow(c, title, sub, right, state="", comic=False):
    return ('<div class="lrow">%s<div class="t"><b class="%s">%s</b><span class="small">%s</span></div><div class="r">%s%s</div></div>'
            % (cov(c, "comic" if comic else "", "width:40px"), "" if comic else "bk", title, sub, right, state))


def books_list():
    return (
        '<div class="chips" style="margin-top:14px"><span class="chip" aria-current="true">This year</span><span class="chip">Reading 3</span><span class="chip">Finished 21</span><span class="chip">Put down 4</span></div>'
        '<div class="h2" style="margin-top:22px">Reading<small>3</small></div>'
        + brow(15, "The Lantern Road", "34% · 6 h 12 so far · since 27 Dec", "5 h 9 left")
        + brow(9, "A Field Guide to Fog", "12% · last opened 28 Dec", "3 h left")
        + brow(8, "Quiet Engines", "41% · last opened 6 Dec", "", '<span class="state warm">Stalled 23 days</span>')
        + '<div class="h2" style="margin-top:22px">Finished<small>21</small></div>'
        + brow(26, "Star Courier #3", "29 Dec · one sitting · 18 min", STARS("★★★★"), comic=True)
        + brow(1, "The Lantern Keepers", "2nd read · 4 to 13 Dec · 7 h 20", STARS("★★★★★"))
        + brow(3, "The Salt Orchard", "21 Nov to 2 Dec · 5 h 44", STARS("★★★½"))
        + brow(20, "How to Lose a Moon", "Finished 9 Nov · date only", "Rate")
        + '<div class="h2" style="margin-top:22px">Put down<small>4</small></div>'
        + brow(14, "Orchard of Bones", "Stopped at 18% · 11 Oct", "", '<span class="state">Not finished</span>'))


# ------------------------------------------------------------------ pages

def build_index():
    cards = [
        ("dashboard", "Dashboard: four ways, one of them none", "The pile on the colour already says what you read. What is missing is a few figures and what comes next.", "My pick: figures on the colour + a Now card in the Journal. No Home."),
        ("journal", "One Journal, three views", "Overview (the lit cards, with five new ones), Days (BookOrbit's Timeline), Books (its History and nightstand).", "Take. This is how statistics, My Reading and Timeline live together."),
        ("book-log", "A book's reading log", "Every read of one book: dates, time, sittings, pace, stars. Not finished, Read again, change a date.", "Take. It is also where a wrong record gets fixed."),
        ("highlights", "Highlights, notes, a Notebook", "Colours and a note in the reader, a book's marks, and all of them in one folder in Lists.", "Take the sync and the Notebook; the reader part is already planned."),
        ("series", "Series and what to read next", "A ladder of volumes: read, next, missing. A What next sheet with a reason for each pick.", "Take the ladder. What next is small and can wait."),
        ("listening", "Listening and read aloud", "An audiobook player, a mini player over the dock, switching between reading and listening.", "Later, and only if audiobooks move to BookOrbit. Large."),
        ("companion", "AI help, Discover, requests", "Who is this, a recap without spoilers, missing volumes, asking the server for a book.", "Recap: maybe. Discover and requests: no, they belong on the server."),
        ("year", "Year in review, on this day", "The year as a few cards to swipe, and what you read on this day in earlier years.", "Cheap once the Journal has the data. Nice in January."),
        ("lists", "Folders that fill themselves, authors", "Want to read, a filter kept as a folder, an author’s page.", "Take the two folders. Author page: maybe."),
        ("moments", "Small moments", "The last page of a book, a line as a picture, panel by panel, a word, widgets.", "Take the last page. Widgets when there is time. Panels: no."),
    ]
    body = '<div class="cards">%s</div>' % "".join('<a href="%s.html"><b>%s</b><span>%s</span><em>%s</em></a>' % c for c in cards)
    body += ('<div class="verdict"><h3>How to read these</h3><ul>'
             '<li>Each page shows a phone and a landscape tablet. <b>Graphite / Paper</b> is the switch at the top right.</li>'
             '<li>Everything is drawn with <b>../loop.css</b>: the book’s colour behind, the sheet in front, books lying on each other. The reader page itself is still Loop 1.0, as the system says.</li>'
             '<li>A piece marked %s is not in the design system yet. If you take it, it goes into <b>docs/design/system/</b> first.</li>'
             '<li>All books and numbers are the fixture ones, not your library.</li></ul></div>' % NEW)
    page("index", "Ideas from BookOrbit, drawn in Loop",
         '<p>Second round, 29 December 2026. The findings and the order to build in are in <b>docs/plans/BOOKORBIT_IDEAS.md</b>. Nothing here is decided.</p>', body)


def build_dashboard():
    figs = ('<div class="figs glass"><div><b>1 h 52</b><span>today</span></div><div><b>4 days</b><span>in a row</span></div><div><b>21 / 24</b><span>2026 goal</span></div></div>')
    a = phone('<div class="on-colour" style="padding-top:56px">%s%s</div>%s' % (lib_top(), lib_front(), lib_sheet(26)), 262)
    b = phone('<div class="on-colour" style="padding-top:56px">%s%s%s</div>%s' % (lib_top(), lib_front(), figs, lib_sheet(18, 3)), 262)
    home_cards = (
        '<div class="grab"></div><div class="h2" style="padding-top:28px">This week %s</div>'
        '<div class="panel" style="margin-top:10px"><div class="row"><div><b style="font:800 30px Manrope;letter-spacing:-.05em">5 h 18</b><div class="small">4 days in a row · best 12</div></div>'
        '<span class="ring" style="--v:.875;color:var(--action);--ringbg:var(--soft)"><b>21</b></span></div>%s</div>'
        '<div class="h2" style="margin-top:22px">Next %s</div>'
        '<div class="panel" style="margin-top:10px;padding:6px 20px">%s%s</div>'
        '<div class="h2" style="margin-top:22px">A line you marked %s</div>'
        '<div class="panel" style="margin-top:10px"><p class="quote">The fog does not hide the hill; it only asks you to remember it.</p><div class="qmeta">A Field Guide to Fog · 3 March</div></div>'
        '<div class="h2" style="margin-top:22px">Time to read %s</div><div class="chips" style="margin-top:10px"><span class="chip">15 min</span><span class="chip">30 min</span><span class="chip">1 h</span><span class="chip">2 h</span></div>'
        % (NEW, week([53, 46, 0, 0, 22, 85, 112]), NEW,
           brow(16, "The Last Lantern", "Next in the series you are reading", "9 h"),
           brow(26, "Star Courier #4", "Next issue · 20 min", "", comic=True), NEW, NEW))
    c = phone('<div class="on-colour" style="padding-top:56px"><div class="row" style="padding:0 16px"><span class="gbtn glass">Tuesday 29 December</span></div>'
              '<div style="display:flex;gap:16px;align-items:center;padding:18px 20px 0">%s<div style="flex:1"><div class="bk" style="font-size:25px;line-height:1.05">The Lantern Road</div>'
              '<div class="small">33%% · 5 h 9 min left</div><div class="line" style="margin-top:10px"><i style="width:33%%"></i></div>'
              '<span class="btn glass" style="height:38px;margin-top:12px">Continue</span></div></div></div>'
              '<div class="sheet" style="margin-top:22px">%s</div>' % (cov(15, "", "width:96px"), home_cards), 262, tall=True, d="home", home=True)
    now = ('<section class="jc done" style="margin-top:16px"><h3>Now %s</h3><div class="row" style="margin-top:8px"><div><div class="sum" style="font-size:40px">5<small>h</small> 18<small>m this week</small></div>'
           '<div class="says">4 days in a row · 21 of 24 for the year</div></div></div>%s'
           '<footer><span>Next: The Last Lantern</span><span>What next ›</span></footer></section>' % (NEW, week([53, 46, 0, 0, 22, 85, 112])))
    d = phone('<div class="sheet full">%s%s%s</div>' % (journal_head("Overview"), now, jc_hours(False)), clock="var(--fg)", d="journal")
    under = ('<div class="gcard glass" style="margin:22px 30px 0"><div class="row"><div><div class="small">This week</div><b style="font:800 24px Manrope;letter-spacing:-.05em">5 h 18</b></div>'
             '<div style="text-align:right"><div class="small">4 days in a row</div><b style="font:800 15px Manrope">21 of 24 for 2026</b></div></div>%s'
             '<div class="row" style="margin-top:12px;padding-top:11px;border-top:1px solid #ffffff2e;font:700 13px Manrope"><span>Next: The Last Lantern</span><span>What next ›</span></div></div>'
             % week([53, 46, 0, 0, 22, 85, 112]))
    body = ('<div class="cap">Phone · four ways</div><div class="frames">%s%s%s%s</div>'
            % (fig(a, "<b>A. Nothing new.</b> The Library as it ships. The pile is the dashboard: what you read and how far. No figures, no goal, no hint what comes after this book."),
               fig(b, "<b>B. On the colour.</b> One glass strip under the progress line: today, days in a row, the goal. A touch opens the Journal. The sheet starts 60 lower; nothing else moves."),
               fig(c, "<b>C. A Home of its own.</b> A fifth place in the dock. The book on the colour; week, next, a marked line and Time to read on the sheet. It says again what the Library and the Journal say."),
               fig(d, "<b>D. In the Journal.</b> The Journal opens with a Now card: this week, the row, the goal, what is next. No new place, but it is one tap from the Library.")))
    body += ('<div class="cap">Tablet · B, where the colour has room</div><div class="frames">%s</div>'
             % fig(tab_library(under), "<b>B on the tablet.</b> Today there is empty colour under Continue. A glass card fits there: the week, the row, the goal and what is next. The grid is untouched.", "tabletwrap"))
    body += ('<div class="verdict"><h3>What I would do</h3><ul>'
             '<li><b>B and D together, no Home.</b> BookOrbit’s dashboard is a page of shelves (Continue reading, Recently added, Your series). Loop took shelves out on purpose; a Home would bring them back as a fifth place.</li>'
             '<li><b>Or A:</b> if the strip feels like noise on the colour, keep the Library clean and let only the Journal carry the figures (D).</li>'
             '<li><b>Data:</b> the week and the row are counted on the device from sittings, as the Journal counts today. Only the goal is new: one number per year, kept on BookOrbit; Grimmory has no place for it. With both servers side by side the figures count reading on all of them.</li>'
             '<li><b>Not drawn on purpose:</b> achievements, challenges, confetti. They are closed to other apps and they are not Loop.</li></ul></div>')
    page("dashboard", "Dashboard", '<p>BookOrbit opens on a dashboard of fourteen cards. Does yabai need one? Four answers, drawn on the Library as it ships.</p>', body)


def build_journal():
    over = phone('<div class="sheet full">%s%s%s%s%s%s%s</div>' % (journal_head("Overview"), jc_hours(), jc_goal(), jc_days(), jc_rhythm(), jc_sittings(), jc_stop()),
                 clock="var(--fg)", d="journal", tall=True)
    days = phone('<div class="sheet full">%s%s</div>' % (journal_head("Days"), days_list()), clock="var(--fg)", d="journal", tall=True)
    books = phone('<div class="sheet full">%s%s</div>' % (journal_head("Books", "2026"), books_list()), clock="var(--fg)", d="journal", tall=True)
    tab = tablet('<div class="sheet side" style="left:88px"><div class="row"><span class="t-period">December <span class="muted" style="font-weight:600">2026</span></span>'
                 '<span style="display:flex;gap:10px;align-items:center"><span class="seg" style="width:330px"><span aria-current="true">Overview</span><span>Days</span><span>Books</span></span>'
                 '<span class="round">%s</span><span class="round" style="opacity:.45">%s</span></span></div>'
                 '<div style="display:grid;grid-template-columns:1fr 1fr 1fr;gap:18px;align-items:start"><div>%s%s</div><div>%s%s</div><div>%s%s</div></div></div>'
                 % (ic("back"), ic("fwd"), jc_hours(), jc_sittings(), jc_goal(), jc_days(), jc_rhythm(), jc_stop()), 262, "journal")
    tab2 = tablet('<div class="sheet side" style="left:88px"><div class="row"><span class="t-period">December <span class="muted" style="font-weight:600">2026</span></span>'
                  '<span class="seg" style="width:330px"><span>Overview</span><span aria-current="true">Days</span><span>Books</span></span></div>'
                  '<div class="cols2" style="gap:44px;margin-top:4px"><div>%s</div><div>%s%s</div></div></div>'
                  % (days_list(), jc_days(), '<div class="small" style="margin-top:14px">On the tablet the month stays beside the days: touch a day in the calendar and the list jumps to it.</div>'), 262, "journal")
    body = ('<div class="cap">Phone · the three views</div><div class="frames">%s%s%s</div>'
            % (fig(over, "<b>Overview.</b> The lit cards you have, plus five: the goal, days in a row (a line in Days read), your rhythm, sittings, where books stop. Each new card ends in one plain sentence, BookOrbit’s best habit."),
               fig(days, "<b>Days.</b> BookOrbit’s Timeline. Each day with its sittings: when, which book, from where to where, on which device, how long. Gaps, a book opened briefly, started and finished marks. A sitting opens the book’s log."),
               fig(books, "<b>Books.</b> BookOrbit’s History and nightstand in one list: what you read now and what stalled, what you finished (which read, how long, stars), what you put down. A row opens the book’s log.")))
    body += ('<div class="cap">Tablet</div><div class="frames">%s%s</div>'
             % (fig(tab, "<b>Overview.</b> Three columns of cards where the phone has one.", "tabletwrap"),
                fig(tab2, "<b>Days.</b> The list on the left, the month on the right.", "tabletwrap")))
    body += ('<div class="verdict"><h3>How statistics, My Reading and the Timeline live together</h3><ul>'
             '<li>BookOrbit has four pages for one subject: Statistics, My Reading, Timeline, History. In yabai they are <b>one place, the Journal, with one switch</b>. The period arrows work in all three views.</li>'
             '<li><b>Overview</b> answers “how much and when”, <b>Days</b> “what did I do on that day”, <b>Books</b> “what happened to each book”. All three lead to the same <b>reading log</b> of one book.</li>'
             '<li><b>Data:</b> all of it comes from sittings and reads the server already gives (tried by track A with a key). yabai keeps counting on the device, so Grimmory gets the same views; only the goal and “put down” need BookOrbit.</li>'
             '<li><b>Left out:</b> hours by genre, device and format split, reading against listening. They need tidy metadata or audiobooks; cheap to add later as cards.</li></ul></div>')
    page("journal", "One Journal, three views", '<p>Your choice: the Journal keeps its lit cards and gains two views. Pieces marked new are the proposal; the rest is the Journal as it ships.</p>', body)


def log_body(edge=True):
    curve = ('<svg viewBox="0 0 340 86" style="width:100%;margin-top:14px;display:block"><path d="M0 84H340" stroke="var(--hair)"/>'
             '<path d="M2 82 L40 70 L58 70 L90 52 L120 50 L122 50 L200 50 L230 34 L262 30 L300 12 L338 4" fill="none" stroke="var(--action)" stroke-width="2.5" stroke-linecap="round" stroke-linejoin="round"/>'
             '<path d="M122 50 L200 50" stroke="var(--highlight)" stroke-width="2.5" stroke-dasharray="2 5" stroke-linecap="round"/><circle cx="338" cy="4" r="4" fill="var(--action)"/></svg>'
             '<div class="row small"><span>27 Dec</span><span style="color:var(--highlight)">no reading</span><span>today · 34%</span></div>')
    srows = "".join('<div class="srow"><span><b>%s</b> · %s</span><span>%s</span><span><b>%s</b></span>%s</div>' % (a, b, c, d2, ic("edit", "width:15px;height:15px;opacity:.6"))
                    for a, b, c, d2 in [("Today", "23:10", "31% to 34%", "41 min"), ("Today", "08:20", "27% to 31%", "53 min"), ("Mon 28", "22:40", "24% to 27%", "38 min"), ("Sun 27", "14:15", "8% to 24%", "2 h 40")])
    return ('<div style="display:flex;gap:14px;align-items:center">%s<div style="flex:1"><div class="bk" style="font-size:23px;line-height:1.05">The Lantern Road</div>'
            '<div class="small">Oona Fitch</div><span class="state act" style="margin-top:6px">Reading · 2nd read</span></div><span class="round">%s</span></div>'
            '<div class="facts"><div><b>6 h 12</b>so far</div><div><b>11</b>sittings</div><div><b>38 p/h</b>pace</div><div><b>5 h 9</b>left</div></div>%s'
            '<div class="t-section" style="margin-top:20px;font-size:17px">Reads</div>'
            '<div class="readbox now"><div class="row"><b>2nd read</b><span class="state act">Reading</span></div><div class="small">Since 27 December · 34%% · 6 h 12</div></div>'
            '<div class="readbox"><div class="row"><b>1st read</b>%s</div><div class="small">3 to 19 March 2025 · finished · 9 h 12 · 14 sittings</div></div>'
            '<div class="t-section" style="margin-top:20px;font-size:17px">Sittings<span class="muted" style="font-weight:650;font-size:14px;margin-left:6px">11</span></div><div style="margin-top:4px">%s</div>'
            '<div style="display:flex;gap:6px;margin-top:14px"><span class="btn main" style="height:40px;padding:0 14px;font-size:13px">Finished</span><span class="btn" style="height:40px;padding:0 14px;font-size:13px">Not finished</span><span class="btn" style="height:40px;padding:0 14px;font-size:13px">%s Sitting</span></div>'
            % (cov(15, "", "width:58px"), ic("close"), curve, STARS("★★★★½"), srows, ic("plus")))


def edit_body():
    return ('<div class="grab" style="top:0;margin-bottom:18px"></div><div class="row"><span class="t-panel">1st read</span><span class="round">%s</span></div>'
            '<div class="small" style="margin-top:2px">The Lantern Road</div>'
            '<div style="margin-top:14px"><div class="field"><span>Started</span><b>3 March 2025</b></div><div class="field"><span>Finished</span><b>19 March 2025</b></div>'
            '<div class="field"><span>Rating</span>%s</div></div>'
            '<div class="t-caption" style="margin-top:14px">How it ended</div><div class="seg" style="margin-top:8px"><span aria-current="true">Finished</span><span>Skimmed</span><span>Not finished</span></div>'
            '<div class="row" style="margin-top:22px"><span style="color:var(--danger);font:700 14px Manrope">Remove this read</span><span class="btn main">Save</span></div>'
            '<div class="small" style="margin-top:14px">Saved to the server; the Journal and your other devices follow.</div>' % (ic("close"), STARS("★★★★½")))


def details_behind():
    return ('<div class="on-colour" style="padding:60px 20px 0;text-align:center">%s<div class="bk" style="font-size:30px;margin-top:16px">The Lantern Road</div><div class="small">Oona Fitch</div></div>'
            % cov(15, "", "width:150px;margin:0 auto"))


def build_book_log():
    p1 = phone(details_behind() + '<div class="scrim"></div><div class="panel-sheet edge" style="top:64px;padding-top:22px">%s</div>' % log_body(), 262, d=None)
    p2 = phone(details_behind() + '<div class="scrim"></div><div class="panel-sheet edge">%s</div>' % edit_body(), 262, d=None)
    ask = ('<div class="grab" style="top:0;margin-bottom:18px"></div><span class="t-panel">Did you finish these?</span>'
           '<div class="small" style="margin-top:4px">The server says finished, but there is no reading behind it. Usually a book marked read by mistake, or read elsewhere.</div>'
           '<div style="margin-top:10px">%s%s%s</div><div class="row" style="margin-top:14px"><span class="btn">Ask later</span><span class="btn main">Keep all as finished</span></div>'
           % tuple('<div class="lrow">%s<div class="t"><b class="bk">%s</b><span class="small">%s</span></div><span class="chip">No</span><span class="chip" aria-current="true">Yes</span></div>' % (cov(c, "", "width:38px"), t, s)
                   for c, t, s in [(20, "How to Lose a Moon", "9 Nov · date only"), (27, "A Short History of Doors", "14 Apr · date only"), (31, "Letters to a Lighthouse", "14 Apr · date only")]))
    p3 = phone('<div class="sheet full">%s%s</div><div class="scrim"></div><div class="panel-sheet edge">%s</div>' % (journal_head("Books", "2026"), books_list(), ask), clock="var(--fg)", d=None)
    t = tablet('<div class="backpane" style="width:760px;display:flex;gap:34px;align-items:flex-start;padding-top:60px;padding-left:40px">%s<div><div class="bk" style="font-size:44px;line-height:1">The Lantern Road</div>'
               '<div style="font:600 17px Manrope;margin-top:8px">Oona Fitch · Lantern, book 2</div><div class="line" style="margin-top:22px;width:360px"><i style="width:34%%"></i></div>'
               '<div class="small" style="margin-top:8px">34%% · Page 232 of 684 · 5 h 9 min left</div><div style="display:flex;gap:10px;margin-top:22px"><span class="btn glass">Continue</span><span class="btn glass">Reading log</span></div></div></div>'
               '<div class="panel-sheet edge">%s</div>' % (cov(15, "", "width:230px"), log_body()), 262)
    body = ('<div class="cap">Phone</div><div class="frames">%s%s%s</div>'
            % (fig(p1, "<b>The log.</b> A sheet from the edge over the book’s details. Time, sittings, pace, time left; how the reading went (the flat stretch is the twelve days off); every read of the book; every sitting."),
               fig(p2, "<b>Changing a read.</b> Dates, stars and how it ended, per read. This is where “finished by mistake” becomes Not finished, and a second reading gets its own stars."),
               fig(p3, "<b>Did you finish these?</b> yabai’s own addition: reads the server calls finished with no sitting behind them, asked once, from the Books view.")))
    body += '<div class="cap">Tablet</div><div class="frames">%s</div>' % fig(t, "<b>The log beside the book.</b> The same sheet at the right edge, one width (AppSideSheet). It opens from the book’s details, from a row in Books and from a sitting in Days.", "tabletwrap")
    body += ('<div class="verdict"><h3>Why this one first</h3><ul>'
             '<li>It is the only place that <b>fixes</b> the record: Not finished, Read again, a wrong date, a doubled sitting. Your BookOrbit already shows doubled sittings and April finishes with a date only.</li>'
             '<li><b>Server:</b> BookOrbit keeps reads as attempts with their own dates, outcome and half stars; list, add, change, merge and remove are open to a key (code; listing tried by track A). Grimmory has one finish date per book: there the log shows one read and the sittings.</li>'
             '<li><b>Rule of the house:</b> every change here is written to the server, so a new device shows the same log.</li></ul></div>')
    page("book-log", "A book’s reading log", '<p>BookOrbit has a Reading Log tab on every book. yabai shows a book’s sittings nowhere and cannot say “I did not finish this”.</p>', body)


QUOTES = [("", "The fog does not hide the hill; it only asks you to remember it.", "A Field Guide to Fog · ch. 2 · 3 March", ""),
          ("b", "A road is a promise somebody else made, and you keep it with your feet.", "The Lantern Road · ch. 4 · today", "The whole book in one line?"),
          ("g", "She counted the lamps the way other people count their money.", "The Lantern Road · ch. 3 · yesterday", "")]


def quote(q):
    return ('<div style="padding:14px 0;border-top:1px solid var(--hair)"><p class="quote %s">%s</p>%s<div class="qmeta">%s</div></div>'
            % (q[0], q[1], '<div class="qnote">%s %s</div>' % (ic("note", "width:14px;height:14px;vertical-align:-2px"), q[3]) if q[3] else "", q[2]))


def reader_page(sel=True, now=False):
    return ('<div class="page"><p>The road out of Harrow was older than the town, and it showed. <mark class="g">She counted the lamps the way other people count their money</mark>, '
            'and by the ninth she knew that someone had been here before her.</p><p>%s Maren said nothing. The keeper’s glass was still warm.</p>'
            '<p>“You will want the north gate,” the old man said, “and you will want it before the bell.” He did not look up from the wick.</p><p>Beyond the wall the marsh was already taking the light.</p></div>'
            % ('<mark class="%s">A road is a promise somebody else made, and you keep it with your feet.</mark>' % ("sel" if sel else "now" if now else "b")))


def build_highlights():
    pop = ('<div class="pop" style="left:22px;right:22px;top:318px;justify-content:space-between"><span style="display:flex;gap:8px">'
           '<i class="dot" style="background:#ffd66e"></i><i class="dot" style="background:#8fd6ff;outline:2px solid var(--fg);outline-offset:2px"></i><i class="dot" style="background:#9fe6a0"></i><i class="dot" style="background:#ffabce"></i></span>'
           '<span style="display:flex;gap:14px;align-items:center">%s Note<span>Copy</span>%s</span></div>' % (ic("note"), ic("speak")))
    p1 = phone(reader_page() + '<div class="rbar"><span>%s</span><span>The Lantern Road</span><span style="display:flex;gap:12px">%s%s</span></div>%s' % (ic("back"), ic("mark"), ic("more"), pop), d=None, clock="var(--fg)")
    marks = ('<div class="grab" style="top:0;margin-bottom:18px"></div><div class="row"><span class="t-panel">Marks</span><span class="round">%s</span></div>'
             '<div class="seg" style="margin-top:12px"><span aria-current="true">Highlights 14</span><span>Notes 3</span><span>Bookmarks 2</span></div><div style="margin-top:6px">%s%s</div>'
             '<div class="row" style="margin-top:6px"><span class="small">Kept on the server</span><span class="btn">Export</span></div>' % (ic("close"), quote(QUOTES[1]), quote(QUOTES[2])))
    p2 = phone(reader_page(False) + '<div class="scrim"></div><div class="panel-sheet edge">%s</div>' % marks, d=None, clock="var(--fg)")
    nb_sheet = ('<div class="grab"></div><div class="row" style="padding-top:26px"><span class="h2">Notebook<small>61</small></span><span class="joined"><button>%s</button><button>%s</button></span></div>'
                '<div class="chips" style="margin-top:14px"><span class="chip" aria-current="true">All</span><span class="chip">Highlights</span><span class="chip">Notes</span><span class="chip">Bookmarks</span></div>'
                '<div class="panel" style="margin-top:16px"><div class="t-caption">From a year ago today %s</div><p class="quote" style="margin-top:8px">%s</p><div class="qmeta">%s</div></div>'
                '<div class="h2" style="margin-top:22px;font-size:17px">The Lantern Road<small>14</small></div>%s%s</div>'
                % (ic("search", "color:var(--highlight)"), ic("filter", "color:var(--highlight)"), NEW, QUOTES[0][1], "A Field Guide to Fog · 29 December 2025", quote(QUOTES[1]), quote(QUOTES[2])))
    nb_back = ('<div class="on-colour" style="padding:56px 16px 0"><div class="row"><span class="gbtn glass">%s Lists</span><span class="gbtn glass">%s</span></div>'
               '<div style="display:flex;align-items:flex-end;gap:14px;margin-top:16px"><div style="position:relative;width:96px;height:112px">%s%s%s</div>'
               '<div><div class="t-title" style="font-size:26px;line-height:30px">Notebook</div><div class="small">61 marks in 9 books · fills itself</div></div></div></div>'
               % (ic("back"), ic("more"), cov(9, "", "position:absolute;width:62px;left:34px;top:6px;rotate:7deg"), cov(1, "", "position:absolute;width:62px;left:17px;top:3px;rotate:2deg"), cov(15, "", "position:absolute;width:66px;left:0;top:0;rotate:-4deg")))
    p3 = phone(nb_back + '<div class="sheet" style="margin-top:18px">%s' % nb_sheet, 38, d="lists")
    t = tablet('<div class="backpane" style="width:380px;padding-top:26px">%s</div><div class="sheet side" style="left:468px">%s'
               % (nb_back.replace('class="on-colour" style="padding:56px 16px 0"', 'style="padding:0"'),
                  nb_sheet.replace('<div class="grab"></div>', "").replace("padding-top:26px", "")), 38, "lists")
    body = ('<div class="cap">Phone</div><div class="frames">%s%s%s</div>'
            % (fig(p1, "<b>In the reader.</b> Select, pick a colour, add a note. Four colours, the last one stays chosen. The page itself is the Loop 1.0 reader, unchanged."),
               fig(p2, "<b>A book’s marks.</b> A sheet from the edge: highlights, notes, bookmarks of this book. A touch jumps to the place."),
               fig(p3, "<b>The Notebook.</b> A folder in Lists that fills itself, like Finished: every mark from every book, with one line from a year ago on top. On the colour: the pile of the books it comes from.")))
    body += '<div class="cap">Tablet</div><div class="frames">%s</div>' % fig(t, "<b>The Notebook on the tablet.</b> The folder on the colour, its marks on the side sheet.", "tabletwrap")
    body += ('<div class="verdict"><h3>What is new here, and what is not</h3><ul>'
             '<li>Highlights, notes and bookmarks in the reader are already in <b>READER_FEATURES_PLAN.md</b>. From BookOrbit come three things: <b>they live on the server</b>, <b>colours</b>, and <b>one Notebook across all books</b>.</li>'
             '<li><b>Server:</b> BookOrbit stores a highlight with its place for EPUB and PDF, a note on a comic page, and bookmarks for EPUB and PDF (tried by track A with a key; a comic page bookmark is refused). Grimmory: to be checked by the plan’s owner.</li>'
             '<li><b>Not taken:</b> the daily review of ten, starring, bulk restyle, Readwise. The line “from a year ago” is the one piece of it worth having.</li>'
             '<li>Your BookOrbit has no highlights yet, so this page is drawn from its code and docs, not from a live look.</li></ul></div>')
    page("highlights", "Highlights, notes and a Notebook", '<p>BookOrbit keeps every highlight, note and bookmark on the server and shows them in one place. yabai would write them from the reader and rebuild them on a new device.</p>', body)


def build_series():
    ladder = "".join('<span class="%s">%s</span>' % (c, n) for n, c in [(1, "read"), (2, "read"), (3, "read"), (4, "now"), (5, ""), (6, "miss"), (7, ""), (8, "")])
    rows = (brow(26, "Star Courier #4", "24 pages · 38% read", "12 min left", comic=True) + brow(6, "Star Courier #5", "26 pages", "20 min", comic=True)
            + '<div class="lrow"><span style="width:40px;aspect-ratio:2/3;border-radius:2px;outline:1.5px dashed var(--hair);outline-offset:-2px"></span><div class="t"><b>Star Courier #6</b><span class="small">Not in your library</span></div><span class="state">Missing</span></div>'
            + brow(25, "Star Courier #7", "22 pages", "18 min", comic=True))
    sheet = ('<div class="grab"></div><div class="row" style="padding-top:26px"><span class="h2">8 issues<small>3 read · 1 missing</small></span></div><div class="ladder">%s</div>'
             '<div class="small" style="margin-top:10px">Read · <span style="color:var(--action)">now</span> · not yet · missing %s</div><div style="margin-top:8px">%s</div>' % (ladder, NEW, rows))
    back = ('<div class="on-colour" style="padding:56px 16px 0"><div class="row"><span class="gbtn glass">%s</span><span class="gbtn glass">%s</span></div>'
            '<div class="pile s" style="height:236px;margin-top:10px">%s%s%s</div><div style="text-align:center"><div class="t-title" style="font-size:26px;line-height:30px">Star Courier</div>'
            '<div class="small">M. Aster · about 1 h 50 left in the series</div><span class="read-pill" style="margin-top:14px">%s Read #4</span></div></div>'
            % (ic("back"), ic("more"), cov(25, "l comic"), cov(26, "comic"), cov(6, "r comic"), ic("play", "fill:currentColor;stroke:none")))
    p1 = phone(back + '<div class="sheet" style="margin-top:20px">%s</div>' % sheet, 205, d="library")
    nxt = ('<div class="grab" style="top:0;margin-bottom:18px"></div><div class="row"><span class="t-panel">What next?</span><span class="round">%s</span></div>'
           '<div class="chips" style="margin-top:12px"><span class="chip" aria-current="true">Any time</span><span class="chip">15 min</span><span class="chip">1 h</span><span class="chip">An evening</span></div>'
           '<div style="margin-top:8px">%s%s%s</div><div class="row" style="margin-top:14px"><span class="small">Three picks, each with its reason. No shelf.</span><span class="btn">Three more</span></div>'
           % (ic("close"),
              brow(16, "The Last Lantern", "Next in a series you are reading", "9 h"),
              brow(26, "Star Courier #4", "You are in the middle of it", "12 min", comic=True),
              brow(21, "Bread and Static", "Waiting since March · your shortest unread", "3 h")))
    p2 = phone('<div class="on-colour" style="padding-top:56px">%s%s</div><div class="scrim"></div><div class="panel-sheet edge">%s</div>' % (lib_top(), lib_front(), nxt), 262, d=None)
    t = tablet('<div class="backpane" style="width:400px">%s</div><div class="sheet side" style="left:488px">%s</div>'
               % (back.replace('class="on-colour" style="padding:56px 16px 0"', 'style="padding:0"'), sheet.replace('<div class="grab"></div>', "").replace("padding-top:26px", "")), 205)
    body = ('<div class="cap">Phone</div><div class="frames">%s%s</div>'
            % (fig(p1, "<b>A series, with its ladder.</b> The stack on the colour and Read, as today. New on the sheet: one square per volume (read, now, not yet, missing) and the time left in the whole series."),
               fig(p2, "<b>What next?</b> A sheet from the Library’s ··· or from the last page of a book. Three picks with a reason each, narrowed by the time you have. BookOrbit’s Pick for me and Time to read in one.")))
    body += '<div class="cap">Tablet</div><div class="frames">%s</div>' % fig(t, "<b>The series on the tablet.</b> Stack and Read on the colour, ladder and issues on the side sheet.", "tabletwrap")
    body += ('<div class="verdict"><h3>Verdict</h3><ul>'
             '<li><b>The ladder: take.</b> Read state yabai has; “missing” needs the volume numbers, which both servers give. BookOrbit also knows the full length of a series from its metadata; not checked whether a key may read that.</li>'
             '<li><b>What next: small, can wait.</b> Counted on the device from what yabai knows (series order, length, date added, your pace). It needs page counts; most of your comics have none on BookOrbit, so comics would be picked by issue order only.</li></ul></div>')
    page("series", "Series and what to read next", '<p>BookOrbit shows a series as a bar of volumes with the missing ones marked, and offers one book to start now with a reason.</p>', body)


def build_listening():
    player = ('<div class="on-colour" style="padding:56px 24px 0"><div class="row"><span class="gbtn glass">%s</span><span class="gbtn glass">%s</span></div>'
              '<img class="cover" src="%s31.jpg" style="width:250px;aspect-ratio:1;border-radius:8px;margin:26px auto 0;box-shadow:0 26px 50px rgb(0 0 0/.5)" alt="">'
              '<div class="bk" style="font-size:28px;text-align:center;margin-top:24px;line-height:1.05">Letters to a Lighthouse</div><div class="small" style="text-align:center">Chapter 7 · read by Ada Lorne</div>'
              '<div class="scrub" style="margin-top:26px"><i style="width:42%%"></i></div><div class="row small" style="margin-top:10px"><span>14:02</span><span>3 h 40 left in the book</span><span>−19:21</span></div>'
              '<div class="ctl"><span class="gbtn glass">−15</span><span class="big">%s</span><span class="gbtn glass">+30</span></div>'
              '<div class="row" style="margin-top:26px"><span class="gbtn glass">1.2×</span><span class="gbtn glass">%s 20 min</span><span class="gbtn glass">%s Read from here</span></div></div>'
              % (ic("back"), ic("more"), COVERS, ic("pause"), ic("moon"), ic("book")))
    p1 = phone(player, 12, d=None)
    mini = ('<div class="dockwrap" style="bottom:90px"><div class="mini">%s<div style="flex:1;min-width:0"><b style="font:700 13.5px Manrope">Letters to a Lighthouse</b>'
            '<span class="small" style="display:block">Ch. 7 · 3 h 40 left</span></div><span class="round" style="background:none">%s</span></div></div>'
            % ('<img class="cover" src="%s31.jpg" alt="">' % COVERS, ic("pause", "fill:currentColor;stroke:none")))
    p2 = phone('<div class="on-colour" style="padding-top:56px">%s%s</div>%s' % (lib_top(), lib_front(), lib_sheet(26)), 262, extra=mini)
    p3 = phone(reader_page(False, True) + '<div class="rbar"><span>%s</span><span>The Lantern Road</span><span>%s</span></div>'
               '<div class="rbar low" style="height:56px;border-radius:28px"><span>1.1×</span><span style="display:flex;gap:22px;align-items:center">%s%s%s</span><span>%s</span></div>'
               % (ic("back"), ic("more"), ic("back"), ic("pause", "fill:currentColor;stroke:none;width:26px;height:26px"), ic("fwd"), ic("moon")), d=None, clock="var(--fg)")
    t = tablet('<div class="backpane" style="width:1140px;display:flex;gap:60px;align-items:center;padding:40px 60px">'
               '<img class="cover" src="%s31.jpg" style="width:380px;aspect-ratio:1;border-radius:8px;box-shadow:0 26px 50px rgb(0 0 0/.5)" alt="">'
               '<div style="flex:1"><div class="bk" style="font-size:46px;line-height:1">Letters to a Lighthouse</div><div style="font:600 17px Manrope;margin-top:8px">Chapter 7 · read by Ada Lorne</div>'
               '<div class="scrub" style="margin-top:40px"><i style="width:42%%"></i></div><div class="row small" style="margin-top:12px"><span>14:02</span><span>3 h 40 left in the book</span><span>−19:21</span></div>'
               '<div class="ctl" style="justify-content:flex-start"><span class="gbtn glass">−15</span><span class="big">%s</span><span class="gbtn glass">+30</span><span class="gbtn glass" style="width:auto;padding:0 16px">1.2×</span>'
               '<span class="gbtn glass" style="width:auto;padding:0 16px">%s 20 min</span></div></div></div>' % (COVERS, ic("pause"), ic("moon")), 12)
    body = ('<div class="cap">Phone</div><div class="frames">%s%s%s</div>'
            % (fig(p1, "<b>The player.</b> The audiobook’s colour fills the screen, as a book’s does. Speed, a sleep timer, and Read from here when the same book is also an EPUB."),
               fig(p2, "<b>While you browse.</b> A small player over the dock. The pile stays the book you read with your eyes."),
               fig(p3, "<b>Read aloud.</b> The device’s voice reads the page and the sentence is marked. Already in the reader plan; from BookOrbit only the idea that listening counts as a sitting.")))
    body += '<div class="cap">Tablet</div><div class="frames">%s</div>' % fig(t, "<b>The player on the tablet.</b> Everything on the colour; no sheet until you open chapters.", "tabletwrap")
    body += ('<div class="verdict"><h3>Verdict: later, and only on purpose</h3><ul>'
             '<li>yabai plays no audio today. An audiobook player is the largest piece on this map: background playback, lock screen, downloads, CarPlay and Android Auto questions, on both apps.</li>'
             '<li>It is worth it only if your audiobooks live on BookOrbit. Not checked: whether its audio and read-along routes are open to a key.</li>'
             '<li><b>Read aloud</b> stays where it is, in READER_FEATURES_PLAN.md; nothing to add but counting its time as reading.</li></ul></div>')
    page("listening", "Listening and read aloud", '<p>BookOrbit plays audiobooks, follows the text while it plays, and reads any book aloud.</p>', body)


def build_companion():
    who = ('<div class="grab" style="top:0;margin-bottom:18px"></div><div class="row"><span class="t-panel">Who is Maren?</span><span class="round">%s</span></div>'
           '<span class="state ok" style="margin-top:6px">Only what you have read · to page 232</span>'
           '<p style="margin:14px 0 0;font-size:15px;line-height:1.5">A lamplighter’s apprentice from Harrow. She left with the keeper’s glass in chapter 2 and has not said why. The old man at the north gate seems to know her mother.</p>'
           '<div class="chips" style="margin-top:14px"><span class="chip">Where did I meet her?</span><span class="chip">Who is the old man?</span></div>'
           '<div class="small" style="margin-top:14px">%s Written by the server’s AI. It can be wrong.</div>' % (ic("close"), ic("spark", "width:14px;height:14px;vertical-align:-2px")))
    p1 = phone(reader_page(False) + '<div class="scrim"></div><div class="panel-sheet edge">%s</div>' % who, d=None, clock="var(--fg)")
    recap = ('<div class="grab" style="top:0;margin-bottom:18px"></div><span class="t-caption">You last read this 23 days ago</span><div class="t-panel" style="margin-top:2px">Where you were</div>'
             '<ul style="margin:12px 0 0;padding-left:18px;font-size:15px;line-height:1.5"><li>Maren reached Harrow’s north gate before the bell.</li><li>The keeper’s glass is still warm: someone lit the lamps ahead of her.</li><li>The old man would not look at her.</li></ul>'
             '<div class="row" style="margin-top:18px"><span class="btn">Skip</span><span class="btn main">Continue at page 232</span></div>'
             '<div class="small" style="margin-top:12px">%s Shown only after two weeks away. Nothing beyond your page.</div>' % ic("spark", "width:14px;height:14px;vertical-align:-2px"))
    p2 = phone(details_behind() + '<div class="scrim"></div><div class="panel-sheet edge">%s</div>' % recap, 262, d=None)
    disc = ('<div class="grab"></div><div class="h2" style="padding-top:28px">Missing from your series<small>3</small></div>'
            + '<div class="lrow">%s<div class="t"><b>Star Courier #6</b><span class="small">Between two issues you have</span></div><span class="btn" style="height:36px">Ask</span></div>' % '<span style="width:40px;aspect-ratio:2/3;border-radius:2px;outline:1.5px dashed var(--hair);outline-offset:-2px"></span>'
            + '<div class="lrow">%s<div class="t"><b class="bk">The Lantern Gate</b><span class="small">Lantern, book 4 · out since May</span></div><span class="state act">Asked</span></div>' % '<span style="width:40px;aspect-ratio:2/3;border-radius:2px 5px 5px 2px;outline:1.5px dashed var(--hair);outline-offset:-2px"></span>'
            + '<div class="h2" style="margin-top:24px">Arrived<small>1</small></div>' + brow(33, "Hollow Mountain", "You asked on 12 December", "", '<span class="state ok">In the library</span>'))
    p3 = phone('<div class="on-colour" style="padding:56px 16px 0"><div class="row"><span class="gbtn glass">%s Lists</span></div><div class="t-title" style="font-size:26px;line-height:30px;margin-top:18px">Wanted</div>'
               '<div class="small">What your library lacks, and what you asked for</div></div><div class="sheet" style="margin-top:22px;min-height:640px">%s</div>' % (ic("back"), disc), 150, d="lists")
    t = tablet('<div class="backpane" style="width:1100px"></div><div class="sheet side" style="left:88px;padding:0"><div style="position:relative;height:100%%">%s</div></div><div class="scrim" style="left:88px;top:30px;border-radius:28px 0 0 0"></div><div class="panel-sheet edge">%s</div>'
               % (reader_page(False).replace('class="page"', 'class="page" style="padding:70px 470px 0 90px;font-size:20px"'), who), 262)
    body = ('<div class="cap">Phone</div><div class="frames">%s%s%s</div>'
            % (fig(p1, "<b>Who is this?</b> Hold a name in the reader. The answer stops at your page. The strongest of BookOrbit’s AI pieces, and the only one I would want while reading."),
               fig(p2, "<b>Where you were.</b> Three lines when you come back to a book after weeks. Fits Loop: one sheet, one action."),
               fig(p3, "<b>Wanted.</b> BookOrbit’s Discover and requests as one folder in Lists: the gaps in your series, what you asked the server for, what arrived.")))
    body += '<div class="cap">Tablet</div><div class="frames">%s</div>' % fig(t, "<b>Who is this, on the tablet.</b> The sheet at the right edge; the page stays readable beside it.", "tabletwrap")
    body += ('<div class="verdict"><h3>Verdict</h3><ul>'
             '<li><b>Who is this / Where you were: maybe, last.</b> They work only if the server has an AI model set up, and only on BookOrbit. Not checked: whether those routes are open to a key, and whether your server has a model set up.</li>'
             '<li><b>Wanted: no.</b> (A plain <b>Want to read</b> folder in Lists, filled from the server’s status, is the small useful part.) Asking for books and suggestions from outside catalogues are the server’s job and need its admin side. The one useful part, “missing from a series”, is already on the series page.</li>'
             '<li><b>Not drawn:</b> the map of characters, the question box, achievements, challenges, Reading DNA. Either closed to other apps or far from what yabai is.</li></ul></div>')
    page("companion", "AI help, Discover, requests", '<p>BookOrbit answers questions about a book without spoilers, suggests what your library lacks and lets you ask for it.</p>', body)


def build_year():
    def story(h, on, inner):
        steps = '<div class="steps">%s</div>' % "".join('<i%s></i>' % (' class="on"' if i <= on else "") for i in range(5))
        return phone(steps + '<div class="ycard">%s</div>' % inner, h, d=None)
    wall = "".join(cov(n) for n in [1, 3, 5, 9, 11, 15, 17, 19, 20, 21, 23, 26, 27, 28, 29, 30, 31, 33])
    s1 = story(262, 0, '<h2>Your 2026</h2><div class="big">21</div><p>books and 143 comics.<br>Four more than last year.</p><div class="wall">%s</div>' % wall)
    s2 = story(330, 2, '<h2>214 hours</h2><p>Nine days of your year, most of it after ten in the evening.</p>%s<div class="axis even"><span>J</span><span>F</span><span>M</span><span>A</span><span>M</span><span>J</span><span>J</span><span>A</span><span>S</span><span>O</span><span>N</span><span>D</span></div>'
               '<p style="margin-top:22px">August was the month: 41 hours, 6 books.</p>' % bars([12, 9, 21, 16, 11, 8, 19, 41, 22, 14, 23, 18], 7).replace("height:96px", "height:150px"))
    s3 = story(20, 4, '<h2>The one you read twice</h2><div style="margin:26px auto 0;width:190px">%s</div><div class="bk" style="font-size:32px;text-align:center;margin-top:22px">The Lantern Keepers</div>'
               '<p style="text-align:center">March and December · ★★★★★ both times</p><div style="margin-top:auto;display:flex;gap:10px;justify-content:center"><span class="btn glass">Save as a picture</span><span class="btn glass">Open the year</span></div>' % cov(1, "", "width:190px"))
    otd = ('<section class="jc rated" style="margin-top:16px"><h3>On this day %s</h3><div style="display:flex;gap:14px;align-items:center;margin-top:12px">%s<div><div class="bk" style="font-size:22px;line-height:1.05">The Salt Orchard</div>'
           '<div class="says" style="margin-top:4px">Two years ago you finished it, in one sitting of 3 h 10.</div></div></div></section>' % (NEW, cov(3, "", "width:58px")))
    yr = ('<section class="jc hours" style="margin-top:14px"><h3>2026 in review %s</h3><div class="sum">21<small>books · 214 h</small></div><div class="says">Ready from 1 January. Five cards to swipe.</div><footer><span>Your year</span><span>Open ›</span></footer></section>' % NEW)
    p4 = phone('<div class="sheet full">%s%s%s%s</div>' % (journal_head("Overview", "2026"), yr, otd, jc_hours(False)), clock="var(--fg)", d="journal")
    t = tablet('<div class="backpane" style="width:1140px;padding:60px 70px;display:grid;grid-template-columns:1fr 1.1fr;gap:70px;align-items:center"><div><h2 style="font:800 60px/1 Manrope;letter-spacing:-.06em;margin:0">Your 2026</h2>'
               '<div style="font:800 170px/.9 Manrope;letter-spacing:-.07em;margin-top:20px">21</div><p style="font:650 21px/1.35 Manrope;color:#ffffffd9">books and 143 comics.<br>Four more than last year.</p></div>'
               '<div class="wall" style="gap:12px;margin:0">%s</div></div>' % wall, 262, "journal")
    body = ('<div class="cap">Phone</div><div class="frames">%s%s%s%s</div>'
            % (fig(s1, "<b>Card 1.</b> The year on the colour of the book you spent most time with. Covers lie as a wall."),
               fig(s2, "<b>Card 3.</b> Hours by month, one sentence under it."),
               fig(s3, "<b>Card 5.</b> One book singled out, then Save as a picture."),
               fig(p4, "<b>Where it lives.</b> In the Journal’s year, as the first card from January; On this day sits under it on days that have one.")))
    body += '<div class="cap">Tablet</div><div class="frames">%s</div>' % fig(t, "<b>Card 1 on the tablet.</b> All of it on the colour.", "tabletwrap")
    body += ('<div class="verdict"><h3>Verdict: cheap, after the Journal views</h3><ul>'
             '<li>BookOrbit’s own year review is closed to other apps. yabai does not need it: the Journal already counts a year, and these cards are that year told in five steps.</li>'
             '<li>Worth doing only once the record is clean (the reading log), or the year will repeat the doubtful finishes.</li></ul></div>')
    page("year", "Year in review, on this day", '<p>BookOrbit closes the year with a story of cards and reminds you what you read on this day.</p>', body)


def fan(a, b, c):
    return ('<span style="position:relative;width:62px;height:58px;flex:none">%s%s%s</span>'
            % (cov(c, "", "position:absolute;width:32px;left:28px;top:6px;rotate:8deg"), cov(b, "", "position:absolute;width:32px;left:15px;top:3px;rotate:2deg"),
               cov(a, "", "position:absolute;width:34px;left:0;top:0;rotate:-5deg")))


def folder(covers, name, sub, n, new=False):
    return ('<div class="lrow">%s<div class="t"><b>%s%s</b><span class="small">%s</span></div><div class="r muted">%s</div></div>'
            % (fan(*covers), name, " " + NEW if new else "", sub, n))


def build_lists():
    folders = (folder((1, 3, 26), "Finished", "Fills itself", 21)
               + folder((16, 21, 28), "Want to read", "Fills itself · the server’s mark", 12, True)
               + folder((9, 15, 1), "Notebook", "Fills itself · your marks", 61, True)
               + folder((13, 18, 7), "Short and unread", "Rule: unread · under 200 pages", 9, True)
               + folder((5, 17, 23), "Favourites", "Yours · 15 titles", 15)
               + folder((6, 25, 12), "Comics for the train", "Yours · 8 titles", 8))
    lists_sheet = ('<div class="grab"></div><div class="row" style="padding-top:26px"><span class="h2">Folders<small>6</small></span><span class="round">%s</span></div><div style="margin-top:6px">%s</div>' % (ic("plus"), folders))
    p1 = phone('<div class="on-colour" style="padding:56px 16px 0"><div class="t-title" style="font-size:26px;line-height:30px;margin-top:6px">Lists</div>'
               '<div class="small">Three of them fill themselves</div></div><div class="sheet" style="margin-top:20px;min-height:700px">%s</div>' % lists_sheet, 262, d="lists")
    def grp(label, chips):
        return '<div class="t-caption" style="margin-top:16px">%s</div><div class="chips" style="margin-top:8px">%s</div>' % (
            label, "".join('<span class="chip"%s>%s</span>' % (' aria-current="true"' if on else "", t) for t, on in chips))
    filt = ('<div class="grab" style="top:0;margin-bottom:18px"></div><div class="row"><span class="t-panel">Filters</span><span class="round">%s</span></div>%s%s%s'
            '<div class="row" style="margin-top:22px"><span class="btn">%s Keep as a folder %s</span><span class="btn main">Show 9</span></div>'
            '<div class="small" style="margin-top:12px">A kept filter is a folder in Lists that fills itself. It lives on the device; a server’s own smart list shows as a folder too, read only.</div>'
            % (ic("close"), grp("State", [("Unread", 1), ("Reading", 0), ("Finished", 0)]), grp("Length", [("Under 200 pages", 1), ("200 to 400", 0), ("Longer", 0)]),
               grp("Format", [("EPUB", 1), ("PDF", 0), ("Comics", 0)]), ic("plus"), NEW))
    p2 = phone('<div class="on-colour" style="padding-top:56px">%s%s</div>%s<div class="scrim"></div><div class="panel-sheet edge">%s</div>' % (lib_top(), lib_front(), lib_sheet(26), filt), 262, d=None)
    a_back = ('<div class="on-colour" style="padding:56px 16px 0"><div class="row"><span class="gbtn glass">%s</span><span class="gbtn glass">%s</span></div>'
              '<div class="pile s" style="height:236px;margin-top:10px">%s%s%s</div><div style="text-align:center"><div class="t-title" style="font-size:26px;line-height:30px">Oona Fitch</div>'
              '<div class="small">1 of 3 read · 14 h left to read them all</div></div></div>' % (ic("back"), ic("more"), cov(1, "l"), cov(15), cov(16, "r")))
    a_sheet = ('<div class="grab"></div><div class="row" style="padding-top:26px"><span class="h2">3 books<small>Lantern, in order</small></span></div><div style="margin-top:6px">%s%s%s</div>'
               '<div class="h2" style="margin-top:22px;font-size:17px">Read this author again?</div><div class="small" style="margin-top:4px">You gave both reads of the first book five stars.</div>'
               % (brow(1, "The Lantern Keepers", "Read twice · last in December", STARS("★★★★★")),
                  brow(15, "The Lantern Road", "34% · 5 h 9 left", "", '<span class="state act">Reading</span>'),
                  brow(16, "The Last Lantern", "Unread · about 9 h", "", '<span class="state">Next</span>')))
    p3 = phone(a_back + '<div class="sheet" style="margin-top:18px;min-height:420px">%s</div>' % a_sheet, 262)
    t = tablet('<div class="backpane" style="width:400px">%s</div><div class="sheet side" style="left:488px">%s</div>'
               % ('<div class="t-title" style="margin-top:12px">Lists</div><div class="small">Three of them fill themselves</div>'
                  '<div style="position:relative;height:300px;margin-top:40px">%s%s%s</div>' % (cov(16, "", "position:absolute;width:150px;left:150px;top:30px;rotate:8deg"), cov(21, "", "position:absolute;width:150px;left:90px;top:14px;rotate:2deg"), cov(28, "", "position:absolute;width:156px;left:30px;top:0;rotate:-5deg")),
                  lists_sheet.replace('<div class="grab"></div>', "").replace("padding-top:26px", "")), 262, "lists")
    body = ('<div class="cap">Phone</div><div class="frames">%s%s%s</div>'
            % (fig(p1, "<b>Folders that fill themselves.</b> Finished exists. New beside it: Want to read (the mark the server keeps), the Notebook, and any filter you kept. Their look in the drawer is the Lists drawer’s; only the rows are drawn here."),
               fig(p2, "<b>Keep a filter as a folder.</b> BookOrbit’s smart collections, reduced to one button in the Filters sheet yabai already has."),
               fig(p3, "<b>An author.</b> From a book’s details. The pile on the colour, what is read and what is left, in series order. BookOrbit’s “15 unread of 16” as a page.")))
    body += '<div class="cap">Tablet</div><div class="frames">%s</div>' % fig(t, "<b>Lists on the tablet.</b> The open folder’s pile on the colour, the folders on the side sheet.", "tabletwrap")
    body += ('<div class="verdict"><h3>Verdict</h3><ul>'
             '<li><b>Want to read: take.</b> BookOrbit keeps it as a status of the book (code); to check on Grimmory. It keeps the server’s order.</li>'
             '<li><b>A kept filter: take, small.</b> No server needed. BookOrbit’s own smart lists were read in its docs only; whether a key may list them is not checked.</li>'
             '<li><b>Author page: maybe.</b> Cheap for books, and it gives “what else by her” a place. Useless for comics, where the series is the unit.</li></ul></div>')
    page("lists", "Folders that fill themselves, and authors", '<p>From BookOrbit’s Want to read mark, its smart collections and its Your authors card.</p>', body)


def build_moments():
    fin = ('<div class="on-colour" style="padding:70px 24px 0;text-align:center">%s<div class="small" style="margin-top:22px;letter-spacing:.08em;text-transform:uppercase">Finished</div>'
           '<div class="bk" style="font-size:32px;line-height:1.05;margin-top:4px">The Lantern Road</div><div class="small" style="margin-top:6px">9 days · 11 h 21 · 19 sittings · your 22nd this year</div>'
           '<div style="font-size:34px;letter-spacing:8px;margin-top:22px;color:#ffffff66"><span style="color:#fff">★★★★</span>★</div><div class="small">Touch to rate</div>'
           '<div style="display:flex;flex-direction:column;gap:10px;margin-top:28px"><span class="btn glass" style="height:52px">%s Next: The Last Lantern</span>'
           '<div style="display:flex;gap:10px"><span class="btn glass" style="flex:1">Add a note</span><span class="btn glass" style="flex:1">Not finished</span></div></div></div>'
           % (cov(15, "", "width:170px;margin:0 auto"), ic("book")))
    p1 = phone(fin, 262, d=None)
    card = ('<div class="on-colour" style="padding:64px 20px 0"><div class="row"><span class="gbtn glass">%s</span><span class="small">A picture of this line</span></div>'
            '<div style="margin-top:22px;border-radius:28px;padding:34px 26px 26px;background:radial-gradient(ellipse 90%% 80%% at 90%% 0,hsl(52 60%% 40%%),transparent),hsl(38 46%% 22%%);box-shadow:0 26px 50px rgb(0 0 0/.45),inset 0 1px 0 #ffffff3d">'
            '<div class="bk" style="font-size:29px;line-height:1.22">The fog does not hide the hill; it only asks you to remember it.</div>'
            '<div style="display:flex;gap:12px;align-items:center;margin-top:28px">%s<div><div style="font:700 14px Manrope">A Field Guide to Fog</div><div class="small">Mae Blake</div></div></div></div>'
            '<div class="chips" style="margin-top:22px;justify-content:center"><span class="chip" aria-current="true" style="background:#ffffff26;color:#fff;box-shadow:none">Book’s colour</span><span class="chip" style="background:#ffffff14;color:#fff">Paper</span><span class="chip" style="background:#ffffff14;color:#fff">Graphite</span></div>'
            '<div style="display:flex;gap:10px;margin-top:22px"><span class="btn glass" style="flex:1">Save</span><span class="btn glass" style="flex:1">Share</span></div></div>' % (ic("close"), cov(9, "", "width:38px")))
    p2 = phone(card, 38, d=None)
    def pan(x, y, w, h, hue, on=False):
        return '<i style="position:absolute;left:%dpx;top:%dpx;width:%dpx;height:%dpx;border-radius:3px;background:linear-gradient(140deg,hsl(%d 45%% %d%%),hsl(%d 50%% %d%%));%s"></i>' % (
            x, y, w, h, hue, 46 if on else 20, hue + 30, 26 if on else 11, "box-shadow:0 0 0 2px #fff,0 18px 40px #000;z-index:2;scale:1.12" if on else "opacity:.55")
    comic = ('<div style="position:absolute;inset:0;background:#08090a"></div><div style="position:absolute;left:24px;top:110px;width:342px;height:520px">%s%s%s%s%s</div>'
             '<div class="rbar"><span>%s</span><span>Star Courier #4</span><span>%s</span></div>'
             '<div class="rbar low"><span>Panel 2 of 5</span><span style="display:flex;gap:6px">%s</span><span>Page 9 of 24</span></div>'
             % (pan(0, 0, 342, 150, 210), pan(0, 160, 200, 190, 20, True), pan(210, 160, 132, 190, 280), pan(0, 360, 130, 160, 150), pan(140, 360, 202, 160, 330),
                ic("back"), ic("more"), "".join('<i style="width:6px;height:6px;border-radius:3px;background:currentColor;opacity:%s"></i>' % (1 if i == 1 else .3) for i in range(5))))
    p3 = phone(comic, d=None, clock="#fff")
    word = ('<div class="pop" style="left:22px;right:22px;top:452px;display:block;padding:16px 18px"><div class="row"><b class="bk" style="font-size:22px">wick</b><span class="small">noun</span></div>'
            '<div style="font:520 14px/1.45 Manrope;margin-top:6px">The cord in a lamp or candle that draws the oil or wax up to the flame.</div>'
            '<div class="row" style="margin-top:12px"><span class="small">From the dictionary on this device</span><span class="chip" aria-current="true">%s Keep %s</span></div></div>' % (ic("mark", "width:14px;height:14px;vertical-align:-2px"), NEW))
    p4 = phone(reader_page(False).replace("from the wick.", '<mark class="sel">from the wick.</mark>') + '<div class="rbar"><span>%s</span><span>The Lantern Road</span><span>%s</span></div>%s' % (ic("back"), ic("more"), word), d=None, clock="var(--fg)")
    w1 = ('<div style="border-radius:26px;padding:16px;color:#fff;display:flex;gap:14px;align-items:center;background:radial-gradient(ellipse 90%% 80%% at 90%% 0,hsl(276 60%% 40%%),transparent),hsl(262 46%% 22%%);box-shadow:0 10px 24px rgb(0 0 0/.3)">%s'
          '<div style="flex:1"><div class="bk" style="font-size:21px;line-height:1.05">The Lantern Road</div><div class="small" style="color:#ffffffc8">34%% · 5 h 9 min left</div><div class="line" style="margin-top:10px"><i style="width:34%%"></i></div></div></div>' % cov(15, "", "width:62px"))
    w2 = ('<div style="display:grid;grid-template-columns:1fr 1fr;gap:14px;margin-top:14px"><div class="jc done" style="margin:0;padding:16px;border-radius:26px"><h3>This week</h3><div class="sum" style="font-size:30px">5 h 18</div>%s</div>'
          '<div class="jc days" style="margin:0;padding:16px;border-radius:26px"><h3>In a row</h3><div class="sum" style="font-size:30px">4<small>days</small></div><div class="says">21 of 24 for 2026</div></div></div>' % week([53, 46, 0, 0, 22, 85, 112]))
    apps = "".join('<i style="aspect-ratio:1;border-radius:16px;background:#ffffff1f;display:block"></i>' for _ in range(8))
    p5 = ('<div class="phone" style="background:linear-gradient(160deg,#2b3350,#141722 60%%,#3a2a3f)"><div class="clock" style="color:#fff"><span>9:41</span><i></i></div>'
          '<div style="padding:70px 22px 0">%s%s<div style="display:grid;grid-template-columns:repeat(4,1fr);gap:22px;margin-top:26px;padding:0 6px">%s</div></div></div>' % (w1, w2, apps))
    t = tablet('<div class="backpane" style="width:1140px;display:flex;gap:70px;align-items:center;padding:40px 80px">%s<div style="flex:1"><div class="small" style="letter-spacing:.08em;text-transform:uppercase">Finished</div>'
               '<div class="bk" style="font-size:50px;line-height:1">The Lantern Road</div><div style="font:600 17px Manrope;margin-top:10px">9 days · 11 h 21 · 19 sittings · your 22nd this year</div>'
               '<div style="font-size:40px;letter-spacing:10px;margin-top:26px;color:#ffffff66"><span style="color:#fff">★★★★</span>★</div>'
               '<div style="display:flex;gap:10px;margin-top:30px"><span class="btn glass" style="height:52px">%s Next: The Last Lantern</span><span class="btn glass" style="height:52px">Add a note</span><span class="btn glass" style="height:52px">Not finished</span></div></div></div>'
               % (cov(15, "", "width:300px"), ic("book")), 262)
    body = ('<div class="cap">Phone</div><div class="frames">%s%s%s%s%s</div>'
            % (fig(p1, "<b>The last page.</b> When the server’s rule says finished: how long it took, stars, the next book, and Not finished for when it was not. BookOrbit throws confetti here; this is the calm version."),
               fig(p2, "<b>A line as a picture.</b> From a highlight’s menu or the Notebook. The card is the book’s colour, the line in Crimson Pro."),
               fig(p3, "<b>Panel by panel.</b> A comic read one panel at a time on a phone; the page dims behind. BookOrbit has it. The comic reader’s bars are still Loop 1.0."),
               fig(p4, "<b>A word.</b> Hold a word for its meaning; Keep puts it in the Notebook. BookOrbit serves dictionaries and a word review."),
               fig(p5, "<b>Home-screen widgets.</b> The book on its colour, the week, the row. Not a yabai screen: the phone’s own.")))
    body += '<div class="cap">Tablet</div><div class="frames">%s</div>' % fig(t, "<b>The last page on the tablet.</b> All of it on the colour.", "tabletwrap")
    body += ('<div class="verdict"><h3>Verdict</h3><ul>'
             '<li><b>The last page: take, with the reading log.</b> It is where stars and “not finished” are asked at the right moment, and it needs nothing the log does not need.</li>'
             '<li><b>A line as a picture: small, after highlights.</b> Drawn on the device.</li>'
             '<li><b>Widgets: small, either time.</b> They read what the app already holds. Two separate pieces of work, Android and iPhone.</li>'
             '<li><b>A word: maybe.</b> Android and iOS both have a system dictionary; BookOrbit’s own dictionaries were read in its docs only, not tried.</li>'
             '<li><b>Panel by panel: not recommended now.</b> Finding panels is the hard part; BookOrbit does it on the server and whether a key may fetch panels is not checked. Large, and a tablet does not need it.</li></ul></div>')
    page("moments", "Small moments", '<p>Smaller things BookOrbit does around reading: finishing a book, sharing a line, comics on a phone, a word, widgets. The last three were read in its docs, not seen live.</p>', body)


if __name__ == "__main__":
    for f in (build_index, build_dashboard, build_journal, build_book_log, build_highlights, build_series, build_listening, build_companion, build_year, build_lists, build_moments):
        f()
    print("wrote", ", ".join(s + ".html" for s, _ in PAGES))
