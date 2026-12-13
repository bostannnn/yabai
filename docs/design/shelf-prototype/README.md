# Shelf prototype

The clickable prototype the Shelf look was chosen from on 2026-12-12 (see `../system/project/shelf.md`). Static
HTML with invented sample data; it is a reference for the look, not a spec. Where it and `shelf.md` disagree,
`shelf.md` wins.

```bash
python3 -I screens.py /tmp/shelf      # writes the pages; the font comes from app/src/main/res/font
python3 -I check.py /tmp/shelf        # links, nesting, sampled contrast
```

Open `a2.html` (journal), `a3.html` (library, lists, book pages, settings), `a4.html` (reader) or `preview.html`
(the phone layouts). The `c*.html` pages are Blocks, the direction that was not chosen; the A / C switch in the
header flips between them.

- `bold.py`: the journal (month, year, a thin month, an empty month). `screens.py`: everything else; it runs
  `bold.py` first. `covers.py`, `icons.py`: the drawn jackets and icons. `*.css`: inlined at build.
- `CODEX_NOTES.md`: the second design pass (gpt-6.3-astra) that produced this version: what felt unfinished in the
  first prototype, what changed, and what to test before release.
