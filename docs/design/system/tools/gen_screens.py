# Screen mocks for the yabai design system (dp = px). Run after gen_components.py.
import sys
sys.path.insert(0, __import__("os").path.dirname(__import__("os").path.abspath(__file__)))
from gen_components import place_tabs, fact_row, LOG_FACTS, fitted_switches, timeline_finish, timeline_mark, timeline_gap, phone_tab, PHONE_GLASS  # noqa: E402
from gen_components import status_icon, COVERS, comp, ic, row, group, cover, theme_preview, chev, DIV, list_cover, list_row, letter_strip, facets, jackets, jacket_choice, tone_field, TONES, folder, drawer, heat_grid  # noqa: E402

TOGGLE_SCRIPT = """<script>
(function(){
  if (window.Yabai) Yabai.hydrate();
  var box = document.getElementById("spec");
  var root = document.getElementById("screens");
  if (!box || !root) return;
  try { if (localStorage.getItem("yb-spec") === "1") { box.checked = true; root.classList.add("yb-show-spec"); } } catch (e) {}
  box.addEventListener("change", function () {
    root.classList.toggle("yb-show-spec", box.checked);
    try { localStorage.setItem("yb-spec", box.checked ? "1" : "0"); } catch (e) {}
  });
})();
</script>"""

TOGGLE = '<label class="yb-spec-toggle"><input type="checkbox" id="spec"> Show spacing</label>'


def statusbar():
    return '<div class="yb-statusbar"><span>10:48</span><span>&#9662; &#9646;</span></div>'


def g(x, label=None, top=40):
    lab = f'<span class="t" style="left:{x + 4}px;top:{top}px">{label}</span>' if label else ""
    return f'<span class="g" style="left:{x}px"></span>{lab}'


def h(y, label=None, left=8):
    lab = f'<span class="t" style="left:{left}px;top:{y - 18}px">{label}</span>' if label else ""
    return f'<span class="h" style="top:{y}px"></span>{lab}'


def rail(selected):
    def item(icon, label):
        cls = "yb-rail-item is-selected" if label == selected else "yb-rail-item"
        return f'<div class="{cls}"><span>{ic(icon)}</span><span>{label}</span></div>'
    return (f'<nav class="yb-rail is-on-colour" style="justify-content:space-between;height:100%">'
            f'<div style="display:flex;flex-direction:column;gap:12px;align-items:center">{item("collections_bookmark", "Kavita")}{item("cloud", "Grimmory")}{item("folder", "Local")}{item("add", "Add")}</div>'
            f'<div style="display:flex;flex-direction:column;gap:12px;align-items:center">{item("checklist", "Lists")}{item("history", "Journal")}{item("settings", "Settings")}</div></nav>')


def theme_tile(name, bg, a, b, c, selected=False):
    edge = "box-shadow:inset 0 0 0 2px var(--on-surface);" if selected else ""
    check = f'<span style="color:var(--on-surface)">{ic("check", 18)}</span>' if selected else ""
    return (f'<div style="background:var(--surface-container);border-radius:var(--radius-container);padding:10px;{edge}display:flex;flex-direction:column;gap:8px">'
            f'<div style="height:96px;border-radius:var(--radius-control);background:{bg};display:flex;align-items:center;justify-content:center;gap:6px">'
            f'<i style="width:22px;height:40px;border-radius:3px;background:{a}"></i><i style="width:22px;height:40px;border-radius:3px;background:{b}"></i><i style="width:22px;height:40px;border-radius:3px;background:{c}"></i></div>'
            f'<div style="display:flex;justify-content:space-between;align-items:center;font:500 14px/20px var(--font-sans)"><span>{name}</span>{check}</div></div>')


HUB_GROUPS = [
    ("Appearance", [("Theme", "Graphite", "palette", "theme")]),
    ("Sources", [("Kavita", ("Synced 09:12", "good"), "collections_bookmark", None), ("Grimmory", ("Synced yesterday", "good"), "cloud", None), ("Reading progress sync", "Up to date", "refresh", None)]),
    ("Library", [("Filter chips", "8 in Kavita, 6 in Grimmory", "filter_list", None), ("Tags", "3 new tags", "sell", None), ("Source order", "Kavita, Grimmory, Local", "swap_vert", None)]),
]


def hub(selected_theme=True, selected=None, supporting=None, show_orbit=False):
    selected = selected or ("Theme" if selected_theme else None)
    supporting = supporting or {}
    out = []
    for label, rows in HUB_GROUPS:
        rs = []
        if show_orbit and label == "Sources":
            rows = rows[:-1] + [("BookOrbit", ("Full sync 19:21", "good"), "cloud", None)] + rows[-1:]
        for title, sup, icon, extra in rows:
            tr = (theme_preview() + chev()) if extra == "theme" else "chev"
            rs.append(row(title, supporting.get(title, sup), icon, tr, selected=(title == selected)))
        out.append(group(label, rs))
    return "".join(out)


def queue_row(title, line, state, failed=False):
    colour = "var(--error)" if failed else "var(--on-surface-variant)"
    return row(title, line, None, f'<span style="font:600 14px/20px var(--font-sans);color:{colour}">{state}</span>')


def source_mark(icon, colour="var(--primary)"):
    return (f'<span style="flex:none;width:44px;height:44px;border-radius:16px;display:grid;place-items:center;color:{colour};'
            f'background:color-mix(in srgb,{colour} 13%,transparent)">{ic(icon)}</span>')


def cover_box(width, title, ground):
    return (f'<span style="flex:none;width:{width}px;aspect-ratio:2/3;border-radius:4px;background:{ground};color:#fff;'
            f'font:600 {max(7, width // 8)}px/1.2 var(--font-book);padding:{width // 10}px;box-sizing:border-box">{title}</span>')


def sync_page():
    """Reading progress sync with three uploads waiting and two books gone from the library."""
    def book(title, line, state, ground, failed=False):
        colour = "var(--error)" if failed else "var(--on-surface-variant)"
        return (f'<div class="yb-row">{cover_box(40, title, ground)}<span class="yb-row-text"><span class="yb-row-title" style="font-family:var(--font-book)">{title}</span>'
                f'<span class="yb-supporting">{line}</span></span><span style="font:600 14px/20px var(--font-sans);color:{colour}">{state}</span></div>')
    waiting = [book("Glass Meridian", "Progress · since 8 Dec", "Failed", "#4b2a86", True), book("The Left Hand of Darkness", "2 reading sessions · since 30 Oct", "Waiting", "#2f5d50")]
    gone = [book("Moths of Lisbon", "Grimmory · Progress, 2 reading sessions", "", "#7a3b3b"), book("A Field Guide to Fog", "Grimmory · Rating or review", "", "#5b7080")]
    return ('<div style="display:flex;gap:16px;align-items:center;justify-content:space-between"><div>'
            '<div style="font:800 32px/38px var(--font-sans);letter-spacing:-.04em">5 waiting</div>'
            '<span class="yb-supporting" style="font-size:14px">3 to upload · 2 books need your choice</span></div>'
            '<button class="yb-btn is-text">Retry now</button></div>'
            '<div style="display:flex;flex-direction:column;gap:8px">'
            f'{group("Grimmory", waiting)}'
            '<p class="yb-supporting" style="margin:0;color:var(--error)">Can&#8217;t reach Grimmory. Uploads wait here until it answers. <b>Details</b></p></div>'
            '<div style="display:flex;flex-direction:column;gap:8px">'
            f'{group("No longer in your library", gone)}'
            '<p class="yb-supporting" style="margin:0">These books left your library on the server. Keep your reading on this device to stop uploads.</p>'
            '<div style="margin:6px 0 0"><button class="yb-btn is-tonal">Keep on this device · 2 books from Grimmory</button></div>'
            '<p class="yb-supporting" style="margin:0">Run Sync now on the server&#39;s page to make Discard available.</p></div>')


def source_page():
    """A connected server: its card, what is in it, then the rows that act or open a page of their own."""
    server = (f'<div class="yb-row">{source_mark("cloud")}<span class="yb-row-text"><span class="yb-row-title">Kavita</span>'
              f'<span class="yb-supporting has-dot is-good">Connected · reader</span></span><button class="yb-icon-btn">{ic("edit")}</button></div>')
    rows = [
        row("Sync now", "Synced today at 09:12", "refresh", None),
        row("Reading progress sync", "1 book needs your choice", "history"),
        row("Fast sync", "Only what changed on the server lately", "bolt", None),
        row("Cached covers", "2 covers didn&#8217;t download", "layers"),
        row("Reading defaults", "Layout and direction by library", "menu_book"),
    ]
    return (f'{group(None, [server])}'
            '<div style="display:flex;align-items:baseline;gap:8px"><b style="font:790 20px/24px var(--font-sans)">Library</b>'
            f'<span class="yb-supporting">15,821 items</span></div>{group(None, rows)}')


def theme_page():
    light = [("Paper", "#fff8f0", "#405f6b", "#476a53", "#86504e"), ("Sepia Reading", "#f7ebd8", "#665037", "#5f5941", "#7b4e3f"), ("Panel Pop", "#fffdf6", "#006e8f", "#c8176b", "#8a6500")]
    dark = [("Graphite", "#101214", "#c9b6ff", "#c4cfd8", "#e4b8a7"), ("High Contrast", "#000000", "#ffffff", "#ffd166", "#82d4ff"), ("OLED Reader", "#000000", "#b9c7ff", "#bfc6d8", "#e5b8c8")]
    tiles_l = "".join(theme_tile(*t) for t in light)
    tiles_d = "".join(theme_tile(*t, selected=(t[0] == "Graphite")) for t in dark)
    return (f'<p class="yb-supporting" style="margin:0">Use neutral dark surfaces with stronger layer contrast for repeated browsing.</p>'
            f'<section class="yb-group"><h3 class="yb-group-label">Light</h3><div style="display:grid;grid-template-columns:repeat(3,1fr);gap:16px">{tiles_l}</div></section>'
            f'<section class="yb-group"><h3 class="yb-group-label">Dark</h3><div style="display:grid;grid-template-columns:repeat(3,1fr);gap:16px">{tiles_d}</div></section>')


# ------------------------------------------------------------------ Settings
W, H = 1280, 800
settings_expanded = f"""
<div class="yb-device" style="width:{W}px;height:{H}px">
  {statusbar()}
  <div class="yb-device-body">
    {rail("Settings")}
    <div class="yb-pane" style="--yb-gutter:24px">
      <div style="position:absolute;top:84px;left:24px;width:320px;display:flex;flex-direction:column;gap:24px">{hub()}</div>
      <div style="position:absolute;top:84px;left:368px;right:24px;display:flex;flex-direction:column;gap:24px;max-width:800px">{theme_page()}</div>
      <div class="yb-spec">{g(24)}{g(344)}{g(368)}<span class="t" style="left:28px;top:30px">24 gutter</span><span class="t" style="left:140px;top:52px">320 list pane</span><span class="t" style="left:346px;top:30px">24</span>{h(84)}<span class="t" style="left:700px;top:62px">84 content top, both panes</span></div>
    </div>
  </div>
</div>"""

settings_sync_expanded = f"""
<div class="yb-device" style="width:{W}px;height:{H}px">
  {statusbar()}
  <div class="yb-device-body">
    {rail("Settings")}
    <div class="yb-pane" style="--yb-gutter:24px">
      <div style="position:absolute;top:84px;left:24px;width:320px;display:flex;flex-direction:column;gap:24px">{hub(selected="Reading progress sync", supporting={"Grimmory": ("Synced yesterday · 2 books need your choice · 1 reading upload failed · 2 reading updates waiting", "neutral"), "Reading progress sync": "5 changes waiting"})}</div>
      <div style="position:absolute;top:84px;left:368px;right:24px;display:flex;flex-direction:column;gap:24px;max-width:800px">{sync_page()}</div>
      <div class="yb-spec">{g(24)}{g(344)}{g(368)}{h(84)}<span class="t" style="left:700px;top:62px">84 content top, both panes</span></div>
    </div>
  </div>
</div>"""

settings_source_expanded = f"""
<div class="yb-device" style="width:{W}px;height:{H}px">
  {statusbar()}
  <div class="yb-device-body">
    {rail("Settings")}
    <div class="yb-pane" style="--yb-gutter:24px">
      <div style="position:absolute;top:84px;left:24px;width:320px;display:flex;flex-direction:column;gap:24px">{hub(selected="Kavita", show_orbit=True, supporting={"Kavita": ("Synced 09:12 · 1 book needs your choice", "neutral"), "Reading progress sync": "1 book no longer in your library", "Source order": "Kavita, Grimmory, Local, BookOrbit"})}</div>
      <div style="position:absolute;top:84px;left:368px;right:24px;display:flex;flex-direction:column;gap:24px;max-width:800px">{source_page()}</div>
      <div class="yb-spec">{g(24)}{g(344)}{g(368)}{h(84)}<span class="t" style="left:700px;top:62px">84 content top, both panes</span></div>
    </div>
  </div>
</div>"""

PW, PH = 412, 915
settings_compact = f"""
<div class="yb-device yb-compact" style="width:{PW}px;height:{PH}px">
  {statusbar()}
  <div class="yb-device-body">
    <div class="yb-pane">
      <div class="yb-bar"><button class="yb-icon-btn">{ic("menu")}</button></div>
      <div class="yb-scroll">{hub(selected_theme=False, show_orbit=True, supporting={"Grimmory": ("Synced 18:36 · 1 book needs your choice", "neutral"), "Reading progress sync": "1 book no longer in your library", "Source order": "Kavita, Grimmory, Local, BookOrbit"})}</div>
      <div class="yb-spec">{g(16)}{g(PW - 16)}<span class="t" style="left:20px;top:30px">16</span>{h(84)}<span class="t" style="left:300px;top:62px">84</span></div>
    </div>
  </div>
</div>"""

comp("SettingsScreen", "Screens", 3500, """
# Settings

The settings hub and its pages, on the frame in Layout and spacing.

- **The hub** starts with its name, Settings, in the display face, then its first group, Appearance. It has no bar on any window.
- **Expanded: two panes on one top line.** The hub is the 320 list pane on the gutter; the open page follows 24 later and is at most 800 wide. The page starts with its name on the line of the hub's "Settings", a hairline under it, then its first line; a page opened from another has Back before the name.
- **Gutter 24** from Medium, 16 on phones; the panes are a gutter apart. A page has one left edge: its name, group labels, icons, words and hairlines all start on it. A row's touch area and its selected wash reach 8 past that edge.
- A page opened on Compact or Medium has Back in a tonal circle and its name beside it in the heading face (`headlineMedium`, 28 sp; smaller only when a long name or larger text needs it), in the bar. The bar has no glass until something scrolls under it.
- **On the iPhone** (decided 2026-12-07):
  - The Settings tab is the hub, with no buttons at the top; a page is pushed with Back and its name beside it, as large as on Android, and the system's back swipe leaves it.
  - **Theme:** the Device group holds one entry, System, which follows the phone's appearance: Paper in light, Graphite in dark. There is no dynamic colour.
  - **About** holds Version (a plain row, no update check) and Open-source licenses. Check for updates daily is gone, with the updater.
  - **Source order** orders the Library tab's source menu. It and Filter chips reorder by the drag handle.
  - **The sign-in form** is one column; the password field offers the system's saved passwords.
- The open page is marked by the selected hub row (Loop's wash) as well as by its name.
- **Theme.** A switch, Follow device appearance ("Paper by day, Graphite by night"), then tiles of one height in groups: Dark, Light, From this device (the wallpaper's colours). A tile is the theme itself: "Aa" in its accent on its ground. The one in use has the accent's ring and a check; while the device decides, its two tiles say "by day" and "by night". Picking a tile turns the switch off.
- **A server's problem is said in plain words**, with what still works or what to check: "Can't reach Grimmory. Showing what's on this device." A server that answers with a fault of its own (5xx) reads "Kavita isn't working right now." The raw error is behind Details.
- **The sign-in form** starts empty. A grey example address shows the form an address takes; no build carries a real one.

## The hub

- **Every row says its value**, not what its page is for: a server's row its state ("Synced 09:12", "Synced yesterday", "Offline", "Checking", "Syncing", "Not connected") after the status dot (`AppSettingsRow(supportingTone)`: Good while connected, Neutral otherwise); Filter chips how many each library shows ("8 in Kavita, 6 in Grimmory"); Source order the order ("Kavita, Grimmory, Local"). Nothing claims which source opens on launch: launch restores where you were.
- **Groups:** Appearance (Theme); Sources (one row per server, then Reading progress sync, which is about those servers); Library (Filter chips, Tags, Source order); About (Version, Check for updates daily, Open-source licenses).

**Owner’s decision, 31 December 2026.** Kavita and Grimmory say “Synced 18:36”. BookOrbit says “Full sync 19:21” for the last full sync, even after a later automatic refresh. Append that server’s unsent reading after a middle dot. Count each missing book once, then failed uploads, then queued updates. For example, “1 book needs your choice · 1 reading upload failed · 2 reading updates waiting”. Use “2 books need your choice”, “2 reading uploads failed” and “1 reading update waiting” as appropriate. Name list edits separately.

## A server's page

Connected, top to bottom:

- **The server** (Loop's card). The source's mark (`SourceMark`: its icon on a 44 tile of its own colour, Grimmory in the accent, Kavita in the highlight, Local in the positive green), the address, and under it the state's dot with "Connected · reader · backup books.example.com". A pencil at the end opens Edit account. A connection or sync error stands above it as one plain line, with Details for the raw one.
- **Library** (owner’s decision, 31 December 2026). Show the catalogue count beside the heading, “1 item” or “15,821 items”. Each comic issue counts separately. Omit the cover strip here. Keep the previews in first sync, the source picker and Cached covers.
- **Reading progress sync** (owner’s decision, 31 December 2026). Only when this server has outstanding uploads or choices, place one `AppSettingsRow` immediately below **Sync now** with the same wording as the server row. It opens Reading progress sync with only this server’s queue, choices and counts. Back returns to this server.
- **Rows.** **Sync now** does it on a tap: "Synced today at 09:12" under it, or the step and an `AppProgressBar` the row's width while it runs. Kavita adds **Fast sync**, a row of its own ("Only what changed on the server lately"), not a hidden •••. **Cached covers** and **Reading defaults** open pages and have a chevron. When covers failed the row says so in `alert` ("2 covers didn't download"); while they load it carries the bar.

Not connected, the page is the source's mark, one line that says what signing in brings, and the form.

**Pages opened from it** stand in the same pane (pushed on a phone), with Back to the server's page; the hub keeps the server's row selected. None of them is a sheet: a form, a list of failures and a row of choices per library each need the room.

- **Edit account.** The sign-in form with the saved values, one column, at most 480 wide, then Reconnect. Leaving without reconnecting puts the saved values back. A successful reconnect returns to the server's page.
- **Cached covers.** "34 of 36" in the figure style beside a fan of three covers, "Loaded in the last run", and the meter, a tick per cover (36 at most). Then the covers that failed, each with its reason, Retry failed covers, Preload covers, and Remove cached covers in `danger`. With no run to report, explain what preloading is for. Below the actions, count files separately from the last run, for example “600 files on device, including originals and thumbnails.” Keep the three previews cache-only after removal until the user leaves this page or starts a preload.
- **Reading defaults.** One line on top, "Comics in each library open this way, unless you picked something else for a book or a series in the reader.", then per library its name, Direction (Left to right / Right to left) and Open as (Paged / Scroll), side by side from 640 wide.

## First launch and adding a server

"Where are your books?", a server's sign-in, connecting, what went wrong and the first sync are one page frame (`SourceStartPage`).

- **Expanded: two columns**, centred on the height. The statement stands at the start (the source's mark, the headline, one line in the synopsis face), what you do about it at the end: the choices, the form, or the actions, at most 440 wide.
- **Compact and Medium: one column.** A short state (Connecting, Can't connect, Your first sync, Your library is here) and the choices sit in the middle of the height; the form starts at the top, so the keyboard never moves it.

## Source order

Each row has its place ("01"), the source's mark, its name and what is in it ("36 books", "Not connected"), arrows for one step and the drag handle.

## Reading progress sync

What waits to upload, and why. With nothing waiting it says "Up to date" and "Everything is uploaded".

- **Waiting uploads.** "3 pending" in the heading style, "Since 30 Oct · Last tried today at 09:14" under it and Retry now at the end, in the accent (green is for what went well). Then a group per server: a book's uploads of one kind on one `AppBookRow` with its cover, "Waiting" or "Failed" at the end, and under the group the server's last error in plain words, the raw one behind Details.
- **Upload details** (owner’s decision, 31 December 2026). Name a Journal edit “Rating”, “Review” or “Rating and review” when field receipts identify the edit. Otherwise say “Rating or review”, even when a value is present. Reading events appear as “Reading status”. Show six grouped rows per server. “and N more” opens the rest of that server’s queue in place.
- **Books no longer in your library** (30 December 2026). Show one row per book with its saved cover and a line like “Grimmory · Progress, 2 reading sessions”. Use the catalogue title for highlights too. Match books by ID. A server with no books here may still be loading or signed out. Keep its uploads waiting until removal is known.
- **Keep on this device** stops uploads only for the book IDs shown in its group and keeps their reading on this device. The general Reading progress sync row opens all servers. Each Keep button there names the distinct book count and the servers in its group, for example “Keep on this device · 2 books from Kavita and Grimmory”. BookOrbit’s unavailable uploads have their own group with Keep and **Discard unavailable BookOrbit uploads**. Its confirmation mentions reading and highlights.
- **Discard** (owner’s decision, 31 December 2026). For Grimmory and Kavita, offer Discard directly below Keep for books missing after a successful full sync this run. If a fast refresh changes the catalogue, hide Discard for that server until the next successful full sync. Only when a book needs a choice and awaits full sync confirmation, show this line under Keep. “Run Sync now on the server's page to make Discard available.” Use the same settings row as BookOrbit, one per book. When several books are shown, name the book and server under each Discard action. Hide it while loading, after a failed sync and for ordinary waiting or failed uploads. The confirmation names each affected book as shown and lists only its unsent changes on this device (place, rating or review, reading time). For a rating or review, say “This cancels the unsent rating or review upload. A later sync may replace or remove it on this device.” Use **Cancel** and destructive **Discard**. A server page acts only on that server’s displayed books.
- **Counts.** The server row, Reading progress sync row and page count each waiting upload and each unavailable book once. With both, say “5 changes waiting” on the shared Reading progress sync row and “5 waiting” above “3 to upload · 2 books need your choice” on the page. Retry applies to uploads only. With just removed books, say “1 book no longer in your library” on the shared row and “1 book needs your choice” on the page. Reserve the green check for a completed check with no waits, choices or warnings.
""", f"""
<div class="yb" style="padding:16px">
  {TOGGLE}
  <div id="screens" style="display:flex;flex-direction:column;gap:28px">
    <div><div class="yb-caption" style="margin-bottom:8px">Expanded, 1280 × 800: rail, hub, Theme page</div>{settings_expanded}</div>
    <div><div class="yb-caption" style="margin-bottom:8px">Expanded: a connected server's page (Kavita)</div>{settings_source_expanded}</div>
    <div><div class="yb-caption" style="margin-bottom:8px">Expanded: Reading progress sync, two books waiting and two no longer in the library</div>{settings_sync_expanded}</div>
    <div style="display:flex;gap:28px;align-items:flex-start">
      <div><div class="yb-caption" style="margin-bottom:8px">Compact, 412: the hub</div>{settings_compact}</div>
      <div class="yb-caption" style="max-width:520px;padding-top:24px;line-height:20px">
        Switch on <b>Show spacing</b> to see the gutter, the list pane and the content-top line. The rows, groups and panels are the kit's (AppSettingsGroup, AppSettingsRow); nothing here is hand-made.
      </div>
    </div>
  </div>
</div>""", width=1312, page=True, script=TOGGLE_SCRIPT)

# ------------------------------------------------------------------ Library home (Medium portrait)
LW, LH = 800, 1010
cols = 4


def reading_card(width, height, cover_w, lines, title_font="500 22px/28px", tall=False):
    """The reading card: `surface-card`, the cover, the label, title and lines, the bar; ••• at the top end."""
    pieces = ('<div style="flex:1;display:flex;gap:2px;height:4px">'
              + "".join(f'<i style="flex:{w};border-radius:2px;background:linear-gradient(to right,var(--primary) {f}%,color-mix(in srgb,var(--on-surface) 14%,transparent) {f}%)"></i>'
                        for w, f in [(12, 100), (18, 40), (16, 0), (20, 0), (14, 0), (20, 0)])
              + '</div>')
    label = '<span style="font:500 12px/18px var(--font-sans);color:var(--on-surface-variant)">24% · 2 h 10 min left</span>'
    # Beside the shelves the column is narrow: the percentage over the bar; on its own, beside it.
    bar = (f'<div style="display:flex;flex-direction:column;gap:8px">{label}<div style="display:flex">{pieces}</div></div>' if tall
           else f'<div style="display:flex;align-items:center;gap:8px">{pieces}{label}</div>')
    text_lines = "".join(
        f'<span style="font:500 13px/18px var(--font-sans);opacity:.74;margin-top:2px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis">{line}</span>'
        for line in lines)
    return (f'<div style="position:relative;flex:none;width:{width}px;height:{height}px;box-sizing:border-box;background:var(--surface-card);color:var(--on-surface);'
            f'border-radius:var(--radius-container);padding:20px;display:flex;gap:16px">'
            f'<div style="flex:none;width:{cover_w}px">{cover(0, width=cover_w, font=max(8, cover_w // 10))}</div>'
            f'<div style="flex:1;min-width:0;display:flex;flex-direction:column">'
            f'<span class="yb-overline" style="opacity:1;color:var(--primary);padding-right:28px">Continue reading · today</span>'
            f'<span style="font:{title_font} var(--font-book);margin-top:4px;padding-right:28px">The Lantern Keepers</span>'
            f'{text_lines}<span style="flex:1"></span>{bar}</div>'
            f'<span style="position:absolute;top:10px;right:10px;color:var(--on-surface-variant)">{ic("more_horiz", 20)}</span></div>')
def comic_pile(i):
    """A comic series: the cover with square corners and no spine, two darker copies under it (AppCoverShape.comicPile)."""
    bg = COVERS[i % len(COVERS)][2]
    return f'<div class="yb-pile" style="--yb-pile:{bg}">{cover(i).replace('class="yb-cover"', 'class="yb-cover is-comic"')}</div>'


grid_tiles = "".join(
    f'<div style="display:flex;flex-direction:column;gap:6px">{comic_pile(5) if comic else cover(i)}<div style="display:flex;justify-content:space-between;align-items:flex-start"><div style="min-width:0"><div class="yb-book-title{" is-comic" if comic else ""}" style="font-size:14px">{t}</div><div class="yb-caption">{m}</div></div><span style="color:var(--on-surface-variant)">{ic("more_horiz", 20)}</span></div></div>'
    for i, (t, m, comic) in enumerate([("Ferry Notes", "", False), ("The Lantern Keepers", "4%", False), ("Quiet Engines", "Finished", False), ("Star Courier", "22 issues · 3 read", True)])
)
strip_tiles = "".join(
    f'<div style="width:176px;display:flex;flex-direction:column;gap:6px">{cover(i)}<div class="yb-book-title" style="font-size:14px">{t}</div><div class="yb-caption">{m}</div></div>'
    for i, (t, m) in [(1, ("Дом у реки", "96%")), (5, ("Star Courier #2", "58%"))]
)
library = f"""
<div class="yb-device" style="width:{LW}px;height:{LH}px">
  {statusbar()}
  <div class="yb-device-body">
    <div class="yb-pane" style="--yb-gutter:24px">
      <div class="yb-bar is-centred"><span class="yb-bar-lead"><button class="yb-icon-btn">{ic("menu")}</button></span><div class="yb-search">{ic("search")}<span>Search Kavita</span></div><span class="yb-bar-trail"><button class="yb-icon-btn">{ic("download")}</button><button class="yb-icon-btn">{ic("more_horiz")}</button></span></div>
      <div class="yb-scroll">
        {reading_card(LW - 48, 160, 80, ("Oona Fitch · Chapter 1 of 6",))}
        <div style="display:flex;flex-direction:column;gap:8px">
          <div style="display:flex;align-items:center"><div class="yb-tabs" style="flex:1"><span class="yb-tab is-selected">In progress <span class="yb-count">3</span></span><span class="yb-tab">Up next <span class="yb-count">1</span></span><span class="yb-tab">Finished <span class="yb-count">12</span></span></div><button class="yb-btn is-text">See all</button></div>
          <div style="display:flex;gap:16px">{strip_tiles}</div>
        </div>
        <div style="display:flex;flex-direction:column;gap:8px">
          <div style="display:flex;align-items:center;gap:8px"><h2 class="yb-section-heading" style="flex:1">All books <span class="yb-count">1,474</span></h2><span class="yb-chip">{ic("filter_list")}Filters</span><span class="yb-chip">{ic("tune")}Last read</span></div>
          <div style="display:grid;grid-template-columns:repeat({cols},1fr);gap:16px">{grid_tiles}</div>
        </div>
      </div>
      <div class="yb-spec">{g(24)}{g(LW - 24)}<span class="t" style="left:28px;top:30px">24 gutter</span><span class="t" style="left:{LW - 46}px;top:30px">24</span>{h(84)}<span class="t" style="left:560px;top:90px">84 content top</span></div>
    </div>
  </div>
</div>"""

# Expanded landscape: the card over 2 of the 6 columns beside the shelves, whose strip is Small (96).
EW, EH = 1280, 800
small_strip = "".join(
    f'<div style="width:96px;flex:none;display:flex;flex-direction:column;gap:6px">{cover(i, width=96, font=9)}<div class="yb-book-title" style="font-size:14px">{t}</div><div class="yb-caption">{m}</div></div>'
    for i, (t, m) in [(1, ("Дом у реки", "96%")), (5, ("Star Courier #2", "58%")), (2, ("Quiet Engines", "12%")), (3, ("Moths of Lisbon", "41%")), (4, ("Glass Meridian", "70%")), (6, ("The Salt Orchard", "3%")), (7, ("Paper Cranes", "88%"))]
)
wide_tiles = "".join(
    f'<div style="display:flex;flex-direction:column;gap:6px">{cover(i)}<div style="display:flex;justify-content:space-between;align-items:flex-start"><div style="min-width:0"><div class="yb-book-title" style="font-size:14px">{t}</div><div class="yb-caption">{m}</div></div><span style="color:var(--on-surface-variant)">{ic("more_horiz", 20)}</span></div></div>'
    for i, (t, m) in enumerate([("Ferry Notes", ""), ("The Lantern Keepers", "4%"), ("Quiet Engines", "Finished"), ("Moths of Lisbon", "Finished"), ("Glass Meridian", "70%"), ("Star Courier #2", "58%")])
)
library_wide = f"""
<div class="yb-device" style="width:{EW}px;height:{EH}px">
  {statusbar()}
  <div class="yb-device-body">
    {rail("Kavita")}
    <div class="yb-pane" style="--yb-gutter:24px">
      <div class="yb-bar is-centred"><span class="yb-bar-lead"></span><div class="yb-search">{ic("search")}<span>Search Kavita</span></div><span class="yb-bar-trail"><button class="yb-icon-btn">{ic("download")}</button><button class="yb-icon-btn">{ic("more_horiz")}</button></span></div>
      <div class="yb-scroll">
        <div style="display:flex;gap:16px;align-items:stretch">
          {reading_card(370, 236, 131, ("Oona Fitch", "Chapter 1 of 6 · The Ferry"), title_font="500 22px/28px", tall=True)}
          <div style="flex:1;min-width:0;display:flex;flex-direction:column;gap:14px;overflow:hidden">
            <div style="display:flex;align-items:center"><div class="yb-tabs" style="flex:1"><span class="yb-tab is-selected">In progress <span class="yb-count">8</span></span><span class="yb-tab">Up next <span class="yb-count">1</span></span><span class="yb-tab">Finished <span class="yb-count">12</span></span></div><button class="yb-btn is-text">See all</button></div>
            <div style="display:flex;gap:16px">{small_strip}</div>
          </div>
        </div>
        <div style="display:flex;flex-direction:column;gap:8px">
          <div style="display:flex;align-items:center;gap:8px"><h2 class="yb-section-heading" style="flex:1">All books <span class="yb-count">1,474</span></h2><span class="yb-chip">{ic("filter_list")}Filters</span><span class="yb-chip">{ic("tune")}Last read</span></div>
          <div style="display:grid;grid-template-columns:repeat(6,1fr);gap:16px">{wide_tiles}</div>
        </div>
      </div>
    </div>
  </div>
</div>"""

# The phone's Library: books lying behind the list. The numbers are LibraryFoldMetrics', for 390 x 844 with a status bar of 47.
FW, FH, FSTATUS = 390, 844, 47
PILE_ICON = ('<svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round">'
             '<path d="M8 4.5h8v15H8ZM4.5 7.5v9M1.8 9.5v5M19.5 7.5v9M22.2 9.5v5"/></svg>')
FOLD_COVERS = [(4, 0), (1, 1), (6, -1), (3, 2), (0, -2)]


def fold_ramp(value, start, end):
    share = max(0, min(1, (value - start) / (end - start)))
    return share * share * (3 - 2 * share)


def library_fold(progress, tones, title, author, facts, paper=False):
    """The Library with its list [progress] of the way up: 0 open, 1 the bar."""
    height = 481 - FSTATUS
    top = FSTATUS + 59 + (height - 59) * (1 - progress)
    rise, near = fold_ramp(progress, .1, 1), 1 - fold_ramp(progress, 0, .5)
    width = 160 + (34 - 160) * fold_ramp(progress, 0, 1)
    left = 115 + (20 - 115) * rise
    y = FSTATUS + 65 + (2 - 65) * rise
    covers = ""
    for book, place in reversed(FOLD_COVERS):
        side = (place > 0) - (place < 0)
        aside, size, shade = {0: (0, 1, 0), 1: (.6, .8, .3), 2: (.82, .67, .52)}[abs(place)]
        if place and near <= 0:
            continue
        covers += (f'<span style="position:absolute;left:{left + side * aside * near * width:.1f}px;top:{y:.1f}px;width:{width:.1f}px;'
                   f'opacity:{1 if not place else near:.2f};transform:scale({size});border-radius:{max(2, width / 32):.0f}px;overflow:hidden;'
                   f'box-shadow:0 2px 5px rgb(0 0 0/.3),0 16px 20px -6px rgb(0 0 0/.5)">{cover(book, round(width), max(3, round(width / 11)))}'
                   f'<i style="position:absolute;inset:0;background:rgb(10 8 16/{shade})"></i></span>')
    words = 1 - fold_ramp(progress, .03, .34)
    small = fold_ramp(progress, .62, .96)
    name = 1 - fold_ramp(progress, .2, .5)
    glass = "display:inline-flex;align-items:center;justify-content:center;height:40px;border-radius:20px;background:rgb(255 255 255/.13);gap:6px"
    number = (f'<span style="{glass};padding:0 13px;font:780 15px/1 var(--font-sans);opacity:{name:.2f}">{PILE_ICON}8</span>' if progress < .5
              else f'<span style="{glass};width:40px">{ic("search", 20)}</span>')
    ground, ink = ("#fff", "#17191e") if paper else ("#101318", "#f1f2f5")
    tiles = "".join(f'<div>{cover(i, 171, 15)}<div style="font:500 14px/20px var(--font-book);margin-top:6px">{name_}</div></div>'
                    for i, name_ in [(i, COVERS[i][0]) for i in (0, 2, 5, 7, 3, 6)])
    share = 33
    return f"""<div style="position:relative;width:{FW}px;height:{FH}px;overflow:hidden;border-radius:36px;flex:none;color:#fff;{tone_field(tones)}">
  <div style="position:absolute;left:28px;top:15px;font:700 14px/18px var(--font-sans)">10:48</div>
  <div style="position:absolute;left:20px;right:12px;top:{FSTATUS}px;height:59px;display:flex;align-items:center;gap:4px">
    <b style="flex:1;font:800 23px/30px var(--font-sans);letter-spacing:-.8px;opacity:{name:.2f}">Kavita &#8964;</b>{number}
    <span style="{glass};width:40px">{ic("download", 20)}</span><span style="{glass};width:40px">{ic("more_horiz", 20)}</span></div>
  <div style="position:absolute;left:66px;top:{FSTATUS + 10}px;opacity:{small:.2f}"><b style="font:780 15.5px/18px var(--font-sans);letter-spacing:-.6px">{title}</b>
    <i style="display:block;margin-top:7px;width:150px;height:3px;border-radius:2px;background:linear-gradient(90deg,#fff {share}%,rgb(255 255 255/.24) 0)"></i></div>
  {covers}
  <div style="position:absolute;left:0;right:0;top:{FSTATUS + 65 + 240 + 15 - 158 * progress:.0f}px;text-align:center;opacity:{words:.2f}">
    <b style="font:800 27px/30px var(--font-sans);letter-spacing:-1.4px">{title}</b><span style="position:absolute;right:24px;top:4px;opacity:.86">{ic("more_horiz", 20)}</span>
    <div style="font:650 15px/20px var(--font-sans);opacity:.86;margin-top:3px">{author}</div>
    <i style="display:block;margin:12px auto 7px;width:250px;height:5px;border-radius:3px;background:linear-gradient(90deg,#fff {share}%,rgb(255 255 255/.24) 0)"></i>
    <div style="width:250px;margin:auto;display:flex;justify-content:space-between;font:620 12.5px/17px var(--font-sans)">{"".join(f"<span>{f}</span>" for f in facts)}</div></div>
  <div style="position:absolute;left:0;right:0;top:{top:.0f}px;height:{FH}px;border-radius:28px 28px 0 0;background:{ground};color:{ink};box-shadow:0 -10px 44px rgb(0 0 0/{.22 + .18 * progress:.2f})">
    <i style="position:absolute;left:177px;top:7px;width:36px;height:4px;border-radius:2px;background:currentColor;opacity:.2"></i>
    <div style="display:flex;align-items:center;padding:16px 16px 12px"><b style="flex:1;font:800 22px/30px var(--font-sans);letter-spacing:-.9px">All books <span style="opacity:.6">1,474</span></b>{ic("filter_list", 20)}&nbsp;&nbsp;{ic("tune", 20)}</div>
    <div style="display:grid;grid-template-columns:1fr 1fr;gap:16px;padding:0 16px">{tiles}</div></div>
</div>"""


LIBRARY_FOLD = "".join(
    f'<div style="display:flex;flex-direction:column;gap:8px"><span class="yb-caption">{label}</span>{library_fold(at, TONES[tone], *book, paper=paper)}</div>'
    for label, at, tone, paper, book in [
        ("At rest", 0, "Violet", False, ("Glass Meridian", "J. R. Okafor", ("33%", "Page 66 of 200", "1 h left"))),
        ("A third up", 1 / 3, "Violet", False, ("Glass Meridian", "J. R. Okafor", ("33%", "Page 66 of 200", "1 h left"))),
        ("Up: the bar", 1, "Violet", False, ("Glass Meridian", "J. R. Okafor", ("33%", "Page 66 of 200", "1 h left"))),
        ("At rest, Paper", 0, "Green", True, ("Glass Meridian", "J. R. Okafor", ("33%", "Page 66 of 200", "1 h left"))),
    ]
)

# The Library on a wide tablet, 1280 x 800 with the rail of 88: the list beside the pane, on its way, beside the strip.
TW, TH, TRAIL, TSTATUS = 1280, 800, 88, 30


def library_slide(progress, tones, paper=False):
    """[progress] 0 is beside the open pane, 1 beside the strip."""
    pane = 400 + (108 - 400) * progress
    rise, size = fold_ramp(progress, .1, 1), 236 + (60 - 236) * fold_ramp(progress, 0, 1)
    middle, top = (400 + (108 - 400) * rise) / 2, 82 + (74 - 82) * rise
    near, words = 1 - fold_ramp(progress, 0, .5), 1 - fold_ramp(progress, .03, .45)
    covers = ""
    for book, place in reversed(FOLD_COVERS):
        side = (place > 0) - (place < 0)
        aside, scale, shade = {0: (0, 1, 0), 1: (.6, .8, .3), 2: (.82, .67, .52)}[abs(place)]
        if place and near <= 0:
            continue
        covers += (f'<span style="position:absolute;left:{middle - size / 2 + side * aside * near * size:.1f}px;top:{top:.1f}px;width:{size:.1f}px;'
                   f'opacity:{1 if not place else near:.2f};transform:scale({scale});border-radius:{max(3, size / 32):.0f}px;overflow:hidden;'
                   f'box-shadow:0 2px 5px rgb(0 0 0/.3),0 16px 20px -6px rgb(0 0 0/.5)">{cover(book, round(size), max(5, round(size / 11)))}'
                   f'<i style="position:absolute;inset:0;background:rgb(10 8 16/{shade})"></i></span>')
    track = "linear-gradient(90deg,#fff 33%,rgb(255 255 255/.24) 0)"
    glass = "display:inline-flex;align-items:center;gap:8px;border-radius:27px;background:rgb(255 255 255/.13)"
    ground, ink, chip = ("#fff", "#17191e", "rgb(23 25 30/.07)") if paper else ("#101318", "#f1f2f5", "rgb(255 255 255/.08)")
    columns, laid = (6, 1036) if progress > .5 else (4, 744)
    cell = (laid - 20 * (columns - 1)) / columns
    tiles = "".join(
        f'<div style="opacity:{1 if n < columns or progress in (0, 1) else .1}">{cover(n % len(COVERS), round(cell), 13)}'
        f'<div style="font:500 14px/20px var(--font-book);margin-top:8px">{COVERS[n % len(COVERS)][0]}</div></div>' for n in range(columns * 3))
    button = f"display:inline-flex;align-items:center;justify-content:center;gap:8px;height:40px;border-radius:20px;background:{chip}"
    rail = "".join(f'<span style="display:grid;align-content:center;justify-items:center;gap:4px;width:72px;height:64px;border-radius:22px;font:{800 if not n else 600} 12px/16px var(--font-sans);{"background:rgb(255 255 255/.15);box-shadow:inset 0 0 0 1px rgb(255 255 255/.2)" if not n else "color:rgb(255 255 255/.72)"}">{ic(icon, 24)}{label}</span>'
                   for n, (icon, label) in enumerate([("menu_book", "Kavita"), ("folder", "Local"), ("list", "Lists"), ("history", "Journal"), ("settings", "Settings")]))
    return f"""<div style="width:{TW * .72:.0f}px;height:{TH * .72:.0f}px;flex:none"><div style="position:relative;width:{TW}px;height:{TH}px;overflow:hidden;border-radius:24px;transform:scale(.72);transform-origin:0 0;color:#fff;{tone_field(tones)}">
  <div style="position:absolute;left:20px;top:7px;font:700 13px/16px var(--font-sans)">10:48</div>
  <div style="position:absolute;left:0;top:{TSTATUS}px;bottom:0;width:{TRAIL}px;display:flex;flex-direction:column;align-items:center;padding-top:12px">{rail}</div>
  <div style="position:absolute;left:{TRAIL}px;top:{TSTATUS}px;right:0;bottom:0;overflow:hidden">
    <span style="{glass};position:absolute;left:246px;top:14px;height:40px;padding:0 14px;font:740 14.5px/1 var(--font-sans);opacity:{1 - fold_ramp(progress, .05, .5):.2f}">{PILE_ICON}8 in progress</span>
    {covers}
    <div style="position:absolute;left:{-90 * progress:.0f}px;top:460px;width:400px;text-align:center;opacity:{words:.2f}">
      <b style="font:800 31px/35px var(--font-sans);letter-spacing:-1.6px">Glass Meridian</b>
      <div style="font:650 16px/23px var(--font-sans);opacity:.86">J. R. Okafor</div>
      <i style="display:block;margin:18px auto 7px;width:280px;height:5px;border-radius:3px;background:{track}"></i>
      <div style="width:280px;margin:auto;display:flex;justify-content:space-between;font:620 12.5px/17px var(--font-sans)"><span>33%</span><span>Page 66 of 200</span><span>1 h left</span></div>
      <span style="{glass};margin-top:22px;width:240px;height:54px;padding:0 20px;font:740 16px/1 var(--font-sans)">{ic("menu_book", 20)}<span style="flex:1;text-align:start">Continue</span>{ic("arrow_forward", 20)}</span></div>
    <div style="position:absolute;left:0;top:178px;width:108px;text-align:center;opacity:{fold_ramp(progress, .72, .96):.2f}"><b style="font:780 14px/19px var(--font-sans)">33%</b>
      <i style="display:block;margin:6px auto;width:60px;height:3px;border-radius:2px;background:{track}"></i></div>
    <div style="position:absolute;left:{pane:.0f}px;top:0;bottom:0;width:1200px;background:{ground};color:{ink};border-radius:28px 0 0 0;box-shadow:-10px 0 44px rgb(0 0 0/.42)">
      <i style="position:absolute;left:8px;top:361px;width:4px;height:48px;border-radius:2px;background:currentColor;opacity:.24"></i>
      <div style="position:absolute;left:24px;top:14px;width:{TW - TRAIL - pane - 48:.0f}px;display:flex;align-items:center;gap:8px;height:40px"><b style="flex:1;font:800 22px/30px var(--font-sans);letter-spacing:-.9px">All books <span style="opacity:.6">1,474</span></b>
        <span style="{button};width:40px">{ic("search", 20)}</span><span style="{button};padding:0 14px;font:700 13px/1 var(--font-sans)">{ic("filter_list", 18)}Filter&nbsp;&nbsp;{ic("tune", 18)}Last read</span><span style="{button};width:40px">{ic("more_horiz", 20)}</span></div>
      <div style="position:absolute;left:24px;top:74px;width:{laid}px;display:grid;grid-template-columns:repeat({columns},1fr);gap:20px">{tiles}</div></div>
  </div>
</div></div>"""


LIBRARY_SLIDE = "".join(
    f'<div style="display:flex;flex-direction:column;gap:8px"><span class="yb-caption">{label}</span>{library_slide(at, TONES[tone], paper)}</div>'
    for label, at, tone, paper in [
        ("Beside the pane", 0, "Violet", False), ("Half way: the lower rows are faint while the columns change", .5, "Violet", False),
        ("Beside the strip", 1, "Violet", False), ("Beside the pane, Paper", 0, "Green", True),
    ]
)

comp("LibraryHome", "Screens", 4500, """
# Library home

Follow [the current prototype](../../../../loop-system/motion/index.html?idea=over) for the layout; the Library scene of Loop 1.0 (`Yabai.html?view=library`) is out of date. Use the top bar, the pile of books you are reading and the catalogue grid. On a landscape tablet, keep the navigation rail at the edge, the pile in the left pane and the scrolling catalogue beside it. The older static previews show legacy Shelf spacing only.

- **Gutters.** Use 16 on phones and 24 from Medium. The phone reading header extends to the window edges behind the toolbar while its text and controls stay inside the gutters.
- **Spacing.** Use a 16-unit grid gap. At the end of the grid leave the last row clear of system bars, the expanded dock and Back to top.
- **Cover size.** Tiny, Small, Medium, Large and Huge use nominal widths of 70, 96, 140, 176 and 240. Start at Large when there is no saved choice. Preserve existing preferences. Compare the [default Library](../../../../loop-system/screens/Yabai.html?view=library&os=iOS&size=0) and [Small](../../../../loop-system/screens/Yabai.html?view=small&os=iOS&size=0) separately. Changing the density resizes the catalogue. The books you are reading keep their size.
- **Cover shape** (the sort menu's View, under Cover size): an `AppSegmentedRow` with All the same (the default) and As printed. All the same crops every cover to 2:3. As printed keeps each cover's own proportions: the 2:3 slot stays, so the grid and its rows don't move, and the cover sits on the slot's bottom edge, centred, as wide as the slot when it is wider than 2:3 and as tall when it is taller. Its corners, hairline and badges follow the printed cover; a cover without art (the generated one) fills the slot. It applies everywhere a library cover is drawn: the grid, the pile, the book page, Lists and the journal.
- **Catalogue controls.** Place Filter and Sort in a common capsule with a one-unit divider. Give each its own accessible action. Use Filter with the active count, Sort on phones and the active sort key on a wide tablet. Keep applied values available for removal.
- **The reading pane's button.** One button, Hide reading pane and Show reading pane, before Search in the catalogue's row on a wide tablet. It changes between the pane and the strip; from the two wider places (**Four widths**) it brings the pane. Keep it reachable while scrolling. Omit it where no books lie beside the list: also while the sheet covers them (**The sheet alone**), and with nothing in progress.
- **The row's sizes** (decided 2026-12-27, Android; iPhone to follow). On a wide tablet the round buttons are drawn 38 high with icons of 18, Filter and Sort in their capsule 38 as well, 8 below the sheet's edge and 18 above the covers. Every touch is still 48. The same on a series' heading and a list's page. `librarySheet.commands` in tokens.json.
- **Sort is a menu** (decided 2026-12-27, Android; iPhone to follow). On a wide tablet it opens at its button as a [LoopMenu](../LoopMenu/README.md): the orders, the chosen one ticked with its direction, and a second tap on it turns it round. The covers' size and look come after a line, as "Cover size and look", which opens them in a sheet: they need a slider, and a menu closes at a tap. On a phone Sort stays a sheet. Filters stay a side sheet everywhere.
- **More options.** Use the [Library options sheet or panel](../AppMenu/README.md). Offer sort and display, selection, import and server refresh where available. Keep Sort and display available even when the catalogue heading has scrolled off screen. Show the current sort and cover size. Closing the menu without changing either should preserve the grid position.
- **Parallel layout.** Keep the rail and the reading pane in place during catalogue scrolling. Filters comes from the right edge over the page, like a book's details; the first filter picked there sends the list over the pane behind it.
- **The sheet alone** (decided 2026-12-27, Android; iPhone to follow). The books you are reading lie beside or behind the list in All titles and in a server library picked in the heading’s menu. On a series page, during a search or with a filter applied, the list’s sheet covers them. In progress, On hold, Dropped, Not started and On this device are filters too, as is a series in Local and Grimmory. Sizes are `librarySheet` in tokens.json.
  - **On a wide tablet** the sheet goes on to the rail, or over it in the full window (**Four widths**). The pane, the strip and the pane's button are not there. The back layer keeps the colour of the book in front (a series has its own), and shows it under the clock and the rail only.
  - **On a phone** the sheet covers the header up to 12 below the status bar; no books, no small bar. The Library's name, Downloads and •••, or the field of a search, lie on the sheet above the heading, the name in the muted colour, and all of it scrolls away with the list. A tablet standing up does the same.
  - **There and back is one movement** of the sheet: over the pane or the header as it goes over the strip (`AppMotion.listSlide`), on a phone as fast as the list folds (`AppMotion.listFold`). Another page's rows change on the moving sheet in the two beats of a screen change; the sheet itself never fades. The first visible book stays the first. The header opens again after a filter or a search if it was open before. With animations off it is there at once.
  - **Picking books** is not a filter: the pane stays, set aside, and on a phone the header waits behind the list.
  - **The library opened for a smart list** has its filters, so it is the sheet alone from the start. Closing Filters there in any way is its Cancel: the library doesn't stay behind with a list's filters. Adding books to a list isn't a filter.
- **Pull to return** (owner’s decision, 31 December 2026, [sketch D](../../../../sketches/library-handle/titles.html)). With a reading pile and a status, On this device, any extra filters or Show all search results, pull the sheet by its grip. Keep the results and chips on it until release, even at zero matches. The pile behind it is a preview and takes no input.
  - Start at Rail and pull towards the end edge to Pane, skipping Strip. From Full restore Rail first. On a phone or upright tablet pull the top grip down to the open header. Scrolling the results never triggers this. Taps still switch Rail and Full on a covered page and do nothing on the top grip.
  - From halfway through the actual travel show “All titles” beside the grip. Keep the cue inside the moving sheet. On a phone or upright tablet reserve a line above the results, towards the end edge from the top grip. On a landscape tablet run the label up the start gutter above the grip. Keep it clear of the rounded corner, pile text and catalogue at every scroll position. Shorten long names with an ellipsis. Hide it on reversal below halfway. Release with the cue visible to clear the view, filters and search together and settle at Pane or the open header. A short pull or cancellation springs back unchanged, whatever the speed. Keep the source, sort and front book. A single named library stays selected even beneath a status or search. Use its name as the cue.
  - Offer “All titles” as a TalkBack action. Announce the result in one Loop notice with Undo. Undo restores the view, every pick, the query, the covered sheet and the exact scroll place. Ordinary search dismissal still restores parked filters.
  - Leave normal widths and folding alone on unfiltered home pages, including named libraries. No return on a series or list page, during live search, selection or editing, or without a reading card. While the live search panel is open the grip is not drawn at all (owner’s decision, 2 January 2027): it comes back with Show all or when the search is cancelled.
- **The pile follows the library** (owner’s decision, 31 December 2026). Pick Books, Comics or Manga and the pile, its position (“1 of N”) and the “N in progress” chip count only cards in that library. Search, status, tags, format, other filters and sort leave the pile alone. Show the next issue, volume or reading-order book only if it belongs to the chosen library. In that library the chip counts every card, including an unopened successor. If the pile is empty, the grid takes its room as usual.
  - Tap the chip to add In progress inside that library. Back returns to the same library. The heading menu keeps its whole-view counts. All titles keeps the rule below.
- **The pile reaches all 33** (the owner chose [Pile A](../../../../after-0.65.1/library.html) on 30 December 2026). In All titles on every server and in Local the chip counts the books in progress, the same books its tap opens in the list, and every one of them is a card you can swipe to. The next book of a reading order that is not opened yet is one more card in front: the position counts it ("1 of 34"), the chip does not (decided in the review before 0.65.2). Each book appears once and each active series has one card. After the last card comes the first. A single book has no chip, position or swipe.
  - Put the next book of the active reading order first, even if unopened. Then show the most recent reads across devices first, using saved progress time where reading time is missing. For a series use the newest time across its issues. Break ties by title, then by ID. Keep the chosen front cover through refreshes and wait for a swipe to finish before changing the order.
  - Offer the issue being read, otherwise the next unread issue after the last finished one. If the final issue is finished, go back to the first unread gap.
  - **Position only** (owner’s decision, 31 December 2026). Show “1 of 33” on the book’s colour. Remove the order explanation and its divider. On a landscape tablet the position is 15 opposite the chip, with no extra row above the covers. On a phone or upright tablet centre it at 14 on one line, 8 below the facts. Keep it clear of the sheet even with a two-line title and enlarged text.
  - **Next in series** (owner’s decision, 31 December 2026). An unopened issue or volume in an ongoing series says “Next in series”. The button uses the same unit and number as the card (“Read volume 4” or “Read issue 4”). Without a number it says “Read”. A reading order keeps its own wording.
  - Draw only the front and its neighbours. Load cover colours in the same window and keep the tablet strip lazy.
- **On a phone the books you are reading lie behind the list** (decided 2026-12-26). They are an [AppCoverPile](../AppCoverPile/README.md) on the deep colour of the one in front, which goes on under the status bar; the list is a sheet that slides up over them. A tablet standing up gets the same page. All sizes are `libraryFold` in tokens.json, all heights count from the status bar.
  - **One position.** The list's scroll position moves everything: the sheet, the covers, the words and the bar can't come apart. A scroll never stops half way: a flick decides by its direction, a slow drag by whether it is 42% of the way (`AppMotion.listFold`: damping 1, stiffness 190). The list goes on with the speed it was thrown with.
  - **Open**, the header takes 57% of the window's height, 420 to 540 high, status bar included, and never more than its cover and words need. The cover is 41% of the width, 180 at most (200 × 300 from 600 wide), 65 below the status bar. Under it stand the title (one line of 27 that gets smaller to 20 for a long name, then two lines), the author or "Issue 7 of 22", a line of 250 × 5, and the percentage, the place and the time left. A series has one part of the line for each issue, up to 24.
  - **On its way** the neighbours tuck in behind the front cover in the first half, the words are gone at 34%, and the front cover gets small first and moves after that.
  - **Up**, the header is a bar of 59 on the same colour: the cover, 34 × 51, the title and a line of 150 × 3. The bar is one button that goes on reading. The library's name makes room for it.
  - **The list** has a round upper edge of 28, a grabber of 36 × 4 and throws a shade on the books. Its heading with Filter and Sort stays at the top; the covers slip under a soft edge of 10. With large text or in a low window the heading scrolls away, because there it would take the covers' room.
  - **Touches.** A tap on the front cover or its words reads. A tap on a cover beside it brings that one to the front. A swipe turns the pile. A long press, or the ⋯ beside the title, opens the book's page.
  - **The button with the number** counts the books in progress and shows them in the list. That is a filter, so the books behind the list go away and the button with them; Back returns to the view it was pressed in. On the iPhone, until it follows, a second press does. It isn't there for one book. It keeps its place when the list is up: Search is in the list's own row.
  - **Nothing in progress:** a short header, "Nothing in progress", "Open anything below to start". **One book:** no neighbours, no number. **Loading:** the header keeps its height and shows quiet shapes. **An empty library, not connected, out of reach:** no colour and no books, the page's own words.
  - **A few books** in the list leave room below them, so the list can still come all the way up.
  - **Selecting** brings the list up by itself and keeps it there; it opens again afterwards if that is where it was. The colour stays. Another sort leaves everything where it is. A search and a filter cover the header (**The sheet alone**), and the list goes back to where it was after them.
  - **Offline** stands beside the library's name in white; a tap tries again.
  - **Large text:** from 1.3 the header may be 640 high, and the cover gets smaller only when the words need its room; from 1.6 the percentage, the place and the time stand below each other.
  - **A window under 480 high** (a phone on its side, a split screen) opens with the list up. The books are a pull away.
  - **Keyboard:** Left and Right turn the pile, Enter reads. The front cover has a ring of 3.
  - **TalkBack** finds one adjustable element, "In progress. Glass Meridian, J. R. Okafor, 33%, page 66 of 200, 1 of 8", with Continue and Details as its actions. With the list up there is a button "Continue: Glass Meridian…".
  - **Animations off:** nothing travels. The header changes into the bar when the list is half way.
- **The pile spreads out** (December 2026, Android; on trial, `PileSpreadEnabled` switches it off). The button with the number of books in progress sends the pile's covers to their places in the grid of In progress, each a little after the one before it, and Back brings them into the pile again. The sheet goes over the pane, or the header, under the flying covers, and away from it on the way back; it waits until the new grid is there.
  - A cover flies when its place is on the screen, at least a fifth of it. A book further down stays in the pile. On a phone the list slides up under the covers and always starts at its first book. A wide tablet opens it where it was left; if its first row isn't on the screen then, nothing flies and the grid shows at once.
  - The books that were there fade first, the others of In progress come in under the flying ones. While its covers are out the pile is empty on a wide tablet, and so is the cover's place in the bar on a phone.
  - It can be turned round at any moment, and goes on from where the covers are. A finger on the list, a letter on the rail, a book or its details end it at once. A cover takes a tap or a long press once it is half visible; the list scrolls from the start.
  - Back returns to the view the button was pressed in (Not started, one library), with the other filters as they are now, from the press on, and also after a series, a book, a search or another tab. Reached through the heading's menu, In progress keeps the Back it had.
- **Another order or filter** in a grid that keeps its books (a series, a list, In progress, a small library): covers that were on the screen and still are travel to their new place in 0.48 seconds, the others appear, rising 22. A server's whole library, which loads page by page as you scroll, only changes.
- **Neither of them** while scrolling, with animations off, or for covers that aren't on the screen. All values are `coverTravel` in tokens.json.
- **Another library pushes its books in.** The books of the library you pick push the old ones out: sideways on a phone, up and down on a wide tablet, where the libraries stand below each other in the rail. The one further down comes from below, or from the end. No bounce, stiffness 150; the ground goes over from one colour to the other, and the list and the page of an empty library fade. With animations off everything fades.
- **On a wide tablet the books lie beside the list** (decided 2026-12-26, Android; an iPad's pane is under On iPhone). The same [AppCoverPile](../AppCoverPile/README.md) on the same deep colour, and the list is a sheet, round (28) at its top corner on their side. All sizes are `librarySlide` in tokens.json. It needs 840 beside the rail, 480 of height, more width than height and text up to 1.3; any other window gets the phone's page. The pile stays in the pane: its outer covers fade out over the pane's first 28 (`railFade`) and never lie behind the rail's words, at rest or on the way to the strip.
  - **The pane** takes a third of the width (33.6%, 350 to 420). The cover is 58% of it, 236 × 354 at 1280 × 800, and gets smaller where the height is short. Under it: the title at 31, the author, the line and the facts of 280, and Continue, 54 high on glass. The number of books in progress stands above, at the list's side.
  - **The words keep their places** (decided 2026-12-27). The title has a room of two lines, whatever it needs of it, with the ⋯ beside its middle, and the author's line is kept free where there is none. So the line, the facts and Continue stand at the same height for every book, and turning the pile moves only words.
  - **The strip** is 108 (changed 2026-12-27) and holds every book in progress in one column: covers of 64 × 96, 14 apart, the first 18 below the sheet's top, each with how far it is read and a line of 3. The front book comes first and has an outline of 2, 3 away from the cover. The column scrolls, and fades where it goes on. A tap on a cover goes on reading that book. The column contains the whole pile. `librarySheet.strip` in tokens.json.
  - **Four widths** (decided 2026-12-27, Android; iPhone to follow). The list's edge has four places: over the whole window, at the rail, at the strip, at the pane. A finger takes it by the handle through all of them, and it settles at the nearest, or at the next one the way it was thrown. The Library keeps its choice across restarts. The Lists overview, Journal and Settings keep the rail.
    - **The full window.** The sheet goes over the rail, without its round corner. The status bar is a band in the sheet's own colour, and nothing of the book's colour is left. The clock and the battery have the ink that reads best on what lies behind them now, at every point of the pull: white on the book's colour, and dark as soon as a pale sheet's band has made it light. The sheet's top stays where it is in every width, and nothing scrolls or lies under the clock. The handle stays at the window's edge, a button of 48 × 48 for a finger: a pull brings the rail back, and so does a tap on it. Where a system bar or a cutout takes a part of that edge, only the sheet's paper goes on under it; the handle and the covers begin beside it. In the Library, Back leaves this width alone.
    - **A page without books beside it** (a series, a search, a filter, nothing in progress) rests at Full or Rail. A separate pull from Rail can return to the pile as described in **Pull to return**. Ordinary dismissal keeps the previous width.
    - **A list opened from Lists** starts at the rail on every visit (decided 2026-12-28). The reading pile belongs only on the Library's front page. The list has just two widths, at the rail and over the full window. Tap or drag the handle to switch between them. Back in the full window brings the rail back first. The Library keeps its own width.
  - **The slide.** The button moves the list, and a finger can take it by its edge (20 before it, 20 behind it; a handle of 4 × 48 shows where), from the strip anywhere on it. TalkBack finds the handle, with the widths as its actions. It goes without a bounce (`AppMotion.listSlide`: damping 1, stiffness 110) and can be turned round at any time. Let go, it goes where it was thrown (250 a second), or to the nearer place.
  - **The covers change columns once,** half way between two places. The first row goes along to its new places when it is at the top of the list; every other row fades to 10% before the change and comes back after it. Further down the first visible book stays the first through all widths until you scroll, and sliding back brings the list to exactly where it was. The number of columns stays the reader's cover size.
  - **The row over the covers** keeps its buttons at the window's edge while the list slides; only the heading goes along. With less than 720 beside the open pane Filter and Sort have a row of their own, beside the strip too, so the covers don't change their height on the way.
  - **The number button** shows the books in progress in the list, which then covers the pile; Back goes to what the list showed.
  - **One back layer** (decided 2026-12-27; it replaced the band of colour over the rail and the list). The deep colour starts at the screen's edge. The clock, the rail and the pane lie on it without a ground of their own, and the list is the only sheet: it starts below the status bar. The colour stays when you leave the Library, see [the frame](../../layout.md).
  - **Filters open:** a side sheet from the right (see [Filters](../LibraryFilters/README.md)). Nothing in the page changes its place: the pane, the strip and the list only step back with it.
  - **Picking books:** the pane stays where it is, at 38%, and takes no touches. The list keeps its width, and its handle is not there. The bar with Add to list, Download and ••• is centred on the list, not on the window: it never lies on the pane, and beside the strip it moves with the list to its new middle.
  - **Nothing in progress** (changed 2026-12-27): no pane and no strip, in any library. The list stands at the rail or over the whole window, the pane's button is not there, and the back layer has the quiet colour. The list itself is the invitation. When the first book is under way, its pane slides in from the rail, if that was the width.
  - **Animations off:** the list is at its new place at once.
  - **Not as in the prototype:** the rail on the colour (there it is a column of its own), the round corner below the status bar, and Filter and Sort in a second row in a narrow window.
- **Cover marks.** At most one leading mark fits a jacket. Prefer the issue count, then a downloaded non-local title (↓), then a finished score (★). Otherwise use the white [reading status glyph](../ReadingStatusPicker/README.md) in the same dark slot. Keep state and progress in the accessible label, and put the glyph beside the state in search results. Only finished artwork follows Fade read books. A mark stands at the cover's foot, where it never covers the art's title. Android's ⋯ is in the caption beside the title, not on the cover; a narrow tile has it on the line below. iPhone offers a context menu. Keep the reading strip beneath the cover.
- **Downloads.** The Graphite toolbar draws the same glyph for idle, active and failed queues. Expose status in the accessible label and in Downloads. The prototype's queue ring is hidden by the toolbar styling.
- **The heading is a menu** (updated 31 December 2026, [pile B](../../../../sketches/reading-status/pile.html)). It names what the grid shows, and a tap opens a [LoopMenu](../LoopMenu/README.md): All books (All comics, All titles), In progress, On hold and Dropped (BookOrbit and Grimmory only), Not started, On this device (not in the device's own library), then each server library when Kavita or BookOrbit offers more than one. Count the whole view, each series once. Dim and disable a zero row unless selected. While counting, leave counts blank and rows enabled. Either new choice names the heading. All titles restores the pile when no other filters remain.
  - It is a filter, not a second state: Filters shows the same pick, and Save as list keeps it. What the heading names has no chip and isn't counted on the Filter button; any other pick has both, also one whose section is hidden from Filters (iPhone; Android to follow). A pick only Filters can make (Finished or multiple statuses) is a filter over All books.
  - "In progress 8" alone; "In progress 2 of 8" while a filter narrows it; "Results 2" for a search, which has no menu. Filters opened for a list have none either.
  - **In progress** means the same everywhere, on the shelf, in this menu, in Filters and in smart lists: read past the first page and past 1%. A book that was only opened is Not started, and its cover says nothing about progress.
  - An empty view says so in its own words ("Nothing in progress") with Show all titles under it.
- **Titles.** Use Crimson Pro for every title in the grid, comics included, and wherever a title is written (rows, lists, search, the journal). Manrope is for metadata, and for a title in letters the serif doesn't have. Allow long titles to wrap. On a cover's caption the title has the room of two lines whether it needs one or two, so the count, the progress and the ⋯ stand at the same height in the whole row (decided 2026-12-27, at every cover size, on Android and iPhone). At large text sizes, reflow the grid to protect title width and keep actions available. Announce the full title even when display text is shortened.
- **Comics look like comics.** A comic (CBZ, CBR) has square corners (2) and no spine shading; a book (EPUB, PDF) keeps the bound cover. Both have their title in the serif. A comic series (Kavita) lies as a pile: the issue to read next in front (the first one of an untouched or a finished series), the covers of the two issues after it darkened under it, 4 and 8 down and toward the end, 7 aside and 10 down each from Large on, the front 8 smaller to make room, so the tile keeps the grid's outline ([AppCoverPile](../AppCoverPile/README.md), A stack of issues). A manga lies toward the other side. Until the grid has looked the issues up, darker copies of the series' cover hold their place. A series of one issue is a single cover; badges, the progress strip and the selection ring follow the cover. A book series keeps its two edges raised above the cover. The line under a series says "22 issues".
- **Sort** says its order in words under the picked key ("Newest first", "A to Z", "Shortest first"). A tap on the picked key turns it round, and each source remembers its own. The panel stays open through both.
- Identify the source in the rail, toolbar selector or Search field.
- **On iPhone**
  - **All books** uses two Large columns at the reference phone width and three for Small. Allow fewer columns when larger text needs more room.
  - **The top bar** keeps the source and the connection status at the start, then the number button, Downloads and More options. All of them are reachable at accessibility sizes.
  - **The clock is white** while the books lie under it, and the theme's colour everywhere else.
  - **Another library** pushes its books in from the side, in the order of the source menu; on an iPad on its side they travel up and down. The bar stands still, the new colour comes in over the old one, and the list changes in its place. With Reduce Motion everything cross-fades.
  - **The page of a series.** On a phone the button that downloads what is left takes the place of Downloads; on an iPad it stands beside it.
  - **An iPad on its side** has the pile in a pane beside the list. A button hides the pane and shows it, without a slide. Beside the rail the deep colour starts below the clock with a round corner of 28, and the clock keeps the theme's colour. Filters lies in the pane's place, with the list's round corners. An iPad standing up has the phone's page.
  - **A long press on a cover opens the book's menu** (the system's context menu), not the selection: Book page, Download, Add to list, Reading status, then Select under a divider. A tile has no ••• under its cover; the line there is only the progress or length.
  - **Select several** opens from Select in a cover menu with one pick or Select books in More with no picks. Match the [selection header](../../../../loop-system/screens/Yabai.html?view=select&os=iOS&size=0) with Back, the pick count and Select all. Move the unfiltered grid directly below the header. Keep the scope of filtered results visible. Put Add to list, Download and Reading status in the footer. Disable actions requiring a pick when the count is zero. Keep the existing dock behavior pending visual review.
  - **Applied filters** scroll horizontally under the heading and commands. When the heading, count and two commands cannot fit, move both commands to the next line. If they still need more room, stack the buttons and let labels wrap.
  - **The jump rail** is as written for Compact (15 a letter, over the end gutter). **Pulling down refreshes** a server's library; Refresh library stays in ••• too.
  - **Sort and display** opens its own sheet for the sort key, Cover size, Fade read books and Cover shape. Picking a sort closes it. View controls keep it open.
  - **The issue browser** below describes the iPhone as it is now. On Android a series is the sheet alone, see **The page of a series**.
  - **[The issue browser](../../../../loop-system/screens/Yabai.html?view=issues&mode=graphite)** lives inside Library. It is the Library's own page as the sheet alone (see **The sheet alone** above): the issues of the series in the list, no pile behind or beside it. Loop 1.0's scene shows its content, not its frame: the frame is in [the current prototype](../../../../loop-system/motion/index.html?idea=kavita). Reading the next issue starts from the cover marked "Up next"; on a phone it is also the [Read pill](../AppReadPill/README.md).
    - **The bar** says Back in place of the Library's name; Back stays when the list is up, and the folded cover stands after it. Search looks through its issues, by title or number.
    - **The heading** on a tablet is one row (the owner, 28 December 2026): Back, the series' name without a count, Search, Filter and the order, then the menu, which holds Download; on a phone "Issues 25" or "Volumes 6", because the name stands above with the books. A series of books keeps its name there too.
    - **The order** is Unread first (the next issue, the unread ones after it, the ones before it, then the read ones, the last read first) or Issue order; the reader's choice holds for every series on this device. A search shows Issue order.
    - **All its issues, however you got there.** The Library's view, filters and search choose which series are shown, never which issues of an open one. Filters and a search on this page count its issues only, end with the visit, and leave the pile and Download alone. Back shows the Library as it was left. Local and Grimmory have no such page: "See all" on a book's page shows the Library with that series as its only filter.
    - **The line under the pile** has one part per issue up to 24, and while each part is 7 long or more; after that it is one line, and the facts say "12 of 214". A finished series says "Read again" and "All 9 read".
    - **One button downloads what is left**, where the Library has "5 in progress": "Download 14", then a question with the number and the size as far as the server knows it, then "Downloading 14" (it opens the queue), then a check and "On this device". A finished series offers all its issues.
  - **[Book details](../../../../loop-system/screens/Yabai.html?view=book&mode=graphite)** uses a full-height phone sheet or a 540-unit trailing panel on a landscape tablet. The header has a source or content label, Back for a related title and Close for the entire stack. Leave the underlying shelf in place. At the reference sizes the upright jacket takes 40% of the content width (158 on phone, 196 on tablet). Beside it are format and length, the serif title, creators and a series link when available.
  - **Below the jacket**, place progress and read status above the applicable item actions. Follow with series preferences where relevant, the serif synopsis, linked metadata, facts, lists, related covers and removal for local imports. Let the title and controls wrap at large sizes. Keep the 56-unit reading action above the bottom safe area while content scrolls. Its label follows the state of the book or series. See the [Phase 2 review](../../../../loop-system/implementation/STATUS.md#book-details).
- **Book details and Book actions** (31 December 2026). Use [one status picker](../ReadingStatusPicker/README.md) beside the percentage, including 0% and 100%. Keep the strip, file and list actions and the pinned reading button. In Book actions put the status row after Read, with a leading glyph.
- **The page of a series** (Android, decided 2026-12-27; iPhone to follow). Its issues lie on the sheet alone. Order, search and filters work as in **The issue browser**.
  - **Beside the rail** one row holds Back, the name alone (26), Search, Filter and Sort joined together, and •••. TalkBack reads the count with the name when known. Open the next issue from its cover.
  - **Reading status in •••** (31 December 2026). Show “2 started, unfinished issues” above the row. Count the whole series, including hidden issues. Skip unopened and finished issues for every choice and hide the row when none qualify. Lead with the current glyph, or Book for Mixed. Use the same scope on a series detail sheet.
  - **Download is in •••** on the wide tablet. “Download 14” asks for confirmation with the size when known. “Downloading 14” opens the queue. A status such as “On this device” stays visible and disabled.
  - **On a phone** the first row has Back, the title (22) with its count, Download with its number and •••. The next row has a line of 13 beside Search, Filter and Sort. It says "Issue 5 is next · 7 more after it", "Issue 5 is 40% read · 7 more after it", "Issue 12 is next · the last one" or "All 9 read". A search leaves it out.
  - **Read on a phone** is a pill over the dock, see [AppReadPill](../AppReadPill/README.md). It says "Read issue 5", "Continue issue 5" once started or "Read issue 1 again" when all are read. A book has its title there. It is the issue that a series' stack shows in front.
  - **The next issue is marked in the grid** in the action colour: "Up next · 22 pages", or "Reading · 40%" once started. Read issues say so, and fade if the reader has set that.
  - **The page's colour** is that of the next issue, on the back layer or under the clock.
- **Search** (the owner, 28 December 2026, Android and iPhone; it replaces the dock's button, the tab and the floating panel). It is the first of three joined buttons, Search, Filter and Sort, in the row with the heading that stays while the grid scrolls. Icons on a phone, words where they fit. On a wide tablet the row is the pane's button, Search, Filter, Sort, Downloads and •••. Pressed, it grows into the field and the sheet covers the books you are reading. Results, words and Cancel are in [AppSearchPanel](../AppSearchPanel/README.md). Show all opens the results grid with its field at the top of the sheet.
- **Offline and recovery.** In [Loop](../../../../loop-system/screens/Yabai.html?view=library&mode=graphite), Offline · Retry sits over the books you are reading. Checking temporarily replaces the books with placeholders. If the source is unreachable and there are no cached books, the empty state provides Try again.
  - **Native proposal under [1.7 review](../../../../loop-system/implementation/STATUS.md#library-motion-and-recovery).** Keep cached books visible while checking. Place the status next to the iPhone source name when space permits or in the joined catalogue toolbar on wide Android. Keep the neutral status pill at the end of the separate Android search field where that layout applies. While the server is out of reach the books that are not on this device fade to 60%, covers and marks alike, and a book's page says "Not on this device" in place of its Read button. Downloaded books keep their full colour, so what can be read now is plain. In the reviewed layouts, avoid a second retry control when the empty state offers the same action.
- **The jump rail** runs down the right edge for a sort that groups by letter: Title, Author and Series. From 600 wide it stands in the end gutter, so the grid keeps its width with or without it. Only letters with books show. It appears once the titles are on screen and goes while the reading card or the shelves are, so it never lies over them. Pages, Date added, Last read and Issues have none: nobody jumps to "150 pages", and every cover already says its length.
- **Sorted by Pages** (shortest first, unknown lengths last), the line under each cover gives its length instead of its progress: "212 pages", a series "212 pages · 8 issues". A series' length is all its issues together, for the sort and the Pages filter alike.
- **Select several** (long-press a cover on a server's library): nothing on the page moves, so the cover under the finger stays there. On a wide landscape tablet the tools beside the catalogue heading become the selection's; elsewhere the bar turns into the selection bar (`surface-selected`): Close, "5 selected", Select all, Add to list, Download 5, then the status picker itself. Show Mixed for different states and count the books each choice changes. Each action ends the selection.
- **The card follows a reading order** when the book you read last was finished and is in the reading order under way, and that order's next book is from this library: its label is "Next in The Long Eclipse · 7 of 14", the line under the title names the two after it ("Then Neon Ronin #13, The Long Eclipse #3") in place of the place, and a tap reads it (Read, or Continue once started). The list itself opens from the book page's In your lists or the Lists tab; the card has no Open list.
- **Refresh.** The bar's ••• holds Import a file and, on a server, Refresh library. While the library refreshes, the ••• button wears the progress ring. The library also refreshes by itself each time it shows (the app opening or coming back, another source picked) once its server last synced 15 minutes ago or more. That is Kavita and Grimmory, whose refresh saves only the books that changed. A refresh keeps you where you are, says nothing when it ends and stays quiet offline. The status control shows the connection state. The full sync stays in Settings, under the server's Sync now.
""", f"""
<div class="yb" style="padding:16px">
  {TOGGLE}
  <div class="yb-caption" style="margin-bottom:8px">On a phone, 390 &#215; 844: the list slides up over the books you are reading.</div>
  <div style="display:flex;gap:24px;overflow-x:auto;margin-bottom:32px">{LIBRARY_FOLD}</div>
  <div class="yb-caption" style="margin-bottom:8px">On a wide tablet, 1280 &#215; 800: the list slides over the books beside it.</div>
  <div style="display:grid;gap:24px;margin-bottom:32px">{LIBRARY_SLIDE}</div>
  <div id="screens"><div class="yb-caption" style="margin-bottom:8px">Legacy Shelf spacing study · 800 wide. See Loop for current Library layouts.</div>{library}
  <div class="yb-caption" style="margin:24px 0 8px">Legacy Shelf spacing study · 1280 &#215; 800. See Loop for Parallel.</div>{library_wide}</div>
</div>""", width=1312, page=True, script=TOGGLE_SCRIPT)

# ------------------------------------------------------------------ Filters (a side sheet on Expanded); its helpers serve Tags too
BW, BH = 1280, 800
# The app's title-cover fills (LibraryCoverPlaceholder): the shelf's spines take these.
SPINES = ["#0F6E56", "#993C1D", "#534AB7", "#185FA5", "#993556", "#854F0B", "#3B6D11", "#5F5E5A", "#0C447C", "#3C3489", "#72243E", "#085041"]
SLOTS = [("Prehistory", 6), ("Ancient", 46), ("Middle Ages", 55), ("Renais&shy;sance", 8), ("1500s", 9), ("1600s", 22), ("1700s", 39),
         ("1800s", 152), ("1900s", 8), ("1910s", 12), ("1920s", 52), ("1930s", 70), ("1940s", 32), ("1950s", 63), ("1960s", 72),
         ("1970s", 70), ("1980s", 64), ("1990s", 104), ("2000s", 38), ("2010s", 35), ("21st c.", 50), ("Future", 70)]


def chips(values, selected=()):
    return "".join(
        f'<span class="yb-chip{" is-selected" if v in selected else ""}">{v} <span class="yb-count">{n}</span></span>'
        for v, n in values
    )


def spine_color(seed, i):
    return SPINES[(sum(map(ord, seed)) * 7 + i * 5) % len(SPINES)]


def pile(label, count, top, picked=None):
    n = max(1, round(14 * (count / top) ** 0.5))
    widths = [86, 94, 80, 91, 98, 83, 89]
    shift = [-2, 1, 3, -1, 0, 2, -3]
    books = "".join(
        f'<i style="display:block;height:7px;width:{widths[(len(label) + i) % 7]}%;margin-left:auto;margin-right:auto;'
        f'transform:translateX({shift[(len(label) + i * 3) % 7]}px);border-radius:1.5px;background:{spine_color(label, i)}"></i>'
        for i in range(n))
    fade = "opacity:.3;" if picked and label != picked else ""
    return (f'<div style="width:40px;flex:none;display:flex;flex-direction:column;align-items:center;gap:5px;{fade}">'
            f'<span style="font:600 11px/14px var(--font-sans)">{count}</span>'
            f'<div style="width:100%;display:flex;flex-direction:column-reverse;gap:1px">{books}</div></div>')


def shelf(slots, picked=None, first=0):
    shown = slots[first:]
    top = max(c for _, c in slots)
    piles = "".join(pile(label, count, top, picked) for label, count in shown)
    labels = "".join(
        f'<span style="width:40px;flex:none;text-align:center;font:{"700" if label == picked else "500"} 10px/12px var(--font-sans);height:24px;'
        + ('background:var(--primary-container);color:var(--on-primary-container);border-radius:8px;' if label == picked else 'color:var(--on-surface-variant);' + ("opacity:.55;" if picked else ""))
        + f'">{label.replace(" ", "<br>")}</span>'
        for label, _ in shown)
    return (f'<div class="yb-panel" style="padding:20px 0 14px 20px;overflow:hidden">'
            f'<div style="display:flex;gap:4px;align-items:flex-end">{piles}</div>'
            f'<div style="height:6px;border-radius:3px;margin:1px 0 6px;background:var(--outline-variant)"></div>'
            f'<div style="display:flex;gap:4px">{labels}</div></div>')


def place_card(name, count, cities, covers, picked=False):
    stage_bg = "var(--primary-container)" if picked else "var(--surface-container)"
    stack = "".join(
        f'<div style="position:absolute;top:17px;left:{16 + k * 38}px;z-index:{3 - k};width:68px;border-radius:var(--radius-cover);box-shadow:0 0 0 2px {stage_bg}">{cover(c, 68, 8)}</div>'
        for k, c in enumerate(covers))
    check = (f'<span style="position:absolute;top:10px;right:10px;z-index:5;width:28px;height:28px;border-radius:999px;background:var(--primary);'
             f'color:var(--on-primary);display:flex;align-items:center;justify-content:center">{ic("check", 18)}</span>') if picked else ""
    city_line = f'<span style="font:500 13px/18px var(--font-sans);white-space:nowrap;overflow:hidden;text-overflow:ellipsis">{cities}</span>' if cities else ""
    return (f'<div style="flex:none;width:176px;display:flex;flex-direction:column;gap:10px">'
            f'<div style="position:relative;height:136px;border-radius:var(--radius-container);background:{stage_bg};overflow:hidden">{stack}{check}</div>'
            f'<div style="display:flex;flex-direction:column;gap:1px"><span class="yb-book-title">{name}</span>'
            f'<span class="yb-caption">{count} books</span>{city_line}</div></div>')


def split(left, right):
    return (f'<div class="yb-seg"><span><b style="font-weight:600;color:var(--on-surface)">{left[0]}</b>&nbsp;{left[1]}</span>'
            f'<span><b style="font-weight:600;color:var(--on-surface)">{right[0]}</b>&nbsp;{right[1]}</span></div>')


def genre_tile(name, count, start):
    return (f'<div style="display:flex;flex-direction:column;gap:8px;min-width:0">{list_cover([start, start + 1, start + 2, start + 3])}'
            f'<div style="display:flex;flex-direction:column"><span class="yb-book-title" style="font-size:14px">{name}</span><span class="yb-caption">{count} books</span></div></div>')


def reading_panel():
    books = "".join(
        f'<div style="display:grid;grid-template-columns:36px minmax(0,1fr);gap:12px;align-items:center">{cover(i, 36, 5)}'
        f'<div style="min-width:0"><div class="yb-book-title" style="font-size:14px;line-height:18px">{t}</div><div class="yb-caption">{a}</div>'
        f'<div style="display:flex;align-items:center;gap:8px;margin-top:6px"><div class="yb-progress" style="flex:1"><i style="width:{p}%"></i></div>'
        f'<span class="yb-caption" style="font-weight:600">{p}%</span></div></div></div>'
        for i, (t, a, p) in enumerate([("Moths of Lisbon", "Paulo Serra", 62), ("Glass Meridian", "J. R. Okafor", 81), ("Paper Cranes", "Hana Moriya", 34)]))
    stat = lambda n, label, i: (
        f'<div class="yb-panel" style="flex:1;padding:16px 18px;display:flex;align-items:center;gap:14px">'
        f'<div style="position:relative;width:60px;height:54px">{"".join(f"<div style=\"position:absolute;left:{k * 12}px;z-index:{3 - k};width:36px;box-shadow:0 0 0 2px var(--surface-container);border-radius:var(--radius-cover)\">{cover(i + k, 36, 5)}</div>" for k in range(3))}</div>'
        f'<div><b style="display:block;font:600 22px/28px var(--font-sans)">{n}</b><span class="yb-caption">{label}</span></div></div>')
    return (f'<div style="display:grid;grid-template-columns:minmax(0,1.55fr) minmax(0,1fr);gap:16px">'
            f'<div class="yb-panel" style="padding:20px;display:flex;flex-direction:column;gap:16px"><h3 class="yb-group-label">In progress <span class="yb-caption" style="font-size:13px;font-weight:600">23</span></h3>{books}</div>'
            f'<div style="display:flex;flex-direction:column;gap:16px">{stat("259", "Finished", 2)}{stat("1,812", "Not started", 5)}</div></div>')


def heading(title, count, more=None):
    end = f'<button class="yb-btn is-text" style="margin-left:auto">{more}</button>' if more else ""
    return f'<div style="display:flex;align-items:center"><h2 class="yb-section-heading">{title} <span class="yb-count">{count}</span></h2>{end}</div>'


def pane_row(name, count, lead="", picked=False, indent=False):
    bg = "background:var(--primary-container);color:var(--on-primary-container);" if picked else ""
    pad = "padding-left:48px;height:34px;" if indent else ""
    tail = ic("check", 18) if picked else ""
    return (f'<div style="display:flex;align-items:center;gap:12px;height:44px;padding:0 12px;margin:0 -12px;border-radius:var(--radius-control);{bg}{pad}">'
            f'{lead}<span style="flex:1;font:500 {13.5 if indent else 14}px/20px var(--font-sans);{"color:var(--on-surface-variant)" if indent else ""}">{name}</span>'
            f'<span style="font:600 13px/18px var(--font-sans);{"" if picked else "color:var(--on-surface-variant)"}">{count}</span>{tail}</div>')


def era_row(label, count, top, picked=False):
    n = max(1, round(26 * (count / top) ** 0.5))
    books = "".join(f'<i style="display:block;width:4px;height:{11 + (i * 5 + len(label)) % 7}px;border-radius:1px;background:{spine_color(label, i)}"></i>' for i in range(n))
    bg = "background:var(--primary-container);color:var(--on-primary-container);" if picked else ""
    return (f'<div style="display:grid;grid-template-columns:92px minmax(0,1fr) 28px;align-items:center;gap:10px;height:32px;padding:0 12px;margin:0 -12px;border-radius:var(--radius-control);{bg}">'
            f'<span style="font:500 13px/18px var(--font-sans)">{label}</span><span style="display:flex;align-items:flex-end;gap:1px;height:18px">{books}</span>'
            f'<span style="text-align:right;font:600 12px/16px var(--font-sans)">{count}</span></div>')


pane_set_in = (pane_row("Russia", 72, f'<span style="width:24px">{cover(3, 24, 3)}</span>', picked=True)
               + pane_row("Saint Petersburg", 14, indent=True) + pane_row("Moscow", 6, indent=True)
               + pane_row("France", 3, f'<span style="width:24px">{cover(1, 24, 3)}</span>')
               + pane_row("Caucasus", 2, f'<span style="width:24px">{cover(5, 24, 3)}</span>'))
era_counts = [("1700s", 3), ("1800s", 72), ("1910s", 2), ("Future", 1)]
pane_when = "".join(era_row(label, count, 72, picked=label == "1800s") for label, count in era_counts)
filters_find = """<div class="yb-search">""" + ic("search") + """<span>Find a place, tag, mood or author</span></div>"""
filter_choices = ('<div style="display:flex;align-items:center;gap:7px"><div style="display:flex;gap:7px;flex:1;min-width:0;overflow:hidden">' + "".join(
    f'<span class="yb-facet is-selected">{v}{ic("close", 15)}</span>' for v in ("Русский", "Russia", "1800s"))
    + '</div><span class="yb-supporting" style="flex:none;font-weight:700;color:var(--primary)">Clear all</span></div>')


def filter_row(name, value):
    return (f'<div style="display:flex;align-items:center;height:52px"><b style="flex:1;font:700 16px/21px var(--font-sans)">{name}</b>'
            f'<span class="yb-supporting">{value}</span>{chev()}</div>')


LINE = '<div class="yb-divider is-full"></div>'
status_chart = ('<div style="display:grid;grid-template-columns:repeat(3,1fr);gap:10px">' + "".join(
    f'<div><div style="background:var(--surface-container-highest)"><div style="width:{n/72:.2%};height:5px;background:var(--primary)"></div></div>'
    f'<b style="display:block;font:800 22px/26px var(--font-sans)">{n}</b><span class="yb-caption">{status_icon(name, 16)} {name}</span></div>'
    for n, name in ((52, "Not started"), (3, "In progress"), (11, "Finished"), (4, "On hold"), (2, "Dropped"))) + "</div>")
filter_tiles = "".join(
    f'<div style="display:flex;flex-direction:column;gap:6px;min-width:0">{cover(i)}<div class="yb-book-title" style="font-size:14px">{t}</div></div>'
    for i, t in enumerate(["The Lantern Keepers", "Дом у реки", "Quiet Engines", "Moths of Lisbon", "Glass Meridian", "Star Courier #2", "The Salt Orchard", "Paper Cranes"])
)
side = f"""
<div class="yb-device" style="width:{BW}px;height:{BH}px">
  {statusbar()}
  <div class="yb-device-body">
    {rail("Grimmory")}
    <div class="yb-pane" style="--yb-gutter:24px">
      <div class="yb-bar is-centred"><span class="yb-bar-lead"></span><div class="yb-search">{ic("search")}<span>Search Grimmory</span></div><span class="yb-bar-trail"><button class="yb-icon-btn">{ic("download")}</button><button class="yb-icon-btn">{ic("more_horiz")}</button></span></div>
      <div style="position:absolute;left:0;top:28px;bottom:0;width:400px;background:var(--primary-container);display:flex;flex-direction:column;align-items:center;justify-content:center;gap:16px"><div style="width:200px">{cover(6)}</div><b class="yb-book-title" style="font-size:22px">The Salt Orchard</b></div>
      <div style="position:absolute;left:424px;right:24px;top:84px;bottom:0;display:flex;flex-direction:column;gap:16px;overflow:hidden">
        <div style="display:flex;gap:8px;align-items:center"><h2 class="yb-section-heading" style="flex:1">All books <span class="yb-count">72</span></h2><span class="yb-chip">{ic("tune")}Date added</span></div>
        <div style="display:grid;grid-template-columns:repeat(4,1fr);gap:16px">{filter_tiles}</div>
      </div>
      <div style="position:absolute;inset:0;background:rgb(0 0 0 / .22)"></div>
      <div class="yb-sheet" style="position:absolute;right:16px;top:44px;bottom:16px;width:540px;display:flex;flex-direction:column;overflow:hidden">
        <div class="yb-panel-header"><div class="yb-panel-header-text"><h2 class="yb-panel-title">Filters</h2><span class="yb-panel-sub">Showing 72 of 1,474 books</span></div><button class="yb-icon-btn">{ic("close")}</button></div>
        <div style="flex:1;min-height:0;padding:0 20px;display:flex;flex-direction:column;gap:16px;overflow:hidden">
          {filters_find}
          {filter_choices}
          {status_chart}
          <div style="display:flex;flex-direction:column;gap:4px"><div style="display:flex"><h3 class="yb-sheet-label" style="flex:1">Genre</h3><span class="yb-supporting" style="font-weight:700;color:var(--primary)">All 19 ›</span></div><div class="yb-jacket-grid">{jacket_choice("Fantasy", 21, [5, 0])}{jacket_choice("Historical fiction", 17, [1, 6])}{jacket_choice("Mystery", 9, [4, 3])}{jacket_choice("Essays", 6, [2, 7])}</div></div>
          <div style="display:flex;flex-direction:column;gap:8px"><h3 class="yb-sheet-label">Library</h3>{facets([("Books", 61), ("Comics", 11)])}</div>
          <div style="display:flex;flex-direction:column;gap:8px"><h3 class="yb-sheet-label">Format</h3>{facets([("EPUB", 58), ("CBZ", 11), ("PDF", 3)])}</div>
        </div>
        <div style="padding:16px 20px;display:flex;gap:8px"><button class="yb-btn is-tonal">Save as list</button><button class="yb-btn is-filled" style="flex:1">Show 72 books</button></div>
      </div>
      <div class="yb-spec">{g(BW - 88 - 556, "sheet 540")}{g(BW - 88 - 16, "16")}</div>
    </div>
  </div>
</div>"""

comp("LibraryFilters", "Screens", 880, """
# Filters

One way to narrow a source's library: by anything its books carry, the places, times, themes and moods included. There is no Browse page; Filters holds what it showed and narrows All books itself. Loop's scenes are [Filters](../../../../loop-system/screens/Yabai.html?view=filters&mode=graphite), [a long section](../../../../loop-system/screens/Yabai.html?view=filter&mode=graphite), [Page range](../../../../loop-system/screens/Yabai.html?view=pages&mode=graphite) and [a saved list](../../../../loop-system/screens/Yabai.html?view=saved&mode=graphite).

- **Opening it.** The Filters chip in All books' row (with the number of applied values); an applied value's chip (opens Filters at its section); a tag on the book page or in the search suggestions, which applies that value to All books and shows its chip.
- **One sheet, from its edge.** Everywhere it is the kit's `AppSideSheet` with `AppPanelHeader`: from the bottom on a phone, from the right on a tablet, as wide (540) and in the same movement as a book's details. The page behind steps back under the plain dimming. On a tablet the sheet has the full height and keeps it on a section's page, so nothing jumps when you go in and out. The foot holds Save as list, once something is picked, and "Show 72 books". Until December 2026 a landscape tablet had the filters in the reading pane's place; the owner chose the sheet, because the pane goes away as soon as a filter is picked.
- **Back** goes one step at a time: from a section's page to the overview, from the overview out of Filters, then out of the Library. A tap beside the sheet and a drag to its edge close it too.
- **The books change with every tap.** What is left of the list beside the sheet, the covers beside the title and the number on the button show it. The pane and the pile stay as they are while Filters is open. Every change of picks scrolls the library to All books' row, unless that combination was scrolled further down before; it opens where it was left.
- **Header:** "Filters", with three covers of the books it leaves beside the title (`LoopJackets`), "Showing 8 of 36 books" under it, and Close.
- **What is picked** stands in one row under the find field: a chip per value with a × on it, and Clear all at the end. The row scrolls sideways. It also names the view the heading over the covers shows (In progress), which has no chip on the page.
- **Find:** a search field ("Find a place, tag, mood or author") at the top. While it holds text, the sections give way to the matches from every text section (a word starting with what you typed: "war" finds Cold War and Ruth Ware, not Edward), grouped under their section's label, picked ones first, each an `AppCheckRow` with the matched letters marked and the count.
- **Sections.** The ones you answer in one tap stand open; the long ones are rows that open their own page. In this order, unless Settings › Filter chips says another:
  - **Reading status** uses [the family glyphs](../ReadingStatusPicker/README.md) and count bars. Show Not started, In progress and Finished first. On hold and Dropped wrap to a second row on phones. Fit five across when wide, stack at large text. Use one total, keep selected counts beside checks, dim unavailable zeros and toggle the whole band. A single On hold or Dropped pick names the Library heading on BookOrbit and Grimmory. Only picks outside the heading have chips and count on Filter. Neither appears in the pile or its count.
  - **Genre:** the six with most books as `LoopJacketChoice`s, two to a row, each with two of its books; "All 19" at the label's end opens the page.
  - **Library, Format, Location:** `LoopFacetButton`s, up to six; a longer list becomes a row.
  - **The rest are rows** with a hairline between them: Series, Author, About, Set in, When, Mood, Language, Publisher, Length. At the end is what is picked, by name, or how many values there are.

  A section no book has stays out, and so does one with a single value to choose unless something is picked in it. **What was there when Filters opened stays there**: a pick never adds, drops or moves a section or a value. A value the other picks leave without books dims to 38% and can't be picked; a section left with none says "None with these filters".
- **A section's page:** Back, the section's name, Clear while something is picked in it, and Close; then "Find an author" when the list is long, and an `AppCheckRow` per value with three of its books, most books first or by letter, with the library's letter rail on lists over 20. Done in the foot goes back to the overview.
  - **Series** say how many you read: "12 of 41 read", "All 9 read".
  - **Set in** is ordered by size with share bars, a picked country with its cities under it, indented.
  - **When** is an `AppTimeline`: every pile in time order, named periods where their years fall.
  - **Length** holds the four plain lengths and the exact pages together: see `AppRangeSlider`.
- **Spacing:** `section-gap` 24 between open sections, `heading-gap` 8 under a label, one hairline above each row, and nothing at a section's end but that gap.
- **Counts narrow.** Each section counts the books every other section leaves. Two picks in one section mean either one (Japan or France); picks in different sections narrow (Japan and Dark).
- **A saved list** (Save as list, or a smart list's Filters) shows its name in the reading serif on a thin line, how many books it finds, what it asks for as label and value lines, Change filters, then Discard and Save changes in the foot.
- **Large text:** the Genre grid and the foot stack, names wrap to two lines, and nothing is cut.
- **On the iPhone** (decided 2026-12-07, rebuilt 2026-12-26) Filters is a full-height sheet with the same sections in the same order. A section's page, Length too, opens inside the same sheet with Back, and the sheet keeps its height, so nothing jumps when you go in and out. The foot stands above the number keyboard, so Done is the only way out of a field that the reader needs.
""", f"""
<div class="yb" style="padding:16px">
  {TOGGLE}
  <div id="screens"><div class="yb-caption" style="margin-bottom:8px">Expanded, 1280 × 800: Russian, Russia and 1800s picked, Filters open over the page</div>{side}</div>
</div>""", width=1312, page=True, script=TOGGLE_SCRIPT)


# ------------------------------------------------------------------ Tags (Settings › Tags, Expanded landscape)


def seg(options, selected):
    return '<div class="yb-seg">' + "".join(
        f'<span class="{"is-selected" if o == selected else ""}">{o}</span>' for o in options) + "</div>"


def text_btn(label):
    return f'<button class="yb-btn is-text" style="flex:none">{label}</button>'


def region_panel(name, caption, values, more=None):
    extra = f'<button class="yb-btn is-text" style="height:36px;padding:0 10px">{more}</button>' if more else ""
    return (f'<div class="yb-panel" style="padding:20px;display:flex;flex-direction:column;gap:10px">'
            f'<h4 class="yb-group-label" style="margin:0">{name} <span class="yb-caption" style="font-size:13px;font-weight:600">{caption}</span></h4>'
            f'<div class="yb-chip-row">{chips(values)}{extra}</div></div>')


tags_new = group(None, [
    row("Iceland", "3 books · Looks like a place · Europe", None, text_btn("Accept")),
    row("Kosovo", "1 book · No guess, in About for now", None, text_btn("Keep in About")),
    row("Weimar Republic", "2 books · No guess, in About for now", None, text_btn("Keep in About")),
])
tags_page = f"""
  {seg(["Kavita", "Grimmory", "Local"], "Grimmory")}
  <section class="yb-group"><h3 class="yb-group-label">New <span class="yb-caption" style="font-size:13px;font-weight:600">3 tags</span></h3>{tags_new.replace('<section class="yb-group">', '').replace('</section>', '')}</section>
  <div style="display:flex;flex-direction:column;gap:16px">
    <div style="display:flex;align-items:center;gap:12px"><div class="yb-tabs" style="flex:1"><span class="yb-tab is-selected">Set in <span class="yb-count">102</span></span><span class="yb-tab">When <span class="yb-count">32</span></span><span class="yb-tab">About <span class="yb-count">130</span></span></div><div class="yb-search" style="width:240px">{ic("search")}<span>Find a tag</span></div></div>
    <div style="display:flex;gap:16px;align-items:flex-start">
      <div style="flex:1;min-width:0;display:flex;flex-direction:column;gap:16px">{region_panel("Americas", "18 places", [("United States", 480), ("New York", 75), ("Los Angeles", 40), ("Cuba", 13), ("Mexico", 12), ("San Francisco", 10)], "All 18")}{region_panel("Russia and around", "9 places", [("Russia", 246), ("Moscow", 35), ("Saint Petersburg", 26), ("Ukraine", 9)], "All 9")}</div>
      <div style="flex:1;min-width:0;display:flex;flex-direction:column;gap:16px">{region_panel("Europe", "39 places", [("England", 103), ("France", 95), ("Germany", 60), ("Paris", 59), ("United Kingdom", 52)], "All 39")}{region_panel("Asia", "18 places", [("Japan", 96), ("China", 23), ("Tokyo", 16), ("India", 9)], "All 18")}</div>
    </div>
  </div>"""
tags = f"""
<div class="yb-device" style="width:1280px;height:800px">
  {statusbar()}
  <div class="yb-device-body">
    {rail("Settings")}
    <div class="yb-pane" style="--yb-gutter:24px">
      <div style="position:absolute;top:84px;left:24px;width:320px;display:flex;flex-direction:column;gap:24px">{hub(selected="Tags")}</div>
      <div style="position:absolute;top:84px;left:368px;right:24px;max-width:800px;display:flex;flex-direction:column;gap:24px">{tags_page}</div>
      <div class="yb-spec">{g(24)}{g(344, "320 list pane")}{g(368, "24")}{h(84)}<span class="t" style="left:700px;top:62px">84 content top, both panes</span></div>
    </div>
  </div>
</div>"""

sort_books = "".join(
    f'<div class="yb-book-row" style="padding:8px 0;min-height:68px">{cover(i, 40, 7)}<div style="min-width:0;display:flex;flex-direction:column"><span class="yb-book-title">{t}</span><span class="yb-book-line">{line}</span></div></div>'
    for i, (t, line) in enumerate([
        ("The Last Great American Picture Show", "Thomas Elsaesser · United States · 1970s"),
        ("5001 Nights at the Movies", "Pauline Kael · 20th century"),
        ("New Hollywood Cinema", "Geoff King · United States · 20th century"),
    ])
)
sort_sheet = f"""
<section class="yb-sheet" style="height:620px">
  <div class="yb-panel-header"><div class="yb-panel-header-text"><h2 class="yb-panel-title">Hollywood</h2><span class="yb-panel-sub">28 books · Grimmory</span></div><button class="yb-icon-btn">{ic("close")}</button></div>
  <div class="yb-sheet-body">
    <p class="yb-supporting" style="margin:0">The app guessed Set in · Americas, because Hollywood is on its list of place names. Your choice holds for every book with this tag.</p>
    <h3 class="yb-sheet-label" style="padding-top:14px">Filters shows it in</h3>
    {seg(["Set in", "When", "About"], "About")}
    <div class="yb-divider" style="margin:14px 0 0"></div>
    <h3 class="yb-sheet-label" style="padding-top:14px">Books with this tag</h3>
    {sort_books}
    <button class="yb-btn is-text" style="align-self:flex-start;padding:0 8px;margin-left:-8px">Filter by it · 28</button>
  </div>
</section>"""
region_sheet = f"""
<section class="yb-sheet" style="height:440px">
  <div class="yb-panel-header"><div class="yb-panel-header-text"><h2 class="yb-panel-title">Kosovo</h2><span class="yb-panel-sub">New tag · 1 book · Grimmory</span></div><button class="yb-icon-btn">{ic("close")}</button></div>
  <div class="yb-sheet-body">
    <p class="yb-supporting" style="margin:0">The app doesn't know this name, so it has no guess. The tag is in About until you choose.</p>
    <h3 class="yb-sheet-label" style="padding-top:14px">Filters shows it in</h3>
    {seg(["Set in", "When", "About"], "Set in")}
    <h3 class="yb-sheet-label" style="padding-top:14px">Region</h3>
    <div class="yb-chip-row">{"".join(f'<span class="yb-chip{" is-selected" if r == "Europe" else ""}">{r}</span>' for r in ["Americas", "Europe", "Russia and around", "Asia", "Middle East and Africa", "Oceania", "Made-up places", "Elsewhere"])}</div>
  </div>
</section>"""

comp("LibraryTags", "Screens", 1560, """
# Tags

Settings › Library › Tags: where each source's tags go in Filters and on the book page. You decide; the app only suggests.

- **Three rows.** Every tag is in Set in, When or About, and a place has a region. A tag nobody has sorted is in About, so Filters never shows a guess as a fact.
- **The app's guess** (`libraryTagGuess`, core:model): about 400 place names with their regions, decades and centuries by their shape, and some named periods. It is shown beside the tag, never applied, until you accept it.
- **The page**, opened from the hub's Tags row (on Expanded it is the page pane, the row selected; elsewhere Back and "Tags" in the bar): the sources as an `AppSegmentedRow`, as on Filter chips; it opens on the library's source, or on the source Filters sent you from.
- **New** comes first: the tags nobody has sorted. Up to 10 are `AppSettingsRow`s with the guess as the supporting line ("3 books · Looks like a place · Europe") and one text button, Accept, or Keep in About when there is no guess; a tap on the row opens the tag's sheet. More than 10 (the first time) are grouped by the guess under one line saying what happens and an **Accept all N tags** filled button: Looks like a place (an `AppPanel` with an `AppSheetLabel` per region beside its chips), Looks like a time (On the timeline, then Periods), No guess: stays in About.
- **The sorted tags** follow as `AppTabPill`s, Set in · When · About with their counts, and a Find a tag `AppSearchField` beside them: Set in as region panels in two columns (one on Compact), When as the timeline's tags then the periods, About as chips. A tap on any tag opens its sheet.
- **The sort sheet** (`AppSideSheet`; `AppPanelHeader` with the tag and "28 books · Grimmory", "New tag · ..." while unsorted): one line saying the app's guess and why ("The app guessed Set in · Americas, because Hollywood is on its list of place names."); "Filters shows it in" as an `AppSegmentedRow` (Set in, When, About); for Set in, "Region" as single-choice `AppChip`s (Americas, Europe, Russia and around, Asia, Middle East and Africa, Oceania, Made-up places, Elsewhere; Elsewhere until you pick); then up to five of its books (`AppBookRow`: the author and the book's other tags) and "Filter by it · N". A choice saves at once and holds for every book with that tag.
- **A long press** on a Set in, When or About value in Filters, or on a tag on the book page, opens the same sheet over what you were looking at.
- **Kavita's Locations** (comics, from ComicInfo) are places already: they join Set in as they arrive, under Elsewhere until you give them a region, and New asks only for that ("Location from Kavita · 8 issues · Looks like Asia"); their sheet has no row choice. Grimmory and local books have tags only.
- **On the iPhone** the page is as written for Compact, in one column, and the sort sheet is a bottom sheet as tall as its content.
- **Per source**, like Filter chips: each source's tags are sorted on their own. Choices are kept on the device by name, so a tag that leaves every book keeps its place in case it comes back.
- **The hub row**: `sell` icon, "Tags", and "N tags to check" while nothing is sorted, "N new tags" while some wait, else "Where Filters shows each tag".
""", f"""
<div class="yb" style="padding:16px">
  {TOGGLE}
  <div id="screens"><div class="yb-caption" style="margin-bottom:8px">Expanded, 1280 × 800: three new tags, the sorted ones under Set in</div>{tags}</div>
  <div class="yb-caption" style="margin:24px 0 8px">The sort sheet: a guess corrected, and a new place given its region</div>
  <div class="yb-ground" style="display:flex;gap:40px;align-items:flex-start;padding:24px">{sort_sheet}{region_sheet}</div>
</div>""", width=1312, page=True, script=TOGGLE_SCRIPT)

# ------------------------------------------------------------------ Journal (Expanded landscape)
def jpanel(title, caption, body, span, style=""):
    return (f'<div class="yb-panel" style="padding:20px;grid-column:span {span};display:flex;flex-direction:column;{style}">'
            f'<div style="font:600 17px/24px var(--font-sans)">{title}</div><div class="yb-caption">{caption}</div>{body}</div>')


def sitting_rows():
    counts = [9, 24, 14, 5]
    labels = ["Under 15 min", "15–30 min", "30–60 min", "Over an hour"]
    return "".join(
        f'<div style="display:flex;justify-content:space-between;align-items:center;min-height:40px;padding:0 8px;'
        f'font:600 14px/20px var(--font-sans);position:relative">'
        f'<i style="position:absolute;inset:0 auto 0 0;width:{count * 100 / max(counts):.2f}%;background:#ffffff24;'
        f'border-radius:var(--radius-cover)"></i>{label}<b>{count}</b></div>'
        for label, count in zip(labels, counts))


journal_rhythm = f"""
  <div style="position:relative;padding:20px;border-radius:24px;background:linear-gradient(145deg,#702044,#421533,#171822);color:white;box-shadow:0 -10px 22px -10px #0009">
    <strong style="font-size:22px">Your rhythm</strong>
    <div style="font-size:34px;font-weight:800;color:#ff9bd0;margin:8px 0 16px">Saturday nights</div>
    {heat_grid("#ff9bd0")}
    <div style="margin-top:16px;font-size:14px">Almost none of your reading is on weekday mornings.</div>
  </div>
"""
journal_sittings = f"""
  <div style="padding:20px;border-radius:24px;background:linear-gradient(145deg,#13634d,#0d4540,#171822);color:white">
    <strong style="font-size:22px">Sittings</strong>
    <div style="color:#72f9e1;font-weight:700;font-size:20px"><b style="font-size:54px">38 min</b> a typical sitting</div>
    <div style="display:grid;gap:8px;margin-top:16px">{sitting_rows()}</div>
    <div style="margin-top:16px;font-size:14px">Of 52 sittings, the longest was 2 h 40 min on Sunday 27 December.</div>
  </div>
"""


def pace_line(values, labels, width=560, height=110):
    top, low = max(values) * 1.1, min(values) * 0.8
    step = width / (len(values) - 1)
    pts = [(round(i * step, 1), round(height - (v - low) / (top - low) * height, 1)) for i, v in enumerate(values)]
    path = " ".join(f"{'M' if i == 0 else 'L'}{x} {y}" for i, (x, y) in enumerate(pts))
    dots = "".join(
        f'<circle cx="{x}" cy="{y}" r="{5 if i == len(pts) - 1 else 3.5}" fill="{"var(--primary)" if i == len(pts) - 1 else "var(--surface-container)"}" stroke="var(--primary)" stroke-width="2"/>'
        f'<text x="{x}" y="{y - 12}" text-anchor="{"start" if i == 0 else "end" if i == len(pts) - 1 else "middle"}" font-size="12" font-weight="500" fill="var(--on-surface-variant)">{values[i]}</text>'
        for i, (x, y) in enumerate(pts))
    axis = "".join(f'<span>{label}</span>' for label in labels)
    return (f'<div style="flex:1;display:flex;flex-direction:column;justify-content:flex-end;margin-top:16px">'
            f'<svg viewBox="-8 -24 {width + 16} {height + 32}" style="width:100%;height:auto;overflow:visible;font-family:var(--font-sans)">'
            f'<path d="{path}" fill="none" stroke="var(--primary)" stroke-width="2" stroke-linejoin="round"/>{dots}</svg>'
            f'<div class="yb-caption" style="display:flex;justify-content:space-between;margin-top:4px">{axis}</div></div>')


def finish_row(i, title, days, hours, share):
    return (f'<div style="display:flex;align-items:center;gap:16px;min-height:64px">{cover(i, width=36, font=4).replace('style="', 'style="flex:none;height:54px;padding:3px;')}'
            f'<div style="flex:1;min-width:0;display:flex;flex-direction:column;gap:6px">'
            f'<div style="display:flex;gap:12px;align-items:baseline"><span style="flex:1;min-width:0;font:600 15px/20px var(--font-sans);white-space:nowrap;overflow:hidden;text-overflow:ellipsis">{title}</span>'
            f'<span class="yb-caption" style="white-space:nowrap">{days} · {hours}</span></div>'
            f'<div class="yb-progress" style="background:transparent"><i style="width:{share}%;background:var(--outline)"></i></div></div></div>')


def genre_row(name, time, share, first=False):
    return (f'<div style="display:grid;grid-template-columns:140px 1fr 84px;align-items:center;gap:16px;height:36px">'
            f'<span style="font:500 14px/20px var(--font-sans);white-space:nowrap;overflow:hidden;text-overflow:ellipsis">{name}</span>'
            f'<div style="height:12px;border-radius:6px;background:color-mix(in srgb,var(--on-surface) 8%,transparent)"><i style="display:block;height:100%;width:{share}%;border-radius:6px;background:{"var(--primary)" if first else "var(--outline)"}"></i></div>'
            f'<span class="yb-caption" style="text-align:right;white-space:nowrap;font-variant-numeric:tabular-nums">{time}</span></div>')


def rating_line(stars, share, count):
    return (f'<div style="display:grid;grid-template-columns:20px 1fr 20px;align-items:center;gap:12px;height:28px"><span class="yb-caption">{stars}</span>'
            f'<div style="height:8px;border-radius:4px;background:color-mix(in srgb,var(--on-surface) 8%,transparent)"><i style="display:block;height:100%;width:{share}%;border-radius:4px;background:var(--outline)"></i></div>'
            f'<span class="yb-caption" style="text-align:right">{count}</span></div>')


GENRES = [("Fantasy", "5 h 10 min", 100), ("Mystery &amp; crime", "3 h 40 min", 71), ("Classics", "2 h 55 min", 56),
          ("Horror", "1 h 30 min", 29), ("Literary", "50 min", 16), ("Humour", "35 min", 11)]
GRID = 'display:grid;grid-template-columns:repeat(12,minmax(0,1fr));gap:16px'
journal_added = f"""
<div class="yb-ground" style="width:1192px;padding:24px;display:flex;flex-direction:column;gap:24px">
  <div class="yb-group-label" style="margin-bottom:-8px">Time <span class="yb-caption" style="font-weight:500">· after Reading days</span></div>
  <div style="{GRID}">
    {jpanel("Pace", "38 pages an hour · 33 in September", pace_line([31, 36, 34, 41, 38], ["1–7 Oct", "8–14", "15–21", "22–28", "29–31"]), 12)}
  </div>
  <div class="yb-group-label" style="margin-bottom:-8px">Books <span class="yb-caption" style="font-weight:500">· after What you read</span></div>
  <div style="{GRID}">
    {jpanel("Time to finish", "About 8 days and 5 h 20 min a book",
            '<div style="margin-top:8px">' + finish_row(0, "The Lantern Keepers", "19 days", "11 h 5 min", 100) + finish_row(3, "Moths of Lisbon", "9 days", "6 h 40 min", 47)
            + finish_row(6, "The Salt Orchard", "6 days", "4 h 10 min", 32) + finish_row(2, "Quiet Engines", "2 days", "3 h 25 min", 11) + finish_row(5, "Star Courier #2", "The same day", "35 min", 3)
            + '</div><button class="yb-btn is-text" style="align-self:flex-start;padding:0 8px;margin:4px 0 -8px -8px">Show all 15</button>', 7)}
    {jpanel("Lists you finished", "1 this month", '<div style="flex:1;min-height:120px;margin-top:16px;border-radius:var(--radius-control);box-shadow:inset 0 0 0 1px color-mix(in srgb,var(--outline-variant) 60%,transparent);display:flex;align-items:center;justify-content:center" class="yb-caption">As it is today</div>', 5)}
  </div>
  <div class="yb-group-label" style="margin-bottom:-8px">Taste</div>
  <div style="{GRID}">
    {jpanel("Ratings", "Average 7.8 of 10", '<div style="margin-top:12px">' + "".join(rating_line(s, w, c) for s, w, c in [(10, 20, 1), (9, 60, 3), (8, 100, 5), (7, 40, 2), (6, 20, 1), (5, 0, 0)]) + '</div>', 4)}
    {jpanel("Time by genre", "Where the 15 hours went · a book counts under each of its genres",
            '<div style="margin-top:12px">' + "".join(genre_row(n, t, s, first=(i == 0)) for i, (n, t, s) in enumerate(GENRES))
            + '</div><button class="yb-btn is-text" style="align-self:flex-start;padding:0 8px;margin:4px 0 -8px -8px">Show all 14</button>', 8)}
  </div>
  <div style="{GRID}">
    {jpanel("Most read", "Authors, genres, writers, artists and tags", '<div style="height:56px;margin-top:16px;border-radius:var(--radius-control);box-shadow:inset 0 0 0 1px color-mix(in srgb,var(--outline-variant) 60%,transparent);display:flex;align-items:center;justify-content:center" class="yb-caption">As it is today, now the full row</div>', 12)}
  </div>
</div>"""


# ------------------------------------------------------------------ Reading log
def log_day(day, total):
    return (f'<div style="display:flex;align-items:baseline;gap:8px;padding:16px 0 8px">'
            f'<span style="flex:1;font:600 14px/20px var(--font-sans)">{day}</span><span class="yb-caption">{total}</span></div>')


def log_sitting(time, line, length):
    return (f'<div style="display:flex;justify-content:space-between;align-items:center;gap:8px;padding:8px 0;'
            f'border-top:1px solid var(--outline-variant);font:500 13px/18px var(--font-sans);font-variant-numeric:tabular-nums">'
            f'<span>{time}</span><span style="color:var(--on-surface-variant)">{line}</span><b>{length}</b></div>')


reading_log = f"""
<section class="yb-sheet" style="height:auto">
  <div class="yb-panel-header has-back"><button class="yb-icon-btn">{ic("arrow_back")}</button>
    <div class="yb-panel-header-text"><h2 class="yb-panel-title">Reading log</h2></div><button class="yb-icon-btn">{ic("close")}</button></div>
  <div class="yb-sheet-body" style="gap:0">
    <div style="display:flex;gap:14px;align-items:center;margin:8px 0 16px">{cover(0, 58, 8)}
      <div><div style="font:500 23px/25px var(--font-book, Georgia, serif)">The Lantern Keepers</div>
      <div class="yb-caption">Oona Fitch</div><span class="yb-pill is-good" style="color:var(--primary)">Reading</span></div>
    </div>
    {fact_row(LOG_FACTS)}
    <svg viewBox="0 0 360 84" style="width:100%;margin-top:16px" fill="none" stroke-width="2.5" stroke-linecap="round">
      <path d="M0 83H360" stroke="var(--outline-variant)" stroke-width="1"/>
      <path d="M4 76 L40 70 L68 65 L84 67" stroke="var(--primary)"/>
      <path d="M84 67 H228" stroke="var(--highlight,var(--tertiary,var(--primary)))" stroke-dasharray="2 5"/>
      <path d="M228 67 L230 63 L260 29 L300 23 L330 14 L356 8" stroke="var(--primary)"/>
      <circle cx="356" cy="8" r="4" fill="var(--primary)"/>
    </svg>
    <div class="yb-caption" style="display:flex;justify-content:space-between;margin-top:8px"><span>17 Dec</span>
      <span style="color:var(--highlight,var(--tertiary,var(--primary)))">no reading</span><span>today · 34%</span></div>
    <h3 style="margin:24px 0 0">Sittings <span class="yb-caption">11</span></h3>
    {log_day("Today", "1 h 34 min")}
    {log_sitting("23:10", "31% to 34%", "41 min")}
    {log_sitting("08:20", "27% to 31%", "53 min")}
    {log_day("Yesterday", "38 min")}
    {log_sitting("22:40", "24% to 27%", "38 min")}
    {log_day("Sunday 27 December", "2 h 40 min")}
    {log_sitting("14:15", "8% to 24%", "2 h 40 min")}
    {log_day("Saturday 26 December", "30 min")}
    {log_sitting("21:00", "6% to 8%", "30 min")}
    {timeline_gap("4 days without reading")}
    {log_day("Monday 21 December", "15 min")}
    {log_sitting("19:45", "Went back", "5 min")}
    {log_sitting("18:20", "5% to 7%", "10 min")}
    {log_day("Sunday 20 December", "10 min")}
    {log_sitting("15:12", "4% to 5%", "10 min")}
    <button class="yb-btn is-text" style="align-self:flex-start">Show earlier · 3</button>
  </div>
</section>"""
reading_log_entry = f"""
<div class="yb-sheet" style="height:auto;padding-bottom:12px">
  <div class="yb-panel-header"><h2 class="yb-panel-title">Reading journal</h2></div>
  <div class="yb-caption" style="padding:0 20px 8px">Review</div>
  <div style="padding:0 20px 20px">The storm chapter is worth reading twice.</div>
  {row("Reading log", "11 sittings · 6 h 12 min · last read today")}
</div>"""

comp("ReadingLog", "Screens", 1200, """
# Reading log

A read-only page of the Android [Journal](../JournalScreen/README.md) sheet. The four figures, status, entry summary and chart cover only the latest read, in progress or last finished, across months. Each finish ends a read. Opening it records nothing.

- **Open the log** from the Reading journal page. After Review, one `AppSettingsRow` says “Reading log” with “11 sittings · 6 h 12 min · last read today” below. Use yesterday or a short date for earlier reading. Hide the row without sittings. A log opened from untimed progress shows dated positions even without sittings. In Days a sitting or trace opens the log directly and a mark opens Reading journal.
- **Sheet.** Keep the same bottom sheet on a phone and right-edge sheet on a tablet, with 20 inside. The header says “Reading log”. Back returns to the preceding page. From Days the sheet closes back to the list.
- **Book.** A 58-wide cover, title in the book face, author when known and an `AppStatusPill` below. Say “Finished 12 Dec” for the latest finish, even if the sitting ended later. Say “Reading” if there is no finish or a new sitting or untimed reading followed it.
- **[Facts](../AppFactRow/README.md).** Show reading time (“so far”, or “total” when finished), sitting count, pace and time left. Count active time only. Pace needs at least 30 minutes in forward sittings. When both pages are known, the page must advance. Without a page count, allow two percentage points per minute, rounded up, plus one point of slack. Omit a larger jump and its time from pace. Show pages per hour (“38 p/h”) or “6% an hour” without a page count. For EPUB pace use catalogue pages first. Use the latest place, including untimed progress, and unrounded timed pace for “left”. Hide an estimate that rounds to zero. A finish replaces the estimate with “19 days” over “to finish”, counting both the first and last date. Leave out unknown figures.
- **Line.** Plot known sitting ends and untimed positions by time. Start at the first known place and end with a dot at the last. A finish gives a final point at 100%. Hide the chart below two points. Fit the height to the lowest and highest places, with 5% padding at each edge and a minimum span of five percentage points. Draw breaks as flat dashes in the highlight colour. Below, show the first known date and “no reading” under the longest visible break. End with the finish date, “today · 34%” for a known latest place, or “16 Dec · 34%” for an earlier observation. Cap unfinished percentages at 99%. Give TalkBack the same dates, progress and breaks.
- **Sittings.** Put the count of all listed sittings beside the heading. Group newest first under Today, Yesterday or “Sunday 6 December”, with the total at the end. Count a sitting on the day it began. Use the [Days](../JournalScreen/README.md#days) time, range or “Went back” and a strong duration. No cover or action on the row. When consecutive reading dates, including untimed reading, are at least five days apart, count the empty dates between them, as in “4 days without reading”. Show eight sittings, then “Show earlier · 42” to reveal the rest.
- **Earlier reads.** Start each older group with an `AppGroupLabel` such as “Earlier read · finished 14 January 2026 · 9 days · 6 h 40 min”. Count both dates from that read’s first sitting through its finish. Sum only its sittings. Use a read-only [AppTimelineMark](../AppTimelineRows/README.md) for each finish. Show stars on the latest read’s finish alone.

## Not here

Finished and Not finished actions, Read again, changing dates, adding, editing or deleting a sitting, export and the device used.
""", f"""
<div class="yb" style="padding:16px">
  <div class="yb-caption" style="margin-bottom:8px">The row on Reading journal and the page it opens</div>
  <div class="yb-ground" style="display:flex;gap:24px;align-items:flex-start;padding:20px">{reading_log_entry}{reading_log}</div>
</div>""", width=920, page=True)


def journal_header(phone, view="Days"):
    arrows = "".join(f'<span class="yb-icon-btn" style="background:var(--surface-container);opacity:{alpha}">'
                     f'{ic("keyboard_arrow_" + side)}</span>' for side, alpha in [("left", 1), ("right", .38)])
    switches = fitted_switches(view)
    return f"""
    <div style="display:flex;align-items:center;gap:8px;min-height:48px">
      <b style="font-size:{28 if phone else 36}px;letter-spacing:-.045em;flex:{1 if phone else 0};white-space:nowrap">December
        <span style="font-weight:500;color:var(--on-surface-variant)">2026</span></b>{arrows}
      {"" if phone else '<div style="width:488px;margin-left:auto">' + switches + '</div>'}
    </div>{'<div style="margin-top:8px">' + switches + '</div>' if phone else ""}
    <div style="margin-top:8px;min-width:0">{place_tabs()}</div>"""


def days_calendar(overview=False):
    minutes = {14: 65, 27: 160, 28: 46, 29: 112}
    if overview:
        minutes.update({1: 30, 2: 15, 5: 80, 8: 60, 12: 91, 13: 40, 19: 108, 24: 41})
    cells = ['<i></i>']
    for day in range(1, 32):
        value = minutes.get(day, 0)
        label = f"{value // 60}h {value % 60:02}" if value >= 60 else f"{value}m" if value else ""
        finished = day in (29, 30)
        color = "#ffc293" if finished else "#50d6bc" if value else "#ffffff10"
        line = f'<i style="height:3px;border-radius:4px;background:currentColor;width:{value/1.6}%"></i>' if value else ""
        cells.append(f'<div style="border-radius:12px;padding:7px;display:grid;gap:3px;min-height:62px;background:{color};'
                     f'color:{"#112832" if value or finished else "#ffffff99"};{"outline:2px solid white" if day == 30 else ""}">'
                     f'<b>{day} {"★" if finished else ""}</b><span>{label}</span>{line}</div>')
    return f"""
    <div style="border-radius:24px;padding:20px;background:linear-gradient(145deg,#124d56,#12333f,#171822);color:white">
      <b style="font-size:28px"><span style="font-size:52px;color:#72f9e1">{len(minutes)}</span> days read</b>
      <div style="display:flex;justify-content:space-between;margin:8px 0 16px">Of 30 so far<span>★ Finished</span></div>
      <div style="display:grid;grid-template-columns:repeat(7,1fr);gap:6px;font-size:13px">
        {"".join(f'<b style="text-align:center">{d}</b>' for d in "MTWTFSS")}{"".join(cells)}</div>
      <div style="display:flex;justify-content:space-between;margin-top:16px">In a row now<b>3 days · best 3</b></div>
    </div>"""


def days_mock(phone):
    def heading(text, total, top=24):
        return (f'<div style="display:flex;justify-content:space-between;align-items:baseline;margin:{top}px 0 8px;'
                f'font:650 14px/18px var(--font-sans)"><span style="color:var(--on-surface-variant)">{text}</span>{total}</div>')

    def visit(time, book, line, length):
        return (f'<div class="yb-book-row" style="padding:10px 0;border-top:1px solid var(--outline-variant);font-size:13px">'
                f'<b style="width:36px;text-align:center;color:var(--on-surface-variant)">{time}</b>{cover(book)}<div style="flex:1;min-width:0">'
                f'<div class="yb-book-title" style="font-size:18px">{COVERS[book][0]}</div><div class="yb-book-line">{line}</div>'
                f'</div><b>{length}</b></div>')

    rows = (heading("Today, Wednesday 30", "", 0) + timeline_finish(3, 4)
            + heading("Yesterday, Tuesday 29", "1 h 52 min") + visit("23:10", 0, "31% to 34%", "41 min")
            + visit("13:05", 5, "Pages 1 to 24", "18 min") + timeline_mark("Finished Star Courier #2", True, 4)
            + visit("08:20", 0, "27% to 31%", "53 min") + heading("Monday 28", "46 min")
            + visit("22:40", 0, "24% to 27%", "45 min") + visit("19:02", 2, "Opened briefly", "1 min")
            + heading("Sunday 27", "2 h 40 min") + visit("14:15", 0, "8% to 24%", "2 h 40 min")
            + timeline_mark("Started The Lantern Keepers") + timeline_gap("12 days without reading")
            + heading("Monday 14", "1 h 5 min") + visit("21:30", 3, "Went back", "1 h 5 min"))
    tabs = "".join(phone_tab(icon, label, label == "Journal") for icon, label in
                   [("collections_bookmark", "Library"), ("view_list", "Lists"), ("history", "Journal"), ("settings", "Settings")])
    dock = f'<div style="{PHONE_GLASS};left:16px;right:16px;padding:0 4px">{tabs}</div>'
    frame = f"""
    <div class="yb-device yb-ground" style="width:{393 if phone else 1280}px;height:{852 if phone else 900}px">
      {statusbar()}<div class="yb-device-body">{"" if phone else rail("Journal")}
        <div class="yb-pane" style="padding:8px {16 if phone else 24}px 0;display:flex;flex-direction:column">
          {journal_header(phone)}
          <div style="display:grid;grid-template-columns:{"1fr" if phone else "1fr 1fr"};gap:16px;margin-top:16px;flex:1;grid-template-rows:minmax(0,1fr);min-height:0;align-items:start">
            <div style="overflow:auto;height:100%;padding-bottom:{100 if phone else 24}px">{rows}</div>
            {"" if phone else days_calendar()}
          </div>{dock if phone else ""}
        </div>
      </div>
    </div>"""
    return "\n".join(line for line in frame.splitlines() if line.strip())


journal_overview = f"""
<div class="yb-device yb-ground" style="width:1280px;height:800px">
  {statusbar()}<div class="yb-device-body">{rail("Journal")}
    <div class="yb-pane" style="padding:8px 24px 0">
      {journal_header(False, "Overview").strip()}
      <div style="display:grid;grid-template-columns:1fr 1fr;gap:16px;margin-top:16px;align-items:start;overflow:hidden">
        <div style="position:relative;padding-top:8px">
          <div aria-label="Reading time" style="position:absolute;inset:0 1.7% auto;height:96px;border-radius:24px;background:linear-gradient(145deg,#543691,#302798,#171822)"></div>
          {journal_rhythm.strip()}
          <div style="margin-top:16px;padding:20px;border-radius:24px;background:linear-gradient(145deg,#752435,#361621);color:white">
            <strong style="font-size:22px">Ratings</strong>
            <div style="font-size:36px;font-weight:800;color:#ffd483;margin-top:8px">4.0 ★</div>
            <div style="display:flex;gap:6px;margin:12px 0 16px">
              {"".join(f'<i style="height:16px;flex:1;background:{color};border-radius:4px"></i>' for color in
                       ("#ff6262","#ff705c","#ff805c","#ff9057","#ff9f57","#ffb65c","#ffca62","#ffda6d","#ffffff21","#ffffff21"))}
            </div><div style="width:76px">{cover(0, 76, 9)}</div>
          </div>
        </div>
        <div style="display:grid;gap:16px">{days_calendar(overview=True)}{journal_sittings}</div>
      </div>
    </div>
  </div>
</div>"""


comp("JournalScreen", "Screens", 4500, """
# Journal

The Journal opens on Overview. The month or year and its arrows stay above the lit panels or the Days list. Rebuilt on Loop on 25 December 2026. The original panels take their light and figures from Loop 1.0’s scene `Yabai.html?view=journal`; how the panels pile as you scroll is [AppCardPile](../AppCardPile/README.md) and [the current prototype](../../../../loop-system/motion/index.html?idea=journal), which that scene does not show.

- **The period is the title.** "December 2026", its year quieter, then two round arrows. The solid switches share that line on a tablet and the next line on a phone. No "Journal" above it and no bar. Where a phone lies on its side the round menu button stands on the same line.

## Server

- **All adds the servers together.** A book on two servers counts twice in All. The owner chose this on 30 December 2026. Choosing one source filters events, sessions and entries before counting anything, including Days, the calendar, ratings and logs. All keeps the recorded list membership. Ordinary sessions count through completion. Count an overnight sitting whole from its start. The book that finished the list determines its period. On one server, show a list only with reading by completion, even if the period is otherwise empty. Count just that server’s members and series, show their covers and measure from their first reading through completion. Later rereads add no time. Saving and uploads still use the original item and the whole journal.
- **Offer [place tabs](../AppPlaceTabs/README.md)** only when at least two sources have history. Show All, then servers in rail order, then This device. Include a source with any event, session or entry, even outside the period. Omit counts. Five names overflow a phone’s segmented track and three switches together look like one control. The familiar Lists tabs scroll sideways.
- **Until a tap, follow the rail.** Use its server whenever it has history, otherwise All. Check again when either history or the rail changes, including during sync. Save nothing. The owner saw doubled reading in All and is already looking at the rail’s server.
- **Only tapping a tab saves a preference**, including All or the selected tab. Then keep that choice across launches regardless of the rail. If a remembered server loses its history, show All until it returns or the reader taps another tab.
- **Changes.** Keep the period, Overview / Days and Month / Year when switching servers. Close the sheet stack when the displayed source changes. On first load show the period header and placeholders without figures or tabs. For later changes show the new controls together with placeholders until their figures are ready.
- **Fixed header.** Stay below the status bar with `AppLayout.headingGap` between lines. On a tablet put tabs at the start of line two under the period, arrows and switches. On a phone put them on line three below both switches. Keep tabs on one scrolling line even when switches stack. At Compact height share a line when they fit, tabs first and switches at the end. Otherwise give tabs their own line. Never shrink the period.
- **Labels in All** with multiple sources only. Put the server in a quiet `AppBookRowLine` under the title on the book page and in its reading log. Label a row only when another source has the same displayed title after trimming and ignoring case. Use the same series and issue or volume in sheet lists and in the comparison. Show the label under the title or alongside a Days mark. Put each waiting cover’s own label directly below it in Ratings. This comparison affects labels alone.

## Days

- **Switches.** On Android, [Overview / Days and Month / Year](../AppSegmentedRow/README.md) stay in view. Place them in that order after the arrows on a tablet. On a phone give them equal halves of the second line with 8 between them. The arrows and scope work in either view. Keep the chosen view on rotation and when opening a month.
- **Dates.** List only dates and months with a visible sitting, a progress trace or a mark, newest first on the sheet, with the same gutters and bottom clearance as Overview. Use a group label such as “Today, Tuesday 29”, “Yesterday, Monday 28” or “Sunday 27”. In Year, open each represented month with a section heading such as “November” and include the month in every date, as in “Sunday 27 December”. Both kinds are headings for TalkBack. Sum the full reading time for the date, including hidden sittings, and put the total at the end, such as “1 h 52 min”. Leave it out when there is no timed reading. The calendar cell, day sheet and heading all use whole minutes from the same sum, showing “<1 min” for positive time below a minute, spoken as “less than a minute”. Use the same rule for rows.
- **Sittings.** From 31 December 2026, list a sitting in Days only after grouping and only with at least 60 seconds of active reading. Check traces against all sittings, including hidden ones. Keep start and finish marks. Short sittings still count for totals, days read and streaks, remain in book logs and keep their calendar day available. Show each qualifying sitting once, newest first on its start date, even across midnight. Count all its time on that day, month and year throughout the Journal, including the calendar, day sheet, list totals and book log. In an [AppBookRow](../AppBookRow/README.md), place “23:10” before the 40-wide cover, then the title, with “41 min” or “2 h 40 min” at the end. TalkBack reads the row together, as in “23:10, The Lantern Road, 31% to 34%, 41 minutes”.
- **One supporting line.** Use “31% to 34%” for a book and “Pages 1 to 24” for a comic with both pages. Check movement before rounding. Explicit comic pages take precedence. Without pages or a count, never claim a whole page moved. Recover missing comic pages from percentages and a page count for that file. When the source leaves the file length unresolved, use percentages for the range and pace until it supplies the count. Otherwise use known percentages rounded to whole numbers, capped at 99% until completion. Leave out a forward range if both ends round to the same number. Say “Went back” only for a reversal of at least one percentage point, or one page for a comic. For less movement either way say “Opened briefly” below two minutes. Otherwise omit the line for a stay or an unknown position.
- **[Journal B · tick in the time column](../../../../after-0.65.1/journal.html)** (owner’s decision, 30 December 2026). On phones and tablets, for every server and This device, a finish without a visible sitting of that book on that date gets a full [timeline row](../AppTimelineRows/README.md) under the date. Centre a positive tick in the time column, then show the cover, title and “Finished” under the title. Leave out time and duration. Another book’s sitting does not change this. With a sitting of the same book, keep the small “Finished Star Courier #2” mark under the sitting. Both forms show stars only for a rated latest read. TalkBack reads “Finished Moths of Lisbon, Rated 4.0” together, omitting the rating when absent.
- **Starts and gaps.** Put “Started The Lantern Keepers” under the matching sitting or just below the date if there is none. Use the first recorded start in the entire journal, falling back to the earliest event or session. Omit “Started” when the same book finished on that date. A finish alone adds no time or day read. Between two reading dates, ignoring finish-only headings, show “12 days without reading” for three or more empty calendar days. Leave the ends of the period alone.
- **Reading without time.** Use the calendar’s definition of a day read. For each book with a non-finish trace but no sitting that day, show one `AppBookRow` with an empty time slot and no duration. Say “Reached 34%”, “Reached page 24” for a comic or “Read, no time recorded”. These dates interrupt gaps and are tablet calendar jump targets.
- **Opening a book.** Tap a sitting or trace to open the book’s [Reading log](../ReadingLog/README.md) directly. A finish row or a small mark opens its Reading journal page. There is no device information or Books view. An empty period uses Overview’s empty state.
- **Width.** Where Overview has two piles, use two equal columns 16 apart. Scroll the list on the left. The reading-days panel stays on the right. In Month, tap a listed date to jump to it. In Year, only months with reading open from the calendar. To reach a month with marks alone, use the arrows or switch to Month. Elsewhere show just the list.

## Overview

- **Every panel has its own light**, the same in every theme except High Contrast: a dark ground with glows of one colour, and that colour for its figure. Reading time violet, days teal, ratings red to yellow, pages and Your rhythm rose, What you read blue, Finished copper, Most read and Sittings green with teal figures. The light carries dark text colours of its own, so in Paper the panels stay dark on the light page. Text on any point of a light keeps 4.5:1. High Contrast draws black panels with an outline, white bars and one blue.
- **A figure says what the panel is about** and usually replaces a heading: "12 days read", "1,113 pages", "1 finished", with one line under it. Details, or See all, sits at the end of that line and opens a side sheet (a bottom sheet on phones).
- **Two piles on a wide Android tablet.** The owner chose [K · Two piles](../../../../loop-system/polish/src/round4-journal-pile.html) on 28 December 2026. Use two equal columns when content is at least 880 dp wide, the window is at least 480 dp tall (`height != AppWindowHeight.Compact`) and text is at most 125%, as in `journalWide`. Keep the same panels in the same columns as before. Take Reading time, Days, Your rhythm, Sittings, Ratings, What you read, Finished, Pages, Most read and Lists finished in that order. In Year, insert Reading time by month just before Most read. Skip missing panels, then deal alternately left and right. Each card keeps its own height. Panels can move out of line with their neighbours.
- **One pile** below 880 dp of content width, in a window under 480 dp tall or with text above 125%. Read down through Reading time, Days, Your rhythm, Sittings, Ratings, Pages, What you read, Finished, Reading time by month in Year, Most read and Lists finished.
- **Independent piles.** On 30 December 2026 the owner replaced the single scroll from 28 December and kept the fixed controls (“so I can scroll a card and still see the Month / Year toggle”). Keep the period, arrows, Overview / Days, Month / Year and server tabs in view. Below them each [AppCardPile](../AppCardPile/README.md) scrolls, covers cards and stops on its own, following [Columns on a tablet](../../layout.md#columns-on-a-tablet). Android's Remove animations leaves the layout in place and scrolls it plainly.
- **Returning.** Start both columns at the top on the first visit to a month or year. Remember each leading card and offset for that period. Restore both when returning to the period, switching back from Days or closing a sheet.
- **On iPhone** the [Journal motion study](../../../../loop-system/motion/index.html?idea=journal) led to a single pile on 27 December. Reduce Motion and High Contrast keep the overlap without shrinking or dimming. Accessibility text sizes, VoiceOver, Switch Control and the wide grid use plain scrolling. Sideways transitions between months remain a prototype.
- **A panel with nothing in it steps aside.** A period with nothing at all, and a new journal, show one panel in the reading time's light: the outline of a day's hours, one line, and a button to the latest period that has reading or to the library.
- **Reading time:** the total large, the pace per day read under it (from two days on), and the hours of the day on a round scale (4h, 2h, 0). The peak hour is yellow and named under the chart; a tap on a bar names that hour instead.
- **Days:** Light each day read according to its reading time and show the time with a short bar. Give every finish an amber cell with a star, even on a day without reading. Outline today. A day with little reading is still clearly brighter than an empty one. The year shows twelve months of dots, four to a row, three on phones. Draw an amber star in place of a dot for every finish date. Only months with reading open.
- **Days in a row** ends both calendars. Only a day with reading time or progress beyond a finish counts. Marking a book as read alone breaks a run. In the current period show “In a row now” opposite “4 days · best 12”. Count back from today, or yesterday if today is empty, across month and year boundaries. Best covers the whole selected journal through today too. In a past period count only its dates and show “Longest run” and “12 days”. The heading gives the number of days in the period so far.
- **Your rhythm** appears from two hours and five reading days. [AppHeatGrid](../AppHeatGrid/README.md) shows Monday to Sunday, midnight to midnight, scaled to the busiest cell. For both hour charts, include whole sittings starting in the period. Split active time across the actual local hours and weekdays, even after the period ends. The figure names the busiest weekday and part of day. It starts at 34 sp and can use two lines, shrinking to keep each word whole. Morning starts at 05, afternoon at 12, evening at 17 and night at 22. “Saturday nights” includes Sunday before 05. The grid keeps those hours on Sunday. Ties go to the first weekday from Monday, then the first part from morning.
- **Sittings** replaces the five groups of the Session lengths study with four. Within a read, join sessions of one book across gaps shorter than ten minutes, even across midnight. A finish closes the read, including a session already underway. Count the whole sitting where it starts, including short reads. From three sittings, show “a typical sitting”, the middle duration by count when ordered shortest first. For an even count use the shorter middle sitting. Gaps contribute no time. Cap the sum of active durations at the union of the sessions’ clock intervals. Give a long duration or enlarged text its own line above the label. Use Most read rows scaled to the largest count. Under 15 min, 15–30 min, 30–60 min, Over an hour. Exactly 15 and 30 start a group and exactly 60 stays in the third.
- **One conclusion at most** below each of these charts. Use the first fact that holds for that panel and leave no space if none does. Set it in semibold body text 16 dp below the chart. Reading time needs an hour over at least three reading days. Prefer a majority from 22 to midnight, then before 09, then the shortest stretch of up to six hours holding at least 60%. Your rhythm prefers weekday mornings below 3% after ten days with recorded reading time, then a weekend share of at least half, rounded down to a whole percent. Sittings gives the count and date of a unique longest sitting of at least an hour or twice the typical length, then a majority under 15 minutes.
- **Ratings:** one rated book shows its score, ten half-star blocks and its cover; more show the average over how many got each half star. What was finished and has no rating waits in a row at the bottom, one tap from rating it.
- **Pages** and **Reading time by month** are curves that end today. Reconcile sessions and progress for each book on each counted day before adding them up. A finish stays on its date while its progress follows the sitting it closes. A finish with no recorded movement leaves the sitting’s endpoint unchanged. The highest point has a dot.
- **What you read** and **Finished** stand covers side by side, as many as fit at a readable size; phones scroll them to the edge of the panel. Under a cover: title, author, time and days, or the date and the rating. The rest is behind See all, where the ones "opened for a minute or two" come last.
- **Most read:** authors, genres, writers, artists and tags of what was finished, each name on a bar as long as its count. It needs two finished titles.
- **A vertical swipe scrolls only the column where it began**, even from the hour chart or the stars. Only a sideways move goes through the hours or picks a rating, so scrolling never rates a book.
- **Numbers** are written out: "3 h 41 min", "1,113 pages", never 0:08:00.
- **Motion.** The light drifts slowly and stands still with reduced motion. On Android a covered panel pauses its light and hourly bars.

Not built. These three were drawn before Loop and need a Loop mock first:

- **Pace**: pages an hour as a 2 wide `primary` line with a dot and its figure at each point: the month's weeks, the year's months. The caption gives the period's pace and the one before. It counts only sessions that moved forward in a book with pages (an EPUB's pages are its share read times its page count); a point with under 30 minutes of such reading is left out and the line passes over it, and the panel steps aside under two points.
- **Time to finish**: the period's finished books, the latest first: cover, title, "9 days · 6 h 40 min" (first session to the finish, and the time in sessions), and under them a 4 tall `outline` bar as long as the days against the longest. Five, then Show all. A book with a finish and no sessions shows the days alone; "The same day" for one day.
- **Time by genre**: the period's reading time under each genre, the longest first: name, a 12 tall bar against the longest (the first `primary`, the rest `outline`), the time. Six, then Show all. A book counts under each of its genres, so the bars add up to more than the reading time, and the caption says so. Books without genres are left out. Bars, not a treemap: the theme has one accent, and names and times stay readable at every size.
- A book row in any of them opens the book page, where [Reading log](../ReadingLog/README.md) shows its sittings.
""", f"""
<div class="yb" style="padding:16px;display:flex;flex-direction:column;gap:24px">
  <div><div class="yb-caption" style="margin-bottom:8px">Overview · landscape tablet</div>{journal_overview}</div>
  <div><div class="yb-caption" style="margin-bottom:8px">Days · phone</div>{days_mock(True)}</div>
  <div><div class="yb-caption" style="margin-bottom:8px">Days · landscape tablet</div>{days_mock(False)}</div>
  <div><div class="yb-caption" style="margin-bottom:8px">Earlier phone layout · before the new figures</div>
    <img src="phone.jpg" alt="The journal month on a phone" style="width:1280px;border-radius:16px"></div>
  <div><div class="yb-caption" style="margin-bottom:8px">Not built, drawn before Loop: Pace, Time to finish, Time by genre</div>
  {journal_added}</div>
</div>""", width=1312, page=True)


# ------------------------------------------------------------------ Lists (Expanded landscape)
def check_box(on):
    if on:
        return (f'<span style="width:22px;height:22px;border-radius:6px;background:var(--primary);color:var(--on-primary);'
                f'display:flex;align-items:center;justify-content:center;flex:none">{ic("check", 18)}</span>')
    return '<span style="width:22px;height:22px;border-radius:6px;box-shadow:inset 0 0 0 2px var(--outline);flex:none"></span>'


def round_check(on):
    if on:
        return (f'<span style="width:22px;height:22px;border-radius:50%;background:var(--primary);color:var(--on-primary);'
                f'display:flex;align-items:center;justify-content:center;flex:none">{ic("check", 16)}</span>')
    return '<span style="width:22px;height:22px;border-radius:50%;box-shadow:inset 0 0 0 2px var(--outline);flex:none"></span>'


def filter_chip(label, count=None, selected=False):
    n = f' <span class="yb-count">{count}</span>' if count is not None else ""
    return f'<span class="yb-chip{" is-selected" if selected else ""}">{label}{n}</span>'


LISTS_H = 1000


def place_row(selected, counts=(("All", None), ("Your lists", 5), ("Kavita", 64), ("Grimmory", 61)), style=""):
    return f'<div class="yb-chip-row" style="flex-wrap:nowrap;{style}">{"".join(filter_chip(n, c, n == selected) for n, c in counts)}</div>'


def see_all(n):
    return f'<button class="yb-btn is-text" style="height:32px;margin-right:-12px;font-weight:600">See all {n}{ic("navigate_next", 18)}</button>'


def lists_heading(title, count, more=None):
    end = see_all(more) if more else ""
    return (f'<div style="display:flex;align-items:center;justify-content:space-between;gap:16px">'
            f'<h2 class="yb-section-heading">{title} <span class="yb-count">{count}</span></h2>{end}</div>')


def bar(menu=False):
    lead = f'<button class="yb-icon-btn">{ic("menu")}</button>' if menu else ""
    # On a phone the search field takes the bar's room; on wider windows it stops at its maximum and a spacer follows.
    spacer = "" if menu else '<span class="yb-spacer"></span>'
    return (f'<div class="yb-bar">{lead}<div class="yb-search">{ic("search")}<span>Search lists</span></div>{spacer}'
            f'<button class="yb-icon-btn">{ic("add")}</button><button class="yb-icon-btn">{ic("more_vert")}</button></div>')


def folder_column(title, folders, covered=0):
    # Once the heading scrolls away, each covered folder leaves an 8 px edge.
    heading = "" if covered else lists_heading(title, len(folders))
    cards = []
    for i, f in enumerate(folders):
        depth = max(0, covered - i)
        pitch = None if i == len(folders) - 1 else 8 if depth else 132
        style = f"transform-origin:top;transform:scale({1 - .034 * depth});filter:brightness({1 - .2 * depth})" if depth else ""
        cards.append(folder(*f[:4], height=236, pitch=pitch, icon=f[4] if len(f) > 4 else None, style=style))
    return f'<div style="min-width:0">{heading}<div style="margin-top:{0 if covered else 8}px">{"".join(cards)}</div></div>'


def lists_bar():
    return (f'<div class="yb-bar"><b style="font:800 28px/34px var(--font-sans);letter-spacing:-1px">Lists</b><span class="yb-spacer"></span>'
            f'<button class="yb-icon-btn">{ic("add")}</button><button class="yb-icon-btn">{ic("more_vert")}</button></div>')


lists_field = f'<div class="yb-search" style="max-width:none">{ic("search")}<span>Search lists and books</span></div>'

lists = f"""
<div class="yb-device" style="width:{W}px;height:{LISTS_H}px">
  {statusbar()}
  <div class="yb-device-body">
    {rail("Lists")}
    <div class="yb-pane" style="--yb-gutter:24px">
      {lists_bar()}
      <div class="yb-scroll">
        {lists_field}
        {place_row("All", (("All", None), ("Your lists", 5), ("Kavita", 3), ("Grimmory", 2)))}
        <div class="yb-panel" style="display:flex;align-items:center;gap:16px;padding:8px 20px">
          <div style="width:36px">{cover(5, 36, 6)}</div><span style="flex:1"><small>Continue · Saga in order</small><br><b>Star Courier #2</b></span>
          <span class="yb-supporting">Book 3 of 22</span>{chev()}
        </div>
        <div style="display:grid;grid-template-columns:repeat(3,minmax(0,1fr));gap:16px;align-items:start;overflow:hidden">
          {folder_column("Your lists", [("Want to read", "1 of 5 read", [1, 6, 0], "Slate blue"), ("Winter evenings", "1 of 9 read", [3, 2, 5], "Copper"), ("Short nights", "4 books · Smart list", [0, 4, 7], "Violet", "tune"), ("Later", "Empty", [], None), ("Finished", "13 titles · Fills itself", [6, 4, 2], "Green", "tune")], covered=2)}
          {folder_column("Kavita", [("Saga in order", "22 issues · Reading list", [4, 1, 3], "Copper", "keep"), ("Eisner winners", "9 series · Collection", [5, 0, 6], "Violet"), ("Black Tide", "24 issues · Reading list", [3, 5, 1], "Slate blue")])}
          {folder_column("Grimmory", [("Book club", "6 books · Shelf", [2, 7, 4], "Green"), ("Coastlines", "5 books · Shelf", [7, 1, 0], "Sage")])}
        </div>
      </div>
      <div class="yb-spec">{g(24)}<span class="t" style="left:28px;top:30px">24 gutter</span>{h(84)}<span class="t" style="left:520px;top:62px">84 content top</span></div>
    </div>
  </div>
</div>"""

lists_phone = f"""
<div class="yb-device yb-compact" style="width:{PW}px;height:{PH}px">
  {statusbar()}
  <div class="yb-device-body" style="flex-direction:column">
    <div class="yb-pane">
      {lists_bar()}
      <div class="yb-scroll">
        {lists_field}
        <div style="margin:0 -16px;overflow:hidden">{place_row("All", style="padding:0 16px")}</div>
        <div>{drawer([("Saga in order", "22 issues · Kavita", [4, 1, 3], "Copper", "keep"), ("Want to read", "1 of 5 read · Your lists", [1, 6, 0], "Slate blue"), ("Winter evenings", "1 of 9 read · Your lists", [3, 2, 5], "Violet"), ("Later", "Empty · Your lists", [], None), ("Finished", "13 titles · Fills itself", [6, 4, 2], "Green", "tune"), ("Book club", "6 books · Grimmory", [2, 7, 4], "Sage")])}</div>
      </div>
    </div>
  </div>
</div>"""

glass = "background:rgb(255 255 255/.14);box-shadow:inset 0 0 0 1px rgb(255 255 255/.12)"
list_page_phone = f"""
<div class="yb-device yb-compact" style="width:{PW}px;height:{PH}px;position:relative;{tone_field(TONES["Violet"])}">
  <div style="padding:92px 16px 0;color:#fff">
    <b style="display:block;font:800 32px/1.12 var(--font-sans);letter-spacing:-1.6px">Winter evenings</b>
    <div style="margin-top:6px;font:600 15px/20px var(--font-sans);opacity:.86">Your list · on this device</div>
    <div style="margin-top:8px;font:600 15px/20px var(--font-sans)"><b>9 books</b> <span style="opacity:.86">· 1 read</span></div>
    <div style="margin-top:16px;{glass};border-radius:16px;padding:8px 16px;display:flex;align-items:center;gap:16px">{cover(2, 36, 6)}<span style="flex:1"><small style="opacity:.86">Continue · Page 80 of 200</small><br><b>Juniper</b></span>{chev()}</div>
    <div style="margin-top:16px;display:flex;gap:8px"><span style="{glass};border-radius:99px;padding:12px 16px;font-weight:700">Add books</span><span style="{glass};border-radius:99px;padding:12px 16px;font-weight:700">Edit</span></div>
  </div>
  <div style="position:absolute;left:0;right:0;top:360px;bottom:0;background:var(--background);border-radius:26px 26px 0 0;padding:20px 16px">
    {lists_heading("Books", 9)}
    <div style="display:grid;grid-template-columns:repeat(3,1fr);gap:16px;margin-top:16px">{"".join(cover(n) for n in (3, 2, 5, 0, 1, 6))}</div>
  </div>
</div>"""


def lmenu_row(icon, title, line=None, muted=False):
    sub = f'<span class="yb-caption">{line}</span>' if line else ""
    op = "opacity:.45;" if muted else ""
    return (f'<div class="yb-menu-item" style="height:{56 if line else 44}px;gap:14px;{op}"><span style="display:flex;color:var(--on-surface-variant)">{ic(icon)}</span>'
            f'<span style="display:flex;flex-direction:column"><span style="font:500 15px/20px var(--font-sans)">{title}</span>{sub}</span></div>')


list_menu = f"""
<div style="position:relative;width:420px;height:440px">
  <div class="yb-panel" style="padding:4px 0">
    {list_row("Ashfall", "Reading list · 11 issues · 2017–2018", [6, 2, 4, 1])}
    {list_row("Black Tide", "Reading list · 24 issues · 2012–2013", [3, 0, 6, 2], pressed=True)}
    {list_row("Blood Moon Rising", "Reading list · 2 of 18 read · 2020", [4, 7, 2, 0], progress=11)}
    {list_row("Broken Crown", "Reading list · 6 issues · 2023", [6, 1, 3, 5])}
  </div>
  <div class="yb-menu" style="position:absolute;left:96px;top:158px;width:300px;padding:8px 0">
    {lmenu_row("keep", "Pin to the top", "First on All and on Kavita")}
    {lmenu_row("visibility_off", "Hide from Lists", "Stays on Kavita. Hidden brings it back.")}
    {lmenu_row("select_all", "Select several")}
    <div class="yb-divider" style="margin:4px 16px"></div>
    {lmenu_row("edit", "Edit", "Promoted by someone else: read-only", muted=True)}
  </div>
</div>"""

select_bar = f"""
<div style="position:relative;width:860px;display:flex;flex-direction:column;gap:16px">
  <div class="yb-bar is-glass" style="position:relative;top:0;left:0;right:0;background:var(--surface-container-high)"><button class="yb-icon-btn">{ic("close")}</button><span class="yb-bar-title">5 selected</span><button class="yb-icon-btn">{ic("select_all")}</button><button class="yb-btn is-tonal" style="padding:0 16px">{ic("keep", 18)}Pin</button><button class="yb-btn is-filled" style="padding:0 16px">{ic("visibility_off", 18)}Hide</button></div>
  <div class="yb-panel" style="display:grid;grid-template-columns:1fr 1fr;padding:4px 0">
    {list_row("Absolute Zero", "Reading list · 18 issues · 2014", [5, 3, 0, 4], check=True)}
    {list_row("Best of the decade", "Collection · 14 series", [1, 4, 0, 7], check=False)}
    {list_row("After the Flood", "Reading list · 7 issues · 2022", [2, 6, 1, 0], check=True)}
    {list_row("Broken Crown", "Reading list · 6 issues · 2023", [6, 1, 3, 5], check=True)}
    {list_row("Ashfall", "Reading list · 11 issues · 2017–2018", [6, 2, 4, 1], check=False)}
    {list_row("Cinder Road", "Reading list · 9 issues · 2019", [1, 5, 2, 7], check=True)}
  </div>
  <div style="align-self:center;display:flex;align-items:center;gap:16px;padding:0 8px 0 20px;height:52px;border-radius:var(--radius-control);background:var(--on-surface);color:var(--surface);font:500 14px/20px var(--font-sans)"><span>5 lists hidden</span><button class="yb-btn is-text" style="color:var(--primary-container);font-weight:600">Undo</button></div>
</div>"""


def shows_switch(title, line, on):
    return row(title, line, trailing="switch-on" if on else "switch", dense=True)


def hidden_row(name, line):
    return (f'<div class="yb-row is-dense"><span class="yb-row-text"><span class="yb-row-title">{name}</span><span class="yb-supporting">{line}</span></span>'
            f'<button class="yb-btn is-text">Show</button></div>')


what_lists_shows = f"""
<div class="yb-sheet" style="height:auto;padding-bottom:12px">
  <div class="yb-panel-header"><div class="yb-panel-header-text"><h2 class="yb-panel-title">What Lists shows</h2><span class="yb-panel-sub">On this device only. Nothing changes on the servers.</span></div><button class="yb-icon-btn">{ic("close")}</button></div>
  <div class="yb-sheet-section"><h3 class="yb-sheet-label" style="padding:0 20px">Kavita</h3></div>
  {shows_switch("Lists other people share", "14 promoted by someone else", True)}
  {shows_switch("Collections", "16 groups of series", True)}
  <div class="yb-divider is-full"></div>
  <div class="yb-sheet-section"><h3 class="yb-sheet-label" style="padding:0 20px">Grimmory</h3></div>
  {shows_switch("Public shelves of other people", "4 shelves", False)}
  {shows_switch("Empty shelves", "3 hold no books", False)}
  <div class="yb-divider is-full"></div>
  <div class="yb-sheet-section"><h3 class="yb-sheet-label" style="padding:0 20px">Everywhere</h3></div>
  <div style="padding:4px 20px 8px;display:flex;flex-direction:column;gap:8px"><span class="yb-row-title">Lists you have read through</span><div class="yb-seg"><span class="is-selected">At the end</span><span>Hide</span><span>With the rest</span></div></div>
  <div class="yb-divider is-full"></div>
  <div class="yb-sheet-section"><h3 class="yb-sheet-label" style="padding:0 20px">Hidden · 11</h3></div>
  {hidden_row("Kobo", "Grimmory · shelf · 12 books")}
  {hidden_row("Absolute Zero", "Kavita · reading list · 18 issues")}
  {hidden_row("After the Flood", "Kavita · reading list · 7 issues")}
  <button class="yb-btn is-text" style="margin:4px 8px">See all 11 hidden</button>
</div>"""


def hl(text, q="Moon"):
    return text.replace(q, f'<span style="color:var(--primary)">{q}</span>')


def found_book(i, title, by, where):
    return (f'<div class="yb-book-row" style="padding:8px 12px 8px 20px">{cover(i)}<div style="flex:1;min-width:0;display:flex;flex-direction:column;gap:2px">'
            f'<div class="yb-book-title">{hl(title)}</div><div class="yb-book-line">{by}</div>'
            f'<div class="yb-book-line" style="color:var(--on-surface);white-space:nowrap;overflow:hidden;text-overflow:ellipsis">{where}</div></div>{chev()}</div>')


lists_search = f"""
<div class="yb-device" style="width:{W}px;height:700px">
  {statusbar()}
  <div class="yb-device-body">
    {rail("Lists")}
    <div class="yb-pane" style="--yb-gutter:24px">
      <div class="yb-bar"><div class="yb-search" style="color:var(--on-surface);box-shadow:inset 0 0 0 2px var(--primary)">{ic("search")}<span style="flex:1">Moon</span>{ic("close", 20)}</div><span class="yb-spacer"></span><b style="color:var(--primary)">Cancel</b></div>
      <div class="yb-scroll">
        <div class="yb-group">
          {lists_heading("Lists", 3)}
          <div class="yb-panel" style="display:grid;grid-template-columns:1fr 1fr;padding:4px 0">
            {list_row("Blood Moon Rising", "Kavita · reading list · 2 of 18 read", [4, 7, 2, 0], progress=11, name_html=hl("Blood Moon Rising"))}
            {list_row("Half Moon Bay", "Kavita · reading list · 6 issues · 2023", [0, 2, 5, 6], name_html=hl("Half Moon Bay"))}
            {list_row("Moon and stars", "Grimmory · shelf · 12 books", [7, 1, 4, 2], name_html=hl("Moon and stars"))}
          </div>
        </div>
        <div class="yb-group">
          {lists_heading("Books in your lists", 4)}
          <div class="yb-panel" style="display:grid;grid-template-columns:1fr 1fr;padding:4px 0">
            {found_book(0, "The Moonstone", "Wilkie Collins", "In Want to read · Victorian mysteries")}
            {found_book(5, "Moonfall #2", "Moonfall · Kavita", "In Blood Moon Rising, 2 of 18 · Night Run")}
            {found_book(6, "The Moon and Sixpence", "W. Somerset Maugham", "In British classics · Book club picks")}
            {found_book(3, "Paper Moon", "Joe David Brown", "In Cinema")}
          </div>
        </div>
      </div>
    </div>
  </div>
</div>"""


def menu_row(icon, title, line):
    return (f'<div class="yb-menu-item" style="height:56px;gap:14px;align-items:center"><span style="display:flex;color:var(--on-surface-variant)">{ic(icon)}</span>'
            f'<span style="display:flex;flex-direction:column"><span style="font:500 15px/20px var(--font-sans)">{title}</span>'
            f'<span class="yb-caption">{line}</span></span></div>')


plus_menu = f"""
<div class="yb-menu" style="width:320px">
  {menu_row("checklist", "List", "You pick the books")}
  {menu_row("tune", "Smart list", "Picked by rules, kept up to date")}
  {menu_row("description", "Import a reading order", "From a .cbl file")}
</div>"""


def radio_row(title, sup, on):
    return (f'<div class="yb-row is-dense" style="padding:0"><span class="yb-row-text"><span class="yb-row-title">{title}</span>'
            f'<span class="yb-supporting">{sup}</span></span>{round_check(on)}</div>')


new_list = f"""
<div class="yb-dialog" style="width:400px">
  <h2 class="yb-dialog-title">New list</h2>
  <span class="yb-field" style="box-shadow:inset 0 0 0 2px var(--primary)"><span class="yb-field-label" style="color:var(--primary)">Name</span>Book club</span>
  <h3 class="yb-sheet-label" style="margin:4px 0 -8px">Keep it</h3>
  <div>
    {radio_row("On this device", "Books from every source, in your order.", True)}
    {radio_row("On Kavita", "A reading list, also in Kavita's web reader. Kavita issues only.", False)}
    {radio_row("On Grimmory", "A shelf, also in Grimmory's web app. Grimmory books only.", False)}
  </div>
  <div class="yb-dialog-actions"><button class="yb-btn is-text">Cancel</button><button class="yb-btn is-filled">Create</button></div>
</div>"""


def check_row(title, sup, on):
    return (f'<div class="yb-row is-dense"><span class="yb-row-text"><span class="yb-row-title">{title}</span>'
            f'<span class="yb-supporting">{sup}</span></span>{check_box(on)}</div>')


add_to_list = f"""
<div class="yb-sheet" style="height:720px">
  <div class="yb-panel-header has-back"><button class="yb-icon-btn">{ic("arrow_back")}</button><div class="yb-panel-header-text"><h2 class="yb-panel-title">Add to list</h2><span class="yb-panel-sub">Отцы и дети</span></div><button class="yb-icon-btn">{ic("close")}</button></div>
  <div class="yb-sheet-section"><h3 class="yb-sheet-label">Your lists</h3></div>
  {check_row("Want to read", "9 books", False)}
  {check_row("Book club picks", "1 book", True)}
  {check_row("Night Run", "5 books", False)}
  <div class="yb-divider is-full"></div>
  <div class="yb-sheet-section"><h3 class="yb-sheet-label">Grimmory shelves</h3></div>
  {check_row("Russian Classics", "55 books", True)}
  {check_row("Poetry", "70 books", False)}
  <div class="yb-divider is-full"></div>
  {row("New list", icon="add", trailing=None, dense=True)}
</div>"""


def rule_row(field, value):
    return (f'<div class="yb-row is-dense"><span class="yb-row-text"><span class="yb-row-title">{field}</span>'
            f'<span class="yb-supporting">{value}</span></span><button class="yb-icon-btn">{ic("close")}</button></div>')


smart_editor = f"""
<div class="yb-device" style="width:{W}px;height:800px">
  {statusbar()}
  <div class="yb-device-body">
    {rail("Lists")}
    <div class="yb-pane" style="--yb-gutter:24px">
      <div class="yb-bar"><button class="yb-icon-btn">{ic("close")}</button><span class="yb-bar-title">New smart list</span><span class="yb-spacer"></span><button class="yb-btn is-filled">Create</button></div>
      <div class="yb-scroll" style="flex-direction:row;gap:24px;align-items:flex-start">
        <div style="flex:1;min-width:0;display:flex;flex-direction:column;gap:24px">
          <span class="yb-field"><span class="yb-field-label">Name</span>Short Russian classics</span>
          <div style="display:flex;flex-direction:column;gap:8px">
            <h3 class="yb-group-label">Keep it</h3>
            <div class="yb-seg"><span>On this device</span><span class="is-selected">On Grimmory</span></div>
            <span class="yb-caption">A Grimmory magic shelf, also in Grimmory's web app. Grimmory books only.</span>
          </div>
          <div class="yb-group">
            <h3 class="yb-group-label">Rules</h3>
            <div class="yb-panel">
              <div class="yb-row is-dense"><span class="yb-row-text"><span class="yb-row-title">Books that match</span></span><span class="yb-chip">all {ic("arrow_downward", 16)}</span></div>
              {DIV}{rule_row("Tag", "is all of: Russia, 19th century")}
              {DIV}{rule_row("Genre", "is any of: Classics, Poetry")}
              {DIV}{rule_row("Pages", "under 500")}
              {DIV}<div class="yb-row is-dense" style="gap:8px"><button class="yb-btn is-text">{ic("add")}Add rule</button><button class="yb-btn is-text">{ic("add")}Add a group</button></div>
            </div>
          </div>
          <div class="yb-panel">{row("Sort by", "Published, oldest first", dense=True)}{DIV}{row("How many", "Every match", dense=True)}</div>
        </div>
        <div style="width:320px;display:flex;flex-direction:column;gap:12px">
          <h2 class="yb-section-heading">Matches <span class="yb-count">44</span></h2>
          <div style="display:grid;grid-template-columns:repeat(3,1fr);gap:8px">{"".join(cover(1, font=10) for _ in range(9))}</div>
          <span class="yb-caption">and 35 more</span>
        </div>
      </div>
    </div>
  </div>
</div>"""


def picker_row(title, hint, enabled=True):
    style = "" if enabled else ' style="opacity:.45"'
    return (f'<div class="yb-row is-dense"{style}><span class="yb-row-text"><span class="yb-row-title">{title}</span>'
            f'<span class="yb-supporting">{hint}</span></span></div>')


rule_picker = f"""
<div class="yb-sheet" style="height:760px">
  <div class="yb-panel-header has-back"><button class="yb-icon-btn">{ic("arrow_back")}</button><div class="yb-panel-header-text"><h2 class="yb-panel-title">Add a rule</h2></div><button class="yb-icon-btn">{ic("close")}</button></div>
  <div class="yb-sheet-section"><h3 class="yb-sheet-label">About the book</h3></div>
  {picker_row("Author", "Any of, none of")}{picker_row("Series", "Any of, none of")}{picker_row("Genre", "Any of, all of, none of")}{picker_row("Tag", "Set in, when, about")}
  {picker_row("Language", "Any of, none of")}{picker_row("Pages", "Under, over, between")}{picker_row("Published", "Before, after, between")}
  <div class="yb-divider is-full"></div>
  <div class="yb-sheet-section"><h3 class="yb-sheet-label">Your reading</h3></div>
  {picker_row("Status", "Not started, reading, finished")}{picker_row("Last read", "In the last, not for")}
  <div class="yb-divider is-full"></div>
  <div class="yb-sheet-section"><h3 class="yb-sheet-label">In your library</h3></div>
  {picker_row("Added", "In the last, before")}{picker_row("Downloaded", "Lists on this device only", enabled=False)}{picker_row("Source", "Lists on this device only", enabled=False)}
</div>"""


def value_row(label, count, on):
    return (f'<div class="yb-row is-dense"><span class="yb-row-text"><span class="yb-row-title">{label}</span></span>'
            f'<span class="yb-caption" style="margin-right:12px">{count}</span>{check_box(on)}</div>')


rule_value = f"""
<div class="yb-sheet" style="height:760px">
  <div class="yb-panel-header has-back"><button class="yb-icon-btn">{ic("arrow_back")}</button><div class="yb-panel-header-text"><h2 class="yb-panel-title">Tag</h2></div><button class="yb-icon-btn">{ic("close")}</button></div>
  <div style="padding:0 20px 12px;display:flex;flex-direction:column;gap:12px">
    <div class="yb-seg"><span>Any of</span><span class="is-selected">All of</span><span>None of</span></div>
    <div class="yb-search" style="max-width:none">{ic("search")}<span>Search 264 tags</span></div>
  </div>
  <div class="yb-sheet-section"><h3 class="yb-sheet-label">Set in</h3></div>
  {value_row("Russia", 246, True)}{value_row("Moscow", 61, False)}{value_row("Saint Petersburg", 58, False)}
  <div class="yb-sheet-section"><h3 class="yb-sheet-label">When</h3></div>
  {value_row("19th century", 152, True)}{value_row("20th century", 690, False)}
  <div class="yb-sheet-section"><h3 class="yb-sheet-label">About</h3></div>
  {value_row("Family", 210, False)}
  <div style="margin-top:auto;padding:12px 20px 20px;display:flex;align-items:center;gap:12px;border-top:1px solid var(--outline-variant)">
    <span class="yb-supporting" style="flex:1">Books tagged both Russia and 19th century · 72 in your library</span>
    <button class="yb-btn is-filled">Save rule</button>
  </div>
</div>"""


def rule_pill(text):
    return f'<span class="yb-chip" style="height:30px;font-weight:500">{text}</span>'


def book_row_html(i, title, line, number=None):
    num = f'<span class="yb-caption" style="width:24px;text-align:right;font-weight:600">{number}</span>' if number else ""
    return (f'<div class="yb-row" style="gap:16px">{num}{cover(i, width=44, font=6)}<span class="yb-row-text"><span class="yb-row-title">{title}</span>'
            f'<span class="yb-supporting">{line}</span></span></div>')


magic_page = f"""
<div class="yb-ground" style="width:900px;padding:24px;display:flex;flex-direction:column;gap:24px">
  <div style="display:flex;gap:24px;align-items:flex-end">
    <div style="position:relative;width:132px">{list_cover([1, 1, 1, 1])}<span style="position:absolute;right:8px;top:8px;width:32px;height:32px;border-radius:50%;background:var(--surface-container-high);display:flex;align-items:center;justify-content:center">{ic("tune", 18)}</span></div>
    <div style="flex:1;display:flex;flex-direction:column;gap:8px">
      <span class="yb-caption" style="font-weight:600">Grimmory magic shelf · updates itself</span>
      <span class="yb-display" style="font-size:32px;line-height:40px">Short Russian classics</span>
      <div class="yb-chip-row">{rule_pill("Tag: Russia and 19th century")}{rule_pill("Genre: Classics or Poetry")}{rule_pill("Pages under 500")}</div>
      <span class="yb-supporting" style="color:var(--on-surface)">44 books · 3 read</span>
      <div style="display:flex;gap:8px"><button class="yb-btn is-filled">Read · Кавказский пленник</button><button class="yb-btn is-tonal">{ic("edit", 18)}Edit rules</button></div>
    </div>
  </div>
  <div style="display:flex;flex-direction:column;gap:12px">
    <div style="display:flex;align-items:center;gap:8px"><h2 class="yb-section-heading" style="flex:1">Books <span class="yb-count">44</span></h2><span class="yb-chip">{ic("swap_vert")}Published</span><span class="yb-chip">Hide finished</span></div>
    <div class="yb-panel">{book_row_html(1, "Кавказский пленник", "Лев Толстой · 1872")}{DIV}{book_row_html(1, "Шинель", "Николай Гоголь · 1842")}{DIV}{book_row_html(1, "Отцы и дети", "Иван Тургенев · Finished")}</div>
  </div>
</div>"""

collection_page = f"""
<div class="yb-ground" style="width:900px;padding:24px;display:flex;flex-direction:column;gap:24px">
  <div style="display:flex;gap:24px;align-items:flex-end">
    <div style="width:132px">{list_cover([4, 1, 3, 0])}</div>
    <div style="flex:1;display:flex;flex-direction:column;gap:8px">
      <span class="yb-caption" style="font-weight:600">Kavita collection · on the server</span>
      <span class="yb-display" style="font-size:32px;line-height:40px">Eisner winners</span>
      <span class="yb-supporting" style="color:var(--on-surface)">9 series · 212 issues · 41 read</span>
      <div style="display:flex;gap:8px"><button class="yb-btn is-tonal">{ic("edit", 18)}Edit</button></div>
    </div>
  </div>
  <div style="display:flex;flex-direction:column;gap:12px">
    <h2 class="yb-section-heading">Series <span class="yb-count">9</span></h2>
    <div class="yb-panel">
      <div class="yb-row" style="gap:16px">{cover(4, width=44, font=6)}<span class="yb-row-text"><span class="yb-row-title">Glass Meridian</span><span class="yb-supporting">24 issues · 6 read</span></span><span class="yb-chev">{ic("navigate_next")}</span></div>{DIV}
      <div class="yb-row" style="gap:16px">{cover(0, width=44, font=6)}<span class="yb-row-text"><span class="yb-row-title">The Lantern Keepers</span><span class="yb-supporting">12 issues</span></span><span class="yb-chev">{ic("navigate_next")}</span></div>
    </div>
  </div>
</div>"""

in_your_lists = f"""
<div class="yb-sheet" style="height:auto;padding-bottom:12px">
  <div class="yb-panel-header"><div class="yb-panel-header-text"><h2 class="yb-panel-title">Отцы и дети</h2><span class="yb-panel-sub">Иван Тургенев</span></div><button class="yb-icon-btn">{ic("close")}</button></div>
  <div style="padding:12px 20px">42% &nbsp; {status_icon("In progress")} In progress ⌄</div>
  <div style="display:grid;grid-template-columns:repeat(2,1fr);gap:10px;padding:0 20px 8px">
    {"".join(f'<button class="yb-btn is-tonal" style="height:64px;flex-direction:column;gap:4px;padding:0 8px;font-size:13px">{ic(i, 20)}{t}</button>' for i, t in [("download", "Download"), ("checklist", "Add to list")])}
  </div>
  <div class="yb-sheet-section"><h3 class="yb-sheet-label">In your lists</h3></div>
  {row("Book club picks", "Your list · 1 book", dense=True)}
  {row("Short Russian classics", "Grimmory magic shelf · 44 books", dense=True)}
  {row("Russian Classics", "Grimmory shelf · 55 books", dense=True)}
</div>"""

keep_row = f"""
<div class="yb-panel" style="width:560px">{row("Keep the next 3 downloaded", "Neon Ronin #12 and Harbor Lights #7 are ready; The Long Eclipse #3 is on its way.", icon="download", trailing="switch-on")}</div>"""

list_finished = f"""
<div class="yb-dialog" style="width:400px;gap:16px">
  <div style="display:flex;gap:16px;align-items:flex-end">{list_cover([0, 5, 4, 3], width=96)}<div style="display:flex;flex-direction:column;gap:4px;min-width:0"><span class="yb-overline">List finished</span><h2 class="yb-dialog-title" style="margin:0">The Long Eclipse</h2><span class="yb-supporting">Started 19 Oct · finished today</span></div></div>
  <div style="display:grid;grid-template-columns:repeat(4,1fr);gap:8px">{"".join(f'<div class="yb-panel" style="padding:12px 10px;display:flex;flex-direction:column;gap:2px"><b style="font:600 20px/24px var(--font-sans)">{v}</b><span class="yb-caption">{k}</span></div>' for v, k in [("14", "books"), ("4", "series"), ("9 h 20", "read"), ("12", "days")])}</div>
  <div style="display:grid;grid-template-columns:repeat(14,1fr);gap:3px">{"".join(f'<span style="aspect-ratio:2/3;border-radius:3px;background:{c}"></span>' for c in ["#5c3d1e", "#1f3b57", "#4a2c5e", "#5c3d1e", "#4a2c5e", "#1f3b57", "#0f4c5c", "#5c3d1e", "#1f3b57", "#2a2a2a", "#4a2c5e", "#5c3d1e", "#5c3d1e", "#0f4c5c"])}</div>
  <span class="yb-supporting" style="color:var(--on-surface-variant)">It goes in your journal for October.</span>
  <div class="yb-dialog-actions"><button class="yb-btn is-text" style="color:var(--error)">Delete the list</button><span class="yb-spacer"></span><button class="yb-btn is-filled">Done</button></div>
</div>"""


comp("ListsScreen", "Screens", 9200, """
# Lists

Every list in one place, as folders in a drawer ([AppListFolder](../AppListFolder/README.md); chosen by the owner on 26 December 2026, built on Android first). The one you touch comes out and becomes its page. A place's chip shows its lists alone, to sort, narrow and jump through.

- **The bar** says Lists and holds New (`add`) and a menu (`more_vert`: What Lists shows, Select several); under it "Search lists and books".
- **New** opens an `AppMenu` of three: Smart list ("Filters in a library, kept up to date"), List ("You pick the books, in your order") and Import a reading order ("From a .cbl file"), each with its icon and line (`AppMenuItem` with `supporting`).
- **The place row** sits at the content top: `AppChip`s All, Your lists, then one per connected server that has lists (Kavita, Grimmory), each with the count of lists it shows (hidden ones aside); one is picked at a time and the pick is kept in the route's saved state. There is no Smart chip: smart lists and magic shelves are a kind inside their place. Back from a place returns to All; Back on All leaves Lists.
- **All** holds every list that isn't hidden or read through:
  - **On a phone** they lie in one drawer: the pinned ones in the order they were pinned, then Want to read, Stalled while it holds a book, your lists and smart lists, the latest opened first, **Finished** after them (every book you have read to the end, from every source, the last one first), then each server's, the latest opened first and the rest by name. Every folder's line names its place, so there are no headings.
  - **On a tablet** fit up to three columns with folders at least 300 wide. Give each place a column under its heading, pinned lists first. Start with Your lists, then the servers in rail order. Put each extra place under the shortest column with its own heading. With four places in three columns, the fourth stays there for the visit. A refresh never moves a place between columns while Lists is open.
  - Give a spare column to the place with the most lists. Deal its folders across its two columns row by row. Each scrolls independently.
  - **The next book** of the reading order opened last is one slim row above them: a small cover, "Continue · Night Run", the book, "Book 3 of 5". Not shown when no order is under way, nor under a place.
  - A list you open keeps its place in the drawer until you leave Lists, so Back finds the folder where it was.
  - While lists are hidden, a caption closes the page: "11 lists hidden · What Lists shows" (the link opens the sheet).
- **Independent columns.** On 30 December 2026 the owner replaced the rule that short columns wait. Above a tablet’s columns keep Search, the places, Sort and the kinds in view. On All, keep Continue above the columns once when present. Each swipe or fling moves only its starting column, even across the gap. Each pile stops at its own end with its own bottom clearance. Build only what is near the screen in each column. See [Columns on a tablet](../../layout.md#columns-on-a-tablet).
- **Returning.** Save each column’s leading folder and offset separately for All and for each place at each column count. When a layout has no saved position, follow the last touched column’s leading folder. Restore them when switching back or coming Back from a list or book. Use the folder’s identity so new folders above it cause no jump.
- **A place** (its chip, or See all):
  - **The tool row** under the chips: the kinds as `AppTabPill`s with counts (Your lists: All, Smart while one exists; Kavita: All, Reading lists, Collections; Grimmory: All, Magic shelves, Shelves), then at the end the Sort chip (`swap_vert` and the sort: Name, Recently opened, Most books, and Year for Kavita, from the reading lists' first year). On Compact, Sort is an icon button and the kinds scroll.
  - Keep one pile on a phone. On a tablet deal the selected place’s main folders across the columns row by row. Each column scrolls and piles independently, even with a partial last row. Recent and the main section pile separately. Each place keeps its kind and sort on this device. There is no Show as.
  - **Recent** is the first row group of the first column. Show up to six of the place’s lists you opened lately, newest first. Omit Recent when sorted by Recently opened.
  - Then every list that is not finished, in the sort's order, under a heading that names it ("A to Z 59", "Most books", "By year"). Finished stays last in every sort, after the letters and under none. When sorted by name with more than 20 lists, show [AppLetterStrip](../AppLetterStrip/README.md) down the end edge. Tap a letter to jump only the column holding its first folder in sort order. The other columns stay put.
  - **Read through and Hidden** are the last rows of the first column, below its folders. They span that column’s full width and open in place. Use one `AppPanel` with two `AppSettingsRow`s (`check`, `visibility_off`). “Read through 4” shows the first names of lists whose books are all read. Finished never folds away. “Hidden 5” says what is hidden.
- **A list's menu** (`AppMenu`, from a long-press on a folder or a row, or ⋯ on its page): Pin to the top ("First on All and on Kavita"; Unpin with `keep_off` once pinned), Hide from Lists ("Stays on Kavita. Hidden brings it back."; Show again once hidden), Select several, then Edit, greyed with its reason when the list is someone else's ("Promoted by someone else: read-only"). A row takes `surface-container-highest` while its menu is open.
- **Select several** turns the bar into the selection bar (`surface-container-high`): Close, "5 selected", Select all, then Pin (tonal) and Hide (filled). The lists become rows with an `AppRoundCheck` at their start and a picked one takes `primary-container`. Hide or Pin ends the selection; Hide's toast says "5 lists hidden" with Undo.
- **Pinned, hidden, Recent and each place's choices live on this device only.** Nothing changes on Kavita or Grimmory, and a list hidden here still shows in their web apps.
- **What Lists shows** (`AppSideSheet` from the bar's menu, `AppPanelHeader` with the line "On this device only. Nothing changes on the servers."): Kavita: Lists other people share (promoted by someone else), Collections. Grimmory: Public shelves of other people, Empty shelves. Everywhere: Lists you have read through (`AppSegmentedRow` At the end, Hide, With the rest). Hidden · N: a row per hidden list (its place, kind and size) with Show, the first five, then See all N hidden. A switch that is off takes that whole group out of All, the place and its chip's count.
- **Search** looks through every list, whichever place is open (the owner, 28 December 2026). Pressed, the field goes to the top with Cancel beside it; the title, the places and Sort step aside, and the folders stay until the first letter. Then two sections: Lists (names that match, as `AppListRow`s with the match in `primary`), and Books in your lists (the book, its author or series, and the lists holding it: "In Blood Moon Rising, 2 of 18 · Night Run"). A book's row opens its book page, where In your lists opens a list. Hidden lists are left out, and the row What Lists shows is not among the results. The last row, "Search Kavita for “moon”", opens the Library's search with the same words. "No matches" keeps that row. See [AppSearchPanel](../AppSearchPanel/README.md).
- The servers' lists show while that server is connected; the app reads them again when Lists opens (at most every five minutes) and keeps the last copy for offline. Captions name the kind on All and under a place's All: "Reading list · 32 issues", "Collection · 9 series", "Magic shelf · 44 books", "Shelf · 55 books".
- **Opening.** The folder grows from where it lies in its column to fill the page (spring, stiffness 78, no bounce). Its three covers fly in low arcs to their matching grid tiles, starting 5% of the way apart. A cover with no visible tile fades. On a phone the name grows from 22 to 32 and lands in the header as the sheet rises from below. On a wide tablet the name comes in with the sheet. The rail and clock take the folder's colour when it reaches them. Back reverses the flight a little faster (125). A swipe back moves the page 60% of the way with the finger. Let go early and the page opens again. If the folder is off screen or the page has scrolled past its header, the page fades. With animations off it simply changes.
- **Finished** is worked out, never kept: nothing is added to it, it can't be edited, and a book's page doesn't name it. A Kavita comic series is one entry, once its last issue is read. On its page "12 books · 2 series" is the summary, no cover is faded or checked, and the line under a title starts with your stars ("4.5 ★ · Ursula K. Le Guin"). There is no Hide finished (decided 2026-12-26).
- **A list's page** has the Library's two layers. The name is in the interface's face, ExtraBold.
  - **On a phone and an upright tablet** the colour of the list's first book lies at the back, up under the status bar, with the name (32, three lines at most), what it is and where it lives ("Your list · Kavita and Local", "Smart list · updates itself"), "**48 books** · 24 read", a smart list's filters as small pills ("Fantasy or Horror"), then one glass row with the book to go on with ("Read next · Neon Ronin 12", "Continue · Page 80 of 200") and Add books and Edit, or Change filters for a smart list. This header stands still. The sheet with the books (the page's ground, corner 26) goes up over it as you scroll, the header fades under it, the bar takes the list's name in the colour's ink, and the dock leaves as in the Library. "Books 48", Select books and the joined pair Filter and order stay at the sheet's top; from 1.3 times the text size they scroll away with the books.
  - **On a wide landscape tablet** the sheet stands alone at the rail, as for a series. The first book gives the rail and clock their colour. The top row holds Back, the name at 26, Filter and order, and •••. Below it come the list's details ("Your list · Kavita and Local · 24 read"), Add books and Edit, then the grid. The next book is marked in the grid. There is no reading pane, strip or pane button. Tap or drag the handle to [cover the rail or bring it back](../LibraryHome/README.md). In the full window the clock is dark on pale paper and Back first restores the rail. While picking books, selection tools take the top row and the sheet keeps its width.
  - **Both** put the books as covers in the library's grid, its cover size and gap. A list in Your order puts its number on each cover (a pill at the top start, white on black at 62%); a finished book wears the check at the top end and fades to 70%; a book that is gone is a grey cover. Filter opens the library's panel over the list's own books (their counts, the panels of their sources) and narrows what shows ("17 of 64"), kept on this page only; on a smart list saved from Filters it carries its picks' count and opens Change filters. In Your order the next unread book's line starts "Next ·" in `primary`.
  - **An empty list** you pick is an invitation on the plain raised surface: the name, "No books yet. Pick titles from your library." once, and one Add books, at most 360 wide. On the sheet stand the outlines of the covers to come, fading out downwards. Edit, the order and Keep the next 3 downloaded wait for the first book.
  - **•••** holds: Change filters (a smart list), Add books and Select books (a list you pick), Rename, Pin to the top, Hide from Lists, then Delete list in `error`. Rename is an `AppDialogCard` with Name, and Description for a list you pick on this device.
- **On the iPhone** (decided 2026-12-07):
  - **Top:** New list and ••• as one glass group at the end.
  - **The tools stay** (the owner, 28 December 2026: "pin upper menu the same way month/year is pinned in journal", so search and sort are always at hand): Search, then the places with Sort at their end, then the place's kinds if it has any. Sort is an icon button on a phone, where the heading over the folders names the order, and a chip with the order's name from two columns on. The folders pile up under them. At the accessibility text sizes the tools scroll with the page.
  - **Content:** the reading order under way, then the folders.
  - **A list's page** (rebuilt 2026-12-27) grows out of its folder and has the Library's two layers, as written. Add books is the + beside •••; Edit and Keep the next 3 downloaded are in •••. "Books 48", Select, Filters and the order stay at the top of the sheet; from 1.3 times the text they scroll away with it.
  - **On an iPad on its side** the same sheet-alone rule applies (decided 2026-12-28). The current iPad layout still shows the list's own pile and a pane button.
  - **A long press on a list** opens its menu, as written (Pin or Unpin, Hide or Show again, Select several, Edit); on a book, the book's menu, as in the library. Selecting puts its actions where the tab bar is.
  - **Add to list** is a bottom sheet: Want to read, your lists, the server's lists, then New list.
- **Changing a list you pick**: long-press a cover (or ••• › Select books) to select; the bar turns into the selection bar ("3 selected", Select all, Move to the top, Remove). A shelf with no order of its own has no Move to the top. Each change is saved at once (on the server first for a server's list) and says so in a toast with Undo ("2 books removed", "1 book moved to the top"); Undo puts the books back and the order as it was. **Add books** opens the library of the list's books (this device's list: the library last open) in adding mode: the selection bar reads "Adding to “Gothic before bed”" with how many are picked and Done; on a wide tablet that takes the place of the heading; covers already in the list start picked, and unpicking one takes it out. This device's list takes books from every source: change the source in the rail or the bar while adding, or search, and what you picked stays picked (the count is of all of it). Every cover can be picked, a Kavita series too: it goes in as its issues, in issue order. Done saves and returns to the list.
- **A shelf's page** is the same page. A Grimmory shelf has no order of its own, so the Order chip offers Date added (to Grimmory) and Title, and a shelf is never a reading order. Edit renames it, removes books and deletes the shelf, each saved on Grimmory with Done; there is no description and no dragging. Someone else's public shelf has no Edit.
- **Kavita reading lists** open as a list page, numbered in Kavita's order (Read next follows it). Yours can be renamed, reordered (drag or the row's menu), have books removed and be deleted, each saved on Kavita with Done; one someone else promoted is read-only. Add to list shows your Kavita reading lists for a Kavita issue.
- **A Kavita collection's page** holds series, not issues: "Kavita collection · on the server", "9 series · 212 issues · 41 read", and one row per series (its cover, "24 issues · 6 read", a chevron) that opens the series. Edit renames it, removes series and deletes it, each saved on Kavita with Done. One someone else promoted, or one Kavita+ keeps in step with another site, is read-only. Collections are never reading orders.
- **Smart lists are saved Filters.** A smart list keeps one library's Filters picks (and the rules they make). Make one from Lists › New › Smart list (pick the library, then that library opens with Filters, titled "New smart list", Cancel and Save as list at its foot) or from any library's Filters › Save as list; either asks a name in the Save as list dialog (the New list dialog, its device line "Books from this library; Change filters can change it later."). In Grimmory, while it keeps magic shelves and every pick makes a rule one can hold, Keep it also offers On Grimmory, a magic shelf of the same rules without Source. **Change filters** (the page's button, its ••• or its Filters chip) opens that library with the list's picks in Filters, titled with the list's name, its line saying how many books match now and how many before, and Discard / Save changes at the foot. The library's own filters come back when you leave. On this device a smart list looks at the library it was made in; kept on Grimmory it is a **magic shelf**, which Grimmory's web app shows too. Never a reading order.
- **Smart lists made before Filters kept their picks** (rules the panel can't show: any of, groups, time rules) keep the rule editor for Change filters until they are saved from Filters once.
- **Add a rule** (`AppSideSheet`): the fields in three groups under `AppSheetLabel`s, each row with a line saying what it asks. About the book: Author, Series, Genre, Tag, Mood, Language, Publisher, Pages, Published. Your reading: Status, Last read. In your library: Added, Format, Grimmory shelf, Downloaded, Source. A field a magic shelf can't use (Downloaded, Source) is greyed with "Lists on this device only"; Grimmory shelf only shows while Grimmory is connected.
- **A rule's values** (the same sheet, one page further): for names (author, genre, tag…) an `AppSegmentedRow` Any of / All of / None of (All of only where a book has several), a search field, then `AppCheckbox` rows with how many books have each, tags under Set in, When and About as Filters groups them; for numbers and years Under / Over / Between and the values; for dates In the last / Not in the last and a number of days, weeks or months; for Status the three states. The sheet's foot says what the rule matches in words and how many books ("Books tagged both Russia and 19th century · 72 in your library") beside Save rule.
- **Add to list** (`AppSideSheet`, `AppPanelHeader` "Add to list" and the book): Your lists under an `AppSheetLabel` (Want to read first), then a server's lists under its own label ("Grimmory shelves", "Kavita reading lists", yours only) when every book being added is that server's, each an `AppSettingsRow` with `AppCheckbox`; an `AppSheetDivider` between sections, and New list last on its own row. A label shows only over rows. Smart lists and magic shelves are not here: their rules pick their books. A tap saves at once; for a server's list on the server first, and a failure says so in a toast and leaves the box as it was.
- **New list** (`AppDialogCard`, from New › List or Add to list): the title, 16 below it the name, then, while a server is connected, "Keep it" (`AppSheetLabel`) over one tile per place, 4 apart: an `AppRoundCheck` at the start, the place and its line always shown, the picked tile in `surface-selected` with `radius-control` 12: On this device ("Books from every source, in your order."), On Kavita ("A reading list, also in Kavita's web reader. Kavita issues only."), On Grimmory ("A shelf, also in Grimmory's web app. Grimmory books only."). From Add to list a server's row shows only when every book going in is that server's. Copy says "this device", never "tablet".
- **On the book page**, put the [status picker](../ReadingStatusPicker/README.md) beside the percentage. Download and Add to list keep their own keys. Choosing Not started resets the place. **In your lists** follows Reading: an `AppSheetLabel` and one `AppSettingsRow` with a chevron per list holding the book (Want to read, your lists and smart lists, shelves, magic shelves, Kavita reading lists; never Stalled). Its line says where the book is: "Number 6 of 14 · Read next follows this list" in an order, else what the list is and its size. A tap closes the page and opens the list.
- **Want to read on Kavita**: ticking a Kavita book into Want to read also puts its series on Kavita's Want to read; unticking takes the series off once no other book of it is left in Want to read. The row's line says "Also on Kavita's Want to read" for a Kavita book. The list on this device changes either way; a failure on Kavita says so in a toast.
- **Keep the next 3 downloaded**: on the page of one of your lists, an `AppPanel` holding one `AppSettingsRow` (`download` icon, a switch). On, the next three unread server books in the list's order are queued for download whenever the list or your reading changes; its line says which are ready and which are on their way. Finished books are not removed: removing downloads stays your call.
- **A list finished**: reading the last unread book of a list in Your order opens the list-finished card over Finished (`AppDialogCard`): the mosaic, "List finished", the name, "Started 19 Oct · finished today", four figures (books, series, time read, days) in `AppPanel` tiles, the covers in a row, "It goes in your journal for October", then Delete the list and Done. The journal's month shows it as a card among the books.
- **Import a reading order (.cbl)**: the books are matched to comics in your library by series and number, from any source; one that isn't there keeps a greyed row ("Not in your library") so the order stays whole. A toast says how many were found.
- **The library home has no lists chip**: Kavita's reading lists and collections live on Lists.
""", f"""
<div class="yb" style="padding:16px">
  {TOGGLE}
  <div id="screens"><div class="yb-caption" style="margin-bottom:8px">Expanded, 1280 wide: All, a column for each place</div>{lists}
  <div class="yb-caption" style="margin:24px 0 8px">Compact, 412: All in one drawer, and a list's page</div>
  <div style="display:flex;gap:40px;align-items:flex-start">{lists_phone}{list_page_phone}</div></div>
  <div class="yb-caption" style="margin:24px 0 8px">A list's menu, Select several, and What Lists shows</div>
  <div class="yb-ground" style="display:flex;gap:40px;align-items:flex-start;flex-wrap:wrap;padding:24px">{list_menu}{what_lists_shows}{select_bar}</div>
  <div class="yb-caption" style="margin:24px 0 8px">Search: lists by name, then the books in your lists</div>
  {lists_search}
  <div class="yb-caption" style="margin:24px 0 8px">New, New list, and Add to list for a Grimmory book</div>
  <div class="yb-ground" style="display:flex;gap:40px;align-items:flex-start;flex-wrap:wrap;padding:24px">{plus_menu}{new_list}{add_to_list}</div>
  <div class="yb-caption" style="margin:24px 0 8px">The smart list editor, kept on Grimmory as a magic shelf</div>
  {smart_editor}
  <div class="yb-caption" style="margin:24px 0 8px">Add a rule, and a rule's values</div>
  <div class="yb-ground" style="display:flex;gap:40px;align-items:flex-start;padding:24px">{rule_picker}{rule_value}</div>
  <div class="yb-caption" style="margin:24px 0 8px">A magic shelf's page, and a Kavita collection's</div>
  <div style="display:flex;flex-direction:column;gap:24px">{magic_page}{collection_page}</div>
  <div class="yb-caption" style="margin:24px 0 8px">The book page's actions and In your lists, Keep the next 3 downloaded, and a list finished</div>
  <div class="yb-ground" style="display:flex;gap:40px;align-items:flex-start;flex-wrap:wrap;padding:24px">{in_your_lists}<div style="display:flex;flex-direction:column;gap:24px">{keep_row}{list_finished}</div></div>
</div>""", width=1312, page=True, script=TOGGLE_SCRIPT)


# ------------------------------------------------------------------ Finished (the end of a book)
# Cover colours as appCoverColors gives them for two of the emulator's covers (dark themes).
GLASS = {"title": "Glass Meridian", "sub": "J. R. Okafor", "bg": "#3b2350", "ink": "#f4c7a1",
         "ts": "#302858", "te": "#61385d", "fg": "#f6eef1", "acc": "#dba4ba", "on": "#331421"}
COURIER = {"title": "Star Courier #1", "sub": "Issue 1", "bg": "#0f4c5c", "ink": "#f6f1e7",
           "ts": "#23415c", "te": "#6f622a", "fg": "#f6eef1", "acc": "#f5e289", "on": "#423705"}


def rgba(hex_colour, alpha):
    n = int(hex_colour[1:], 16)
    return f"rgb({n >> 16 & 255} {n >> 8 & 255} {n & 255} / {alpha})"


def fin_cover(b, width, font, title=None, shadow="0 12px 28px rgb(0 0 0 / .4)"):
    return (f'<div class="yb-cover" style="width:{width}px;font-size:{font}px;background:{b["bg"]};color:{b["ink"]};flex:none;box-shadow:{shadow}">'
            f'<b>{title or b["title"]}</b><small>{b["sub"] if not title else ""}</small></div>')


def fin_stars(b, rating, spread):
    stars = []
    for k in range(5):
        part = max(0, min(2, rating - 2 * k))
        name, colour = ("star_filled", b["acc"]) if part == 2 else ("star_half", b["acc"]) if part == 1 else ("star", rgba(b["fg"], .28))
        stars.append(f'<span style="width:52px;height:52px;display:flex;align-items:center;justify-content:center;color:{colour}">{ic(name, 48)}</span>')
    layout = "justify-content:space-between;margin:4px -2px 0" if spread else "justify-content:center;gap:4px;margin-top:20px"
    return f'<div style="display:flex;align-items:center;height:56px;{layout}">{"".join(stars)}</div>'


def fin_hint(rating):
    return f"Rated {rating / 2:.1f}" if rating else "Tap to rate"


def fin_pill(b):
    return (f'<span style="display:inline-flex;align-items:center;gap:8px;height:40px;padding:0 16px;border-radius:var(--radius-pill);'
            f'background:{rgba(b["fg"], .10)};font:600 14px/20px var(--font-sans)">{ic("edit", 18)}Write a review</span>')


def fin_note(b):
    return (f'<div style="margin-top:16px;padding:10px 16px 12px;border-radius:var(--radius-control);box-shadow:inset 0 0 0 1px {rgba(b["fg"], .38)}">'
            f'<div style="font:600 12px/16px var(--font-sans);color:{b["acc"]}">Review</div>'
            f'<div style="margin-top:4px;font:400 15px/22px var(--font-sans);min-height:66px">The ending earns the slow start. Lend it to Ira.</div></div>')


def fin_next(b, top):
    nxt = dict(b, title="Star Courier #2")
    return (f'<div style="display:flex;align-items:center;gap:14px;margin-top:{top}px;padding:12px;border-radius:var(--radius-container);background:rgb(11 13 15 / .3)">'
            f'{fin_cover(nxt, 48, 6, shadow="none")}<div style="display:flex;flex-direction:column;gap:2px">'
            f'<span style="font:500 12px/16px var(--font-sans);color:{rgba(b["fg"], .74)}">Up next in Star Courier</span>'
            f'<span style="font:600 15px/20px var(--font-sans)">Star Courier #2</span></div></div>')


def fin_buttons(b, has_next):
    back = rgba(b["fg"], .12) if has_next else b["acc"]
    back_ink = b["fg"] if has_next else b["on"]
    btn = "flex:1 1 0;height:48px;border:0;border-radius:var(--radius-pill);display:flex;align-items:center;justify-content:center;gap:8px;font:600 15px/20px var(--font-sans)"
    read = f'<span style="{btn};background:{b["acc"]};color:{b["on"]}">{ic("menu_book", 18)}Read next</span>' if has_next else ""
    return f'<span style="{btn};background:{back};color:{back_ink}">Back to library</span>{read}'


def fin_tint(b, reach):
    return f'background:radial-gradient(circle {reach}px at 100% 100%,{b["te"]},{rgba(b["te"], 0)}),{b["ts"]};color:{b["fg"]}'


def finished_card(b, rating, note=False, has_next=False):
    head = (f'<div style="font:600 12px/16px var(--font-sans);color:{b["acc"]}">Finished</div>'
            f'<div style="margin-top:6px;padding-right:40px;font:600 26px/30px var(--font-sans)">{b["title"]}</div>'
            f'<div style="margin-top:4px;font:500 14px/20px var(--font-sans);color:{rgba(b["fg"], .74)}">{b["sub"]}</div>')
    rating_row = (f'<div style="display:flex;margin-top:24px;font:13px/18px var(--font-sans)"><span style="flex:1;font-weight:600">Your rating</span>'
                  f'<span style="font-weight:500;color:{rgba(b["fg"], .74)}">{fin_hint(rating)}</span></div>{fin_stars(b, rating, True)}')
    note_html = fin_note(b) if note else f'<div style="display:flex;margin-top:16px">{fin_pill(b)}</div>'
    return (f'<div style="position:relative;width:640px;display:flex;border-radius:var(--radius-sheet);overflow:hidden;{fin_tint(b, 610)};box-shadow:0 16px 40px rgb(0 0 0 / .4)">'
            f'<div style="flex:none;width:232px;display:flex;align-items:center;justify-content:center;padding:36px 0;background:rgb(0 0 0 / .22)">{fin_cover(b, 152, 19)}</div>'
            f'<div style="flex:1;min-width:0;display:flex;flex-direction:column;padding:24px">{head}{rating_row}{note_html}'
            f'{fin_next(b, 20) if has_next else ""}<div style="display:flex;gap:10px;margin-top:auto;padding-top:24px">{fin_buttons(b, has_next)}</div></div>'
            f'<span style="position:absolute;top:16px;right:16px;width:40px;height:40px;border-radius:50%;background:{rgba(b["fg"], .10)};display:flex;align-items:center;justify-content:center">{ic("close", 22)}</span>'
            f'</div>')


def reader_page(w, h, pad, lines):
    bars = "".join(f'<i style="display:block;height:10px;margin:0 0 17px;border-radius:5px;background:#b9bec4;opacity:.55;width:{92 - (i * 37) % 23}%"></i>' for i in range(lines))
    return (f'<div style="position:absolute;inset:0;background:#0b0d0f;padding:{pad}">{bars}</div>'
            f'<div style="position:absolute;inset:0;background:rgb(0 0 0 / .6)"></div>')


finished_tablet = f"""
<div class="yb-device" style="width:{W}px;height:{H}px">
  {reader_page(W, H, "64px 120px", 28)}
  <div style="position:absolute;left:{(W - 640) // 2}px;top:50%;transform:translateY(-50%)">{finished_card(GLASS, 0)}</div>
  <div class="yb-spec">{g((W - 640) // 2, "640 card")}{g((W - 640) // 2 + 232, "232 band")}{g((W - 640) // 2 + 256, "24 inset", top=60)}{g((W + 640) // 2 - 24)}</div>
</div>"""

PW, PH = 412, 892
fb = COURIER
finished_phone = f"""
<div class="yb-device" style="width:{PW}px;height:{PH}px">
  {reader_page(PW, PH, "48px 22px", 34)}
  <div style="position:absolute;left:0;right:0;bottom:0;border-radius:var(--radius-sheet) var(--radius-sheet) 0 0;{fin_tint(fb, 660)};padding:0 20px 36px">
    <div style="display:flex;justify-content:center;padding:22px 0"><i style="width:32px;height:4px;border-radius:2px;background:{rgba(fb["fg"], .4)}"></i></div>
    <div style="display:flex;flex-direction:column;align-items:center;text-align:center">
      {fin_cover(fb, 96, 12)}
      <div style="margin-top:20px;font:600 12px/16px var(--font-sans);color:{fb["acc"]}">Finished</div>
      <div style="margin-top:6px;font:600 24px/30px var(--font-sans)">{fb["title"]}</div>
      <div style="margin-top:4px;font:500 14px/20px var(--font-sans);color:{rgba(fb["fg"], .74)}">{fb["sub"]}</div>
      {fin_stars(fb, 8, False)}
      <div style="margin-top:4px;font:500 13px/18px var(--font-sans);color:{rgba(fb["fg"], .74)}">{fin_hint(8)}</div>
      <div style="margin-top:16px">{fin_pill(fb)}</div>
    </div>
    {fin_next(fb, 24)}
    <div style="display:flex;gap:10px;margin-top:24px">{fin_buttons(fb, True)}</div>
  </div>
  <div class="yb-spec">{g(20, "20 inset")}{g(PW - 20)}</div>
</div>"""

comp("FinishedScreen", "Screens", 1900, """
# Finished

The screen at the end of a book (`JournalFinishedScreen`, feature:journal; app `ReaderFinishedHost`). It opens when the reader turns past the last page of a book, comic or PDF: a tap or a swipe onward, a pull up from the end in Scroll, or ✓ in the bar. The last page itself stays open to be read. ×, Back or a tap outside returns to that page.

- **Tablets (Medium and Expanded, when 640 + two 24 window margins fit): the cover beside**, one surface in the cover's colours (`coverTint`, `AppCoverColors`; the raised ground until they are known, for a book without a cover, and in high contrast). A 640 card at `radius-sheet` 28 in a dialog window. On the left a 232 band, the tint deepened (black at 22% on a dark tint, the text colour at 6% on a light one), with the cover at 152 centred in it and a 36 margin above and below. On the right a column at `inset-dialog` 24: × (40, at 16 from the top and end), Finished (12 SemiBold, sentence case, the cover's accent), the title (26/30 SemiBold, 40 clear of ×), the author (14 Medium, the text colour at 74%). Loop draws one narrow sheet here; the wide card keeps the cover large and everything in view without scrolling.
- **Rating**: 24 below, "Your rating" (13 SemiBold) with the hint at the end ("Tap to rate", the value while picking, "Rated 3.5"), then five 48 stars in 52 slots spread across the column, the first and last on its edges. Empty stars are the text colour at 28%, rated ones the accent. A tap saves; the left half of a star is a half; tapping the rating again clears it.
- **Review**: 16 below, "Write a review" as a pill that hugs its label (40 tall, `edit` 18, 14 SemiBold, the text colour at 10% behind it, 8% on a light tint), which opens into the field across the column. It saves when the screen closes, whichever way.
- **Next**: 20 below, when something follows: a strip at `radius-container` (the theme's lowest surface at 30% on dark tints, 55% on light) with the next cover at 48, over its title (15 SemiBold) where it comes from: "Up next in Star Courier" for a series, "Up next in Coastal walks · 2 of 6" for the list the book was opened from (12 Medium, 74%). No button in it.
- **Buttons** at the foot of the column, 24 clear of what is above: Back to library (Back to the list when opened from one) and Read next, equal halves, 48 tall; Back to library is tonal (the text colour at 12%, 10% on a light tint) beside Read next and the accent when it is the only one, across the column.
- **Windows too narrow for the 640 card**: the same tint, everything centred in a card at 440.
- **Phones (Compact): Loop's sheet** in the app's own colours: "Finished" with ×, the book as a row (its cover, title in the book face, author), the stars, the review field, then the next book as a row and Read next across, with Back to library under it.
- **Motion**: the card fades in from 0.96 (the sheet slides up by itself), the cover rises 12 after 60 ms, the stars pop in from 0.6 one after another. All at once with animations off.
- **List finished** opens over it as a detail sheet when that book was the last unread one of its reading order: the covers, the list's name and dates, titles, series, reading time ("3 h 45 min", never "3 h 45") and days, and where the journal keeps it.
""", f"""
<div class="yb" style="padding:16px">
  {TOGGLE}
  <div id="screens">
    <div class="yb-caption" style="margin-bottom:8px">Expanded, 1280 &#215; 800: just finished, not rated, nothing next</div>{finished_tablet}
    <div class="yb-caption" style="margin:24px 0 8px">Rated 3.5, a note, and the next issue &#183; a phone, 412 wide</div>
    <div style="display:flex;gap:40px;align-items:flex-start">
      <div class="yb-ground" style="padding:40px;border-radius:18px;background:#0b0d0f">{finished_card(COURIER, 7, note=True, has_next=True)}</div>
      {finished_phone}
    </div>
  </div>
</div>""", width=1312, page=True, script=TOGGLE_SCRIPT)


def tr_pill(name):
    return (f'<span style="display:inline-flex;align-items:center;gap:4px;height:40px;padding:0 14px 0 18px;border-radius:999px;'
            f'background:var(--surface-container-highest);font:500 14px/20px var(--font-sans)">{name}{ic("keyboard_arrow_down", 18)}</span>')


def tr_row(close=True):
    x = f'<span style="flex:1"></span>{ic("close")}' if close else ""
    return f'<div style="display:flex;align-items:center;gap:8px">{tr_pill("English")}{ic("swap_horiz")}{tr_pill("Russian")}{x}</div>'


TR_PAGE = "".join(
    f'<p style="margin:0 0 14px;text-indent:24px">{t}</p>' for t in [
        "It was the kind of evening that seemed to go on longer than the clocks allowed, the light "
        '<span style="background:rgb(91 134 196 / .45);border-radius:2px">thinning</span> but never quite giving up.',
        "The river had been low all summer, and by September the stones on its bed had turned the colour of old bread.",
        "In the mornings the fog came off the water in long pale sheets, and the town woke slowly underneath it.",
    ])

TR_FOOT = (f'<div style="display:flex;align-items:center;gap:8px;font:12px/16px var(--font-sans);color:var(--on-surface-variant)">'
           f'{ic("tablet_android", 16)}<span style="flex:1">Translated on this device</span>'
           f'<span style="font:600 14px/20px var(--font-sans);color:var(--primary)">Copy</span>'
           f'<span style="font:600 14px/20px var(--font-sans);color:var(--primary);margin-left:12px">Open full</span></div>')

translation_card = f"""
<div class="yb-device" style="width:720px;height:560px;background:#000;color:#c9c6bf">
  <div style="position:absolute;left:72px;right:72px;top:56px;font:400 17px/28px var(--font-book)">{TR_PAGE}</div>
  <div style="position:absolute;left:120px;top:118px;width:380px;box-sizing:border-box;padding:20px;border-radius:var(--radius-container);background:var(--surface-container-high);color:var(--on-surface);box-shadow:0 8px 24px rgb(0 0 0 / .45);display:flex;flex-direction:column;gap:12px">
    {tr_row()}
    <div style="font:14px/20px var(--font-sans);color:var(--on-surface-variant)">thinning</div>
    <div style="font:600 24px/30px var(--font-sans)">истончение</div>
    <div class="yb-divider is-full"></div>
    <div style="font:14px/20px var(--font-sans);color:var(--on-surface-variant)">In this sentence</div>
    <div style="font:16px/24px var(--font-sans)">Это был вечер, который, казалось, продолжался дольше, чем позволяли часы…</div>
    {TR_FOOT}
  </div>
  <div class="yb-spec">{g(120, "card at the word")}{g(500)}</div>
</div>"""

translation_sheet = f"""
<div class="yb-device" style="width:720px;height:560px;background:#000;color:#c9c6bf">
  <div style="position:absolute;left:40px;width:240px;top:56px;font:400 17px/28px var(--font-book);opacity:.5">{TR_PAGE}</div>
  <div style="position:absolute;top:12px;right:12px;bottom:12px;width:400px;box-sizing:border-box;border-radius:var(--radius-sheet);background:var(--surface);color:var(--on-surface);display:flex;flex-direction:column">
    <div style="display:flex;align-items:center;padding:16px 12px 8px 20px;font:600 20px/28px var(--font-sans)"><span style="flex:1">Translation</span>{ic("close")}</div>
    <div style="flex:1;padding:0 20px;display:flex;flex-direction:column;gap:12px">
      {tr_row(close=False)}
      <div style="font:14px/20px var(--font-sans);color:var(--on-surface-variant)">Selected<br>river had been low all summer,</div>
      <div class="yb-divider is-full"></div>
      <div style="font:14px/20px var(--font-sans);color:var(--on-surface-variant)">Russian</div>
      <div style="font:16px/24px var(--font-sans)">Река была низкой все лето,</div>
    </div>
    <div style="padding:20px;display:flex;gap:8px"><button class="yb-btn is-filled" style="flex:1">Copy translation</button><button class="yb-btn is-tonal" style="flex:1">Open in…</button></div>
  </div>
  <div class="yb-spec">{g(308, "sheet-width 400")}</div>
</div>"""

comp("ReaderTranslation", "Screens", 1300, """
# Translation in the reader

On Android, the EPUB toolbar starts with **Highlight** and **Note**. With Settings › Translation › Open when I select text on, the card opens by itself and **Copy** follows those actions. With it off, **Translate** appears before **Copy** and opens the card or sheet. Translation runs on the device (Google ML Kit, feature:translation); a language is a one-time download of about 30 MB.

- **Selected text** is filled with one see-through blue, `rgb(91 134 196 / .45)`, on every page colour, and keeps its own text colour: 5.4:1 or better on Paper, Sepia, Grey, Dusk and Black (`EpubSelectionHighlightTest`). Readium's own opaque pale blue left Dusk and Black unreadable (1.0:1).
- **One to three words open the card** (`AppAnchoredCard`) at the words: From and To as tonal pills with a down arrow and the swap between them, ×; the selection in Loop's muted ink, the translation as a headword in the book face and the action colour, then "In this sentence" and the sentence it sits in, translated. Footer: who translates ("This device" or "DeepL", see below), Copy, Open full. It keeps clear of the selection's handles.
- **The handles** are the selection's own blue, `rgb(91 134 196)`, not the platform's teal.
- **The card follows the selection**: drag a handle and, once you let go and it rests (300 ms), the card translates the longer text in place, at any length; your language picks stay. The card never opens or moves while a finger is on the page (a long press that drags the selection on waits for the finger to lift). Outside the card the page keeps its touches: a long press on another word selects it and the card follows, a drag that misses a handle stays with the page. A passage in the card reads at 16 Regular, its source cut to two lines, the body scrolling past 320. Tapping the page closes the card and clears the selection; closing the card clears it too.
- **With Translate (switch off), longer selections and Open full open the sheet**; with the switch on only Open full does: the reader's sheet (at the end edge on tablets, from the bottom on phones), "Translation" with ×, and Back when it came from the card, the same language row with 20 under it, Selected, a hairline, the language's name and the translation. The original sentence stays above its translation: Loop shows only the translation, but the two together answer "which word was that". The footer sits at the bottom: a "Translate with" row naming who translated, then Copy (filled) and Open in… (tonal), which hands the text to any app that translates selected text.
- **From** is the book's language (its details), English when they don't say; **To** is your language from Settings › Translation (the device's by default); a book already in your language goes into the other language you used last. Either pill opens Choose language, a sheet over the page: a search field, "On this device", then "Available to download". It keeps its full height while a search shortens the list, so nothing jumps under the finger. The status bar stays hidden, as in the rest of the reader. A pick is remembered.
- **States** in the same surface: a language not downloaded asks first (Not now / Download), downloading shows an indeterminate bar and "You can keep reading", translating shows skeleton lines, a failure says what happened with Close / Try again. In the sheet the answer to the question comes first, a full-width Download or Try again; the way round it (another service, Open in…) sits under it.
- **DeepL, with your own key** (online, optional). The card's footer starts with a **chip naming who translates**: `public` 14 "DeepL" or `tablet_android` 14 "This tablet", with a down arrow. Its menu, "Translate with": DeepL (or "Add DeepL…" before a key, which opens the key dialog) and This tablet ("Private, offline"); the pick is Settings' Translate with, so it holds for later cards. DeepL needs no download. When DeepL can't help (offline, over the month's limit, the key refused, or a language it doesn't have) the tablet translates instead, the chip says This tablet and a caption under the translation says why ("DeepL couldn't be reached, so this tablet translated").
- **Settings › Translation** (hub group Reading): **Languages**: Translate into (a value row that opens the language menu), Open when I select text (a switch, on by default; "Off: select text, then tap Translate"). **Translate with**: DeepL ("Better wording. Sends the selected text and its sentence to DeepL"; before a key it opens the key dialog) and This tablet ("Private and offline. Used whenever DeepL can't help"), the chosen one `selected` with a check. **DeepL** (with a key): API key ("Free plan · ••••3f2a:fx", Change) and This month (an `AppProgressBar`, "41,200 of 500,000 characters"). **On this tablet**: each language with Remove (English is built in), Add a language.
- **The key dialog** (`AppDialog`): "Translate with DeepL", what it is and the free plan's 500,000 characters a month, an `AppTextField` "API key" (supporting: where to find it, kept on this tablet only), the privacy line "What you select, and the sentence around it, goes to DeepL. Nothing else from your books does." Buttons: Remove key (only when changing a saved one), Cancel, Check and save (a spinner while DeepL checks; a refused key says so in the field).
""", f"""
<div class="yb" style="padding:16px">
  {TOGGLE}
  <div id="screens">
    <div class="yb-caption" style="margin-bottom:8px">A word: the card at it, on Black</div>{translation_card}
    <div class="yb-caption" style="margin:24px 0 8px">A passage, or Open full: the sheet</div>{translation_sheet}
  </div>
</div>""", width=752, page=True, script=TOGGLE_SCRIPT)


# ----------------------------------------------------------------- the reader's states
def rs_cover(w):
    return (f'<div class="yb-cover" style="width:{w}px;font-size:{round(w / 8)}px;background:{GLASS["bg"]};color:{GLASS["ink"]};flex:none;box-shadow:0 12px 28px rgb(0 0 0 / .4)">'
            f'<b>{GLASS["title"]}</b><small>{GLASS["sub"]}</small></div>')


RS_TITLE = "font:500 {0}px/1.18 var(--font-book)"
rs_head = (f'<div style="position:absolute;left:24px;top:24px;display:flex;align-items:center;gap:12px;font:700 17px/22px var(--font-sans)">'
           f'<span style="width:41px;height:41px;border-radius:50%;background:var(--surface-container);display:flex;align-items:center;justify-content:center">{ic("arrow_back", 22)}</span>Reader</div>')
rs_button = "height:48px;border-radius:var(--radius-pill);background:var(--primary);color:var(--on-primary);display:flex;align-items:center;justify-content:center;font:600 15px/20px var(--font-sans)"

recovery_tablet = f"""
<div class="yb-device" style="width:{W}px;height:{H}px;background:var(--background)">
  {rs_head}
  <div style="position:absolute;inset:0;display:flex;align-items:center;justify-content:center;gap:88px">
    <div style="width:260px;display:flex;flex-direction:column;align-items:center;text-align:center">{rs_cover(184)}
      <div style="margin-top:20px;{RS_TITLE.format(26)}">{GLASS["title"]}</div>
      <div style="margin-top:4px;font:14px/20px var(--font-sans);color:var(--on-surface-variant)">{GLASS["sub"]} · EPUB</div></div>
    <div style="width:360px"><div style="font:700 34px/40px var(--font-sans)">Server unavailable</div>
      <div style="margin-top:8px;font:15px/22px var(--font-sans);color:var(--on-surface-variant)">Grimmory didn’t answer. Check that you’re on the same network as your server, then try again.</div>
      <div style="margin-top:24px;{rs_button}">Try again</div>
      <div style="margin-top:14px;font:600 14px/19px var(--font-sans);color:var(--primary)">Back to library</div></div>
  </div>
</div>"""

recovery_phone = f"""
<div class="yb-device" style="width:{PW}px;height:{PH}px;background:var(--background)">
  {rs_head}
  <div style="position:absolute;inset:0;padding:0 24px;display:flex;flex-direction:column;align-items:center;justify-content:center;text-align:center">{rs_cover(132)}
    <div style="margin-top:16px;{RS_TITLE.format(26)}">{GLASS["title"]}</div>
    <div style="margin-top:4px;font:14px/20px var(--font-sans);color:var(--on-surface-variant)">{GLASS["sub"]} · EPUB</div>
    <div style="margin-top:28px;font:700 28px/34px var(--font-sans)">Sign in again</div>
    <div style="margin-top:8px;font:14px/20px var(--font-sans);color:var(--on-surface-variant)">You’re signed out of Grimmory. Reconnect to open this book.</div>
    <div style="margin-top:20px;align-self:stretch;{rs_button}">Reconnect</div>
    <div style="margin-top:14px;font:600 14px/19px var(--font-sans);color:var(--primary)">Back to library</div>
  </div>
</div>"""

comp("ReaderStates", "Screens", 1900, """
# Opening, notes and recovery in the reader

What stands between you and the page: a book on its way, a note, a book that can't open. Every reader uses the first and the last (`ReaderOpeningLayer`, `ReaderRecovery`, feature:reader-core); notes are the EPUB reader's.

- **Opening**: the cover on the colour the book opens on, the title and author, a line that moves. After 600 ms the words say what is taking time ("Getting it from Grimmory…", "Finding your page…") and **Back** appears under them; a book that opens at once shows neither, so nothing flashes. A book that opens out of its cover ([AppBookFilm](../AppBookFilm/README.md)) shows its blank page first; the cover and the line come only if the page is still missing when it has arrived.
- **Recovery**: a round Back and "Reader" at the top (the same head as any page you opened, not an empty reader bar), then the book and what happened. **From 840 wide, two columns**: the book on the left (cover 184, title in the book face, author and format), on the right, from one left edge, the heading (34/40), one sentence that says what to do and never repeats the heading, the button (at most 360) and Back to library. **Narrower, one centred column** with the cover at 132. The page scrolls when the text is large.
- **One way forward, named for what it does**: Download again (missing or damaged download), Import again (a moved local file), Reconnect (signed out; it opens the server's own sign-in, never "Try again"), Try again (the server didn't answer). Back to library is always there.
- **A note** opens in the reader's sheet: "Note 12", its text in the book's own face and size straight on the sheet (no box inside the box), and Go to note when it lives elsewhere in the book.
- **The way back from a note** (`LoopReaderPill`): after Go to note a pill in the reader's glass, "Back to page 3" with a back arrow, stays at the bottom for as long as you are in the notes. It takes the dock's place, and the page number's, so it never covers a note, and moves above the dock while that is out. It returns to the same page; so does the system Back on Android. A note opened from among the notes still leads back to the text. Turning out of the notes by yourself ends it. It was a toast that left after six seconds. The note itself is marked with a quiet wash for a moment, never the browser's yellow.
- **The page line** in paged reflowable EPUBs shows the book position and chapter turns remaining ("225 / 684 · 6 left in chapter" or "End of chapter"), falling back to the book count from the last visible page ("3–4 / 11 · 7 left") when the chapter count is unknown. Scroll has no page line.
- **The EPUB dock** keeps the page number, total and percentage (100% once the last page is in view) and marks chapter starts with quiet ticks beneath the slider thumb, mirrored for right-to-left books and spaced at least 6 dp apart.
""", f"""
<div class="yb" style="padding:16px">
  {TOGGLE}
  <div id="screens">
    <div class="yb-caption" style="margin-bottom:8px">Recovery on a tablet: two columns</div>{recovery_tablet}
    <div class="yb-caption" style="margin:24px 0 8px">Recovery on a phone</div>{recovery_phone}
  </div>
</div>""", width=W + 32, page=True, script=TOGGLE_SCRIPT)


# The readers' controls: Loop's bars over a comic, its settings beside it, a zoomed PDF.
RP_GLASS = "background:rgb(20 21 25 / .82);border:1px solid rgb(255 255 255 / .1);border-radius:26px;color:#f4f2f7"
RP_ACT = "var(--primary)"


def rp_comic(w, h, label):
    return (f'<div style="width:{w}px;height:{h}px;background:#fffaf0;padding:{max(1, w // 40)}px;box-sizing:border-box;display:flex;flex-direction:column;gap:{max(1, w // 60)}px">'
            f'<div style="flex:3;background:#f0653a;color:#fff4dc;font:700 {max(7, w // 5)}px/1 var(--font-sans);padding:{w // 8}px {w // 12}px">{label}</div>'
            f'<div style="flex:2;display:flex;gap:{max(1, w // 60)}px"><i style="flex:1;background:#16384a"></i><i style="flex:1;background:#24506a"></i></div></div>')


def rp_tile(pages, label, on=False, height=97):
    pics = "".join(rp_comic(round(height * .67), height, p) for p in pages)
    ring = f"box-shadow:0 0 0 2px {RP_ACT};background:color-mix(in srgb,{RP_ACT} 13%,transparent)" if on else ""
    return (f'<div style="flex:none;padding:4px;border-radius:9px;{ring}"><div style="display:flex;gap:1px;border-radius:5px;overflow:hidden">{pics}</div>'
            f'<div style="margin-top:3px;text-align:center;font:690 12px/14px var(--font-sans);color:#f4f2f7">{label}</div></div>')


def rp_header(title, sub, actions):
    return (f'<div style="position:absolute;left:14px;right:14px;top:32px;height:56px;{RP_GLASS};display:flex;align-items:center;justify-content:space-between;padding:0 6px;box-sizing:border-box">'
            f'<span style="width:44px;display:grid;place-items:center">{ic("arrow_back", 20)}</span>'
            f'<div style="position:absolute;left:110px;right:110px;text-align:center"><div style="font:690 15px/19px var(--font-sans)">{title}</div><div style="font:500 12px/16px var(--font-sans);opacity:.7">{sub}</div></div>'
            f'<span style="display:flex;color:{RP_ACT}">{actions}</span></div>')


def rp_dock(tiles, percent, position, at):
    return (f'<div style="position:absolute;left:14px;right:14px;bottom:22px;{RP_GLASS};overflow:hidden">'
            f'<div style="display:flex;gap:8px;padding:9px 6px 0">{tiles}</div>'
            f'<div style="height:56px;display:flex;align-items:center;gap:8px;padding:0 6px"><span style="width:44px;display:grid;place-items:center;color:{RP_ACT}">{ic("grid_view", 20)}</span>'
            f'<b style="font:700 13px/18px var(--font-sans)">{percent}</b><div style="flex:1;height:4px;border-radius:2px;background:linear-gradient(90deg,{RP_ACT} {at}%,rgb(255 255 255 / .18) {at}%);position:relative"><i style="position:absolute;left:{at}%;top:-9px;width:9px;height:23px;margin-left:-4px;border-radius:5px;background:{RP_ACT}"></i></div>'
            f'<span style="font:520 13px/18px var(--font-sans);padding-right:12px">{position}</span></div></div>')


rp_strip = "".join([rp_tile(["01"], "1"), rp_tile(["17", "59"], "2–3", True), rp_tile(["01", "17"], "4–5"), rp_tile(["59", "01"], "6–7"), rp_tile(["17", "59"], "8–9"), rp_tile(["01"], "10")])
rp_comic_tablet = f"""
<div style="position:relative;width:{W}px;height:716px;background:#0a0d11;overflow:hidden">
  <div style="position:absolute;inset:0;display:flex;justify-content:center;gap:1px">{rp_comic(478, 716, "00:17")}{rp_comic(478, 716, "23:59")}</div>
  {rp_header("Star Courier #2", "M. Aster", f'<span style="width:44px;display:grid;place-items:center">{ic("tune", 20)}</span>')}
  {rp_dock(rp_strip, "30%", "2–3 / 10", 22)}
</div>"""


def rp_choice(label, icon, on=False):
    look = f"background:color-mix(in srgb,{RP_ACT} 13%,transparent);color:{RP_ACT};box-shadow:inset 0 0 0 1px color-mix(in srgb,{RP_ACT} 34%,transparent)" if on else "background:var(--surface-container-high)"
    return f'<div style="flex:1;height:48px;border-radius:14px;display:flex;align-items:center;justify-content:center;gap:8px;font:640 13px/18px var(--font-sans);{look}">{ic(icon, 18)}{label}</div>'


def rp_label(text):
    return f'<div style="margin:16px 0 8px;font:600 13px/18px var(--font-sans);color:var(--on-surface-variant)">{text}</div>'


rp_settings_tablet = f"""
<div style="position:relative;width:{W}px;height:716px;background:#0a0d11;overflow:hidden">
  <div style="position:absolute;left:16px;top:92px;width:837px;display:flex;justify-content:center;gap:1px">{rp_comic(355, 532, "00:17")}{rp_comic(355, 532, "23:59")}</div>
  <div style="position:absolute;right:16px;top:150px;width:395px;box-sizing:border-box;background:var(--surface-container);border-radius:26px;padding:18px 20px 22px">
    <div style="display:flex;justify-content:space-between;align-items:center"><b style="font:700 18px/24px var(--font-sans)">Reading settings</b><span style="display:flex;gap:6px;align-items:center;font:640 13px/18px var(--font-sans);color:{RP_ACT}">Done {ic("check", 18)}</span></div>
    <div style="display:flex;gap:20px;margin-top:14px;font:640 13px/18px var(--font-sans)"><span style="padding-bottom:9px;color:{RP_ACT};border-bottom:2px solid {RP_ACT}">Reading</span><span style="opacity:.7">Display</span></div>
    {rp_label("Layout")}<div style="display:flex;gap:6px">{rp_choice("Paged", "description", True)}{rp_choice("Scroll", "swap_vert")}</div>
    {rp_label("Direction")}<div style="display:flex;gap:6px">{rp_choice("Left to right", "arrow_forward", True)}{rp_choice("Right to left", "arrow_back")}</div>
    {rp_label("Pages")}<div style="display:flex;gap:6px">{rp_choice("Auto", "select_all", True)}{rp_choice("Single", "description")}{rp_choice("Spread", "menu_book")}</div>
  </div>
</div>"""

rp_zoom_tablet = f"""
<div style="position:relative;width:{W}px;height:360px;background:#0a0d11;overflow:hidden">
  <div style="position:absolute;left:180px;right:180px;top:0;bottom:0;background:#fffdf6;color:#23211f;padding:36px 60px;box-sizing:border-box;font:500 25px/40px var(--font-book)"><b>Against the grain</b><br>Paper remembers the direction in which it was folded. Open the sheet again and hold it up to the light.</div>
  <div style="position:absolute;left:50%;bottom:22px;transform:translateX(-50%);height:44px;{RP_GLASS};border-radius:22px;display:flex;align-items:center;gap:12px;padding:0 16px;font:600 13px/18px var(--font-sans)">
    <span style="position:relative;width:21px;height:30px;border:1px solid rgb(255 255 255 / .35);border-radius:2px"><i style="position:absolute;left:0;right:0;top:9px;height:9px;background:color-mix(in srgb,{RP_ACT} 35%,transparent);box-shadow:0 0 0 1px {RP_ACT}"></i></span>
    <span>3 / 10</span><i style="width:1px;height:20px;background:rgb(255 255 255 / .16)"></i><span style="color:{RP_ACT};display:flex;gap:6px;align-items:center">{ic("close", 18)}Whole page</span></div>
</div>"""

comp("ReaderPages", "Screens", 2000, """
# Reader pages

## Two-page EPUB spreads

On 30 December 2026 the owner chose uninterrupted paper between the columns in every theme. Leave the existing margins and pagination in place. Draw no centre line.

## EPUB highlights on Android

- Select text for **Highlight**, **Note**, **Translate** and **Copy**. Translate appears only when translation is available and the card does not open automatically. Highlight saves and clears the selection. If Highlight or Note cannot save it, a toast says “Couldn't highlight this selection.” The first mark is yellow. Later marks use the last colour picked in any book.
- [Page tints](../AppHighlightColors/README.md) keep the ink visible. Paper gets warm yellow, blue, green or pink at 30%. Sepia and Grey use deeper tints, Dusk softens the bright colours and Black uses the pastel dot colours at the same opacity. A note adds an underline.
- Tap a mark for **Highlight**. The sheet shows the full passage, [colour dots](../AppColorDots/README.md), a Note field, Copy and Delete. Picking a colour changes it immediately. Notes save automatically. Copy takes the passage. Delete closes the sheet. **Note** in the toolbar creates the mark and focuses the field.
- The quotation marks beside Contents open **Highlights** with the count. [Passages](../AppHighlightRow/README.md) appear in book order under chapter headings. Tap a passage to jump. If its place is missing, the list stays open and a toast says “This place isn't in the book any more.” The More menu offers Edit and Delete even then. An empty list reads “Select text to highlight it.”
- Both sheets open from the bottom on phones. On tablets the list opens at the start edge and the editor at the end. Highlights stay on this device.

## Comics and PDF

The EPUB reader's controls (Loop's reader glass) around pages that are pictures. All three readers share them: `ReaderHeader`, `ReaderLoopDock`, `ReaderControlsFrame`, `ReaderPageStrip`, `ReaderPagesPanel`, `ReaderSettingsHeader` and its choices, `ReaderZoomPill` (feature:reader-core). Sizes come from `LoopReaderDefaults` and `LoopPageDefaults`.

- **The canvas** behind a comic or a PDF page is near-black in every theme (`readerCanvas`), so a white page always has an edge. A comic's bars are dark in every theme; a PDF's bars keep the theme, like the page they lie on.
- **The bar at the top** names what you read and one thing that is not already in the name: a comic's own title, its volume or its writer, a PDF's author. Never "Star Courier · issue 2" under "Star Courier #2". The title is centred on the bar, also when there are two actions at the end. Arrows turn a PDF's page; a chevron to the left always means Back.
- **The dock** is one row (Pages, percentage, slider, "2–3 / 10") with the page strip over it. On the last page a ✓ slides in at the end of the row: it finishes the book, as turning past the end does. On every other page the count keeps clear of the round corner.
  - Slider, percentage and position count from the **last page on screen**, so the last spread reads 100% with the knob at the end.
  - **Dragging the slider** moves the numbers and the strip at once; the page turns when you let go.
- **The strip.** A tile is a picture over its number in one tap target (padding 4, corner 9, picture corner 5). The current one has a 2 ring in the accent and a wash, around picture and number together. Pictures are 97 high on tablets, 66 on phones, in the page's own shape. **Pages you see side by side are one tile** ("2–3"), a hair apart; Loop's mock shows them apart, but the strip should look like what a tap opens. The current tile glides to the middle; both ends fade out where there is more. In a window too short for it the strip is left out.
- **Pages** (the grid button) shows every page: 3 columns in a 440 panel, 4 in a 560 panel from 840 wide, a sheet on phones, at its full height from the start (73% of the screen: a half-open grid would only hide rows). It opens at the current page. The strip folds away while it is open, so the grid gets the height; the dock's row stays and says where you are. On phones, where the dock is covered, a footer says it.
- **Right to left** turns the slider, the strip and the grid around. Numbers stay as they are.
- **Reading settings** (comics): Loop's panel at the end edge, 395 wide, as tall as its content, Reading and Display, Done ✓. The bars leave and **the comic becomes a small live copy of itself beside the panel** (above the sheet on phones), so every choice is seen at once. The copy is as big as the page fits, not the screen with its black bars, and glides to its new size when a page becomes a spread. Pages, Fit and Page turn do nothing in Scroll and leave, with one line that says how to get them back; Direction stays, because it turns the strip and the grid.
- **Zoomed in** (`ReaderZoomPill`): a pill in the bars' glass at the bottom, over the dock when it is out: a small map of the page with the part you see, "3 / 10", and **Whole page**, the way back. It takes the page number's place. Double tap and pinch work as before. Loop's mock shows only the number.
- **Motion.** Bars, panels and the pill fade and spring as the EPUB reader's; a ring fades from page to page; pictures fade in once. With animations removed in Android all of it is instant.
""", f"""
<div class="yb" style="padding:16px">
  {TOGGLE}
  <div id="screens">
    <div class="yb-caption" style="margin-bottom:8px">A comic with its bars: the pages you see are one tile</div>{rp_comic_tablet}
    <div class="yb-caption" style="margin:24px 0 8px">Reading settings, the comic live beside them</div>{rp_settings_tablet}
    <div class="yb-caption" style="margin:24px 0 8px">A zoomed PDF page and the way back</div>{rp_zoom_tablet}
  </div>
</div>""", width=W + 32, page=True, script=TOGGLE_SCRIPT)


print("screens written")
