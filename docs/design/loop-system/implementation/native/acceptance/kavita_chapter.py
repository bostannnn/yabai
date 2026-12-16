"""Reproduce the 64-page test chapter without a server or credentials."""
import hashlib
from pathlib import Path
import sys
import zipfile


def write_chapter(destination):
    fixture = Path(__file__).resolve().parents[1] / "fixtures" / "Tidal Atlas.cbz"
    with zipfile.ZipFile(fixture) as src, zipfile.ZipFile(destination, "x") as out:
        pages = sorted(name for name in src.namelist() if name.endswith(".png"))
        if len(pages) != 4:
            raise ValueError("Expected the four-page Tidal Atlas fixture")

        def add(name, data):
            out.writestr(zipfile.ZipInfo(name, (2026, 12, 16, 17, 56, 32)), data)

        for i in range(64):
            add(f"page-{i+1:03d}.png", src.read(pages[i % len(pages)]))
        add("ComicInfo.xml", '<?xml version="1.0" encoding="utf-8"?><ComicInfo><Series>Tidal Atlas</Series>'
            '<Title>Island Day</Title><Number>1</Number><PageCount>64</PageCount></ComicInfo>')
    return hashlib.sha256(destination.read_bytes()).hexdigest()


if __name__ == "__main__":
    if len(sys.argv) != 2:
        raise SystemExit('Pass a new file path such as "Tidal Atlas #001.cbz"')
    print(write_chapter(Path(sys.argv[1])))
