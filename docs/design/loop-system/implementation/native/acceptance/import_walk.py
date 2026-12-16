"""Publish reviewed runtime screenshots into the local gallery.

Run from any directory with a capture directory and a unique batch name.
The directory contains android/<scene>.png, ios/<scene>.png, and findings.csv
with Scene,Platform,Finding columns. Only explicitly reviewed rows are imported.
Use --check to validate the batch without writing. Raw filenames alone never
count as verification of a route.
"""
import argparse
import csv
import os
from pathlib import Path
import re
import shutil
import struct
import subprocess
import sys
import tempfile
from primary_images import check_primary_images

HERE = Path(__file__).resolve().parent
REPO = HERE.parents[5]


def read(path):
    with path.open(encoding="utf-8-sig", newline="") as stream:
        return list(csv.DictReader(stream))


def write(path, records):
    with tempfile.NamedTemporaryFile("w", dir=HERE, delete=False, encoding="utf-8", newline="") as stream:
        writer = csv.DictWriter(stream, fieldnames=records[0], lineterminator="\n")
        writer.writeheader()
        writer.writerows(records)
    shutil.copymode(path, stream.name)
    Path(stream.name).replace(path)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("folder", type=Path)
    parser.add_argument("batch")
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    if not re.fullmatch(r"walk[0-9]+", args.batch):
        parser.error("Choose a batch like walk85")
    rows = read(HERE / "review.csv")
    by_scene = {r["Scene"]: r for r in rows}
    extras = read(HERE / "runtime.csv")
    copies = {}
    seen = set()
    for entry in read(args.folder / "findings.csv"):
        key, platform = entry["Scene"], entry["Platform"]
        note = entry["Finding"].strip()
        if key not in by_scene or platform not in ("Android", "iOS") or not note:
            parser.error(f"Missing finding or unknown route {key} {platform}")
        if (key, platform) in seen:
            parser.error(f"Repeated route {key} {platform}")
        seen.add((key, platform))
        row = by_scene[key]
        level = row[platform+" evidence"]
        if level == "N/A":
            parser.error(f"Unavailable on {platform}: {key}")
        source = args.folder / platform.lower() / (key+".png")
        with source.open("rb") as stream:
            header = stream.read(24)
        if not header.startswith(b"\x89PNG\r\n\x1a\n") or len(header) < 24 or min(struct.unpack(">II", header[16:24])) < 320:
            parser.error(f"Expected a full screenshot at {source}")
        subdir, label = ("android", "Android app") if platform == "Android" else ("iphone", "iPhone simulator")
        target = HERE / subdir / f"{args.batch}-{key}.png"
        if target.exists() and target.read_bytes() != source.read_bytes():
            parser.error(f"Use a new batch for changed capture {target}")
        copies[source] = target
        old = row[platform+" image"]
        if old and REPO / old != target:
            path = os.path.relpath(REPO / old, HERE)
            if not any(x["Scene"] == key and x["Platform"] == platform and x["Image"] == path for x in extras):
                extras.append(dict(Scene=key, Platform=platform, Caption="Previous · "+level, Image=path))
        row[platform+" image"] = str(target.relative_to(REPO))
        row[platform+" evidence"] = label
        row[platform+" finding"] = note
    if not copies:
        parser.error("No reviewed captures")
    check_primary_images(rows, REPO, {target: source for source, target in copies.items()})
    print(f"Checked {len(copies)} platform captures across {len({s for s, _ in seen})} scenarios")
    if args.check:
        return
    for source, target in copies.items():
        if not target.exists():
            shutil.copyfile(source, target)
    write(HERE / "runtime.csv", extras)
    write(HERE / "review.csv", rows)
    subprocess.run([sys.executable, "-B", HERE / "refresh.py"], check=True)


if __name__ == "__main__":
    main()
