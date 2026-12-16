#!/usr/bin/env python3
"""Run additional Loop walks against a booted, disposable Loop QA Catalog simulator.

Use the simulator .xctestrun produced by build-for-testing for YabaiUITests.
These cases use isolated catalogs. They do not require Files setup, a server,
credentials or device models. The system share sheet is opened for preview only.
"""
import argparse
import json
from pathlib import Path
import plistlib
import re
import shutil
import subprocess
import tempfile
import time
import uuid


CASES = {
    "facets": ("LoopAcceptanceTests/testRecoveryCatalogFacets", ("place", "era")),
    "next": ("LoopAcceptanceTests/testRecoveryCatalogNext", ("next",)),
    "unsupported": ("LoopAcceptanceTests/testRecoveryMissingFactory", ("unsupported",)),
    "interrupted": ("LoopAcceptanceTests/testRecoveryTranslationInterrupted", ("offlineModel", "transfail")),
    "fallback": ("LoopAcceptanceTests/testRecoveryTranslationQuota", ("fallback",)),
    "translation": ("LoopAcceptanceTests/testRecoveryTranslationResult", ("translate", "full", "share")),
    "journal": ("LoopJournalListsWalkthrough/testZZWalkJournalPeriods", ("quiet", "daily")),
    "order": ("LoopJournalListsWalkthrough/testZZWalkNextInList", ("orderend", "nextBook")),
    "saved": ("LoopJournalListsWalkthrough/testZZWalkSaveFilters", ("saved",)),
}

# System settings are only touched by explicit selection on a disposable phone.
PHONE_CHECKS = {
    "launch": ("testLoopLibraryLaunch", ("library-launch",)),
    "first-frame": ("testLoopLibraryFirstFrame", ("library-first-frame",)),
    "dock": ("testNativePhoneDock", ("glass-library", "glass-journal", "glass-search-1", "glass-search-2")),
    "sheets": ("testAccessibilitySheets", ("downloads-medium", "audit-downloads", "audit-filters",
                                            "library-last-row", "audit-book")),
    "large-downloads": ("testDownloadsLargeText", ("downloads-large-text",)),
    "download-sizes": ("testDownloadsTextSizes", tuple(f"downloads-size-{i}" for i in range(12))),
    "maximum-downloads": ("testDownloadsMaximumText", ("downloads-maximum-top", "downloads-maximum-browse",
                                                       "downloads-maximum-return")),
    "reader": ("testAccessibilityReader", ("audit-reader",)),
    "contents": ("testAccessibilityContents", ("audit-chapters",)),
    "header": ("testReadingHeaderWalk", ("banner-start", "banner-later", "banner-partial", "banner-away",
                                          "journal-start", "journal-later", "journal-scrub")),
    "motion": ("testAccessibilityMotion", ("motion-1", "motion-2", "reduced-1", "reduced-2")),
    "resume": ("testLoopColdReaderRestore", ("before-relaunch", "after-relaunch")),
    "voiceover": ("testAccessibilityVoiceOverAvailability",
                  ("voiceover-restored", *(f"voiceover-library-{i}" for i in range(4)),
                   *(f"voiceover-downloads-{i}" for i in range(6)))),
    "rotor": ("testAccessibilityVoiceOverAvailability",
              ("voiceover-restored", "rotor-start", "rotor-continue", "rotor-next", "rotor-previous")),
    "restore-voiceover": ("testRestoreInterruptedVoiceOver", ("voiceover-restored",)),
}


def watch_rotor(device, out, process):
    """Capture the title during each gesture, before XCTest waits for the UI to idle."""
    last = 0
    while process.poll() is None:
        time.sleep(0.1)
        turns = re.findall(r"WALK rotor turn (\d+)", (out / "xcode.log").read_text(errors="replace"))
        if not turns or int(turns[-1]) <= last:
            continue
        last = int(turns[-1])
        time.sleep(0.55)
        shot = out / f"rotor-turn-{last}.png"
        subprocess.run(["xcrun", "simctl", "io", device, "screenshot", str(shot)], check=True)
        label = subprocess.check_output([out / "read-rotor", shot], text=True).strip()
        print(f"Turn {last} · {label or 'No title detected'}", flush=True)
        if label == "Headings":
            # Rotation can settle either before or after Vision finishes. Signal
            # only this turn, while its matching XCTest waiter is still active.
            while process.poll() is None:
                log = (out / "xcode.log").read_text(errors="replace")
                if f"WALK rotor turn {last + 1}" in log:
                    break
                if f"WALK rotor ready {last}" in log:
                    shutil.copyfile(shot, out / "rotor-headings.png")
                    subprocess.run(["xcrun", "simctl", "spawn", device, "notifyutil", "-p",
                                    f"com.example.unifiedreader.rotorHeadings.{last}"], check=True)
                    return
                time.sleep(0.1)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--device", type=uuid.UUID, required=True)
    parser.add_argument("--product", type=Path, required=True)
    parser.add_argument("--only", choices=[*CASES, *PHONE_CHECKS], action="append",
                        help="Repeat to select more walks. Run restore-voiceover alone after an interrupted check.")
    parser.add_argument("--raw-clipping", action="store_true",
                        help="Add the compact Downloads clipping check. Expanded and accessibility sizes always enforce it.")
    parser.add_argument("out", type=Path)
    args = parser.parse_args()
    device = str(args.device).upper()
    devices = json.loads(subprocess.check_output(
        ["xcrun", "simctl", "list", "devices", "booted", "--json"]))["devices"]
    if not any(row["udid"] == device and re.fullmatch(r"Loop QA Catalog [0-9]+", row["name"])
               for group in devices.values() for row in group):
        parser.error("Choose a booted Loop QA Catalog simulator")
    product = args.product.resolve(strict=True)
    plan = plistlib.loads(product.read_bytes())
    if product.suffix != ".xctestrun" or "YabaiUITests" not in plan:
        parser.error("Expected an iPhone simulator YabaiUITests product")
    selected = args.only or list(CASES)
    if "restore-voiceover" in selected and len(selected) != 1:
        parser.error("Restore VoiceOver separately from other walks")
    env = plan["YabaiUITests"].setdefault("EnvironmentVariables", {})
    if "download-sizes" in selected:
        env["LOOP_DOWNLOAD_SIZES"] = "1"
    if args.raw_clipping:
        if not {"sheets", "large-downloads", "maximum-downloads"}.intersection(selected):
            parser.error("--raw-clipping requires --only sheets, large-downloads or maximum-downloads")
        env["LOOP_AUDIT_SCALED_CLIPPING"] = "1"
    if "rotor" in selected:
        if "voiceover" in selected:
            parser.error("Choose either rotor or voiceover in one run")
        env["LOOP_VOICEOVER_ROTOR"] = "1"
    if "restore-voiceover" in selected:
        env["LOOP_RESTORE_VOICEOVER"] = "1"
    if any(key in CASES for key in selected):
        env["LOOP_FILE_FAULTS"] = "1"
    args.out.mkdir(parents=True, exist_ok=False)
    bundle = args.out / "tests.xcresult"
    cases = [CASES[key] if key in CASES else
             ("LoopAcceptanceTests/" + PHONE_CHECKS[key][0], PHONE_CHECKS[key][1]) for key in selected]
    required = {frame for _, frames in cases for frame in frames}
    if "rotor" in selected:
        required.add("rotor-headings")
        subprocess.run(["xcrun", "swiftc", Path(__file__).with_name("loop-rotor.swift"),
                        "-o", args.out / "read-rotor"], check=True)
    # Xcode resolves the test application relative to the plan's enclosing directory.
    with tempfile.NamedTemporaryFile(dir=product.parent, suffix=".xctestrun") as copy:
        plistlib.dump(plan, copy)
        copy.flush()
        with (args.out / "xcode.log").open("w") as log:
            with subprocess.Popen([
                "xcodebuild", "test-without-building", "-xctestrun", copy.name,
                "-destination", "platform=iOS Simulator,id=" + device, "-parallel-testing-enabled", "NO",
                "-resultBundlePath", str(bundle), *["-only-testing:YabaiUITests/" + name for name, _ in cases]
            ], stdout=log, stderr=subprocess.STDOUT) as result:
                if "rotor" in selected:
                    watch_rotor(device, args.out, result)
                result.wait()
    if bundle.is_dir():
        folder = args.out / "attachments"
        subprocess.run(["xcrun", "xcresulttool", "export", "attachments", "--path", bundle,
                        "--output-path", folder], check=True)
        for group in json.loads((folder / "manifest.json").read_text()):
            for entry in group["attachments"]:
                name = entry["suggestedHumanReadableName"].split("_")[0]
                frame = folder / entry["exportedFileName"]
                if name in required and frame.suffix.lower() == ".png" and not entry.get("isAssociatedWithFailure"):
                    shutil.copyfile(frame, args.out / (name + ".png"))
    missing = sorted(name for name in required if not (args.out / (name + ".png")).is_file())
    if result.returncode or missing:
        raise SystemExit(f"Test status {result.returncode}, missing {missing}. Inspect {args.out / 'xcode.log'}")
    if "download-sizes" in selected:
        # Measure the pixels independently of UIKit's accessibility frames.
        paths = [args.out / name for name in PHONE_CHECKS["download-sizes"][1]]
        subprocess.run(["xcrun", "swift", Path(__file__).with_name("loop-downloads.swift"),
                        *(path.with_suffix(".png") for path in paths)], check=True)
    print(f"Captured {len(required)} frames in {args.out}. Compare each to Loop before recording a finding.")


if __name__ == "__main__":
    main()
