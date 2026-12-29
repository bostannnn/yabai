ICONS = {
    "library": '<rect x="4" y="4" width="4" height="16" rx="1.5"/><rect x="10" y="4" width="4" height="16" rx="1.5"/><path d="M16.5 6.5l3.6 13" stroke-width="4"/>',
    "cloud": '<path d="M7 18h10a4 4 0 0 0 .6-7.96A6 6 0 0 0 6 11.5 3.3 3.3 0 0 0 7 18z"/>',
    "folder": '<path d="M3 7a2 2 0 0 1 2-2h4l2 2h8a2 2 0 0 1 2 2v8a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2z"/>',
    "list": '<path d="M5 7h14M5 12h14M5 17h9"/>',
    "journal": '<path d="M5 20V10M12 20V4M19 20v-7"/>',
    "settings": '<circle cx="12" cy="12" r="3.2"/><path d="M12 3v3M12 18v3M3 12h3M18 12h3M5.6 5.6l2.1 2.1M16.3 16.3l2.1 2.1M18.4 5.6l-2.1 2.1M7.7 16.3l-2.1 2.1"/>',
    "search": '<circle cx="11" cy="11" r="6"/><path d="M16 16l4 4"/>',
    "plus": '<path d="M12 5v14M5 12h14"/>',
    "check": '<path d="M5 12.5l4.5 4.5L19 7.5"/>',
    "download": '<path d="M12 4v11M7 11l5 5 5-5M5 20h14"/>',
    "next": '<path d="M9 6l6 6-6 6"/>',
    "close": '<path d="M6 6l12 12M18 6L6 18"/>',
    "play": '<path d="M8 5.5v13l11-6.5z" fill="currentColor" stroke="none"/>',
    "filter": '<path d="M4 7h16M7 12h10M10 17h4"/>',
    "palette": '<circle cx="12" cy="12" r="8.5"/><circle cx="9" cy="9" r="1" fill="currentColor"/><circle cx="15" cy="9" r="1" fill="currentColor"/><circle cx="8" cy="14" r="1" fill="currentColor"/>',
    "sync": '<path d="M19 8a8 8 0 0 0-14-1M5 16a8 8 0 0 0 14 1M19 4v4h-4M5 20v-4h4"/>',
    "tag": '<path d="M4 4h8l8 8-8 8-8-8z"/><circle cx="8.5" cy="8.5" r="1" fill="currentColor"/>',
    "info": '<circle cx="12" cy="12" r="8.5"/><path d="M12 11v5M12 8v.5"/>',
}


def ic(name, size=24, sw=2):
    return (f'<svg aria-hidden="true" viewBox="0 0 24 24" style="width:{size}px;height:{size}px;flex:none" fill="none" stroke="currentColor" stroke-width="{sw}" stroke-linecap="round" stroke-linejoin="round">{ICONS[name]}</svg>')


ICONS.update({
    'prev': '<path d="m15 6-6 6 6 6"/>',
    'down': '<path d="m6 9 6 6 6-6"/>',
    'arrow': '<path d="M4 12h16m-7-7 7 7-7 7"/>',
    'clock': '<circle cx="12" cy="12" r="9"/><path d="M12 7v5l3 2"/>',
    'calendar': '<rect x="3" y="5" width="18" height="16" rx="3"/><path d="M3 10h18M8 3v4m8-4v4"/>',
    'book': '<path d="M12 6Q8 3 2 5v14q6-2 10 1 4-3 10-1V5q-6-2-10 1v14"/>',
    'bookmark': '<path d="M6 4q0-1 2-1h8q2 0 2 1v17l-6-4-6 4Z"/>',
    'speed': '<path d="M4 18a9 9 0 1 1 16 0ZM12 14l5-6"/>',
    'moon': '<path d="M20 14A9 9 0 0 1 10 3a9 9 0 1 0 10 11Z"/>',
    'phone': '<rect x="5" y="2" width="14" height="20" rx="3"/><path d="M11 18h2"/>',
    'grid': ''.join(f'<rect x="{x}" y="{y}" width="7" height="7" rx="1.5"/>' for x in (3,14) for y in (3,14)),
    'list': '<path d="M9 6h12M9 12h12M9 18h12M3 6h1M3 12h1M3 18h1"/>',
    'settings': '<path d="M3 7h3m5 0h10M3 17h10m5 0h3"/><circle cx="8.5" cy="7" r="2.5"/><circle cx="15.5" cy="17" r="2.5"/>',
})
