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
    "quote": '<path d="M5 17v-4a5 5 0 0 1 5-5M5 17h4v-4H5M14 17v-4a5 5 0 0 1 5-5M14 17h4v-4h-4"/>',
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


def tag(kind, more=""):
    return '<span class="tag %s">%s%s</span>' % (kind, {"built": "Built", "nb": "Not built", "prop": "Proposed"}[kind], more)


BUILT, NB, PROP = tag("built"), tag("nb"), tag("prop")
LEGEND = ('<p class="legend">%s on Android, on the branch <b>screens/4-highlights</b>: not merged, not on your tablet yet, drawn here from the emulator screenshots. '
          '%s was in the mockups and is still only a drawing. %s is new on 29 December.</p>' % (BUILT, NB, PROP))


def sfig(kind, inner, caption, cls=""):
    return '<figure class="%s st-%s"><div class="stamp">%s</div>%s<figcaption>%s</figcaption></figure>' % (cls, kind, tag(kind), inner, caption)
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


def switch(items, cur, w=None):
    return '<span class="sw"%s>%s</span>' % (' style="width:%dpx"' % w if w else "",
                                             "".join('<span%s>%s</span>' % (' aria-current="true"' if v == cur else "", v) for v in items))


def journal_head(view, period="December", size=26, books=False, alltime=False):
    """The Journal's header as built: the period and its arrows, then Overview / Days and Month / Year side by side.
    books=True draws the planned third view; three labels do not fit beside Month / Year, so the switches take a line each."""
    views = ["Overview", "Days"] + (["Books"] if books else [])
    return ('<div class="row"><span class="t-period" style="font-size:%dpx">%s <span class="muted" style="font-weight:600">%s</span></span>'
            '<span style="display:flex;gap:8px"><span class="round">%s</span><span class="round" style="opacity:.45">%s</span></span></div>'
            '<div class="sws%s">%s%s</div>' % (size, period, "" if period in ("2026", "All time") else "2026", ic("back"), ic("fwd"),
                                               " stack" if books else "", switch(views, view),
                                               switch(["Month", "Year"] + (["All"] if alltime else []), {"2026": "Year", "All time": "All"}.get(period, "Month"))))


HOURS = [16, 2, 0, 0, 0, 0, 0, 0, 5, 3, 0, 4, 0, 5, 9, 8, 7, 0, 0, 3, 0, 62, 18, 19]


def jc_hours(says=True):
    return ('<section class="jc hours"><div class="row"><div><h3>Reading time</h3><div class="sum">15<small>h</small> 56<small>m</small></div></div>'
            '<span class="small" style="text-align:right">About 1 h 3 min<br>on a day you read</span></div>'
            '<div class="row" style="margin-top:14px;font:740 14px Manrope"><span>By hour</span><span>Details ›</span></div>%s'
            '<div class="axis"><span>00</span><span>06</span><span>12</span><span>18</span><span>24</span></div>'
            '<footer><span>Peak · 21:00–22:00</span><b>5 h 11 min</b></footer>%s</section>'
            % (bars(HOURS, 21), '<div class="says">Most of your reading was between 21:00 and 00:00.</div>' if says else ""))


def jc_goal():
    return ('<section class="jc done"><div class="row"><div><h3>2026 goal %s</h3><div class="sum">21<small>of 24 books</small></div></div>'
            '<span class="ring" style="--v:.875;--ringbg:#1b2f66;--ringfg:#fff;color:#b7ccff"><b>88%%</b></span></div>'
            '<div class="says">Three to go in three days: 22 is likely. Last year 17.</div>'
            '<footer><span>Kept on the server</span><span>Change</span></footer></section>' % NB)


def jc_days():
    cells = ""
    read = {1: 3, 2: 2, 3: 3, 5: 2, 6: 2, 7: 3, 8: 2, 9: 2, 10: 2, 11: 2, 12: 2, 13: 4, 27: 3, 28: 2, 29: 4}
    for d in range(1, 32):
        v = read.get(d, 0)
        bg = ["#ffffff14", "#6ff3dc55", "#2a9c94", "#6ff3dcdd", "#ffcf99"][v]
        cells += ('<i style="height:34px;border-radius:10px;display:grid;place-items:center;font:700 12px Manrope;font-style:normal;background:%s;color:%s%s">%d</i>'
                  % (bg, "#062b28" if v > 2 else "#ffffffd0", ";outline:2px solid #fff" if d == 29 else "", d))
    return ('<section class="jc days"><div class="row"><div class="sum">15<small>days read</small></div><span class="small">★ Finished</span></div>'
            '<div class="small" style="margin-top:4px">Of 29 so far</div>'
            '<div style="display:grid;grid-template-columns:repeat(7,1fr);gap:5px;margin-top:14px"><i></i>%s</div>'
            '<footer><span>In a row now</span><b style="color:#fff">3 days · best 9</b></footer></section>' % cells)


def heat_v(r, h):
    v = 0
    if h in (21, 22, 23):
        v = [.75, .7, .35, .6, .3, .5, .55][r] * (1 if (r + h) % 3 else .6)
    if r == 6 and 13 <= h <= 16:
        v = 1 if h < 16 else .7
    if r == 1 and h in (8, 9, 11, 14, 15):
        v = .5
    if r in (2, 3, 5) and h == 0:
        v = .6
    return v


def jc_rhythm():
    rows = ""
    for r, d in enumerate("MTWTFSS"):
        rows += "<b>%s</b>" % d
        for hcol in range(24):
            rows += '<i style="background:rgb(255 192 216 / %.2f)"></i>' % max(.06, heat_v(r, hcol))
    return ('<section class="jc daily"><h3>Your rhythm</h3><div class="sum" style="font-size:34px;letter-spacing:-.05em">Sunday afternoons</div>'
            '<div class="heat">%s</div><div class="axis" style="padding-left:18px"><span>00</span><span>06</span><span>12</span><span>18</span><span>24</span></div>'
            '<div class="says">Almost none of your reading is on weekday mornings.</div></section>' % rows)


def jc_sittings():
    rows = "".join('<div class="mrow"><i style="width:%d%%"></i><span>%s</span><span>%d</span></div>' % (max(13, n * 100 // 7), l, n) for l, n in
                   [("Under 15 min", 1), ("15–30 min", 3), ("30–60 min", 6), ("Over an hour", 7)])
    return ('<section class="jc sits"><h3>Sittings</h3><div class="sum" style="font-size:42px">1 h 1 min</div><div style="font:720 16px Manrope;color:#6ff3dc;margin:2px 0 8px">a typical sitting</div>%s'
            '<div class="says">Of 17 sittings, the longest was 2 h 40 min on Sunday 27 December.</div></section>' % rows)


def jc_stop():
    return ('<section class="jc rated"><h3>Where books stop %s</h3><div class="sum">4<small>put down this year</small></div>%s'
            '<div class="axis even"><span>0–25%%</span><span>25–50</span><span>50–75</span><span>75–99</span></div>'
            '<div class="says">Three of four before a quarter: you decide fast.</div></section>' % (NB, bars([3, 1, 0.05, 0.05], cls="gold")))


def jc_against(year=False, tagged=True):
    """One period beside another. The chips pick the other one: the one before, the same one a year back, or any."""
    if year:
        title, chips, summ, says, foot = "Against 2025", ["2025", "2024", "Other…"], '+76<small>h</small>', "More time and four more books; reading time is recorded from March 2025.", "Bright: 2026 · faint: 2025"
        data = [("Reading time", 100, 69, "244 h", "168 h"), ("Days read", 100, 74, str(YEAR_READ), "141"), ("Finished", 100, 81, "21", "17"), ("A typical sitting", 100, 90, "52 min", "47 min")]
    else:
        title, chips, summ, says, foot = "Against November", ["November", "Dec 2025", "Other…"], '+4<small>h</small> 36<small>m</small>', "More reading on three more days, one book fewer finished.", "Bright: December · faint: November"
        data = [("Reading time", 100, 71, "15 h 56", "11 h 20"), ("Days read", 100, 80, "15", "12"), ("Finished", 67, 100, "2", "3"), ("A typical sitting", 100, 72, "1 h 1", "44 min")]
    rows = "".join('<div class="vs"><span>%s</span><em><i style="width:%d%%"></i><i class="was" style="width:%d%%"></i></em><b>%s</b><small>%s</small></div>' % r for r in data)
    pick = '<div class="chips">%s</div>' % "".join('<span%s>%s</span>' % (' aria-current="true"' if i == 0 else "", c) for i, c in enumerate(chips))
    return ('<section class="jc done"><h3>%s %s</h3><div class="sum" style="font-size:40px">%s</div>%s%s'
            '<div class="says">%s</div><footer><span>%s</span></footer></section>' % (title, PROP if tagged else "", summ, pick, rows, says, foot))


def year_days():
    """2026 day by day, made up: level 0 to 3 by time read, 4 a day with a finish, None for days still to come. 1 January 2026 is a Thursday."""
    import random
    rnd = random.Random(11)
    dec = {1: 3, 2: 2, 3: 3, 5: 2, 6: 2, 7: 3, 8: 2, 9: 2, 10: 2, 11: 2, 12: 2, 13: 4, 27: 3, 28: 2, 29: 4}
    mlen = [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]
    prob = [.34, .26, .45, .38, .22, .45, .18, .1, .34, .42, .46, 0]
    days, on = [], False
    for m, n in enumerate(mlen):
        for d in range(1, n + 1):
            if m == 11:
                v = dec.get(d, 0) if d <= 29 else None
            else:
                on = rnd.random() < (prob[m] + (.25 if on else -.12))
                v = (4 if rnd.random() < .1 else rnd.choice([1, 1, 2, 2, 3])) if on else 0
            days.append(v)
    for d in range(61, 73):                      # 3 to 14 March, the longest run
        days[d] = days[d] or 2
    days[60] = days[73] = 0
    days[156] = 3                                # 6 June, the longest day
    run = 0
    for i, v in enumerate(days):                 # no other run reaches twelve
        run = run + 1 if v else 0
        if run > 9 and not 61 <= i < 73:
            days[i], run = 0, 0
    return days


YEAR = year_days()
YEAR_READ = sum(1 for v in YEAR if v)
MONTHS = "Jan Feb Mar Apr May Jun Jul Aug Sep Oct Nov Dec".split()


def ymap(a, b, labels):
    """A stretch of the year as a commit map: a column a week, Monday on top."""
    first = (3 + a) % 7
    cells = '<i class="x"></i>' * first
    for v in YEAR[a:b]:
        cells += '<i class="%s"></i>' % ("f" if v is None else "l%d" % v)
    weeks = -(-(first + b - a) // 7)
    return ('<div class="ymonths">%s</div><div class="ymap" style="grid-template-columns:repeat(%d,1fr)">%s</div>'
            % ("".join("<span>%s</span>" % m for m in labels), weeks, cells))


def jc_yearmap(halves=False):
    grid = (ymap(0, 181, MONTHS[:6]) + '<div style="height:10px"></div>' + ymap(181, 365, MONTHS[6:])) if halves else ymap(0, 365, MONTHS)
    key = '<span class="ykey">Less <i class="l0"></i><i class="l1"></i><i class="l2"></i><i class="l3"></i> More &nbsp; <i class="l4"></i> Finished</span>'
    return ('<section class="jc days"><div class="row"><div class="sum">%d<small>days read</small></div><span class="small">%s</span></div>'
            '<div class="small" style="margin-top:4px">Of 363 so far</div><div style="margin-top:14px">%s</div>'
            '<div class="small" style="margin-top:10px">%s</div>'
            '<footer><span>Longest run</span><b style="color:#fff">12 days · 3 to 14 March</b></footer>'
            '<footer style="border:0;margin-top:8px;padding:0"><span>Longest day</span><b style="color:#fff">3 h 5 min · 6 June</b></footer></section>'
            % (YEAR_READ, PROP, grid, key))


FIN_YEARS = [("2026", [0, 2, 3, 6, 8, 9, 12, 13, 13, 15, 17, 19, 21]), ("2025", [0, 1, 2, 3, 5, 6, 8, 9, 11, 12, 14, 16, 17]),
             ("2023", [0, 1, 3, 4, 4, 6, 7, 9, 9, 10, 11, 12, 12]), ("2024", [0, 0, 1, 1, 2, 4, 4, 5, 6, 6, 7, 8, 9])]


def jc_finyears():
    w, h, top = 250, 150, 22
    def pts(vals):
        return " ".join("%.1f,%.1f" % (i * w / 12, h - v * h / top) for i, v in enumerate(vals))
    lines = ""
    for i, (y, vals) in reversed(list(enumerate(FIN_YEARS))):
        end = h - vals[-1] * h / top
        lines += ('<polyline points="%s" fill="none" stroke="%s" stroke-width="%s" stroke-linejoin="round" stroke-linecap="round"/>'
                  '<text x="%d" y="%.1f" fill="%s" font-size="%s" font-weight="%s">%s · %d</text>'
                  % (pts(vals), "#ffc489" if i == 0 else "#ffffff66", "3" if i == 0 else "1.6", w + 8, end + 4,
                     "#fff" if i == 0 else "#ffffffb0", "12.5" if i == 0 else "11.5", "800" if i == 0 else "650", y, vals[-1]))
    grid = "".join('<line x1="0" x2="%d" y1="%.1f" y2="%.1f" stroke="#ffffff1c"/>' % (w, h - v * h / top, h - v * h / top) for v in (0, 10, 20))
    return ('<section class="jc fin"><h3>Finished %s</h3><div class="sum">21<small>finished</small></div>'
            '<svg viewBox="-2 -6 318 164" style="width:100%%;display:block;margin-top:12px;font-family:Manrope">%s%s</svg>'
            '<div class="axis" style="padding-right:21%%"><span>Jan</span><span>Apr</span><span>Jul</span><span>Oct</span><span>Dec</span></div>'
            '<div class="says">2026 is your best year, 4 ahead of 2025.</div>'
            '<footer><span>A tap on a year lights its line</span><span>See all ›</span></footer></section>' % (PROP, grid, lines))


def jc_alltime_fin():
    rows = "".join('<div class="mrow"><i style="width:%d%%"></i><span>%s</span><span>%d</span></div>' % (n * 100 // 21, y, n) for y, n in
                   [("2026", 21), ("2025", 17), ("2024", 9), ("2023", 12)])
    return ('<section class="jc fin"><h3>Finished %s</h3><div class="sum">59<small>finished</small></div>%s'
            '<div class="says">2026 is your best year. A year opens it.</div></section>' % (PROP, rows))


def jc_alltime_hours():
    rows = "".join('<div class="mrow"><i style="width:%d%%"></i><span>%s</span><span>%s</span></div>' % r for r in [(100, "2026", "244 h"), (69, "2025 · from March", "168 h")])
    return ('<section class="jc hours"><h3>Reading time %s</h3><div class="sum">412<small>h</small></div>%s'
            '<div class="says">Counted from the first sitting a server holds, 9 March 2025. Earlier years have finishes only.</div></section>' % (PROP, rows))


def jc_onthego():
    def r(c, t, sub, right, warm=False):
        return ('<div class="og">%s<div><b>%s</b><span>%s</span></div><span class="r"%s>%s</span></div>'
                % (cov(c, "", "width:34px"), t, sub, ' style="color:#ffd02e"' if warm else "", right))
    return ('<section class="jc fin"><h3>On the go %s</h3><div class="sum">3<small>books open</small></div>%s%s%s'
            '<div class="says">One has waited 23 days. About 20 hours of reading are open.</div></section>'
            % (PROP, r(15, "The Lantern Road", "34% · read today", "12 h left"), r(9, "A Field Guide to Fog", "12% · read yesterday", "3 h left"),
               r(8, "Quiet Engines", "41% · last read 6 Dec", "23 days", True)))


def jc_records():
    rows = "".join('<div class="rec"><span>%s</span><b>%s</b><small>%s</small></div>' % r for r in [
        ("Longest sitting", "2 h 40 min", "The Lantern Road · 27 Dec"), ("Longest day", "3 h 5 min", "Saturday 6 June"),
        ("Fastest book", "18 min", "Star Courier #3 · one sitting"), ("Longest book", "684 pages", "The Lantern Keepers · 22 days"),
        ("Longest run", "12 days", "3 to 14 March")])
    return ('<section class="jc rated"><h3>Records of 2026 %s</h3>%s<div class="says">In Year. In Month the same panel says “the best of December”.</div></section>' % (PROP, rows))


def sit(t, c, title, sub, dur, comic=False):
    return ('<div class="sit"><time>%s</time>%s<div><b%s>%s</b><span class="small">%s</span></div><span class="r">%s</span></div>'
            % (t, cov(c, "comic" if comic else ""), ' class="c"' if comic else "", title, sub, dur))


def days_list():
    return (
        '<div class="dayh">Today, Tuesday 29<span>1 h 44 min</span></div>'
        + sit("13:40", 15, "The Lantern Road", "31% to 34%", "41 min")
        + sit("11:05", 26, "Star Courier #3", "Pages 1 to 24", "18 min", True)
        + '<div class="mark">%s Finished Star Courier #3 · %s</div>' % (ic("check", "color:var(--positive)"), STARS("★★★★"))
        + sit("08:20", 15, "The Lantern Road", "27% to 31%", "45 min")
        + '<div class="dayh">Yesterday, Monday 28<span>39 min</span></div>'
        + sit("22:40", 15, "The Lantern Road", "24% to 27%", "38 min")
        + sit("19:02", 9, "A Field Guide to Fog", "Opened briefly", "1 min")
        + '<div class="dayh">Sunday 27<span>2 h 40 min</span></div>'
        + sit("14:15", 15, "The Lantern Road", "8% to 24%", "2 h 40 min")
        + '<div class="mark">%s Started The Lantern Road</div>' % ic("book")
        + '<div class="gapline">13 days without reading</div>'
        + '<div class="dayh">Sunday 13<span>25 min</span></div>'
        + sit("21:10", 1, "The Lantern Keepers", "94% to 100%", "25 min")
        + '<div class="mark">%s Finished The Lantern Keepers · %s</div>' % (ic("check", "color:var(--positive)"), STARS("★★★★★")))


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
        ("journal", "The Journal", "Built: rhythm, sittings, days in a row, the Days view. Proposed: against last month, on the go, records. Not built: Books, the goal.", "Partly built on Android. Three more panels proposed."),
        ("book-log", "A book’s reading log", "Built, read only: figures, a line, every sitting. Not built: separate reads, Not finished, Read again, changing a date.", "Half built on Android. The half that fixes the record is open."),
        ("highlights", "Highlights, notes, a Notebook", "Built: highlight, colour, note and a list in the EPUB reader, kept on the device. Not built: the server, bookmarks, the Notebook.", "Built on Android for EPUB. Sending them to the server comes next."),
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


def tab_journal_head(view, year=False):
    return ('<div class="row"><span style="display:flex;gap:12px;align-items:center"><span class="t-period">%s</span>'
            '<span class="round">%s</span><span class="round" style="opacity:.45">%s</span></span>'
            '<span style="display:flex;gap:8px">%s%s</span></div>' % ("2026" if year else 'December <span class="muted" style="font-weight:600">2026</span>', ic("back"), ic("fwd"),
                                                      switch(["Overview", "Days"], view, 230), switch(["Month", "Year"] + (["All"] if year else []), "Year" if year else "Month", 230 + 60 * year)))


def build_journal():
    rest = '<div class="small" style="margin:18px 4px 0">Below, as before: Ratings, Pages, What you read, Finished, Most read, Lists finished.</div>'
    over = phone('<div class="sheet full">%s%s%s%s%s%s</div>' % (journal_head("Overview"), jc_hours(), jc_days(), jc_rhythm(), jc_sittings(), rest),
                 clock="var(--fg)", d="journal", tall=True)
    days = phone('<div class="sheet full">%s%s</div>' % (journal_head("Days"), days_list()), clock="var(--fg)", d="journal", tall=True)
    more = phone('<div class="sheet full">%s%s%s%s</div>' % (journal_head("Overview"), jc_against(), jc_onthego(), jc_records()), clock="var(--fg)", d="journal", tall=True)
    later = phone('<div class="sheet full">%s%s%s</div>' % (journal_head("Overview"), jc_goal(), jc_stop()), clock="var(--fg)", d="journal", tall=True)
    books = phone('<div class="sheet full">%s%s</div>' % (journal_head("Books", "2026", books=True), books_list()), clock="var(--fg)", d="journal", tall=True)
    tab = tablet('<div class="sheet side" style="left:88px">%s<div class="cols2" style="margin-top:6px"><div>%s%s</div><div>%s%s</div></div></div>'
                 % (tab_journal_head("Overview"), jc_hours(), jc_rhythm(), jc_days(), jc_sittings()), 262, "journal")
    tab2 = tablet('<div class="sheet side" style="left:88px">%s<div class="cols2" style="gap:16px;margin-top:4px"><div>%s</div><div>%s</div></div></div>'
                  % (tab_journal_head("Days"), days_list(), jc_days()), 262, "journal")
    yr = phone('<div class="sheet full">%s%s%s%s</div>' % (journal_head("Overview", "2026", alltime=True), jc_yearmap(True), jc_finyears(), jc_against(True)),
               clock="var(--fg)", d="journal", tall=True)
    allt = phone('<div class="sheet full">%s%s%s%s</div>' % (journal_head("Overview", "All time", alltime=True), jc_alltime_fin(), jc_alltime_hours(),
                 '<div class="small" style="margin:18px 4px 0">Below, over all years: Days read by year, Ratings, Most read, Records.</div>'), clock="var(--fg)", d="journal", tall=True)
    tab3 = tablet('<div class="sheet side" style="left:88px">%s%s<div class="cols2"><div>%s</div><div>%s</div></div></div>'
                  % (tab_journal_head("Overview", True), jc_yearmap(), jc_finyears(), jc_against(True)), 262, "journal")
    body = LEGEND
    body += ('<div class="cap">Phone · proposed, second round: the year at a glance, years side by side, all time</div><div class="frames">%s%s</div>'
             % (sfig("prop", yr, "<b>Year.</b> <b>The year as one map</b>, a column a week, in place of the twelve small months: on a phone in two halves so a day stays big enough to tap. A day opens Days. <b>Finished</b> draws this year over every other year; a tap on a year lights its line. <b>Against 2025</b>: the chips pick the other year, “Other…” opens a list of every year with reading."),
                sfig("prop", allt, "<b>All time.</b> A third scope beside Month and Year. Finished counts every year a finish date exists for; reading time starts where the sittings start, and the panel says so. The arrows have nothing to step through here and fade.")))
    body += ('<div class="cap">Tablet · proposed, second round</div><div class="frames">%s</div>'
             % sfig("prop", tab3, "<b>Year.</b> The map takes the full width above the two piles: 53 weeks in one row, as on a commit map. Under it Finished against the other years and Against 2025 start the piles.", "tabletwrap"))
    body += ('<div class="cap">Phone · built</div><div class="frames">%s%s</div>'
             % (sfig("built", over, "<b>Overview.</b> Month / Year stays, as you asked on 28 December; Overview / Days is a second switch beside it. New: one sentence under Reading time, <b>days in a row</b> as a line under the calendar, <b>Your rhythm</b>, <b>Sittings</b> (in the Most read light, not copper). A sitting is the sessions of one book less than ten minutes apart."),
                sfig("built", days, "<b>Days.</b> Each day with its sittings: when, which book, from where to where, how long; the day’s total; Started and Finished marks; a gap line from three empty days. No device on a sitting: the Journal does not know it. A sitting opens the book’s reading log. Works in Year too, under month headings.")))
    body += ('<div class="cap">Tablet · built</div><div class="frames">%s%s</div>'
             % (sfig("built", tab, "<b>Overview.</b> The two piles you chose on 28 December stay, not three columns: Reading time and Days, then Your rhythm and Sittings, then the rest. Both switches stand at the end of the period’s line.", "tabletwrap"),
                sfig("built", tab2, "<b>Days.</b> The list on the left, the calendar on the right; a tap on a day scrolls the list to it.", "tabletwrap")))
    body += ('<div class="cap">Phone · what else the Journal can show</div><div class="frames">%s%s%s</div>'
             % (sfig("prop", more, "<b>Three more panels.</b> <b>Against November</b>: the month beside the one before, or the one the chips pick: the same month a year back, or any month. <b>On the go</b>: every book you have open, time left, and the one that waits. <b>Records</b>: the longest sitting, day, book and run. All three are counted on the device from sittings and finishes the Journal already holds, so they are the same on Grimmory, Kavita and BookOrbit. They use lights the Journal has."),
                sfig("nb", later, "<b>The goal and Where books stop.</b> From the first mockups, not in this run. The goal waits for your answer on where its number lives; Where books stop waits for “put down” as a state."),
                sfig("nb", books, "<b>Books.</b> The third view: reading and stalled, finished (which read, how long, stars), put down. It needs reads as records, which the server work brings. With three views the switches take a line each on a phone.")))
    body += ('<div class="verdict"><h3>Where it stands</h3><ul>'
             '<li><b>Built:</b> Overview with four additions, and Days. Seen on the emulator with made-up reading, in a test screen without the rail, the dock and the colour behind; here they are drawn inside the app’s frame.</li>'
             '<li><b>Everything built is counted on the device</b> from sessions and finishes pulled from the servers. No new server call, nothing kept only on the device.</li>'
             '<li><b>Proposed next, in this order:</b> Against last month, On the go, Records. Then Time by genre and Pace, which the design system already describes as not built. The full list with routes is in <b>BOOKORBIT_IDEAS.md</b>, “What else the Journal can show”.</li>'
             '<li><b>Not taken from BookOrbit:</b> achievements, “reading DNA”, a diversity score. They answer a key, but they are scores, not records.</li></ul></div>')
    page("journal", "The Journal", '<p>What was built from the first mockups, what was not, and three panels proposed on 29 December.</p>', body)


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


def log_built():
    chart = ('<svg viewBox="0 0 340 70" style="width:100%;margin-top:16px;display:block"><path d="M0 68H340" stroke="var(--hair)"/>'
             '<path d="M10 58 C110 54 180 50 230 48 C270 46 280 30 300 26 C315 23 322 12 334 8" fill="none" stroke="var(--action)" stroke-width="2.5" stroke-linecap="round"/><circle cx="334" cy="8" r="4.5" fill="var(--action)"/></svg>'
             '<div class="row small"><span>27 Dec</span><span>today · 34%</span></div>')
    def day(name, total, rows):
        return ('<div class="dayh" style="font-weight:650;color:var(--muted);margin-top:14px">%s<span style="color:var(--fg)">%s</span></div>%s'
                % (name, total, "".join('<div class="srow"><span><b>%s</b></span><span>%s</span><span><b>%s</b></span></div>' % r for r in rows)))
    return ('<div class="row"><span class="t-panel">Reading log</span><span class="round">%s</span></div>'
            '<div style="display:flex;gap:14px;align-items:center;margin-top:14px">%s<div style="flex:1"><div class="bk" style="font-size:23px;line-height:1.05">The Lantern Road</div>'
            '<div class="small">Oona Fitch</div><span class="state act" style="margin-top:6px">● Reading</span></div></div>'
            '<div class="facts"><div><b>4 h 44 min</b>so far</div><div><b>4</b>sittings</div><div><b>38 p/h</b>pace</div><div><b>12 h</b>left</div></div>%s'
            '<div class="t-section" style="margin-top:20px;font-size:19px">Sittings<span class="muted" style="font-weight:650;font-size:14px;margin-left:6px">4</span></div>%s%s%s'
            % (ic("close"), cov(15, "", "width:58px"), chart,
               day("Today", "1 h 26 min", [("13:40", "31% to 34%", "41 min"), ("08:20", "27% to 31%", "45 min")]),
               day("Yesterday", "38 min", [("22:40", "24% to 27%", "38 min")]),
               day("Sunday 27 December", "2 h 40 min", [("14:15", "8% to 24%", "2 h 40 min")])))


def bookpage_body():
    return ('<div class="grab" style="top:0;margin-bottom:16px"></div><div class="row"><span class="t-panel">Reading journal</span><span class="round">%s</span></div>'
            '<div style="display:flex;gap:16px;margin-top:14px">%s<div><div class="t-panel" style="font-size:21px">The Lantern Keepers</div><div class="small">Finished 13 Dec · 18 sessions · 17 h 32 min</div></div></div>'
            '<div class="row" style="margin-top:20px;font:700 14px Manrope"><span>Your rating</span><span style="color:var(--action)">Clear rating</span></div>'
            '<div style="text-align:center;font-size:34px;letter-spacing:10px;margin-top:8px">%s</div>'
            '<div style="font:700 13px Manrope;margin-top:14px">Review</div><div style="height:64px;border-radius:18px;background:var(--raised);margin-top:8px;padding:14px 16px;color:var(--muted);font:600 15px Manrope">Write a review</div>'
            '<div class="row oline" style="margin-top:18px"><div><b style="font:740 16px Manrope">Reading log</b><div class="small">18 sittings · 17 h 32 min · last read 13 Dec</div></div>%s</div>'
            '<div style="color:var(--danger);font:700 14px Manrope;margin-top:20px">Remove from journal</div>'
            '<div class="btn main" style="display:flex;margin-top:18px;height:50px">Done ✓</div>' % (ic("close"), cov(1, "", "width:86px"), STARS("★★★★★"), ic("fwd")))


def build_book_log():
    behind = '<div class="sheet full">%s%s</div>' % (journal_head("Days"), days_list())
    b1 = phone(behind + '<div class="scrim"></div><div class="panel-sheet edge" style="top:64px;padding-top:12px">%s</div>' % bookpage_body(), clock="var(--fg)", d=None)
    b2 = phone(behind + '<div class="scrim"></div><div class="panel-sheet edge" style="top:64px;padding-top:22px">%s</div>' % log_built(), clock="var(--fg)", d=None)
    bt = tablet('<div class="sheet side" style="left:88px">%s<div class="cols2" style="gap:16px;margin-top:4px"><div>%s</div><div>%s</div></div></div><div class="scrim" style="opacity:.5"></div><div class="panel-sheet edge">%s</div>'
                % (tab_journal_head("Days"), days_list(), jc_days(), log_built()), 262, "journal")
    p1 = phone(details_behind() + '<div class="scrim"></div><div class="panel-sheet edge" style="top:64px;padding-top:22px">%s</div>' % log_body(), 262, d=None)
    p2 = phone(details_behind() + '<div class="scrim"></div><div class="panel-sheet edge">%s</div>' % edit_body(), 262, d=None)
    ask = ('<div class="grab" style="top:0;margin-bottom:18px"></div><span class="t-panel">Did you finish these?</span>'
           '<div class="small" style="margin-top:4px">The server says finished, but there is no reading behind it. Usually a book marked read by mistake, or read elsewhere.</div>'
           '<div style="margin-top:10px">%s%s%s</div><div class="row" style="margin-top:14px"><span class="btn">Ask later</span><span class="btn main">Keep all as finished</span></div>'
           % tuple('<div class="lrow">%s<div class="t"><b class="bk">%s</b><span class="small">%s</span></div><span class="chip">No</span><span class="chip" aria-current="true">Yes</span></div>' % (cov(c, "", "width:38px"), t, s)
                   for c, t, s in [(20, "How to Lose a Moon", "9 Nov · date only"), (27, "A Short History of Doors", "14 Apr · date only"), (31, "Letters to a Lighthouse", "14 Apr · date only")]))
    p3 = phone('<div class="sheet full">%s%s</div><div class="scrim"></div><div class="panel-sheet edge">%s</div>' % (journal_head("Books", "2026", books=True), books_list(), ask), clock="var(--fg)", d=None)
    body = LEGEND
    body += ('<div class="cap">Phone · built, read only</div><div class="frames">%s%s</div>'
             % (sfig("built", b1, "<b>Where it opens from.</b> A “Reading log” row on the book’s page inside the Journal, and a tap on a sitting in Days. Not from the library’s book details yet."),
                sfig("built", b2, "<b>The log.</b> Four figures: time, sittings, pace, time left (a finished book shows its total and the days it took). A line of how the reading went. Every sitting by day, eight first, then “Show earlier”. Nothing here can be changed, and all reads of a book are counted together.")))
    body += '<div class="cap">Tablet · built</div><div class="frames">%s</div>' % sfig("built", bt, "<b>The log beside Days.</b> The same sheet at the right edge. Closing it returns to the list.", "tabletwrap")
    body += ('<div class="cap">Phone · not built</div><div class="frames">%s%s%s</div>'
             % (sfig("nb", p1, "<b>Reads and actions.</b> Each read of the book on its own (2nd read, 1st read with its stars), Finished, Not finished, add a sitting, and the log opening from the book’s details."),
                sfig("nb", p2, "<b>Changing a read.</b> Dates, stars and how it ended, per read. This is where “finished by mistake” becomes Not finished."),
                sfig("nb", p3, "<b>Did you finish these?</b> Reads the server calls finished with no sitting behind them, asked once, from the Books view.")))
    body += ('<div class="verdict"><h3>Where it stands</h3><ul>'
             '<li><b>Built:</b> the log as a page you read. It is counted on the device from the sittings the Journal holds; it writes nothing.</li>'
             '<li><b>Not built, and the reason to go on:</b> the log is still the only place that could <b>fix</b> the record: Not finished, Read again, a wrong date, a doubled sitting. That needs reads as records on the server (BookOrbit’s attempts: list, add, change, merge, remove are open to a key). Grimmory has one finish date per book: there the log stays as it is now.</li>'
             '<li><b>Rule of the house:</b> every change would be written to the server, so a new device shows the same log.</li></ul></div>')
    page("book-log", "A book’s reading log", '<p>BookOrbit has a Reading Log tab on every book. yabai now has the read-only half of it.</p>', body)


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


DOTS = ['#ffd66e', '#8fd6ff', '#9fe6a0', '#ffabce']


def hl_sheet(passage, note, sel=0, grab=True):
    dots = "".join('<i class="dot" style="width:34px;height:34px;background:%s%s"></i>' % (c, ";outline:2.5px solid var(--fg);outline-offset:3px" if i == sel else "") for i, c in enumerate(DOTS))
    return ('%s<div class="row"><span class="t-panel">Highlight</span><span class="round">%s</span></div>'
            '<div class="bk" style="font-size:17px;line-height:1.45;margin-top:10px">%s</div><div style="display:flex;gap:22px;margin:18px 6px 0">%s</div>'
            '<div style="font:700 13px Manrope;color:var(--muted);margin-top:18px">Note</div>'
            '<div style="min-height:58px;border-radius:18px;background:var(--raised);margin-top:8px;padding:14px 16px;font:600 15px Manrope">%s</div>'
            '<div class="row" style="margin-top:14px"><span class="btn main" style="flex:1">Copy</span><span style="flex:1;text-align:center;color:var(--danger);font:700 14px Manrope">Delete</span></div>'
            % ('<div class="grab" style="top:0;margin-bottom:16px"></div>' if grab else "", ic("close"), passage, dots, note))


def hl_row(col, passage, note, meta):
    return ('<div class="hrow"><i style="background:%s"></i><div><div class="bk" style="font-size:17px;line-height:1.45">%s</div>%s<div class="small" style="margin-top:5px">%s</div></div>%s</div>'
            % (col, passage, '<div style="font:600 14px Manrope;margin-top:5px">%s %s</div>' % (ic("edit", "width:14px;height:14px;vertical-align:-2px"), note) if note else "", meta, ic("more")))


def hl_list(grab=True):
    return ('%s<div class="row"><span class="t-panel">Highlights<span class="muted" style="font-weight:650;font-size:15px;margin-left:8px">3</span></span><span class="round">%s</span></div>'
            '<div class="chap">The Keeper’s Glass</div>%s<div class="chap">The North Gate</div>%s%s'
            % ('<div class="grab" style="top:0;margin-bottom:16px"></div>' if grab else "", ic("close"),
               hl_row(DOTS[2], "She counted the lamps the way other people count their money", "", "The Keeper’s Glass · yesterday"),
               hl_row(DOTS[1], "A road is a promise somebody else made, and you keep it with your feet.", "The whole book in one line?", "The North Gate · today"),
               hl_row(DOTS[0], "the marsh was already taking the light", "", "The North Gate · today")))


def reader_bars():
    return ('<div class="rbar"><span>%s</span><span style="text-align:center;line-height:1.15">The Lantern Road<br><small style="font-weight:600;color:var(--muted)">Chapter 4 · The North Gate</small></span><span class="bk" style="font-size:17px">Aa</span></div>'
            '<div class="rbar low"><span style="display:flex;gap:16px">%s%s</span><span>34%%</span><span style="flex:1;height:3px;border-radius:3px;background:var(--hair);margin:0 12px;position:relative"><i style="position:absolute;left:0;top:0;bottom:0;width:34%%;background:var(--action);border-radius:3px"></i></span><span>232 / 684</span></div>'
            % (ic("back"), ic("lists"), ic("quote", "color:var(--action)")))


def build_highlights():
    pop = '<div class="pop" style="left:60px;top:196px;padding:12px 20px;gap:22px;border-radius:999px;font-size:14px"><span>Highlight</span><span>Note</span><span>Copy</span></div>'
    b1 = phone(reader_page() + pop, d=None, clock="var(--fg)")
    b2 = phone(reader_page(False).replace('<mark class="b">', '<mark class="b" style="border-bottom:2px solid #8fd6ff">') + '<div class="scrim" style="opacity:.4"></div><div class="panel-sheet edge">%s</div>'
               % hl_sheet("A road is a promise somebody else made, and you keep it with your feet.", "The whole book in one line?", 1), d=None, clock="var(--fg)")
    b3 = phone(reader_page(False) + reader_bars() + '<div class="scrim" style="opacity:.4"></div><div class="panel-sheet edge">%s</div>' % hl_list(), d=None, clock="var(--fg)")
    spread = reader_page(False).replace('class="page"', 'class="page" style="column-count:2;column-gap:90px;padding:120px 80px 90px"')
    bt = ('<div class="tablet">%s%s<div class="panel-sheet" style="position:absolute;left:18px;top:104px;width:420px;padding:22px;z-index:6;border-radius:30px">%s</div></div>'
          % (spread, reader_bars(), hl_list(False)))
    marks = ('<div class="grab" style="top:0;margin-bottom:18px"></div><div class="row"><span class="t-panel">Marks</span><span class="round">%s</span></div>'
             '<div class="seg" style="margin-top:12px"><span aria-current="true">Highlights 14</span><span>Notes 3</span><span>Bookmarks 2</span></div><div style="margin-top:6px">%s%s</div>'
             '<div class="row" style="margin-top:6px"><span class="small">Kept on the server</span><span class="btn">Export</span></div>' % (ic("close"), quote(QUOTES[1]), quote(QUOTES[2])))
    p2 = phone(reader_page(False) + '<div class="scrim"></div><div class="panel-sheet edge">%s</div>' % marks, d=None, clock="var(--fg)")
    nb_sheet = ('<div class="grab"></div><div class="row" style="padding-top:26px"><span class="h2">Notebook<small>61</small></span><span class="joined"><button>%s</button><button>%s</button></span></div>'
                '<div class="chips" style="margin-top:14px"><span class="chip" aria-current="true">All</span><span class="chip">Highlights</span><span class="chip">Notes</span><span class="chip">Bookmarks</span></div>'
                '<div class="panel" style="margin-top:16px"><div class="t-caption">From a year ago today</div><p class="quote" style="margin-top:8px">%s</p><div class="qmeta">%s</div></div>'
                '<div class="h2" style="margin-top:22px;font-size:17px">The Lantern Road<small>14</small></div>%s%s</div>'
                % (ic("search", "color:var(--highlight)"), ic("filter", "color:var(--highlight)"), QUOTES[0][1], "A Field Guide to Fog · 29 December 2025", quote(QUOTES[1]), quote(QUOTES[2])))
    nb_back = ('<div class="on-colour" style="padding:56px 16px 0"><div class="row"><span class="gbtn glass">%s Lists</span><span class="gbtn glass">%s</span></div>'
               '<div style="display:flex;align-items:flex-end;gap:14px;margin-top:16px"><div style="position:relative;width:96px;height:112px">%s%s%s</div>'
               '<div><div class="t-title" style="font-size:26px;line-height:30px">Notebook</div><div class="small">61 marks in 9 books · fills itself</div></div></div></div>'
               % (ic("back"), ic("more"), cov(9, "", "position:absolute;width:62px;left:34px;top:6px;rotate:7deg"), cov(1, "", "position:absolute;width:62px;left:17px;top:3px;rotate:2deg"), cov(15, "", "position:absolute;width:66px;left:0;top:0;rotate:-4deg")))
    p3 = phone(nb_back + '<div class="sheet" style="margin-top:18px">%s' % nb_sheet, 38, d="lists")
    t = tablet('<div class="backpane" style="width:380px;padding-top:26px">%s</div><div class="sheet side" style="left:468px">%s'
               % (nb_back.replace('class="on-colour" style="padding:56px 16px 0"', 'style="padding:0"'),
                  nb_sheet.replace('<div class="grab"></div>', "").replace("padding-top:26px", "")), 38, "lists")
    body = LEGEND
    body += ('<div class="cap">Phone · built, EPUB</div><div class="frames">%s%s%s</div>'
             % (sfig("built", b1, "<b>Select.</b> Android’s toolbar holds words only, so it says Highlight, Note, Copy. Highlight uses the colour you picked last (yellow at first). With “translate on select” on, the translation card still opens beside it."),
                sfig("built", b2, "<b>A highlight’s sheet.</b> The four colours live here, one tap away, not in the toolbar: yellow, blue, green, pink. The note saves while you type; a highlight with a note is underlined. Delete asks nothing."),
                sfig("built", b3, "<b>The book’s highlights.</b> The quotation marks beside Contents in the dock. By chapter: the colour as a bar, the passage, the note under a pencil, chapter and day. A tap jumps to the place; the dots open Edit and Delete.")))
    body += '<div class="cap">Tablet · built</div><div class="frames">%s</div>' % sfig("built", bt, "<b>On a spread.</b> The list and a highlight’s sheet are floating panels over the two pages. A selection on the right-hand page works too.", "tabletwrap")
    body += ('<div class="cap">Not built</div><div class="frames">%s%s</div>'
             % (sfig("nb", p2, "<b>Notes and bookmarks beside highlights, Export, and the server.</b> What is built keeps highlights <b>on the device only</b>: a new device would not have them. Sending them to BookOrbit is the next step."),
                sfig("nb", p3, "<b>The Notebook.</b> A folder in Lists that fills itself: every mark from every book, with one line from a year ago on top.")))
    body += '<div class="frames" style="margin-top:34px">%s</div>' % sfig("nb", t, "<b>The Notebook on the tablet.</b> The folder on the colour, its marks on the side sheet.", "tabletwrap")
    body += ('<div class="verdict"><h3>Where it stands</h3><ul>'
             '<li><b>Built:</b> highlight, colour, note, list, jump, edit, delete, in the EPUB reader. Seen on the emulator in Paper with a two-chapter test book.</li>'
             '<li><b>Against your rule:</b> highlights are a device-only fact until they are sent to a server. The table already has the columns for it. BookOrbit stores an EPUB highlight with its place, colour and note (tried by track A with a key); Grimmory’s side is not checked.</li>'
             '<li><b>Not built:</b> PDF and comics, bookmarks, export, the Notebook.</li>'
             '<li><b>Not taken:</b> the daily review of ten, starring, bulk restyle, Readwise.</li></ul></div>')
    page("highlights", "Highlights, notes and a Notebook", '<p>BookOrbit keeps every highlight, note and bookmark on the server and shows them in one place. yabai now has highlights and notes in the EPUB reader.</p>', body)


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
