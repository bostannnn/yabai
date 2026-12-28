#!/usr/bin/env python3
"""Builds the search mockup: one file that opens from disk and in the app's preview pane without a network.

Covers, fonts and the sample library come from Loop (../screens/base); nothing in Loop is changed.
    python3 build.py
"""
import base64, json, re, subprocess, tempfile
from pathlib import Path

here = Path(__file__).resolve().parent
base = here.parent / "screens" / "base"
catalog = json.loads((base / "catalog.json").read_text())

def data(path, mime):
    return f"data:{mime};base64," + base64.b64encode(path.read_bytes()).decode()

covers = {}
with tempfile.TemporaryDirectory() as tmp:
    for book in catalog["books"]:
        small = Path(tmp) / f"{book['id']}.jpg"
        subprocess.run(["sips", "-Z", "420", "-s", "formatOptions", "68", str(base / book["cover"]), "--out", str(small)],
                       check=True, capture_output=True)
        covers[book["id"]] = data(small, "image/jpeg")
books = [{"id": b["id"], "t": b["title"], "a": b["author"], "p": b["percent"], "s": b["status"], "c": b["colours"]["cloth"],
          "g": b["genres"], "m": b["moods"], "k": b["tags"], "pages": b["pages"]} for b in catalog["books"]]
for source in sorted((here / "src").glob("*.html")):
    page = source.read_text()
    page = re.sub(r"/\*FONT (.+?)\*/", lambda m: data(base / "fonts" / m.group(1), "font/ttf"), page)
    page = page.replace("/*COVERS*/{}", json.dumps(covers)).replace("/*BOOKS*/[]", json.dumps(books, ensure_ascii=False))
    (here / source.name).write_text(page)
    print(source.name, round(len(page) / 1024), "KB")
