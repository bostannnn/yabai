#!/usr/bin/env python3
"""Pass through live W12 output. Sample a slow Yabai open on one simulator.

Run the existing W12 command with pipefail, piping combined output through
python3 ios/scripts/watch-reader-open.py SIMULATOR_UDID OUTPUT_DIRECTORY
Use a live, unfiltered log. A saved log cannot diagnose a past stall.
"""
import argparse
from pathlib import Path
import re
import subprocess
import sys
import tempfile
from threading import Timer
from uuid import UUID


def simulator_pid(udid):
    listing = subprocess.check_output(
        ["xcrun", "simctl", "spawn", udid, "launchctl", "list"], text=True, timeout=5)
    matches = re.findall(
        r"^\s*(\d+)\s+\S+\s+UIKitApplication:com\.example\.unifiedreader(?:\[|$)",
        listing, re.MULTILINE)
    if len(matches) != 1:
        raise RuntimeError("no unique running Yabai app on this simulator")
    pid = matches[0]
    executable = subprocess.check_output(
        ["ps", "-p", pid, "-o", "comm="], text=True, timeout=5).strip()
    if not executable.endswith("/Yabai.app/Yabai"):
        raise RuntimeError("unexpected simulator executable")
    return pid


def capture(udid, directory, book):
    try:
        pid = simulator_pid(udid)
        directory.mkdir(parents=True, exist_ok=True)
        with tempfile.NamedTemporaryFile(
                dir=directory, prefix=f"reader-{book}-{pid}-", suffix=".txt", delete=False) as out:
            subprocess.run(["sample", pid, "3", "-file", out.name], check=True, timeout=20)
            print(f"W12 reader sample saved to {out.name}", file=sys.stderr)
    except (OSError, RuntimeError, subprocess.SubprocessError) as error:
        print(f"W12 reader sample failed: {error}", file=sys.stderr)


def watch(lines, udid, directory):
    timer = None
    current = None
    try:
        for line in lines:
            print(line, end="", flush=True)
            match = re.search(r"MEASURE (epub|comic|pdf) (cover ready|viewport=)", line)
            if not match:
                continue
            book, phase = match.groups()
            if phase == "cover ready":
                if timer:
                    timer.cancel()
                current = book
                timer = Timer(12, capture, (udid, directory, book))
                timer.start()
            elif book == current and timer:
                timer.cancel()
                timer = None
    finally:
        if timer:
            timer.cancel()


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("udid", type=UUID)
    parser.add_argument("directory", type=Path)
    args = parser.parse_args()
    watch(sys.stdin, str(args.udid).upper(), args.directory)
