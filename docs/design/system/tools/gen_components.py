# Writes components/<Comp>/README.md + preview.html for the yabai design system.
import os

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'project', 'components')
HYDRATE = "<script>window.Yabai && Yabai.hydrate();</script>"


def ic(name, size=None):
    s = f' data-size="{size}" style="width:{size}px;height:{size}px"' if size else ""
    return f'<span data-icon="{name}"{s}></span>'


def comp(name, group, height, readme, body, width=None, page=False, subtitle=None, script=""):
    d = os.path.join(ROOT, name)
    os.makedirs(d, exist_ok=True)
    attrs = f'group="{group}" height={height}'
    if width:
        attrs += f" width={width}"
    if page:
        attrs += " page"
    if subtitle:
        attrs += f' subtitle="{subtitle}"'
    html = f"<!-- @dsCard {attrs} -->\n{body}\n{HYDRATE if not script else script}\n"
    assert "<iframe" not in html
    open(os.path.join(d, "preview.html"), "w").write(html)
    open(os.path.join(d, "README.md"), "w").write(readme.strip() + "\n")


# Covers: fixed artwork colours (covers are images, not theme colours)
COVERS = [
    ("The Lantern Keepers", "Oona Fitch", "#1d2a44", "#e7dcc2"),
    ("Дом у реки", "Илья Горский", "#7a2a2e", "#f1d9c8"),
    ("Quiet Engines", "M. Aster", "#efe8da", "#1b1b1b"),
    ("Moths of Lisbon", "Paulo Serra", "#23232b", "#e9c46a"),
    ("Glass Meridian", "J. R. Okafor", "#3b2350", "#f4c7a1"),
    ("Star Courier #2", "", "#0f4c5c", "#f6f1e7"),
    ("The Salt Orchard", "Ines Marlow", "#2f4a3a", "#efe6cf"),
    ("Paper Cranes", "Hana Moriya", "#e9e4dc", "#b3261e"),
]


def cover(i, width=None, font=None):
    t, a, bg, fg = COVERS[i % len(COVERS)]
    w = f"width:{width}px;" if width else ""
    f = f"font-size:{font}px;" if font else ""
    return f'<div class="yb-cover" style="{w}{f}background:{bg};color:{fg}"><b>{t}</b><small>{a}</small></div>'


def facets(values, selected=()):
    """Short choices as chips (LoopFacetButton): the count, or a check once it is picked."""
    return '<div class="yb-facets">' + "".join(
        f'<span class="yb-facet{" is-selected" if name in selected else ""}">{name}'
        + (ic("check", 15) if name in selected else f'<small>{count}</small>') + "</span>"
        for name, count in values) + "</div>"


def jackets(indices, width=26, slots=None, picked=False):
    """LoopJackets: the first cover whole and in front, each next one a strip at its side."""
    step = width * .44
    room = width + step * ((slots or len(indices)) - 1)
    art = "".join(f'<span style="left:{step * k:.1f}px;z-index:{9 - k}">{cover(i, width, 3)}</span>' for k, i in enumerate(indices))
    return f'<span class="yb-jackets{" is-picked" if picked else ""}" style="width:{room:.1f}px;height:{width * 1.5:.0f}px">{art}</span>'


def jacket_choice(name, count, indices, picked=False):
    end = ic("check", 17) if picked else f"<small>{count}</small>"
    return f'<div class="yb-jacket-choice{" is-selected" if picked else ""}">{jackets(indices, 22, 2, picked)}<b>{name}</b>{end}</div>'


def jacket_row(name, line, indices):
    return f'<div class="yb-jacket-row">{jackets(indices, 31, 3)}<span><b>{name}</b><small>{line}</small></span>{ic("open_in_new", 17)}</div>'


def check_row(name, count, checked=False, share=None, indented=False, art=None):
    cls = "yb-check-row" + (" is-checked" if checked else "") + (" is-indented" if indented else "") + (" has-share" if share is not None else "")
    bar = f'<i class="yb-share" style="width:calc((100% - 104px) * {share})"></i>' if share is not None else ""
    tick = ic("check") if checked else ""
    lead = jackets(art, 26, 3, checked) if art else ""
    return f'<div class="{cls}">{bar}{lead}<b>{name}</b><span class="yb-count">{count}</span><span class="yb-box">{tick}</span></div>'


def search_hit(i, title, line):
    return (f'<div style="display:flex;align-items:center;gap:14px;padding:10px 0"><span style="flex:none;width:50px">{cover(i, 50, 3)}</span><span style="flex:1;min-width:0">'
            f'<b style="display:block;font:700 22px/26px var(--font-sans);letter-spacing:-.8px">{title}</b><span class="yb-supporting">{line}</span></span>{ic("navigate_next", 20)}</div>')


def menu_choice(title, count, picked=False, off=False):
    check = f'<span style="color:var(--primary)">{ic("check", 18)}</span>' if picked else ""
    fade = ";opacity:.4" if off else ""
    return (f'<div style="display:flex;align-items:center;gap:7px;height:48px;padding:0 14px;font:680 15px/20px var(--font-sans);letter-spacing:-.3px{fade}">'
            f'{title}<span style="font:600 13px/20px var(--font-sans);color:var(--on-surface-variant);flex:1">{count}</span>{check}</div>')


def row(title, sup=None, icon=None, trailing="chev", selected=False, dense=False):
    cls = "yb-row" + (" is-selected" if selected else "") + (" is-dense" if dense else "")
    lead = f'<span class="yb-lead">{ic(icon)}</span>' if icon else ""
    if isinstance(sup, tuple):  # (line, tone): the status dot in front of the line (supportingTone)
        tone = {"good": " is-good", "neutral": "", "bad": " is-bad"}[sup[1]]
        sup_html = f'<span class="yb-supporting has-dot{tone}">{sup[0]}</span>'
    else:
        sup_html = f'<span class="yb-supporting">{sup}</span>' if sup else ""
    if trailing == "chev":
        tr = f'<span class="yb-chev">{ic("navigate_next")}</span>'
    elif trailing == "switch":
        tr = '<span class="yb-switch"></span>'
    elif trailing == "switch-on":
        tr = '<span class="yb-switch is-on"></span>'
    elif trailing == "drag":
        tr = f'<span class="yb-chev">{ic("drag_handle")}</span>'
    elif trailing is None:
        tr = ""
    else:
        tr = trailing
    return f'<div class="{cls}">{lead}<span class="yb-row-text"><span class="yb-row-title">{title}</span>{sup_html}</span>{tr}</div>'


DIV = '<div class="yb-divider"></div>'


def group(label, rows):
    lab = f'<h3 class="yb-group-label">{label}</h3>' if label else ""
    return f'<section class="yb-group">{lab}<div class="yb-panel">{DIV.join(rows)}</div></section>'


def theme_preview():
    return ('<span style="display:inline-flex;gap:3px;padding:4px;border:1px solid var(--outline-variant);border-radius:8px;margin-right:4px">'
            '<i style="width:12px;height:18px;border-radius:2px;background:var(--surface-container-highest)"></i>'
            '<i style="width:12px;height:18px;border-radius:2px;background:var(--primary)"></i>'
            '<i style="width:12px;height:18px;border-radius:2px;background:var(--tertiary)"></i></span>')


def chev():
    return f'<span class="yb-chev">{ic("navigate_next")}</span>'


# The Pages filter: the slider's stops (the last is "1,000+") and a library's spread over them, one bar per step.
PAGE_STOPS = [0, 10, 20, 30, 40, 50, 75, 100, 150, 200, 250, 300, 400, 500, 750, 1000]
PAGE_BARS = [30, 120, 610, 240, 40, 35, 28, 29, 70, 62, 48, 30, 10, 6, 2]


def page_range(start, end, unknown=114):
    """The Pages section's body for a range between stop indexes start and end."""
    steps = len(PAGE_STOPS) - 1
    top = max(PAGE_BARS) ** 0.5
    bars = "".join(
        f'<i class="{"is-in" if start <= i < end else ""}" style="height:{max(2, round(92 * c ** 0.5 / top))}px"></i>'
        for i, c in enumerate(PAGE_BARS)
    )
    left, right = start / steps * 100, end / steps * 100
    low = "" if start == 0 else f"{PAGE_STOPS[start]:,}"
    high = "" if end == steps else f"{PAGE_STOPS[end]:,}"
    fields = "".join(f'<span class="yb-number"><small>{label}</small><b{"" if value else " class=is-any"}>{value or "Any"}</b></span>'
                     for label, value in (("Minimum", low), ("Maximum", high)))
    return f"""<div style="display:flex;gap:20px">{fields}</div>
<div class="yb-hist">{bars}</div>
<div class="yb-range"><span class="yb-range-track"><b style="left:{left:.2f}%;right:{100 - right:.2f}%"></b></span><i style="left:{left:.2f}%"></i><i style="left:{right:.2f}%"></i></div>
<div class="yb-range-axis"><span style="left:0">0</span><span style="left:{7 / steps * 100:.2f}%;transform:translateX(-50%)">100</span><span style="left:{11 / steps * 100:.2f}%;transform:translateX(-50%)">300</span><span style="right:0">1,000+</span></div>
<div class="yb-supporting" style="text-align:center">140 books</div>
<div style="display:flex;align-items:center;gap:16px;min-height:52px"><span class="yb-row-text"><span class="yb-row-title" style="font-size:15px">Include unknown length</span><span class="yb-caption">{unknown} books have no page count</span></span><span class="yb-switch"></span></div>"""


def page_label(value):
    return f'<div style="display:flex;justify-content:space-between;align-items:baseline"><h3 class="yb-sheet-label">Pages</h3><span class="yb-range-value">{value}</span></div>'


# ---------------------------------------------------------------- Navigation
comp("AppTopBar", "Navigation", 300, """
# AppTopBar

The floating top bar every screen shares: 56 tall, 12 below the status bar, its glass edge on the gutter line.

- Kit: `AppTopBar(surfaceVisible, onDrawerClick, ...)` in `AppTopBar.kt`; `AppTopBarDefaults.contentInset` (76) is the inset content starts under, plus `content-top` 8.
- **At rest it has no glass.** `surfaceVisible` turns true only once content has scrolled under the bar, on every screen: the library, settings and journal report it with `onScrolledChanged`.
- **Its sides follow the gutter** (`appGutter()`): 16 on Compact, 24 from Medium.
- **On the iPhone** a top-level screen has no bar of this kind: its controls are the system's separate glass buttons (the source button at the start, the screen's actions grouped at the end), matching the tab bar (`AppTabBar`). A page you opened has Back, its name and its actions the same way. Decided 2026-12-07.
- Contents by screen: a source's library has the menu, the search field ("Search Kavita"), Downloads and •••. **The library's search field is centred on the bar**, which is centred on the page, so the field shares one centre with the grid under it; it is 640 at most, and where the bar is too narrow for that it fills the space between the buttons (never closer than 4 to them). A top-level screen without search (journal, settings hub) has only the menu, and only while the drawer is the navigation. A page you opened has Back and its name. See Names and titles.
- Icon buttons are the kit's default size; do not force 36.
- The glass edge is `outline-variant` at 28%; a character theme draws it in its `bar-edge` (see Colour).
""", f"""
<div class="yb yb-ground" style="padding:16px;display:flex;flex-direction:column;gap:20px">
  <div style="position:relative;height:80px;--yb-gutter:24px">
    <div class="yb-bar is-centred"><span class="yb-bar-lead"><button class="yb-icon-btn">{ic("menu")}</button></span><div class="yb-search">{ic("search")}<span>Search Kavita</span></div><span class="yb-bar-trail"><button class="yb-icon-btn">{ic("download")}</button><button class="yb-icon-btn">{ic("more_horiz")}</button></span></div>
  </div>
  <div style="position:relative;height:80px;--yb-gutter:24px">
    <div class="yb-bar is-glass is-centred"><span class="yb-bar-lead"><button class="yb-icon-btn">{ic("menu")}</button></span><div class="yb-search">{ic("search")}<span>Search Kavita</span></div><span class="yb-bar-trail"><button class="yb-icon-btn">{ic("download")}</button><button class="yb-icon-btn">{ic("more_horiz")}</button></span></div>
  </div>
  <div style="position:relative;height:80px;--yb-gutter:24px">
    <div class="yb-bar"><button class="yb-icon-btn">{ic("arrow_back")}</button><span class="yb-bar-title">Theme</span></div>
  </div>
  <div class="yb-caption">At rest · scrolled (glass) · a page you opened</div>
</div>""")

comp("AppNavigationRail", "Navigation", 420, """
# AppNavigationRail

Expanded windows with sufficient height use a rail at least 88 dp wide. Sources sit at the top and Journal and Settings at the bottom.

- Kit: `AppNavigationRail` + `AppNavigationRailItem`; `SourceNavigationRail` in feature:navigation chooses it (`sourceNavigationUsesRail()`).
- **On the back layer** (decided 2026-12-27, Android). The rail has no ground, line or shade of its own: it lies on the colour of the book in front, `AppBackLayer`, which starts at the screen's edge and goes on behind the clock. See [the frame](../../layout.md).
- Icons and labels are white in every theme, as all text on a book's colour is. The chosen place is at 100% and weight 800, the others at 72% and weight 600.
- **The mark** of the chosen place is a glass lozenge behind icon and label: 72 x 64, radius 22, white at 15% with an inner line of white at 20%. It glides from the old place to the new one (`AppMotion.spatial`) and is there at once with animations off. It grows with the text size.
- High Contrast: the back layer is the plain raised surface, the mark is filled with the theme's ink and the chosen icon and label are cut out of it; the other places are at 100%.
- Content beside the rail starts `gutter` after the sheet's edge, which is the rail's inner edge.
- The keyboard doesn't move the rail: it covers the rail's foot, as it covers the page. A label is never squeezed or hidden to make room for it.
- The rail is the screen's name: nothing on the screen repeats it.
""", f"""
<div class="yb" style="display:flex;height:480px;border-radius:12px;overflow:hidden;width:260px;padding-top:24px;background:linear-gradient(#1f4737,#0c2620)">
  <nav class="yb-rail is-on-colour" style="justify-content:space-between">
    <div style="display:flex;flex-direction:column;gap:12px;align-items:center">
      <div class="yb-rail-item"><span>{ic("collections_bookmark")}</span><span>Kavita</span></div>
      <div class="yb-rail-item"><span>{ic("folder")}</span><span>Local</span></div>
      <div class="yb-rail-item"><span>{ic("add")}</span><span>Add</span></div>
    </div>
    <div style="display:flex;flex-direction:column;gap:12px;align-items:center">
      <div class="yb-rail-item"><span>{ic("history")}</span><span>Journal</span></div>
      <div class="yb-rail-item is-selected"><span>{ic("settings")}</span><span>Settings</span></div>
    </div>
  </nav>
  <div style="flex:1;padding:84px 24px 0;border-top-left-radius:28px;background:var(--background)" class="yb-caption">the sheet: round at its top start corner, content starts 24 after its edge</div>
</div>""")

def phone_tab(icon, label, selected=False):
    c = "var(--on-surface)" if selected else "var(--on-surface-variant)"
    bg = "background:var(--primary-container);" if selected else ""
    return (f'<div style="flex:1;height:48px;border-radius:24px;{bg}display:flex;flex-direction:column;align-items:center;'
            f'justify-content:center;gap:1px;font:500 11px/14px var(--font-sans);color:{c}">{ic(icon, 22)}<span>{label}</span></div>')


PHONE_GLASS = ("position:absolute;bottom:20px;height:56px;border-radius:28px;display:flex;align-items:center;"
               "background:color-mix(in srgb, var(--background) 76%, transparent);backdrop-filter:blur(22px) saturate(1.55);box-shadow:inset 0 1px 1px #ffffff57,0 4px 16px #0003")


def phone_bottom(caption, inner):
    tiles = "".join(f'<div style="height:150px;border-radius:8px;overflow:hidden">{cover(i)}</div>' for i in range(3))
    return f"""
  <div>
    <div class="yb yb-ground" style="position:relative;width:393px;height:260px;border:1px solid var(--outline-variant);border-radius:12px 12px 40px 40px;overflow:hidden">
      <div style="display:grid;grid-template-columns:repeat(3,1fr);gap:16px;padding:16px 16px 0">{tiles}{tiles}</div>
      {inner or "<!-- Dock hidden -->"}
    </div>
    <div class="yb-caption" style="margin-top:8px">{caption}</div>
  </div>"""


comp("AppTabBar", "Navigation", 760, """
# AppTabBar · phone navigation

Use a floating glass capsule with labelled Library, Lists, Journal and Settings tabs. Search has no tab and no button here (the owner, 28 December 2026): it stands on the Library's and the Lists' own pages, see [AppSearchPanel](../AppSearchPanel/README.md). Show the selected tab with a tinted inset and stronger type. Preserve the active destination when resuming the app.

- **Library scroll.** Hide the dock completely when scrolling down through the catalogue. Reveal it on upward scroll and at the top. Ignore small changes of direction. Loop uses 24 px down and 8 px up as review thresholds. Avoid a sudden jump when the dock returns.
- **Interaction.** Keep the dock visible for High Contrast, reduced motion and keyboard navigation. Restore it when focus returns, when switching tabs and when returning to the top. Hide it in the reader and during first launch. Selection actions replace the dock.
- **Glass.** Use native glass where supported, with a legible opaque surface for high contrast and reduced transparency. Content scrolls under the glass. Leave at least 24 units above the expanded dock at the end of the list and keep the last title clear of Back to top.
- **Where on Android.** Every window under 840 wide and tall enough for it, a tablet held upright included. There is no ☰ beside it.
- **Sources.** Keep source switching in the Library toolbar on both platforms, at the start of the bar. On expanded tablets keep the fixed navigation rail and its original source order. The phone scroll behaviour applies only to the dock.
- **Examples.** See [the current prototype](../../../../loop-system/motion/index.html?idea=over) for the dock as shipped, without Search, and Loop 1.0's [Small iPhone grid](../../../../loop-system/screens/Yabai.html?view=small&mode=graphite&os=iOS&size=0).
""", f"""
<div style="display:flex;flex-wrap:wrap;gap:24px">
{phone_bottom("At rest: four tabs", f"""
      <div style="{PHONE_GLASS};left:16px;right:16px;padding:0 4px">{phone_tab("collections_bookmark", "Library", True)}{phone_tab("view_list", "Lists")}{phone_tab("history", "Journal")}{phone_tab("settings", "Settings")}</div>""")}
{phone_bottom("Scrolling down in Library hides the dock", "")}
</div>""")


# ---------------------------------------------------------------- Lists
comp("AppSettingsGroup", "Lists", 700, """
# AppSettingsGroup

A labelled group of rows on the page's ground, with no box around them (Loop): the settings hub and every settings page, the source page's groups, About.

- Kit: `AppSettingsGroup(label)` holding `AppSettingsRow`s separated by `AppSettingsRowDivider()`.
- The label is `AppGroupLabel` (`group-label`: 14 at weight 650, `on-surface-variant`, a character theme's `label-accent`), **flush with the rows' edge**, `heading-gap` 8 above them. A count may follow it, `heading-gap` apart, in supporting weight ("Rules 1,284 match"). A page's content sections (the account page's Library, the theme page's Dark and Light) use `AppSectionHeading` instead.
- Rows keep an 8 inset inside the group; hairlines between them run its whole width. A **selected** row (the wide settings hub) sits on a 16 radius wash of the action colour, its icon and title in that colour.
- Rows: `AppSettingsRow(title, icon, supporting, selected, onClick, trailing, leading)`. Inset 20, min height 64, icon 24 then 16 to the text. One trailing thing: a chevron (`navigate_next`), a switch, a value, a button or a drag handle.
- **A row says its value.** The supporting line is the current state ("Synced 09:12", "8 in Kavita, 6 in Grimmory", "Kavita, Grimmory, Local"), not a description of what the page does.
- **A state gets the status dot.** `supportingTone = AppStatusTone.Good / Neutral / Problem` puts `AppStatusPill`'s 8 dot 8 before the line: Good in `primary` (`on-surface-selected` on a selected row), Neutral the `outline` ring, Problem the dot and the line in `error`. The hub's server rows use it.
- **One button per row.** A row that can do more puts one button (filled for the thing it is for, tonal otherwise) and a ••• `AppIconButton` whose `AppMenu` holds the rest. Something that deletes (Remove cached covers) never sits on the row; it lives in the •••.
- Dividers start under the text (60) and use `outline-variant` at 60%.
- The selected row (two panes) fills with `primary-container`; its supporting text and chevron drop to 72%.
- Use it instead of hand-made rows: the sync queue row, the reading-defaults row, the filter-chips row and first launch's choices are rows of this family.
- Drag handles lead the row (the filter chips page): `leading = { AppReorderHandleIcon(state, index, label) }`, the 24 arrow on the inset line with its grab area reaching 8 past it on each side. A row with a drag handle has no chevron; its trailing switch stays.
""", f"""
<div class="yb yb-ground" style="padding:24px;width:520px">
  <div class="yb-stack">
    {group("Appearance", [row("Theme", "Graphite", "palette", theme_preview() + chev(), selected=True)])}
    {group("Sources", [row("Kavita", ("Synced 09:12", "good"), "collections_bookmark"), row("Grimmory", ("Offline", "neutral"), "cloud")])}
    {group("Library", [row("Sync", "Synced today, 09:12", None, '<button class="yb-btn is-filled">Sync now</button><button class="yb-icon-btn">' + ic("more_vert") + '</button>')])}
    {group("About", [row("Check for updates daily", "When yabai opens", "history", "switch-on"), row("Open-source licenses", None, "description")])}
  </div>
</div>""", width=568)

comp("AppSwitchRow", "Lists", 208, """
# AppSwitchRow

A setting with an on/off switch at the end. Use `AppSwitchRow` for the whole row. Supply the title, checked state and row action, with an optional supporting line and leading icon.

- `AppSettingsRow` keeps the surrounding group's or sheet's insets, text styles and minimum height. The trailing slot holds just `AppSwitch`. There is no chevron.
- The row is a button. Leave `onCheckedChange` null when the row handles all taps, as in Check for updates daily. The switch then has no separate touch target or TalkBack action.
- For Hide finished and Keep the next 3 downloaded, pass the switch handler too. The switch keeps its own touch target and announces its checked state. Tapping it calls only that handler. Tapping elsewhere calls `onClick`.
- `enabled` applies to both the row and the switch. The caller supplies the displayed state even when disabled.
""", f"""
<div class="yb yb-ground" style="padding:24px;width:520px">
  <div class="yb-panel">
    {row("Keep the next 3 downloaded", "Quiet Engines is ready.", "download", "switch-on")}
    {DIV}
    {row("Check for updates daily", "When yabai opens", trailing="switch")}
  </div>
</div>""", width=568)

comp("AppBookRow", "Lists", 300, """
# AppBookRow

One row for a book in a list: a 40 wide cover, the title in the book serif at 18 (as on its cover's caption; Manrope only where the serif has no letters for it), one line under it at 13 `on-surface-variant`, an optional trailing value or action.

- Kit: `AppBookRow(title, cover, onClick, contentPadding, supporting, trailing, leading)` and `AppBookRowLine(text, color, maxLines)` for the usual line; `AppBookRowDefaults.coverWidth` 40.
- The title is one line. `titleMaxLines` 2 is for a list where the end of a title tells rows apart, as the volumes of one series do in Downloads.
- The journal's What you read, a journal day's books, the downloads list and a list page all use it.
- A list in an order you set numbers its rows: `AppBookRowNumber(n)` in `leading`, 15 SemiBold `on-surface-variant`, right-aligned in 24, 14 before the cover. A book that left the library keeps its row at 55% from the copy saved with the list.
- 14 from the cover to the text; the caller pads the row to its surface's inset. A row on the page ground (See all's list in the library) takes `inset` 20 at its sides too, inside the gutter. Progress, when shown, is an `AppProgressBar` under the line.
""", f"""
<div class="yb yb-ground" style="padding:24px;width:460px">
  <div class="yb-panel">
    <div class="yb-book-row">{cover(0)}<div style="flex:1;min-width:0"><div class="yb-book-title">The Lantern Keepers</div><div class="yb-book-line">Chapter 1 of 6 · 4%</div><div class="yb-progress" style="margin-top:8px"><i style="width:4%"></i></div></div><span class="yb-supporting">9 h 43 min</span></div>
    {DIV}
    <div class="yb-book-row">{cover(3)}<div style="flex:1;min-width:0"><div class="yb-book-title">Moths of Lisbon</div><div class="yb-book-line">Finished 24 Oct · Book</div></div><button class="yb-btn is-tonal">Rate</button></div>
    {DIV}
    <div class="yb-book-row"><span style="width:24px;text-align:right;font:600 15px/20px var(--font-sans);color:var(--on-surface-variant)">7</span>{cover(5)}<div style="flex:1;min-width:0"><div class="yb-book-title">Star Courier #2</div><div class="yb-book-line">Star Courier · Kavita</div></div></div>
  </div>
</div>""", width=508)

def timeline_rating(stars):
    return f'<span style="color:var(--highlight,#d79927);white-space:nowrap">{"★" * stars}{"☆" * (5-stars)}</span>' if stars else ""


def timeline_finish(book, stars=0):
    title = COVERS[book][0]
    rating = f", Rated {stars:.1f}" if stars else ""
    return (f'<div class="yb-book-row" aria-label="Finished {title}{rating}" '
            f'style="padding:10px 0;border-top:1px solid var(--outline-variant)">'
            f'<span style="width:36px;display:grid;place-items:center;color:var(--positive,var(--secondary))">{ic("check", 19)}</span>'
            f'{cover(book)}<div style="flex:1;min-width:0"><div class="yb-book-title" style="font-size:18px">{title}</div>'
            f'<div class="yb-book-line">Finished</div></div>{timeline_rating(stars)}</div>')


def timeline_mark(label, finished=False, stars=0):
    icon = ic("check" if finished else "menu_book", 18)
    tint = "var(--positive,var(--secondary))" if finished else "inherit"
    rating = timeline_rating(stars)
    return (f'<div style="border-top:1px solid var(--outline-variant);display:flex;align-items:center;gap:8px;'
            f'padding:8px 0 8px 58px;min-height:48px;color:var(--on-surface-variant);font:650 13px/18px var(--font-sans)">'
            f'<span style="display:flex;color:{tint}">{icon}</span>{label}{rating}</div>')


def timeline_gap(label):
    rule = '<i style="flex:1;border-top:1px solid var(--outline-variant)"></i>'
    return (f'<div style="display:flex;align-items:center;gap:8px;margin-top:16px;'
            f'color:var(--on-surface-variant);font:600 13px/18px var(--font-sans)">{rule}{label}{rule}</div>')


def fact_row(facts, columns=4):
    cells = []
    for start in range(0, len(facts), columns):
        values = "".join(
            f'<div style="flex:1"><b style="display:block;font:800 17px/21px var(--font-sans);letter-spacing:-.04em;font-variant-numeric:tabular-nums">{value}</b>'
            f'<span class="yb-caption">{name}</span></div>' for value, name in facts[start:start + columns])
        cells.append(f'<div style="display:flex;gap:8px">{values}</div>')
    return '<div style="display:grid;gap:8px">' + "".join(cells) + '</div>'


LOG_FACTS = [("6 h 12 min", "so far"), ("11", "sittings"), ("38 p/h", "pace"), ("5 h 9 min", "left")]

comp("AppFactRow", "Lists", 320, """
# AppFactRow

Use `AppFactRow(facts)` to compare a handful of figures on the same ground, as in the [Reading log](../ReadingLog/README.md).

- Pass only the available `AppFact(value, name)` pairs, in reading order. An empty list takes no space.
- Each value sits above its quiet name. Use 17 extra bold with tabular figures and a small label. Read each pair together.
- Share the width equally, with 8 between neighbours. Allow 84 per fact at normal text size. If there is less room or text reaches 130%, use pairs, with 8 between rows. A final unpaired fact takes the full width. Let long text wrap.
""", f"""
<div class="yb yb-ground" style="display:grid;padding:20px;gap:24px;width:400px">
  {fact_row(LOG_FACTS)}
  <div style="width:264px">{fact_row(LOG_FACTS, 2)}</div>
  {fact_row([("6 h 12 min", "total"), ("11", "sittings"), ("19 days", "to finish")])}
</div>""", width=440)


comp("AppTimelineRows", "Lists", 380, """
# Timeline rows, marks and gaps

Use these rows directly on the sheet under the dates in [Journal Days](../JournalScreen/README.md#days).

- **[Journal B · tick in the time column](../../../../after-0.65.1/journal.html)** (owner’s decision, 30 December 2026). For a finish without a visible sitting of that book on that date, put `AppTimelineTick` in the leading slot of [AppBookRow](../AppBookRow/README.md). Centre the 19-unit positive check in the 36-wide time column. Follow it with the usual 40-wide cover, title and “Finished” on the supporting line. Put any rating at the end. At 130% text size and above, move the stars below “Finished” as for a sitting’s duration. Omit the time and duration. Keep the compact mark for a finish with a visible sitting and for starts.
- `AppTimelineMark(text, icon, onClick)` puts an 18-unit icon before a quiet label. A trailing slot can hold a rating. Let the label wrap and give the whole width a tap target at least 48 tall. Set `indent` to align the icon with a cover above it. The list supplies the hairline. In the [Reading log](../ReadingLog/README.md), omit `onClick` on a finish. Keep the icon, label and optional stars together without a button role or tap action.
- `AppTimelineGap(text)` centres a quiet label between two equal hairlines. Leave 8 on either side of the words. It has no action or heading role.
""", f"""
<div class="yb yb-ground" style="padding:24px;width:460px">
  {timeline_finish(3, 4)}
  {timeline_finish(4)}
  {timeline_mark("Finished Star Courier #2", True, 4)}
  {timeline_mark("Started The Lantern Keepers")}
  {timeline_gap("12 days without reading")}
</div>""", width=460)


# ---------------------------------------------------------------- Text
comp("AppSectionHeading", "Text", 200, """
# AppSectionHeading

The heading on the page ground above a grid or a list: `section-heading`, 20 at weight 790 on every width, `on-surface` (a character theme's `label-accent`), with an optional count in 15 at weight 650 `on-surface-variant`, and optional actions at the end of its row.

- Kit: `AppSectionHeading(text, count)`; the caller puts actions (Filters, sort, Hide finished) after it in the same row.
- **A heading that is a menu** (`onClick`, `onClickLabel`; `onChoose` on iPhone): the library's heading names what the grid shows, and a tap opens a [LoopMenu](../LoopMenu/README.md) that changes it. A 16-unit arrow in `on-surface-variant` follows the count, the target is 48 high, and TalkBack and VoiceOver read it as a heading and a button with the count as its value and what a tap does ("Choose what shows"). A heading without a choice has no arrow (decided 2026-12-26).
- It sits **on the gutter line**, flush with the grid under it, `heading-gap` 8 above it.
- Use it for the library's All books, a search's Results, and the Lists screen's sections (Your lists, Kavita reading lists) and a list page's books.
- Not inside panels (a panel's title is its own) and not in sheets (`AppPanelHeader`, then `sheet-label`s).
- **Count under the text** when the row is too narrow for the heading, its count and the actions at their whole labels: the count (and a menu's arrow) moves onto a line of its own under the text, still one heading, and the actions keep their labels (the iPhone's All books row; see LibraryHome; decided 2026-12-13).
""", f"""
<div class="yb yb-ground" style="padding:24px;width:760px">
  <div style="display:flex;align-items:center;gap:8px">
    <h2 class="yb-section-heading" style="flex:1">All books <span class="yb-count">1,474</span></h2>
    <span class="yb-chip">{ic("filter_list")}Filters</span><span class="yb-chip">{ic("tune")}Last read</span>
  </div>
  <div style="display:grid;grid-template-columns:repeat(5,1fr);gap:16px;margin-top:8px">{''.join(cover(i) for i in range(5))}</div>
</div>""", width=808)


def list_cover(indices, width=None):
    w = f"width:{width}px;" if width else ""
    if 0 < len(indices) < 4:
        t, a, bg, fg = COVERS[indices[0] % len(COVERS)]
        return (f'<div class="yb-cover" style="{w}background:{bg};color:{fg}"><b>{t}</b><small>{a}</small></div>')
    cells = "".join(f'<span style="background:{COVERS[i % len(COVERS)][2]}"></span>' for i in indices)
    return (f'<div style="{w}aspect-ratio:2/3;display:grid;grid-template-columns:1fr 1fr;grid-template-rows:1fr 1fr;gap:2px;'
            f'border-radius:var(--radius-cover);overflow:hidden;background:var(--surface-container-high)">{cells}</div>')


comp("AppListCover", "Lists", 330, """
# AppListCover

A list's cover: its first four books' covers in a 2×2 mosaic, at a cover's 2:3 and `radius-cover`, 2 apart. A list reads apart from a book (one cover) and a series (one cover with a stack behind it).

- Kit: `AppListCover(count, cell = { index, modifier -> ... })`; the caller draws each cover (the library's cover composable) filling the modifier it gets.
- Four books or more make the mosaic. One to three books show the first book's cover, whole: a mosaic with empty cells reads as broken. An empty list is three outlined jackets, fanned: a place for books, not a missing picture.
- Used by `AppListRow` (40) and the Journal's finished lists. On the Lists screen a list is an [AppListFolder](../AppListFolder/README.md) since December 2026; the iPhone's tiles keep the mosaic until it has the drawer.
""", f"""
<div class="yb yb-ground" style="padding:24px;width:520px;display:grid;grid-template-columns:repeat(3,1fr);gap:16px">
  <div>{list_cover([0, 3, 5, 6])}<div class="yb-book-title" style="margin-top:6px">The Long Eclipse</div><div class="yb-caption">6 of 14 read</div></div>
  <div>{list_cover([1, 2])}<div class="yb-book-title" style="margin-top:6px">Want to read</div><div class="yb-caption">2 books</div></div>
  <div style="position:relative">{list_cover([4, 7, 2, 0])}<span style="position:absolute;right:8px;top:8px;width:32px;height:32px;border-radius:50%;background:var(--surface-container-high);display:flex;align-items:center;justify-content:center">{ic("tune", 18)}</span><div class="yb-book-title" style="margin-top:6px">Stalled</div><div class="yb-caption">Updates itself · 4</div></div>
</div>""", width=568)

def list_row(name, line, indices, progress=None, pinned=False, smart=False, check=None, pressed=False, name_html=None):
    """An AppListRow: the list's cover 40 wide, its name and line, a progress bar for an order under way, its marks."""
    lead = ""
    style = ""
    if check is not None:
        lead = (f'<span style="width:22px;height:22px;border-radius:50%;background:var(--primary);color:var(--on-primary);display:flex;'
                f'align-items:center;justify-content:center;flex:none">{ic("check", 16)}</span>') if check else (
                '<span style="width:22px;height:22px;border-radius:50%;box-shadow:inset 0 0 0 2px var(--outline);flex:none"></span>')
        if check:
            style = "background:var(--primary-container);color:var(--on-primary-container);"
    elif pressed:
        style = "background:var(--surface-container-highest);"
    bar = (f'<div class="yb-progress" style="margin-top:6px;max-width:220px"><i style="width:{progress}%"></i></div>'
           if progress is not None else "")
    marks = (f'<span class="yb-chev">{ic("keep", 18)}</span>' if pinned else "") + (f'<span class="yb-chev">{ic("tune", 18)}</span>' if smart else "")
    tail = "" if check is not None else chev()
    return (f'<div class="yb-book-row" style="padding:8px 12px 8px 20px;{style}">{lead}{list_cover(indices, width=40)}'
            f'<div style="flex:1;min-width:0;display:flex;flex-direction:column;gap:2px"><div class="yb-book-title">{name_html or name}</div>'
            f'<div class="yb-book-line" style="white-space:nowrap;overflow:hidden;text-overflow:ellipsis">{line}</div>{bar}</div>{marks}{tail}</div>')


def letter_strip(current, line=17, letters="#ABCDEFGHIJKLMNOPQRSTUVWXYZ", missing="QXZ", style="", bubble=False):
    """An AppLetterStrip: # and A to Z down the end edge, the current group's letter on primary-container."""
    out = []
    for ch in letters:
        if ch == current:
            out.append(f'<span style="width:18px;height:{line}px;display:flex;align-items:center;justify-content:center;border-radius:999px;'
                       f'background:var(--primary-container);color:var(--on-primary-container)">{ch}</span>')
        else:
            op = "opacity:.38;" if ch in missing else ""
            out.append(f'<span style="width:18px;height:{line}px;display:flex;align-items:center;justify-content:center;{op}">{ch}</span>')
    bub = ""
    if bubble:
        top = letters.index(current) * line - 22
        bub = (f'<span style="position:absolute;right:30px;top:{top}px;width:60px;height:60px;border-radius:30px 30px 6px 30px;'
               f'background:var(--primary);color:var(--on-primary);display:flex;align-items:center;justify-content:center;font:600 28px/1 var(--font-sans)">{current}</span>')
    return (f'<div style="position:absolute;display:flex;flex-direction:column;font:600 10.5px/1 var(--font-sans);'
            f'color:var(--on-surface-variant);{style}">{bub}{"".join(out)}</div>')


comp("AppListRow", "Lists", 420, """
# AppListRow

A list as a row: in Lists' search, under Read through and Hidden, and while selecting several. Everywhere else on Lists a list is an [AppListFolder](../AppListFolder/README.md).

- Kit: `AppListRow(name, line, cover, progress, pinned, updatesItself, selection, onClick, onLongClick)`; `cover` draws the list's `AppListCover` 40 wide.
- `AppBookRow`'s shape: `inset` 20 at the start, 12 at the end, 76 tall at least, the cover 40 wide and 14 from the text; the name in 15 SemiBold and one line under it in 13 `on-surface-variant`, each on one line with an ellipsis.
- The line says what the list is, how big, how far you are and, for a Kavita reading list, its years: "Reading list · 9 of 22 read · 2019–2020", "Collection · 9 series", "Magic shelf · 44 books", "Shelf · 55 books · 21 read". Under a kind's tab the kind is left out.
- A reading order with something read and something left adds an `AppProgressBar` under the line, at most 220 wide.
- At the end, `on-surface-variant`: `keep` (18) when pinned, `tune` (18) when it updates itself, then the `navigate_next` chevron.
- Long-press opens the list's menu (Pin, Hide, Select several, Edit); the row takes `surface-container-highest` while the menu is open.
- Selecting several: an `AppRoundCheck` before the cover and no chevron; a picked row takes `primary-container`.
- Rows sit in an `AppPanel` with 4 above and below, an `AppListRowDivider` between two rows: the hairline starts under the text (inset 20 + cover 40 + 14), so the covers read as one column. Two columns of rows on Expanded, each its own panel, `grid-gap` 16 apart; one below it. `AppBookRow`s in a panel take the same divider.
""", f"""
<div class="yb yb-ground" style="padding:24px;width:520px;display:flex;flex-direction:column;gap:16px">
  <div class="yb-panel" style="padding:4px 0">
    {list_row("Eclipse War", "Reading list · 9 of 22 read · 2019–2020", [0, 4, 5, 3], progress=41, pinned=True)}
    {list_row("Short Russian classics", "Magic shelf · 44 books", [1, 1, 1, 1], smart=True)}
    {list_row("Eisner winners", "Collection · 9 series", [4, 1, 3, 0])}
    {list_row("Black Tide", "Reading list · 24 issues · 2012–2013", [3, 0, 6, 2], pressed=True)}
  </div>
  <div class="yb-panel" style="padding:4px 0">
    {list_row("Absolute Zero", "Reading list · 18 issues · 2014", [5, 3, 0, 4], check=True)}
    {list_row("Ashfall", "Reading list · 11 issues · 2017–2018", [6, 2, 4, 1], check=False)}
  </div>
</div>""", width=568)

comp("AppLetterStrip", "Lists", 520, """
# AppLetterStrip

The index down the end edge of a long list sorted by name, to jump to a letter: # (names that start with a digit or a sign) and A to Z.

- Kit: `AppLetterStrip(letters, current, onLetter)`. 18 wide, one letter per 17 (15 on Compact), 11 SemiBold `on-surface-variant`, over the gutter at the end edge, from the first letter group's top down.
- A letter with no group is drawn at 38% and moves to the next letter that has one.
- Tap or drag to jump to a letter. On a list with group labels, jump to the label. A 60 bubble in `primary` shows the letter beside the finger while it is down. The letter of the group at the top of the window sits on `primary-container`.
- Only while the section is sorted by name and holds more than 20 lists. On Lists, jump only in the column holding the letter’s first folder in sort order. Bring it to the front and leave every other column where it was.
- TalkBack: "Jump to a letter", each letter an action; the group labels are headings, so heading navigation does the same.
""", f"""
<div class="yb yb-ground" style="padding:24px;width:460px;height:470px;position:relative">
  <div style="display:flex;flex-direction:column;gap:8px;width:380px">
    <h3 class="yb-group-label" style="color:var(--on-surface-variant)">B</h3>
    <div class="yb-panel" style="padding:4px 0">
      {list_row("Black Tide", "Reading list · 24 issues · 2012–2013", [3, 0, 6, 2])}
      {list_row("Blood Moon Rising", "Reading list · 2 of 18 read · 2020", [4, 7, 2, 0], progress=11)}
      {list_row("Broken Crown", "Reading list · 6 issues · 2023", [6, 1, 3, 5])}
    </div>
    <h3 class="yb-group-label" style="color:var(--on-surface-variant)">C</h3>
    <div class="yb-panel" style="padding:4px 0">{list_row("Cinder Road", "Reading list · 9 issues · 2019", [1, 5, 2, 7])}</div>
  </div>
  {letter_strip("B", style="right:6px;top:24px", bubble=True)}
</div>""", width=508)

# ---------------------------------------------------------------- Surfaces
comp("AppCardPile", "Surfaces", 390, """
# AppCardPile

A short sequence of panels that cover one another as their column scrolls. [Journal](../JournalScreen/README.md) uses one pile on phones and two side by side in [version K](../../../../loop-system/polish/src/round4-journal-pile.html).

- **Layout.** Give each [tablet column](../../layout.md#columns-on-a-tablet) its own pile, cards in order, viewport height and distance scrolled from its first card. Measure the cards in each column at equal width with the grid gap between them.
- **The end.** Each pile stops independently with its last card on top. Reserve bottom clearance in that column alone. Only content that follows in the same column can push the pile away. A column that fits stays still.
- **Motion.** Pin the first card at the top. Leave 8 dp of each earlier edge, up to four. A tall card scrolls far enough to show its bottom before it stops. Cover any part of an older card that would hang below a shorter one.
- **Depth.** Interpolate between consecutive stops. Each step shrinks the card by 3.4% of its original size from the top centre, down to 83%, and adds 20% black up to 62%. Hide it past depth 4.6. Cast a 55% black shadow 10 dp up from a 10 dp inset with an 11 dp blur radius.
- **Place.** Each column remembers its leading card and how far it has moved towards the next. After rotation, insertion above or recreation, restore each card and offset in its own column. If only one column remains, use the leading card from the last column touched. Restore the leading card when a card above it changes height. A change in viewport height alone keeps the scroll position.
- **Access.** Keep focus in reading order. At one full step the old card gives up focus, touch and animation until uncovered. High Contrast keeps the overlap without the shadow, shrink or tint. With Remove animations on Android, cards scroll in place without overlap.
""", """
<div class="yb yb-ground" style="padding:24px;display:flex;gap:16px">
  <div style="flex:1">
    <div class="yb-caption">Two edges</div>
    <div style="position:relative;margin-top:16px;height:290px;overflow:hidden">
      <div style="position:absolute;inset:0 3.4%;background:#272046;border-radius:var(--radius-container)"></div>
      <div style="position:absolute;inset:8px 1.7% 0;background:#693035;border-radius:var(--radius-container);box-shadow:0 -10px 22px -10px #0009"></div>
      <div style="position:absolute;inset:16px 0 0;background:linear-gradient(135deg,#673d25,#211913);border-radius:var(--radius-container);box-shadow:0 -10px 22px -10px #0009;padding:20px;color:#ffe1bf;font-size:22px"><b>8 finished</b></div>
    </div>
  </div>
  <div style="flex:1">
    <div class="yb-caption">One edge, next card approaching</div>
    <div style="position:relative;margin-top:16px;height:290px;overflow:hidden">
      <div style="position:absolute;inset:0 2.55%;background:#12333f;border-radius:var(--radius-container)"></div>
      <div style="position:absolute;inset:8px .85% 0;background:#1f365b;border-radius:var(--radius-container);box-shadow:0 -10px 22px -10px #0009;padding:20px;color:#c6defe;font-size:22px"><b>What you read</b></div>
      <div style="position:absolute;inset:146px 0 0;background:linear-gradient(135deg,#692a49,#281422);border-radius:var(--radius-container);box-shadow:0 -10px 22px -10px #0009;padding:20px;color:#ffb4cc;font-size:22px"><b>1,113 pages</b></div>
    </div>
  </div>
</div>""", width=760)


comp("AppPanelHeader", "Surfaces", 300, """
# AppPanelHeader

The one header for every sheet and panel: an optional Back, the title in `panel-title` (20 SemiBold), an optional subtitle (`label-medium`, `on-surface-variant`), actions, Close.

- Kit: `AppPanelHeader(title, subtitle, onBack, onClose, backContentDescription, closeContentDescription, actions)`. Padding 20 at the start (8 when Back is there), 8 at the end, 16 above, 8 below, at least 64 tall.
- **Every sheet uses it**: filters and a filter's facet page, downloads, a journal day, the book page and the reader panels, so Back and Close sit in the same place on every sheet.
- A sheet whose content starts with its own title (the book page, a journal day) passes no `title`: the header is just Back and Close. On the book page it is the first row of the cover-tinted top, in the tint's content colour.
- A subtitle says something new ("Showing all 35"); it never repeats the book title the reader bar shows.
""", f"""
<div class="yb yb-ground" style="padding:16px;display:flex;gap:16px;flex-wrap:wrap">
  <div class="yb-sheet" style="width:360px"><div class="yb-panel-header"><div class="yb-panel-header-text"><h2 class="yb-panel-title">Filters</h2><span class="yb-panel-sub">Showing all 35</span></div><button class="yb-icon-btn">{ic("close")}</button></div></div>
  <div class="yb-sheet" style="width:360px"><div class="yb-panel-header has-back"><button class="yb-icon-btn">{ic("arrow_back")}</button><div class="yb-panel-header-text"><h2 class="yb-panel-title">Author</h2></div><button class="yb-btn is-text">Clear</button><button class="yb-icon-btn">{ic("close")}</button></div></div>
  <div class="yb-sheet" style="width:360px"><div class="yb-panel-header"><div class="yb-panel-header-text"><h2 class="yb-panel-title">Downloads</h2><span class="yb-panel-sub">1 downloading · 2 waiting</span></div><button class="yb-icon-btn">{ic("close")}</button></div></div>
</div>""")

comp("AppSideSheet", "Surfaces", 1080, """
# AppSideSheet

Use the adaptive sheet for modal content, including Library options, Downloads, Contents and reading settings. Supply the header, actions and body. The kit owns placement, motion, dismissal, the surface and safe areas.

- **Presentation.** Android uses `AppAdaptiveSheet` with `AppSheetOptions`. iOS uses `AppSheetSurface` through the sheet and reader presenters. Keep alerts, system pickers and permanent panes separate.
- **Backdrop.** Use one 22% dim layer without blur. Fade it with dismissal. Keep the existing layer when opening a nested chooser such as Fonts.
- **Surface.** Follow the [Loop sheet](../../../../loop-system/components/controls.css). Mix 70% raised with 30% canvas in sRGB and fade to canvas at 46% along the 168° CSS gradient. Use the full measured panel bounds so the header, rows and safe area share one opaque surface. Keep light fixed to the panel while the body scrolls. Reader tabs have their [own gradient](../../../../loop-system/components/secondary.css) at 167° from 45% raised to canvas over the entire strip.
- **Edges.** Use an 11% foreground outline and fine inner top highlight. A soft black shadow follows the silhouette. On phone reading panels it falls toward the page above the sheet. Retain the solid OLED and High Contrast surfaces with visible outlines.
- **From its edge.** The sheet comes from the bottom on a phone and from the side on a tablet, on Loop's springs (`AppMotion.SheetInStiffness` 112 with damping .94 in, 125 without overshoot out), and leaves the same way. While it comes, the page behind steps back: on a phone to 92.5% of its size around its middle, on a tablet to 95.5% towards the rail, with rounded corners. It is at rest when the sheet is 80% of the way in and moves in every second frame, so the sheet itself stays smooth: the two are separate windows. In a dark theme black shows behind it, in a light one a deeper shade of the paper. The header leads and the rows follow it, the lower ones a little later (`Modifier.followsSheet()` on each row, or the whole body as one block). A sheet over a sheet pushes the lower one back the same way. Over an open book nothing steps back: the passage keeps its place. Try it on the [motion page](../../../../loop-system/motion/index.html).
- **In your hand.** Drag it back to its edge from the handle or from the top of its list: the page behind follows the finger. A flick, or a third of the way, closes it; anything less springs back.
- **A cover slips into its details.** When a book's details come from the side, its cover leaves the page and flies into its place at the head of the panel, over everything, on the panel's own spring: eased at both ends, rising 22 on the way (`SheetCoverFlight`). Its place on the page stays empty until the details close and it flies home; with a finger on the panel it follows the finger. A series flies as the stack it is, and its details show the same issues as its stack in the Library. It doesn't fly when the cover is scrolled away in the panel, when another book was opened from these details, when its place on the page is gone, in High Contrast or with animations off: then the panel moves alone. On a phone the page opens out of the cover instead.
- **On the iPhone** (built 2026-12-26) the page's top edge comes to rest just under the status bar: with Android's 4 below its middle position the edge would cut through the clock. The page and the sheet move on one clock, so the page needs no head start and no skipped frames. Only its picture moves: the page keeps its real place, because safe areas, touches and VoiceOver are measured from it. A closing sheet is a picture that slides away, so the page takes touches at once. Once a sheet follows the finger, the button under the finger is no longer pressed. The book page keeps its zoom out of the cover, over a page that stays still.
- **Animations switched off** in the system: the sheet only fades, and the page behind stays still. High Contrast keeps the page still too.
- **Compact.** Extend the surface to the bottom of the window with 34-unit top corners and a centred 38 × 4 handle. Apply the bottom safe inset inside the surface. Keep controls above the home indicator and system navigation. Fit short menus and scroll longer content.
- **Wide.** Use a side panel, with Contents at the leading edge and reading settings at the trailing edge. The Android presets include 395 dp for reading settings, 440 dp for Library options and Contents, 474 dp for Downloads and 540 dp for book details and Filters. A panel whose pages differ in length (Filters) fills the height, so it doesn't change its size from page to page. Allow space for system bars.
- **From a bar button.** A short panel (Library options, New, a list's menu) opens directly under the bar it came from, at the gutter on its button's side (Sources at the start, under the source's name; the others at the end), and is as tall as what it holds. It never stands at the foot of a tablet, a screen away from the button.
- **Navigation.** Use the shared panel header with a title, optional Back and trailing Close. Keep the passage in place when closing reader controls. Dismiss before launching a follow-up action or picker.
- **Sections.** Use a 20-unit body inset. Place `AppSheetLabel` above a group of rows, `AppGroupLabel` above several groups and `AppSheetDivider` between sections. Leave a 16-unit gap with `AppSheetSectionEnd` unless the last row already supplies padding. Give full-width footer actions a 20-unit inset.
""", f"""
<div class="yb yb-ground" style="padding:24px;display:flex;justify-content:flex-end;width:480px">
  <div class="yb-sheet">
    <div class="yb-panel-header"><div class="yb-panel-header-text"><h2 class="yb-panel-title">Filters</h2><span class="yb-panel-sub">Showing all 35</span></div><button class="yb-icon-btn">{ic("close")}</button></div>
    <div class="yb-sheet-body">
      <div class="yb-sheet-section"><h3 class="yb-sheet-label">Library</h3><div class="yb-facets"><span class="yb-facet is-selected">Comics{ic("check", 15)}</span><span class="yb-facet">Books<small>14</small></span></div></div>
      <div class="yb-sheet-section"><h3 class="yb-sheet-label">Format</h3><div class="yb-facets"><span class="yb-facet">CBZ<small>20</small></span><span class="yb-facet">EPUB<small>14</small></span><span class="yb-facet">PDF<small>1</small></span></div></div>
    </div>
    <div style="margin-top:8px">
      <div class="yb-row is-dense"><span class="yb-row-text"><span class="yb-row-title">Set in</span></span><span class="yb-supporting">102</span>{chev()}</div>
      <div class="yb-row is-dense"><span class="yb-row-text"><span class="yb-row-title">Author</span></span><span class="yb-supporting">38</span>{chev()}</div>
      <div class="yb-row is-dense"><span class="yb-row-text"><span class="yb-row-title">Series</span></span><span class="yb-supporting">86</span>{chev()}</div>
    </div>
    <div style="height:40px"></div>
    <div style="padding:20px"><button class="yb-btn is-filled" style="width:100%">Show 20 books</button></div>
  </div>
</div>""", width=528)

comp("AppDialog", "Surfaces", 320, """
# AppDialog

A question or a short form over the screen: `AppDialogCard` up to 380 wide, `radius-sheet` 28, `inset-dialog` 24, on `surface-container-high`; title 24 SemiBold, body 14; pill actions at the end.

- Kit: `AppDialog`, `AppDialogCard`, `AppListDialog` (a searchable list), `AppDialogConfirmButton` / `AppDialogDismissButton`.
- A destructive confirm is `error` / `on-error`.
- The content starts `grid-gap` 16 below the title (or its subtitle); the actions 24 below the content.
- A search field inside a dialog uses `AppSearchFieldDefaults.dialogContainerColor`.
- The Finished screen keeps its own card (640 with the cover beside, see FinishedScreen), with the dialog's corners, padding and window margin from `AppDialogCardDefaults`.
""", f"""
<div class="yb yb-ground" style="padding:24px;width:440px">
  <div class="yb-dialog">
    <h2 class="yb-dialog-title">Remove from library?</h2>
    <div class="yb-supporting" style="color:var(--on-surface-variant)">This removes The Lantern Keepers from your library and clears local reading state.</div>
    <div class="yb-dialog-actions"><button class="yb-btn is-text">Cancel</button><button class="yb-btn" style="background:var(--error);color:var(--on-error)">Remove</button></div>
  </div>
</div>""", width=488)

comp("AppMenu", "Surfaces", 470, """
# AppMenu

Use [Library options](../../../../loop-system/screens/Yabai.html?view=options&mode=graphite) for the Library More action. On phones use a bottom sheet with 34-unit top radii and 22-unit side insets. On the landscape tablet use the 440-unit trailing panel with a 29-unit radius and 25-unit insets.

- Give the title and Close control a 62-unit row. The menu uses 57-unit rows with a 20-unit glyph, 13-unit gap, 16-unit label and trailing chevron. Allow extra height for supporting text and larger type.
- Show the current sort and cover size under Sort and display. Omit actions the source cannot perform. Allow scrolling and return focus to the trigger on dismissal.
- Retain anchored menus for contextual actions where the corresponding Loop flow calls for one.
""", f"""
<div class="yb yb-ground" style="padding:24px;width:340px">
  <div class="yb-menu">
    <div class="yb-menu-heading">Sort by</div>
    <div class="yb-menu-item"><span class="yb-check"></span>Date added</div>
    <div class="yb-menu-item"><span class="yb-check">{ic("check")}</span>Last read</div>
    <div class="yb-menu-item"><span class="yb-check"></span>Author</div>
    <div class="yb-menu-item"><span class="yb-check"></span>Title</div>
    <div class="yb-divider is-full" style="margin:6px 0"></div>
    <div class="yb-menu-heading">View</div>
    <div class="yb-menu-item" style="justify-content:space-between">Fade read books<span class="yb-switch"></span></div>
    <div class="yb-menu-item" style="justify-content:space-between">Cover size<span class="yb-range-value">Large</span></div>
    <div style="padding:0 16px 10px"><div class="yb-range"><span class="yb-range-track"><b style="left:0;right:25%"></b></span><i style="left:75%"></i></div></div>
  </div>
</div>""", width=388)

comp("LoopMenu", "Surfaces", 440, """
# LoopMenu

A small menu of choices, one of them picked, under the heading or button that opened it. The library's heading uses it: All books, In progress, Not started, On this device, then the server's own libraries. Loop's scene is [Books that lie on each other](../../../../loop-system/motion/index.html?idea=over) (tap the heading).

- Kit: `LoopMenu(expanded, onDismissRequest)` with `LoopMenuChoice(text, count, selected, enabled)` and `LoopMenuDivider()`; sizes in `LoopMenuDefaults`. After a divider `LoopMenuCheck` is something of its own that is on or off (Hide finished), and `LoopMenuMore` the way to a sheet with more (Cover size and look).
- Sort on a tablet is this menu (decided 2026-12-27): the direction of the picked order stands where a count would ("Last read, Most recent first"), and a second pick turns it round. In a row of commands the menu ends where its button ends and goes on before it (`LoopCommandMenu`), so it never hangs under the next buttons; it is 280 wide for every choice.
- With a keyboard the menu is entered at the picked choice. No other row may look picked when it opens.
- 214 to 320 wide, radius 20, 8 around the rows, 4 under what opened it. The raised surface with a hair edge and a soft shadow; black and High Contrast use their raised ground, a stronger edge and no shadow.
- A row is 48 high with radius 14 and 14 inside: the name at 15 (weight 680), how many it holds in 13 `on-surface-variant` after it, and a check at the end in the action colour for the picked one. The check keeps its place in every row. A long name wraps to two lines, larger text makes the row higher, and a long menu scrolls.
- A choice that holds nothing is at 40% and can't be picked. The picked one always can.
- A hairline separates two kinds of choices.
- TalkBack reads a row as a radio button: "In progress, 8, selected". Back or a tap outside closes the menu and changes nothing.
- iPhone: `LoopMenu(isPresented:choices:)`, the same rows in a system popover, which stays a popover on the phone, finds its own place and adds a small arrow to what opened it. The system's own `Menu` is for actions: it sets its own type and has no place for a count beside a name. VoiceOver reads a row as a button: "In progress, 8, selected" (decided 2026-12-26).
- For actions use `AppMenu`; for more than about ten choices use a sheet.
""", f"""
<div class="yb yb-ground" style="padding:24px;width:340px">
  <h2 class="yb-section-heading" style="display:flex;align-items:center;gap:8px">In progress <span class="yb-count">8</span><span style="color:var(--on-surface-variant)">{ic("keyboard_arrow_down", 16)}</span></h2>
  <div class="yb-menu" style="margin-top:8px;width:250px;padding:8px;box-sizing:border-box;border-radius:20px">
    {menu_choice("All books", "1,474")}
    {menu_choice("In progress", "8", picked=True)}
    {menu_choice("Not started", "1,402")}
    {menu_choice("On this device", "0", off=True)}
    <div class="yb-divider is-full" style="margin:8px 14px"></div>
    {menu_choice("Comics", "474")}
    {menu_choice("Manga", "1,000")}
  </div>
</div>""", width=388)

comp("AppAnchoredCard", "Surfaces", 420, """
# AppAnchoredCard

A small card that opens at something on the page rather than at an edge: a word you selected in a book (the translation card). The sheets' own surface (Loop's light from the top, the hair edge and the soft cast; a flat raised ground on black and high contrast themes), the theme's card radius, `inset` 20; at most 380 wide, never wider than the window less two gutters.

- Kit: `AppAnchoredCard(anchor, onDismissRequest)`; where it goes is the pure `placeAnchoredCard` (tested).
- **Under the thing, 12 below it**, centred on it; over it when there isn't room below; always inside the gutter. Without an anchor it sits in the middle.
- **Room for what hangs off the thing** (`clearance`): a text selection has handles under it and the system's toolbar over it, so its card opens 24 further from the words below them and 56 further above. The handles stay in reach. On the iPhone the system puts that toolbar on either side, so the card keeps 56 both ways.
- **Beside it on a short window.** A phone on its side has no room under or over a word (less than 240 both ways). There the card opens beside the word, 220 to 380 wide, on the side with more room.
- **Never higher than its room.** The card stops short of what it is about and its text scrolls inside; the controls keep their place. Only a selection that fills the page leaves no room: the card then keeps 240 and lies over a part of it. Where the card is narrow, or the text large, the languages go by their codes and the service by its icon.
- **No scrim**: what it points at stays readable. A tap anywhere else or Back closes it.
- **Pass-through** (`dismissOnOutsideTap = false`), for a card that follows something the page owns, like a text selection: touches outside the card go to the page, and the page's own tap closes it. A drag that misses a selection handle, or a long press on another word, then works as on a bare page instead of closing the card.
- Opens with a fade from 0.96 (`AppMotion.spatial`), closes the same way.
- For more than a glance (a passage, a long answer) use the side sheet or the reader's floating panel instead; a card is for a few lines.
""", f"""
<div class="yb yb-ground" style="padding:24px;width:420px">
  <div style="font:400 17px/28px var(--font-book);color:var(--on-surface-variant)">allowed, the light <span style="background:rgb(91 134 196 / .45);color:var(--on-surface);border-radius:2px">thinning</span> but never quite giving up.</div>
  <div class="yb-menu" style="margin-top:12px;width:380px;padding:20px;box-sizing:border-box;border-radius:var(--radius-container);box-shadow:0 8px 24px rgb(0 0 0 / .35)">
    <div style="font:13px/18px var(--font-sans);color:var(--on-surface-variant)">thinning</div>
    <div style="margin-top:4px;font:600 24px/30px var(--font-sans)">истончение</div>
  </div>
</div>""", width=468)

# ---------------------------------------------------------------- Actions
comp("AppButton", "Actions", 220, """
# AppButton

Use the [Loop actions example](../../../../loop-system/screens/Yabai.html?view=actionsKit&mode=graphite) for action hierarchy and spacing. A primary action has a 52-unit minimum height, pill ends, action fill and matching foreground. Set Manrope at 16 with weight 800. Allow the label and height to grow with text size.

- Among the commands over a tablet's covers (Read, Done) it is as low as they are, 38, with no space of its own above and below the label, and 48 for a finger.
- In a dialog, a panel or a form on a wide window an action is at most 360 wide (`appActionWidth()`) and starts on the text's edge. It fills the width only on Compact.
- A text button under a column of text starts on the text's edge (`appTextButtonOnEdge()`): its words line up, its touch area hangs past them.
- Use one primary action per surface. Place the quiet secondary action directly beneath it in a sheet footer, with a transparent background. A standalone secondary button uses a soft fill.
- Use danger ink for a destructive link and a danger fill for its confirmation. Keep disabled actions visible when their unavailability matters. Preserve the label and announce progress during work.
- The prototype scales a pressed action to 0.962. Respect reduced motion and leave the hit area in place.
""", f"""
<div class="yb yb-ground" style="padding:24px;display:flex;flex-direction:column;gap:16px">
  <div style="display:flex;gap:10px;flex-wrap:wrap;align-items:center">
    <button class="yb-btn is-filled">{ic("menu_book")}Continue</button>
    <button class="yb-btn is-tonal">Details</button>
    <button class="yb-btn is-outlined">Check for updates</button>
    <button class="yb-btn is-text">Clear</button>
    <button class="yb-btn is-destructive">{ic("delete")}Remove from library</button>
  </div>
  <div style="display:flex;gap:10px;align-items:center">
    <button class="yb-icon-btn">{ic("more_horiz")}</button>
    <button class="yb-icon-btn is-tonal">{ic("close")}</button>
    <button class="yb-icon-btn">{ic("download")}</button>
  </div>
</div>""")

comp("AppSheetDoneButton", "Actions", 332, """
# AppSheetDoneButton

Use this Done button at the foot of a sheet where choices take effect immediately. Place it after the scrolling body and pass the sheet's dismiss action to `onClick`.

- The filled `AppButton` spans the sheet with `AppLayout.inset` (20) on every side. It keeps the action colours, press feedback and minimum height of 52. The label can grow with text size.
- Tag sorting and What Lists shows use the default Bold label (700). List order passes `fontWeight = null` to inherit ExtraBold (800) from `AppButton`.
- The decorative `AppIcons.Check` follows Done at its natural size (24), with `AppLayout.headingGap` (8) between them. The whole button has one action. Set `enabled = false` to disable it.
- `LoopPrimaryAction` adds depth, uses `appActionWidth()` and ends a Done action with a smaller, lighter check.
""", f"""
<div class="yb yb-ground" style="padding:24px;display:grid;gap:20px">
  <div class="yb-sheet" style="padding:20px">
    <span class="yb-group-label">Tag sorting and What Lists shows</span>
    <button class="yb-btn is-filled" style="margin-top:20px;min-height:52px;padding:10px 19px;font:700 16px/22px var(--font-sans);letter-spacing:-.42px">Done{ic("check", 24)}</button>
  </div>
  <div class="yb-sheet" style="padding:20px">
    <span class="yb-group-label">List order</span>
    <button class="yb-btn is-filled" style="margin-top:20px;min-height:52px;padding:10px 19px;font:800 16px/22px var(--font-sans);letter-spacing:-.42px">Done{ic("check", 24)}</button>
  </div>
</div>""", width=448)

comp("AppChip", "Actions", 180, """
# AppChip

Use [Loop filters](../../../../loop-system/screens/Yabai.html?view=filters&mode=graphite) for filter choices. A value in the editor has a 40-unit minimum height, 10-unit radius, soft fill, 13-unit label and a smaller count. Leave 7 units between choices.

- When selected, replace the count with a check, retain the count in the accessible name and use action ink, a tinted wash and a one-unit inset edge. Applied values outside the editor use a pill with a remove action.
- Group Filter and Sort in one capsule in Library. Keep both actions individually focusable. Use 18-unit icons with a stroke of 1.9 in the 24-unit viewBox.
- Preserve the existing long-press action for values with additional sorting choices.
""", f"""
<div class="yb yb-ground" style="padding:24px;display:flex;gap:8px;flex-wrap:wrap">
  <span class="yb-chip">{ic("filter_list")}Filters</span>
  <span class="yb-chip is-selected">{ic("filter_list")}Filters <span class="yb-count">2</span></span>
  <span class="yb-chip">{ic("tune")}Last read</span>
  <span class="yb-chip">EPUB <span class="yb-count">14</span></span>
  <span class="yb-chip is-selected">CBZ <span class="yb-count">20</span></span>
</div>""")

comp("AppReadPill", "Actions", 260, """
# AppReadPill

The one thing to do on a page, as a pill that floats over the list and stays while it scrolls: on a phone, reading the next issue of a series ([Library home](../LibraryHome/README.md), The page of a series).

- Kit: `AppReadPill(label, onClick, cover)`. 54 tall, round, filled with the theme's ink (`onBackground`) and written on in its paper (`background`), so it is dark in Paper and light in Graphite. High Contrast has a border of 2 as well.
- The issue's cover stands at its start, 28 × 42, then the label, 16 at 700 on one line, then an arrow of 20. 12 before the cover, so its corners stay inside the round end, 22 after the arrow, 12 between. Sizes are `readPill` in tokens.json.
- It stands in the middle, 12 above the dock, and never on the dock or its Search. Where the dock hides on the way down the pill goes down with it and takes its place. The list ends 12 above the pill, so the last row can be read; Back to top and a toast stand above it.
- It rises 30 and fades in after the page has come, and is gone while books are picked. With animations off it is there.
- A cover beside the pill would only repeat the label to TalkBack: the pill is one button with the label as its name.
- One pill to a page. In a window with the rail the action stands in the page's heading instead.
""", f"""
<div class="yb yb-ground" style="padding:28px;display:flex;flex-direction:column;align-items:center;gap:12px;width:360px">
  <div style="height:54px;border-radius:27px;background:var(--on-surface);color:var(--surface);display:flex;align-items:center;gap:12px;padding:0 22px 0 8px;font:700 16px/20px var(--font-sans);box-shadow:0 10px 26px rgba(0,0,0,.28)"><span style="width:28px;height:42px;border-radius:2px;background:#1d4456"></span>Read issue 5<span aria-hidden="true">→</span></div>
  <span class="yb-caption">12 above the dock</span>
</div>""", width=416)

comp("AppTabPill", "Actions", 160, """
# AppTabPill

A tab as a pill: 36 tall, 16 inside, text only until selected, then on `surface-container-high` with `on-surface` text. An optional count follows in Regular at 80%, in tabular figures. Quieter than an `AppChip`, so a row of tabs reads as "which list" and chips under it as "which value".

- Kit: `AppTabPill(label, selected, onClick, count)`; 4 apart in a row that scrolls when it doesn't fit.
- The iPhone's shelf tabs (In progress, Up next, Finished) and See all's, until it has the new Library. Android no longer has them.
- **Segmented**, two or three tabs fill one track (`AppTabTrack`): each takes an equal share while every label fits its share, then a share by the length of its label, and at very large text a line of its own. A label never breaks, and the selected pill always reaches its track's edge inset.
""", f"""
<div class="yb yb-ground" style="padding:24px;display:flex;flex-direction:column;gap:16px;width:520px">
  <div class="yb-tabs"><span class="yb-tab is-selected">In progress <span class="yb-count">7</span></span><span class="yb-tab">Up next <span class="yb-count">3</span></span><span class="yb-tab">Finished <span class="yb-count">4</span></span></div>
  <div style="display:flex;flex-direction:column;gap:8px"><div class="yb-tabs"><span class="yb-tab is-selected">Set in</span><span class="yb-tab">When</span><span class="yb-tab">About</span><span class="yb-tab">Genre</span></div><div class="yb-chip-row"><span class="yb-chip is-selected">Japan <span class="yb-count">96</span></span><span class="yb-chip">Tokyo <span class="yb-count">16</span></span><span class="yb-chip">Kyoto <span class="yb-count">2</span></span></div></div>
</div>""", width=568)

def fitted_switches(view="Days"):
    def track(first, last, selected):
        labels = "".join(
            f'<span style="flex:1;padding:0 3px;height:38px;border-radius:32px;font-weight:{800 if word == selected else 700};'
            + ('background:var(--primary);color:var(--on-primary)' if word == selected else '')
            + f'">{word}</span>' for word in (first, last))
        return f'<div class="yb-seg" style="flex:1;gap:3px;padding:3px;border-radius:32px">{labels}</div>'
    return (f'<div style="display:flex;gap:8px;width:100%">{track("Overview", "Days", view)}'
            f'{track("Month", "Year", "Month")}</div>')


def place_tabs():
    names = ("All", "Grimmory", "Kavita", "BookOrbit", "This device")
    selected = "color:var(--primary);box-shadow:inset 0 -3px var(--primary)"
    return ('<div role="tablist" style="display:flex;gap:8px;white-space:nowrap;overflow-x:auto;'
            'font-weight:700;color:var(--on-surface-variant)">' +
            "".join(f'<span role="tab" aria-selected="{str(name == "Grimmory").lower()}" '
                    f'style="padding:14px 8px;{selected if name == "Grimmory" else ""}">{name}</span>'
                    for name in names) + '</div>')


comp("AppPlaceTabs", "Actions", 120, """
# AppPlaceTabs

One start-aligned, horizontally scrolling line shared by Lists and the Journal. Keep every name whole. Each `AppPlaceTab` in `AppPlaceTab.kt` takes a label, optional count, selected state and click action. `AppPlaceTabs.kt` draws the row. Lists puts a space before a count, including zero. The Journal omits counts because there is no single thing to count.

- Bold words in muted ink. Use action ink and a 3 dp underline for the selected tab.
- Use `AppLayout.headingGap` between tabs and on each side of the text, and `LoopLayout.tabVerticalInset` above and below. Keep at least the minimum touch height.
- Expose a single selection group and a tab role with selection state on each word. TalkBack can announce “Grimmory, tab, selected”.
""", f'<div class="yb yb-ground" style="padding:16px">{place_tabs()}</div>')


comp("AppSegmentedRow", "Actions", 240, """
# AppSegmentedRow

Follow [Loop selections](../../../../loop-system/screens/Yabai.html?view=choicesKit&mode=graphite). Choose the control according to what changes.

- Use view tabs for Books and Comics. Set a 46-unit minimum height, an 18-unit gap and a 3-unit underline on the selected tab.
- For mutually exclusive text settings use a soft track with 3-unit insets and gaps. Each segment has a 38-unit minimum height. Use a tinted selection with an inset edge.
- When two solid text switches share a line, use `AppFittedSegment` in each `AppSegmentedRow`. It keeps the 38-unit touch height, uses 3-unit side padding and fits each short label on one line from 14 down to 10 sp. Give both tracks equal width and leave 8 between them.
- For Auto, Single and Spread use the matching Loop glyphs above 13-unit labels. Use 62-unit tiles with a 14-unit radius and 7-unit gaps. Keep options reachable when text scales.
""", f"""
<div class="yb yb-ground" style="padding:24px;display:flex;flex-direction:column;gap:16px;width:420px">
  {fitted_switches()}
  <div class="yb-seg"><span>Small</span><span class="is-selected">Medium</span><span>Large</span></div>
</div>""", width=468)

comp("AppRangeSlider", "Actions", 560, """
# AppRangeSlider

A range on one track, as on Loop's [Page range](../../../../loop-system/screens/Yabai.html?view=pages&mode=graphite): a 4 tall line, soft where it is out of the range and in the action colour inside it, between two round 24 handles in the action colour with a rim of the ground.

- Kit: `AppRangeSlider(values, onValuesChange, valueRange, onValueChangeFinished)`, `AppHistogram(counts, highlighted)`, `AppSliderScale`, and `LoopNumberField` for a bound you type.
- `AppHistogram` stands on the same width: one bar per step, 92 tall at most, 4 apart, corners 4, each as tall as the square root of its count so a few long books still show beside many short ones. Bars inside the range take the action colour, the rest the soft ground.
- `LoopNumberField` is a label over a 31 number on a thin line, two side by side: Minimum and Maximum. An empty field is no bound ("Any").
- The caller snaps the handles to its stops and applies the range on release (`onValueChangeFinished`), not on every step.
- The Length page of Filters: the four lengths as `LoopFacetButton`s (Short, Medium, Long, Very long, each with its pages), then Minimum and Maximum, the histogram, the slider and its scale, how many books that leaves, and, while some books have no page count, an "Include unknown length" switch saying how many. Stops: 0, 10, 20, 30, 40, 50, 75, 100, 150, 200, 250, 300, 400, 500, 750, 1,000+ (the last has no upper bound).
- What counts as pages is what the book page shows: a comic's or a PDF's page count, an EPUB's printed pages (only Grimmory knows them). A series tile's length is all its issues together, as the Pages sort counts it.
""", f"""
<div class="yb yb-ground" style="padding:24px;width:400px">
  <div class="yb-sheet" style="width:360px;padding:16px 20px;display:flex;flex-direction:column;gap:16px">
    <h2 class="yb-panel-title">Length</h2>
    {facets([("Short", "under 150"), ("Medium", "150–299"), ("Long", "300–499")], ("Medium",))}
    {page_range(8, 11)}
  </div>
</div>""", width=448)

comp("AppSearchField", "Actions", 200, """
# AppSearchField

Follow [List details](../../../../loop-system/screens/Yabai.html?view=inputsKit&mode=graphite). At standard type size a search field has a 46-unit minimum height, a capsule background and a 15-unit label. Inset the glyph by 16 and start the text at 46. Use an inset accent edge on focus.

- Name the search scope. Keep Clear available while the query contains text and preserve keyboard submission. The Library's Search button grows into the field ([AppSearchPanel](../AppSearchPanel/README.md)). Preserve connection state and retry access where present.
- The list name is a separate 18-unit input with a thin baseline. The description uses a multiline field with a radius of 18 and 15-unit insets.
""", f"""
<div class="yb yb-ground" style="padding:24px;display:flex;flex-direction:column;gap:12px;width:480px">
  <div class="yb-search">{ic("search")}<span>Search Kavita</span></div>
  <div class="yb-search" style="color:var(--on-surface)">{ic("search")}<span style="flex:1">lantern</span>{ic("close")}</div>
</div>""", width=528)

comp("AppSearchPanel", "Surfaces", 640, """
# AppSearchPanel · search

Search is a page of the Library and of Lists, not a tab and not a floating panel (the owner, 28 December 2026, for Android and iPhone, phone and tablet). The [working mockups](../../../../loop-system/search/src/search.html) decide how it looks and moves: run `python3 build.py` in `docs/design/loop-system/search/`, then open `search.html`.

- **Where it starts.** In the Library and on a series' page Search is the first button of one joined group, before Filter and Sort. The group is in the row that stays while the list scrolls. Icons on a phone, words where there is room. In Lists the field itself stands at the top and stays there. Journal and Settings have no search.
- **Opening.** The button grows into the field from where it stands, and the list's sheet comes up under it: over the header on a phone, over the books beside the list on a wide tablet, as for a filter ([The sheet alone](../LibraryHome/README.md)). The keyboard comes at once.
- **The field's row** is the whole header: the field, then Cancel in the action colour. No title, no Close. The field names what it looks through: "Search Kavita", "Search Star Courier", "Search lists and books". Clear stands in it while it holds words. The whole field takes the press, its icon and edges too, and the keyboard doesn't correct names.
- **Leaving.** Cancel and Back put the page back as it was: the same place in the list, the same filters and view. A drag on the results puts the keyboard away. Another tab ends the search.
- **The results start at the top**, whatever the page was scrolled to, and the first ones end above the keyboard. Nothing is pinned over the keyboard, and the page and the rail behind it don't move for it.
- **The Library's results**, in this order:
  - **Nothing typed: the books you read last**, as covers under "Recently read", each with its title and how far you are ("71% read"): three to a row on a phone, one row on a tablet, six upright and seven or eight sideways, so that the line under a cover ends above the keyboard. Nothing opened yet: one quiet line saying what search looks in.
  - **Filter by**: the tags, genres and moods the words name, whole names first, as one line of pills that scrolls sideways. A pill holds a small fan of three covers, the name and how many books. It applies that value to All books and ends the search. They were three rows, which left room for one book above the keyboard.
  - **Books**, with the count: up to 50 rows, two columns on a wide tablet. The cover, the title in the book face with the letters you typed marked, then the author and how far you are on one line ("Oona Fitch · 71% read"), and a chevron. A row says why it matched when it isn't the title or a name: the sentence of the description that holds the words, two lines at most, with "In the description"; or, for a tag or genre, one line named as Filters names it ("Set in **Japan**").
  - **Show all 446 in All books**, a quiet row with an arrow after the last book. It leaves the search on All books, as covers, with the filters set aside until the search is cleared, so the page shows the number the row promised. The field with the words then lies at the top of the sheet; pressing it opens the search again.
  - **Pull to return** (31 December 2026). Only after Show all, the [Library grip](../LibraryHome/README.md) can clear both the query and parked picks, retaining a single named library. Undo restores both the search and its parked picks. While typing, keep Cancel and Back; the grip is hidden (2 January 2027).
  - No match: `LoopEmptyMessage` "No matches" with Clear search.
- **What it looks through.** The whole source, whatever the Library's filters hide: a book you own is always found. On a series' page its issues, by title or number; the grid stays until something is typed.
- **Lists' results.** While you search, the title and the row of places and Sort step aside. The folders stay until the first letter. Then "Lists" with the names that match, three columns on a wide tablet, and "Books in your lists", two columns: the book, its author or series, and the lists that hold it. It looks through every list whichever place was open; hidden lists are left out. An issue that an imported order names and the library doesn't have says "Not in your library" and opens that list. Select several, started from a result, picks among the results. A last row, "Search Kavita for “moon”", opens the Library's search with the same words, also under "No matches".
- **One matching, one row.** Both searches ignore case and accents (cafe finds Café, ё reads as е), mark the letters they found, and find words in any order. The rules of a smart list still tell Café from Cafe. A book looks the same in both.
- **No row is highlighted.** The keyboard's search key opens the first one, once the results belong to the words typed.
""", f"""
<div class="yb yb-ground" style="padding:24px;width:460px">
  <div style="display:flex;align-items:center;gap:14px"><div class="yb-search" style="flex:1;color:var(--on-surface);box-shadow:inset 0 0 0 2px var(--primary)">{ic("search")}<span style="flex:1">war</span>{ic("close", 20)}</div><b style="color:var(--primary)">Cancel</b></div>
  <div style="padding:18px 0 0"><h3 class="yb-sheet-label">Filter by</h3><div style="display:flex;gap:8px;margin-top:10px;overflow:hidden"><span class="yb-facet">{jackets([4, 1, 6], 18, 3)}War<small>183</small></span><span class="yb-facet">{jackets([3, 2, 0], 18, 3)}World War II<small>65</small></span></div></div>
  <div style="padding:18px 0 4px"><span class="yb-sheet-label">Books</span> <span class="yb-supporting">446</span></div>
  <div>{search_hit(0, "A Drink Before the War", "Dennis Lehane · 71% read")}<div class="yb-divider" style="margin:0"></div>{search_hit(3, "A Rumor of War", "Philip Caputo · Finished")}<div class="yb-divider" style="margin:0"></div>{search_hit(4, "Civil War", "Peter Ackroyd")}</div>
  <div style="display:flex;align-items:center;height:52px;font:700 15px/20px var(--font-sans);color:var(--primary)"><span style="flex:1">Show all 446 in All books</span>{ic("arrow_forward", 20)}</div>
</div>""", width=508)

# ---------------------------------------------------------------- Feedback
comp("AppEmptyState", "Feedback", 360, """
# AppEmptyState

An empty or failed place: an illustration or icon, a 28 SemiBold title, a 14/20 line, up to two actions 12 apart. `inset-dialog` 24 at the sides, 40 above and below.

- Kit: `AppEmptyState`. Every empty state uses it (an empty source, no downloads, no matches, a reader error).
- "No matches" inside a filter facet or a list dialog is a short `AppEmptyState` too, not local text.
""", f"""
<div class="yb yb-ground" style="width:420px">
  <div class="yb-empty"><span style="color:var(--on-surface-variant)">{ic("download_done", 56)}</span><h2 class="yb-empty-title">Nothing downloaded</h2><p class="yb-empty-body">Downloaded books open without the server. Use Download on a book's page, or long-press covers to pick several.</p></div>
</div>""", width=468)

comp("AppStatusPill", "Feedback", 160, """
# AppStatusPill

A source's or a queue's state as a dot and a word, with no container: an 8 dot, 8 before the label in 14 Medium. Good is the dot in `primary` with `on-surface` text; neutral (Checking, Offline, Waiting, Not connected) a ring in `outline` (1.5 wide) with `on-surface-variant` text, because in some themes (Blueprint) `outline` is close to `primary` and a filled dot would read as good; a problem the dot and the text in `error`. 28 tall, so it lines up with the controls beside it. Where the whole word has no room only the dot shows, never half a word; the spoken description stays.

- Kit: `AppStatusPill(label, tone)` with `AppStatusTone.Good`, `Neutral` or `Problem`; the kit picks the colours.
- The source page (at the end of its Server row) and the sync page use it. The hub's server rows use the same dot in front of their line, through `AppSettingsRow(supportingTone)`, not a pill of their own.
""", f"""
<div class="yb yb-ground" style="padding:24px;display:flex;gap:10px;flex-wrap:wrap">
  <span class="yb-pill is-good">Connected</span>
  <span class="yb-pill">Checking</span>
  <span class="yb-pill is-bad">Sign-in needed</span>
</div>""")

comp("AppProgressBar", "Feedback", 160, """
# AppProgressBar

[Loop Downloads](../../../../loop-system/screens/Yabai.html?view=downloads&mode=graphite) uses a four-unit meter. Use the action colour over the line colour. Clamp determinate values to the available range. Keep unknown progress indeterminate. Announce progress and respect reduced motion.

- In the Library grid the three-unit track beneath a jacket shows reading progress. Use the primary colour over surfaceContainerHigh. Do not mix transfer progress into this track.
- The iPhone's Continue reading card has its own six-unit track and position marker, until it has the new Library.
""", f"""
<div class="yb yb-ground" style="padding:24px;display:flex;flex-direction:column;gap:14px;width:420px">
  <div class="yb-progress"><i style="width:4%"></i></div>
  <div class="yb-progress"><i style="width:58%"></i></div>
  <div class="yb-progress"><i style="width:96%"></i></div>
  <div style="display:flex;flex-direction:column;gap:6px;max-width:320px;margin-top:6px"><span class="yb-supporting">Reading history · 12 of 80 books</span><div class="yb-progress"><i style="width:30%"></i></div></div>
</div>""", width=468)

# ---------------------------------------------------------------- Foundations
def timeline_row(label, count, kind=""):
    cls = "yb-timeline-row" + (f" is-{kind}" if kind else "")
    return f'<div class="{cls}"><span class="yb-rail"><span class="yb-dot"></span></span><span>{label}</span><span class="yb-count">{count}</span></div>'


comp("AppCheckRow", "Selection", 480, """
# AppCheckRow

One value of a list you can pick several of: its covers, its name, how many books it has, and a round check at the end. Follow Loop's [long section](../../../../loop-system/screens/Yabai.html?view=filter&mode=graphite) and its [selections](../../../../loop-system/screens/Yabai.html?view=choicesKit&mode=graphite). The whole row is one toggle, and TalkBack hears whether it is on.

- Kit: `AppCheckRow(label, checked, onClick, supporting, share, indent, enabled, found, jackets)`; sizes in `AppCheckRowDefaults`.
- At least 60 tall; the name 16 Bold, two lines at most, in the action colour once picked. The count is 13 `on-surface-variant` before the check. The check is a 24 circle with a 1.5 outline when empty (`emptyRing`: 3:1 on every ground) and an action fill with a 2.7 stroke when picked.
- `jackets` shows the value's own books with `LoopJackets`, 26 wide, three places wide in every row so the names line up. A picked row gets a ring around its covers.
- `share` (0 to 1) lays a soft bar behind the row: how big the value is next to the biggest one in its list. `indent` sets a city 26 in under its country, 52 tall.
- `found` marks the letters a search was after in the action colour.
- A choice that would leave nothing keeps its place at 38% (`AppChoiceDefaults.unavailableAlpha`) and can't be ticked. A ticked one always can be unticked.
""", f"""
<div class="yb yb-ground" style="padding:20px;display:flex;flex-direction:column;max-width:420px">
  <h3 class="yb-sheet-label" style="margin-bottom:6px">Author</h3>
  {check_row("Oona Fitch", "12", art=[0, 4, 6])}{check_row("Илья Горский", "9", checked=True, art=[1, 3, 2])}{check_row("Hana Moriya", "3", art=[7])}
  <h3 class="yb-sheet-label" style="margin:14px 0 6px">Set in</h3>
  {check_row("Russia", "402", checked=True, share=1)}{check_row("Moscow", "120", share=0.3, indented=True)}{check_row("England", "288", share=0.72)}
</div>""")


def tone_field(tones):
    """LoopCoverField: deep to night, with the glow falling in from the top end."""
    deep, glow, night = tones
    return (f"background:radial-gradient(ellipse 90% 52% at 82% 4%,{glow},transparent),"
            f"radial-gradient(ellipse 80% 44% at 4% 40%,color-mix(in srgb,{deep} 60%,{glow}),transparent),linear-gradient({deep},{night})")


def piled(i, x, scale, shade, z):
    return (f'<span style="position:absolute;left:50%;top:0;width:120px;margin-left:-60px;z-index:{z};'
            f'transform:translateX({x * 120:.0f}px) scale({scale});border-radius:3px 6px 6px 3px;overflow:hidden;'
            f'box-shadow:0 2px 5px rgb(0 0 0/.3),0 16px 20px -6px rgb(0 0 0/.5)">{cover(i, 120, 11)}'
            f'<i style="position:absolute;inset:0;background:rgb(10 8 16/{shade})"></i></span>')


def pile(tones, title, author, covers):
    return (f'<div style="{tone_field(tones)};color:#fff;border-radius:20px;overflow:hidden;padding:32px 0 24px;text-align:center">'
            f'<div style="position:relative;height:180px;margin-bottom:24px">{"".join(piled(*c) for c in covers)}</div>'
            f'<b style="font:800 21px/28px var(--font-sans);letter-spacing:-1px">{title}</b>'
            f'<div style="font:650 14px/20px var(--font-sans);opacity:.86">{author}</div></div>')


# The tones the kit makes of a cover (LoopCoverTones.json): deep, glow, night.
TONES = {
    "Violet": ("#301e51", "#6f28a3", "#100f32"),
    "Green": ("#1e5142", "#1b6e68", "#0f321c"),
    "Copper": ("#6b3e14", "#865d12", "#2f170d"),
    "Sage": ("#2f4b24", "#2f732a", "#242e13"),
    "Slate blue": ("#22364d", "#324a99", "#12292f"),
    "No colour": ("#30343f", "#596172", "#191c24"),
}
HALFWAY = tuple(f"color-mix(in srgb,{one},{other})" for one, other in zip(TONES["Violet"], TONES["Green"]))
TONE_TILES = "".join(
    f'<div style="{tone_field(tones)};color:#fff;height:84px;border-radius:8px;display:grid;place-items:end start;padding:10px;'
    f'font:700 13px/18px var(--font-sans)">{name}</div>' for name, tones in TONES.items())

comp("AppCoverPile", "Covers", 900, """
# AppCoverPile

The books you are reading as covers lying on each other, the one in front on a ground of its own colour. Loop's scene is the Library's upper part in the [motion prototype](../../../../loop-system/motion/index.html?idea=over). It takes the place of the reading card in the Library, and Lists will use it too. It knows nothing about books: it draws covers around one position.

- Kit: `AppCoverPile(state, coverSize, gathered, shape, cover)` on `LoopCoverField(state, tones)`, with `rememberAppCoverPileState(count)`. The touches (`appCoverPileSwipe`) and what TalkBack reads (`appCoverPileSemantics`) are modifiers of their own, so a header under a scrolling list can take them somewhere else.
- On the iPhone the pieces have the same names in `YabaiUI`. `AppCoverPile(state:count:…)` takes the number of books itself, so a list that just got shorter is never asked for a book it no longer has. The touches are `appCoverPileSwipe`, what VoiceOver reads is `appCoverPileAccessibility`.
- **Preview behind the Library handle** (31 December 2026). Keep the scoped pile at its open size and current position behind the moving sheet. The sheet owns the gesture and keeps its halfway cue inside its edge, clear of the pile’s words and progress. Until release, keep the pile out of touch and accessibility navigation. See [Pull to return](../LibraryHome/README.md).
- **At rest** the cover in front is whole. Its neighbours lie 60% of a cover aside at 80% of the size and 30% darker, the next two 82% aside at 67% and 52% darker. Never more than five. A cover has a light edge (white, 18%) and a soft shadow that is weaker behind.
- **From three books on it goes round.** Two lie side by side and give way a little at the ends. One lies alone and doesn't swipe.
- **A swipe** keeps the cover in front under the finger, one to one, all the way. For that the pile opens within the first half cover: the covers stand clear of each other, 102% of a cover from one to the next, and lie back together on the book it ends at. A slow drag ends at the nearest book. A flick (250 a second) brings the next one at any distance, and a throw faster than 800 runs through several: the way its speed takes it in a third of a second, six books at most and none twice. Swipes one after another add up. The movement goes on with the finger's speed and never swings past its book. The values are `coverPile` in tokens.json.
- **Each book that a swipe brings to the front is a light tick** in the hand. Taps, keys, TalkBack and VoiceOver turn the pile without one.
- **A cover that opens** ([AppBookFilm](../AppBookFilm/README.md)) leaves its place in the pile empty until it is back: `isAway` hides it with its shadow and edge.
- **A finger takes a moving pile where it is**, as open as it is. Until the finger's direction is clear the pile goes on by itself. A tap on a pile that is still on its way opens nothing.
- **A thumb's arc still turns the pile.** Only a steep drag, less than 6 across for 10 up or down, scrolls the page.
- From right to left the next book lies on the left. With animations off in Android's settings nothing travels: the book changes when the finger lets go. With Reduce Motion on the iPhone the covers fade out (90 ms) and the new ones in (210 ms), and the ground goes from one colour to the other over both.
- **The ground** (`loopCoverTones`) is three tones of the cover's leading colour: `deep` at the top, `night` at the bottom, and `glow` falling in from the top end. The values are `coverTones` in tokens.json. Deep and night go darker until white has a contrast of 8, glow until 5.8, for every hue. The next book's ground comes in evenly over the whole swipe.
  - The leading colour is the cover's, not its smallest vivid spot: the two main colours count by their size, vivid ones count more, neighbouring hues count together. Paper and near black are no colours. Two orange berries leave a green book green; a large coral sun does lead on a navy one.
  - A quiet cover (sage, fog, slate blue) gets a quieter ground of its hue. A cover without colour, and one not read yet, gets a neutral slate. Yellow and orange go towards copper, or they turn into mud.
- **Text on it** is white in every theme, 86% for the second line (`coverInk`, `coverSecondInk`). The status bar's icons are light.
- **High Contrast:** no colour, no shade and no shadow. The ground is the plain raised surface and each cover has a 1 outline in the ink.
- **TalkBack and VoiceOver** have one adjustable element, "Neon Ronin, 1 of 8", and a swipe up or down brings the next book. The covers say nothing themselves.
- **A stack of issues** is another thing: `comicPile` lays a series' next two issues under its cover, 20% and 40% darker, 7 aside and 10 down each from Large covers on, 4 and 4 below that. Until the pictures are there it draws the cover itself, 35% and 55% darker, in the same places.
""", f"""
<div class="yb yb-ground" style="padding:20px;display:flex;flex-direction:column;gap:20px;max-width:390px">
  {pile(TONES["Violet"], "Glass Meridian", "J. R. Okafor", [(3, -.82, .67, .52, 1), (0, .82, .67, .52, 1), (1, -.6, .8, .3, 2), (6, .6, .8, .3, 2), (4, 0, 1, 0, 3)])}
  {pile(HALFWAY, "The Salt Orchard", "Ines Marlow", [(1, -1.53, .735, .41, 1), (0, 1.53, .735, .41, 1), (4, -.51, .9, .15, 2), (6, .51, .9, .15, 3)])}
  <div style="display:grid;grid-template-columns:repeat(3,1fr);gap:8px">{TONE_TILES}</div>
</div>""")


def film(step, words):
    """One moment of AppBookFilm: the cover's angle, the leaves' angles, how far the page has grown."""
    board, leaves, grown = step
    w, h = 96 + 74 * grown, 144 + 111 * grown
    side = f"position:absolute;inset:0;transform-origin:0 50%;border-radius:{0 if grown else 3}px;backface-visibility:hidden"
    lines = "".join(f'<i style="display:block;height:2px;margin-top:{6 + 5 * grown:.0f}px;width:{62 if n % 6 == 5 else 100}%;background:#6b655a;opacity:.6"></i>' for n in range(12))
    turned = "".join(f'<span style="{side};transform:rotateY(-{a}deg);background:linear-gradient(90deg,#d8cfbd,#f7f2e8 60%)"></span>'
                     f'<span style="{side};transform:rotateY({180 - a}deg);transform-origin:0 50%;background:linear-gradient(270deg,#d8cfbd,#f7f2e8 60%);scale:-1 1"></span>'
                     for a in reversed(leaves))
    jacket = f'<span style="{side};transform:rotateY(-{board}deg)">{cover(4, 96, 10)}</span>' if board < 90 else ""
    return (f'<figure style="margin:0"><div style="{tone_field(TONES["Violet"])};height:290px;border-radius:18px;display:grid;place-items:center;overflow:hidden">'
            f'<div style="position:relative;width:{w:.0f}px;height:{h:.0f}px;transform:perspective(900px) rotateY({0 if grown else 12}deg);transform-style:preserve-3d">'
            f'<span style="position:absolute;inset:0;background:linear-gradient(90deg,#d8cfbd,#f7f2e8 40%);box-shadow:0 20px 40px rgb(0 0 0/.5);padding:14% 10%">{lines}</span>{turned}{jacket}</div></div>'
            f'<figcaption class="yb-supporting" style="margin-top:6px">{words}</figcaption></figure>')


comp("AppBookFilm", "Covers", 760, """
# AppBookFilm

A book opens out of the cover you touched and closes back into it. Loop's scene is "The book opens" in the [motion prototype](../../../../loop-system/motion/index.html?idea=open). Android has it since December 2026; the iPhone follows. It is on trial: `BookFilmEnabled` switches it off, and then every book opens with the fade it had before.

- Kit: `AppBookPlaces` knows the covers on the screen (`Modifier` of `rememberBookJacket` in the Library), `AppBookFilm` is one opening or closing, `AppBookFilmStage` draws it around the reader. `AppScreenHost` runs it in place of its fade.
- **Four parts that overlap.** The cover rises from its place to the middle; the cover board turns round its spine; the title page and two leaves follow; the right-hand page grows until it is the reader. 0.9 seconds to open, 0.6 to close.
- **The page is the reader itself,** drawn small and turned, not a picture of it. So it shows the first page as soon as there is one. Until then the page is blank paper in the reader's own colour. The film runs beside the loading and never holds it up.
- **Paper is drawn:** the title and author on the first leaf, grey lines on the second, nothing on the third. No bitmaps besides the cover. On a black page the leaves are a little lighter than the page, because a shadow can't be seen on black.
- **Two pages side by side** grow into a real spread: the left page's words come in as it gets to its place.
- **A comic and a PDF have no spine.** The cover turns once and the page grows. On the first page nothing turns, because the cover is that page: it dissolves while it grows, in 0.7 of the time.
- **A book read from right to left** opens from the other side. It goes by the direction set in the reader.
- **Back** closes the book into the cover it came from. The shelf may have sorted itself meanwhile, then it goes to where the cover is now; if the cover is gone, it fades in 0.2 seconds.
- **It can be turned round at any moment.** Back while it opens closes it, a tap on a closing book opens it again, a swipe back moves it with the finger. A change of direction is eased, never a jump. A tap beside a closing book does nothing.
- **The cover leaves its place empty** while it is in the air, with its shadow, and the page behind gets darker by 60%.
- The reader's bars come when the page has arrived, not on the way.
- **No film,** but the plain fade: High Contrast, animations off, and an opening without a cover on the screen (a link, Recents, a notification).
- **TalkBack** reads nothing of the film; the reader is there as soon as it was before.

The numbers are `bookFilm` in tokens.json.
""", f"""
<div class="yb yb-ground" style="padding:20px;display:grid;grid-template-columns:repeat(2,1fr);gap:16px;max-width:460px">
  {film((14, [], 0), "The cover rises")}
  {film((62, [], 0), "The board turns round its spine")}
  {film((179, [150, 62], 0), "Title page and leaves follow")}
  {film((179, [], 1), "The page grows and is the reader")}
</div>""")


def folder(name, line, indices, tones, height=196, pitch=None, icon=None, style="", width=None):
    """An AppListFolder: the colour of the first book, name and line, three covers fanned out. [pitch] is what shows under the next one."""
    ink = "color:var(--on-surface)" if tones is None else "color:#fff"
    ground = "background:var(--surface-container)" if tones is None else tone_field(TONES[tones])
    fan = "".join(
        f'<span style="position:absolute;right:{18 + 24 * i}px;top:{20 + 9 * i}px;width:76px">'
        + (cover(indices[i], 76, 9) if i < len(indices) else '<i style="display:block;aspect-ratio:2/3;border-radius:5px;background:var(--surface-container);box-shadow:inset 0 0 0 1px var(--outline-variant)"></i>')
        + (f'<i style="position:absolute;inset:0;border-radius:5px;background:rgb(0 0 0/{.14 * i})"></i>' if indices else "") + "</span>"
        for i in (2, 1, 0))
    mark = f'<span style="display:inline-flex;vertical-align:-2px;margin-right:5px">{ic(icon, 14)}</span>' if icon else ""
    shown = f"margin-bottom:{pitch - height}px;" if pitch else ""
    size = f"width:{width}px;" if width else ""
    return (f'<div style="position:relative;height:{height}px;{size}{shown}{ground};{ink};border-radius:26px;overflow:hidden;'
            f'box-shadow:0 -10px 22px -10px rgb(0 0 0/.55),inset 0 1px 0 rgb(255 255 255/.24);{style}">{fan}'
            f'<div style="position:absolute;left:20px;top:19px;right:154px"><b style="display:block;font:800 {20 if height == 236 else 22}px/1.1 var(--font-sans);letter-spacing:-1.1px">{name}</b>'
            f'<span style="display:block;margin-top:6px;font:640 13px/17px var(--font-sans);opacity:.86">{mark}{line}</span></div></div>')


def drawer(folders, pitch=112):
    """Folders lying over each other; the last one shows whole."""
    return "".join(folder(*f[:4], pitch=None if n == len(folders) - 1 else pitch, icon=f[4] if len(f) > 4 else None) for n, f in enumerate(folders))


comp("AppListFolder", "Lists", 900, """
# AppListFolder

A list as a folder in a drawer. Loop's scene is Lists in the [motion prototype](../../../../loop-system/motion/index.html?idea=lists). Android has it since December 2026; the iPhone follows.

- Kit: `AppListFolder(words, tones, covers, onClick, size, places, dim, cover)`; `AppListFolderWords` holds the name, one line and small marks, `loopCoverTones` of the list's first book gives the colour. `AppFolderPlaces` tells a page that grows out of the folder where its name and covers are.
- **Size.** 196 high and 112 apart on a phone, 236 and 132 in a tablet's columns (`AppListFolderDefaults.phone()` and `.tablet()`), corner 26, a light upper edge, a shadow that falls up on the folder behind. Larger text gets up to 64 more of both.
- **Words.** The name 20 from the start and 19 from the top, 22 ExtraBold (20 on a tablet), two lines at most. Under it one line of 13: how much is in it or how far you are, then where it lives or what it is: "5 books · Your lists", "9 of 22 read · Kavita", "13 titles · Fills itself". A list with a series in it counts titles, because a series isn't a book. `keep` stands before the line of a pinned list, `tune` before one that fills itself.
- **Covers.** The first three books, 76 wide, 18 from the end and 20 from the top, each 24 further in, 9 lower and 14% darker than the one before it. They load in the small size and only for folders near the screen. A press lifts them by 7.
- **An empty list** is calm: the plain raised surface, "Empty", and the outlines of three books.
- **In a drawer** (`AppFolderDrawerMetrics`) folders slide over each other as their column scrolls. Leave 8 of each covered edge in view, up to four edges. Each covered folder sinks back by 3.4% and gets darker. In every column build only the folders near the screen, even for hundreds of lists.
- The Journal's cards follow the same rule with heights of their own (`AppCardPile`).
- **The end.** Each [tablet column](../../layout.md#columns-on-a-tablet) piles and stops on its own. Only the next section in that column can push the pile away. Give each drawer its own bottom clearance so its last folder can come to the front, as on a phone. A column that fits stays still. A tall folder can scroll to its bottom before the next covers it.
- **Place.** Remember the leading folder by identity and its offset in each column. Open a folder from its current position in that column.
- **High Contrast:** no colour and no shadow, an outline in the ink. A focused folder has an outline of 2.
- **TalkBack** reads a folder as one button: "Winter evenings, Pinned, 1 of 9 read · Your lists". A long press, "More for this list", opens its menu.
- With animations off nothing sinks or slides; the folders still lie over each other.
""", f"""
<div class="yb yb-ground" style="padding:24px;max-width:414px">
  {drawer([("Saga in order", "22 issues · Kavita", [4, 1, 3], "Copper", "keep"), ("Want to read", "1 of 5 read · Your lists", [1, 6, 0], "Slate blue"),
           ("Winter evenings", "9 books · Your lists", [3, 2, 5], "Violet"), ("Later", "Empty · Your lists", [], None),
           ("Finished", "13 titles · Fills itself", [6, 4, 2], "Green", "tune")])}
</div>""")


comp("LoopJackets", "Selection", 420, """
# LoopJackets

Books as a small group of covers that overlap, so a choice can be told by what is in it. The Library's [pile](../AppCoverPile/README.md) and Loop's [Filters](../../../../loop-system/screens/Yabai.html?view=filters&mode=graphite) share the idea: the covers are the interface.

- Kit: `LoopJackets(count, width, slots, picked, cover)`; `LoopJacketChoice` for a grid of values, `LoopJacketRow` for a way on. Widths in `LoopJacketDefaults`: 22 in a header and a grid, 26 in a list, 31 in search results.
- The first cover is whole and in front; each next one shows a strip of 44% of the width at its side. Covers are 2:3 with corners of 3. `slots` keeps the room of a full group, so names line up and nothing moves when covers arrive. No book: one soft empty cover.
- Picked, the group gets a 2 ring in the action colour, 2 away from it.
- **`LoopJacketChoice`**: two covers, the name in 14 Bold and the count in 13 at the end, at least 50 tall, two to a row (one at large text). Picked, the count becomes a check and the name takes the action colour.
- **`LoopJacketRow`**: three covers, the name in 16 Bold, a line under it ("Genre · 38 books") and a diagonal arrow: it leaves the list you are in. At least 62 tall.
- They only illustrate: the name beside them is what TalkBack reads. Which books a value shows is worked out once per library, away from the main thread, and never blocks a sheet from opening. A cover the Library has not shown yet is fetched when its group comes into view.
""", f"""
<div class="yb yb-ground" style="padding:20px;display:flex;flex-direction:column;gap:14px;max-width:420px">
  <div style="display:flex;align-items:center;gap:12px"><h2 class="yb-panel-title">Filters</h2>{jackets([0, 3, 4], 22)}</div>
  <h3 class="yb-sheet-label">Genre</h3>
  <div class="yb-jacket-grid">{jacket_choice("Fantasy", 38, [5, 0])}{jacket_choice("Historical fiction", 24, [1, 6], picked=True)}{jacket_choice("Mystery", 17, [4, 3])}{jacket_choice("Essays", 6, [2, 7])}</div>
  <h3 class="yb-sheet-label">Filter by</h3>
  <div>{jacket_row("Fantasy", "Genre · 38 books", [5, 0, 4])}{jacket_row("Lisbon", "Set in · 4 books", [3, 6, 2])}</div>
</div>""")


comp("LoopFacetButton", "Selection", 220, """
# LoopFacetButton

A value of a short list you can pick several of: a library, a format, a mood. Loop's chips under Library and Format in [Filters](../../../../loop-system/screens/Yabai.html?view=filters&mode=graphite).

- Kit: `LoopFacetButton(label, selected, count, onToggle, enabled)`. In a wrapping row, 7 apart.
- The chip is at least 40 tall with corners of 10 and 12 at the sides, on the soft ground without an edge; the row that answers a tap is 48. The name is 14 Bold, the count 13 `on-surface-variant` after it.
- Picked: the wash with an edge in the action colour, and a 15 check in the count's place, so a row changes no more than it has to.
- A value that would leave nothing keeps its place at 38%. Up to six values stand open; a longer list opens its own page.
""", f"""
<div class="yb yb-ground" style="padding:20px;display:flex;flex-direction:column;gap:12px;max-width:420px">
  <h3 class="yb-sheet-label">Library</h3>{facets([("Books", "1,102"), ("Comics", "214"), ("Manga", "118")], ("Comics",))}
  <h3 class="yb-sheet-label">Format</h3>{facets([("EPUB", "1,310"), ("CBZ", "332"), ("PDF", "61")])}
</div>""")


comp("LoopEmptyMessage", "Feedback", 260, """
# LoopEmptyMessage

Nothing to list, on a page or in a sheet: what is missing, one plain sentence of what to try, and the one step that brings the books back. Loop's scene is [no matches](../../../../loop-system/screens/Yabai.html?view=none&mode=graphite).

- Kit: `LoopEmptyMessage(title, body, action)`. The title 29 on 34 ExtraBold, the sentence 15 on 23 `on-surface-variant`, 370 wide at most, centred, `heading-gap` 8 apart.
- The title says it in a few words ("No matches", "No books match"), the sentence what to try, and the button names the step ("Clear search", "Clear filters"). The words you typed stay in the field above it.
- The step is the full button with an arrow, as in Loop. Inside a sheet whose foot already holds the main action (Filters) it is the quiet one, so there is one main button at a time.
- TalkBack announces the title when it appears. For a place that has nothing yet, with an illustration or two actions, use `AppEmptyState`.
""", f"""
<div class="yb yb-ground" style="padding:40px 24px;width:420px;display:flex;flex-direction:column;align-items:center;gap:8px;text-align:center">
  <h2 style="margin:0;font:800 29px/34px var(--font-sans);letter-spacing:-1.9px">No matches</h2>
  <p style="margin:0;font:570 15px/23px var(--font-sans);color:var(--on-surface-variant)">Check the spelling, or try a title, an author or a series.</p>
  <button class="yb-btn is-filled" style="width:100%;margin-top:8px">Clear search<span data-icon="arrow_forward"></span></button>
</div>""", width=468)

def heat_grid(ink="var(--primary)"):
    rows = []
    for day, label in enumerate("MTWTFSS"):
        cells = []
        for hour in range(24):
            weight = {(5, 22): .8, (5, 23): 1, (6, 0): .75, (6, 1): .3}.get((day, hour), 0)
            if 17 <= hour < 22 and (day + hour) % 3:
                weight = (hour - 16) / 12
            alpha = .36 + .64 * weight if weight else .06
            cells.append(f'<i style="aspect-ratio:1;border-radius:3px;background:{ink};opacity:{alpha:.3f}"></i>')
        rows.append(f'<div style="display:grid;grid-template-columns:16px repeat(24,1fr);align-items:center;gap:2px">'
                    f'<b style="opacity:.82">{label}</b>{"".join(cells)}</div>')
    axis = "".join(f"<span>{h:02d}</span>" for h in range(0, 25, 6))
    return (f'<div style="display:grid;gap:2px;font:600 11px/16px var(--font-sans)">{"".join(rows)}'
            f'<div style="margin:6px 0 0 18px;display:flex;justify-content:space-between;opacity:.82">{axis}</div></div>')


comp("AppHeatGrid", "Data", 260, """
# AppHeatGrid

Compare the same columns across several rows. [Your rhythm](../JournalScreen/README.md) uses seven weekdays and 24 hours.

- Pass `AppHeatGrid(rows, axisLabels)`. Each `AppHeatGridRow` has a short label, a weight from 0 to 1 per column and a full spoken description. Use the same scale for all rows.
- A 16 sp label column grows with text. Leave 2 dp between cells and rows. Cells are squares with a 3 dp radius, centred beside the label. Row labels and axis use the muted small label style.
- Use the local action colour. Empty cells stay visible at 6% opacity. Positive weights rise linearly from 36% to 100%, or from 60% to 100% in High Contrast.
- Place equally spaced axis labels 8 dp below the cells, from the first boundary to the last. For a day use 00, 06, 12, 18, 24.
- TalkBack reads one description per row. Include the full label and the values it represents. The visible initials and axis are silent.
""", f"""
<div class="yb yb-ground" style="padding:20px;max-width:480px">{heat_grid()}</div>""")


comp("AppTimeline", "Selection", 480, """
# AppTimeline

Time as one line down the start: a dot per pile (a century or a decade) in time order, and the named periods (Russian Revolution, World War II, Cold War) placed where they fall, smaller and in italics.

- Kit: `AppTimeline(entries, onToggle)` with `AppTimelineEntry(label, count, selected, period)`.
- Rows 48 tall; a 2 line in `outline-variant` in a 20 wide rail. It stops short of each dot, so it needs no colour of the ground it stands on. A pile's dot is 10, a period's 8, a picked one 14 in the action colour. The label is 16 Bold (a period 14 italic `on-surface-variant`), the count 13 at the end.
- Filters › When opens it on its own page. A whole century with no pile of its own (20th century) is a stop just before its first decade; a period with no known years goes after the piles.
""", f"""
<div class="yb yb-ground" style="padding:20px;display:flex;flex-direction:column;max-width:420px">
  <h3 class="yb-sheet-label" style="margin-bottom:8px">When</h3>
  <div class="yb-timeline">{timeline_row("1800s", 198)}{timeline_row("1910s", 88)}{timeline_row("Russian Revolution", 31, "period")}{timeline_row("1940s", 140, "selected")}{timeline_row("World War II", 40, "period")}{timeline_row("1960s", 40)}{timeline_row("Future", 88)}</div>
</div>""")

HIGHLIGHT_NAMES = ("Yellow", "Blue", "Green", "Pink")
HIGHLIGHT_PAGES = [line.split() for line in """Paper FAF7F0 1E1C19 FFBD00 2999FF 32BC60 FF609E
Sepia F2E6CC 3B2E1C FFBF00 1889ED 1FA353 F35492
Grey D8D8D4 212121 FFB900 178AFA 1EB859 FF5496
Dusk 24272C D7D4CC EDB327 339DF6 40BD67 F0659E
Black 000000 C9C6BF FFD66E 8FD6FF 9FE6A0 FFABCE""".splitlines()]
HIGHLIGHT_DOTS = HIGHLIGHT_PAGES[-1][3:]


def highlight_page(name, page, ink, *tints):
    samples = "".join(
        f'<span style="background:#{tint}4d;padding:2px 4px">{label}</span>'
        for label, tint in zip(HIGHLIGHT_NAMES, tints))
    return (f'<div style="background:#{page};color:#{ink};display:flex;align-items:center;gap:8px;padding:12px">'
            f'<b style="width:54px">{name}</b>{samples}</div>')


comp("AppHighlightColors", "Foundations", 300, """
# AppHighlightColors

Dots and quote bars use the solid colours in the first row. Each page uses the RGB tint in its own row at 30% opacity, applied once by Readium. Keep the page ink. Text contrast stays above 4.5:1 on all twenty combinations.

| Use | Yellow | Blue | Green | Pink |
|---|---|---|---|---|
""" + "\n".join("| " + name + " | " + " | ".join("#" + t for t in tints) + " |"
                 for name, *tints in [("Dots and bars", *HIGHLIGHT_DOTS)] + [(p[0], *p[3:]) for p in HIGHLIGHT_PAGES]),
     '<div class="yb yb-ground" style="padding:12px;font:14px var(--font-sans)">' +
     "".join(highlight_page(*p) for p in HIGHLIGHT_PAGES) + '</div>')


def highlight_dot(label, color):
    ring = "outline:2px solid currentColor;outline-offset:2px" if label == "Blue" else ""
    return (f'<span title="{label}" style="width:48px;height:48px;display:grid;place-items:center">'
            f'<i style="width:28px;height:28px;border-radius:50%;background:#{color};box-shadow:inset 0 0 0 1px #0002;{ring}"></i></span>')


comp("AppColorDots", "Actions", 100, """
# AppColorDots

Choose one colour. Each 28 dp dot sits in a 48 dp target. The selected dot has a 2 dp ring in the content colour with 2 dp clear inside. TalkBack announces each colour as a radio button and reports the selection. See [the palette](../AppHighlightColors/README.md).
""", '<div class="yb yb-ground" style="padding:20px;display:flex;color:var(--on-surface)">' +
     "".join(highlight_dot(*pair) for pair in zip(HIGHLIGHT_NAMES, HIGHLIGHT_DOTS)) + '</div>')

comp("AppHighlightRow", "Lists", 190, """
# AppHighlightRow

A 3 dp bar in the solid highlight colour runs beside the passage. Set the passage in the book face at 17/25, up to four lines. Below it put the optional note with a pencil, then the chapter and date in muted ink. Read the passage, note and metadata as one target. More opens the row menu separately.
""", f"""
<div class="yb yb-ground" style="padding:20px;display:flex;gap:12px;max-width:440px">
  <div style="flex:1">
    <div style="border-inline-start:3px solid #8FD6FF;padding-inline-start:13px;font:17px/25px var(--font-book,serif)">A road is a promise somebody else made, and you keep it with your feet.</div>
    <div style="margin:8px 0 0 16px;font-size:13px">{ic("edit", 14)} The whole book in one line?</div>
    <div style="margin:8px 0 0 16px;color:var(--on-surface-variant);font-size:12px">Chapter 4 · today</div>
  </div>{ic("more_horiz", 22)}
</div>""")

comp("Icons", "Foundations", 520, """
# Icons

Loop's line glyphs, drawn on a 24 box with one rounded 1.75 stroke, through `AppIcons` (Kotlin and Swift). `AppIcons` names what an icon means; `LoopIcons` holds the drawing, generated by `docs/design/loop-system/implementation/native-glyphs.cjs`. Icons take the colour of the text beside them; a row's leading icon is 22 in the action colour. This page still shows the Material Symbols the mocks were drawn with.

- Sources: Kavita `Shelf`, Grimmory `Cloud`, Local `Folder`.
- Chevrons in rows are `NavigateNext` everywhere, 18; `KeyboardArrow*` is for the journal's period arrows and its expand arrow. More is three dots in a row, never stacked.
- A meaning Loop never draws gets a companion glyph in the generator, in the same hand; never use the Material Icons artifacts or SF Symbols.
""", """
<div class="yb yb-ground" id="icons" style="padding:20px;display:grid;grid-template-columns:repeat(auto-fill,minmax(112px,1fr));gap:10px 8px"></div>
""", script="""<script>
(function(){var root=document.getElementById("icons");var Y=window.Yabai;if(!Y)return;Y.icons.forEach(function(n){var d=document.createElement("div");d.style.cssText="display:flex;flex-direction:column;align-items:center;gap:6px;padding:8px 4px;color:var(--on-surface)";d.innerHTML=Y.icon(n,24)+'<span style="font:500 11px/14px var(--font-sans);color:var(--on-surface-variant);text-align:center;word-break:break-word">'+n+'</span>';root.appendChild(d);});})();
</script>""")


STATUS_PATHS = {
    "Not started": "M21 12a9 9 0 1 1-18 0 9 9 0 1 1 18 0",
    "In progress": "M12 6Q8 3 2 5v14q6-2 10 1 4-3 10 1V5q-6-2-10 1v14",
    "On hold": "M8 5v14M16 5v14",
    "Dropped": "M7 7h10v10H7Z",
    "Finished": "M21 12a9 9 0 1 1-9-9q2 0 3.5.7M8 11l4 4 9-10",
}


def status_icon(name, size=20):
    return (f'<svg aria-hidden="true" width="{size}" height="{size}" viewBox="0 0 24 24" fill="none" '
            f'stroke="currentColor" stroke-width="1.75" stroke-linecap="round" stroke-linejoin="round">'
            f'<path d="{STATUS_PATHS[name]}"/></svg>')


def status_sample(name):
    return (f'<div style="display:flex;align-items:center;gap:10px;min-height:48px">{status_icon(name)}{name}'
            + ('<span style="margin-left:auto">✓</span>' if name == "On hold" else '') + '</div>')


comp("ReadingStatusPicker", "Actions", 380, """
# Reading status · Direction B

Chosen 31 December 2026. [Family and Book](../../../../sketches/reading-status/family.html) show the control at both sizes.

- **ReadingStatusGlyph** uses the empty ring for Not started, Book for In progress, Pause for On hold, StopY for Dropped and Finish for Finished. Use the same line drawing in the cover mark, byline, control, choices and filter bands. Keep selection checks separate.
- **ReadingStatusPicker** shows the current value and down arrow. In every menu and sheet row, lead with its glyph at the neighbouring icons' size and inset. For Mixed use Book as the family icon and leave all choices unchecked.
- Open a [LoopMenu](../LoopMenu/README.md) at the control. Each 48-unit row has a leading glyph, name, changed count for a group and a trailing check for the current state. Focus the checked choice when available. Dismiss without changes on Back, Escape or an outside tap. Apply once on selection.
- BookOrbit and Grimmory offer all five states. In progress only resumes books set aside. Hold and Drop preserve the place. Kavita and local files show measured progress and offer only Not started and Finished. Not started resets the place.
- Wait for server acceptance for Hold, Drop and Resume. Keep the old value and show a short error on failure. Set-aside titles leave the pile and its count. Find them in the Library heading menu or Filters.
""", f"""
<div class="yb yb-ground" style="padding:20px;max-width:400px;color:var(--on-surface)">
  <div style="display:flex;align-items:center;gap:12px;min-height:56px">{status_icon('On hold', 22)} Reading status <b style="margin-left:auto">On hold ⌄</b></div>
  <div class="yb-panel" style="padding:8px 14px;max-width:244px;margin-left:auto">{''.join(map(status_sample, STATUS_PATHS))}</div>
</div>""")

print("components written")
