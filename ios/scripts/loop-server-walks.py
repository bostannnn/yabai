#!/usr/bin/env python3
"""Run the iPhone walks that need the loopback server, in as few starts of the test tool as possible.

Starting each walk on its own costs about a minute more per walk. Here every walk tells the server its name when it
begins (`Walk.begin` in WalkSupport.swift), and the server goes back to the state that walk expects. The walks are
shared out over the simulators you ask for, each with a server of its own. One is the rule: with two, a Mac without a
fan gets so slow that walks fail on time.

  ios/scripts/loop-server-walks.py --product X.xctestrun --only testStopping --only testMagicShelf OUT
  ios/scripts/loop-server-walks.py --product X.xctestrun --release OUT

The user's rule (CLAUDE.md, "Which tests to run"): after a change, the one to three walks that open the changed screen.
Every walk, with --release, only before a new version goes on the user's iPhone.

The .xctestrun comes from build-for-testing for YabaiUITests with -configuration Debug: the scheme tests in Release, which
leaves out the switch that gives each walk a clean app. The simulators are "Loop QA walks 1" and "2". They are made
the first time and only switched off at the end, because a new simulator is busy with itself for minutes. Pass --device
(more than once for more than one) to use other booted, disposable ones named "Loop QA …" and leave them on.
OUT gets xcode-N.log for each simulator, summary.json and a folder of screenshots per walk. A port that another program
holds is passed over.
"""
import argparse
from concurrent.futures import ThreadPoolExecutor
import errno
import fcntl
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile
import threading
import time
import uuid

ROOT = Path(__file__).resolve().parents[2]
sys.dont_write_bytecode = True
sys.path.insert(0, str(ROOT / "docs/design/loop-system/implementation/native/acceptance"))
from kavita_fixture import Catalog  # noqa: E402
from run_server_walk import SCENARIOS  # noqa: E402

# walk: (class, state the server starts in, extra series)
WALKS = {walk: ("LoopOfflineServerTests", start, 0) for start, _, walk in SCENARIOS.values() if walk}
WALKS |= {
    "testServerFormSettles": ("LoopNavigationSettleTests", "ready", 0),
    "testRemoveDownloadAndUndo": ("LoopOfflineServerTests", "ready", 0),
    "testAddingASource": ("LoopSettingsWalkthrough", "reject", 0),
    "testLeavingTheFormByTheTab": ("LoopSettingsWalkthrough", "ready", 0),
    "testDisconnectedServer": ("LoopSettingsWalkthrough", "empty", 0),
    "testSettingsPages": ("LoopSettingsWalkthrough", "ready", 0),
    "testLongDownloadsList": ("LoopSettingsWalkthrough", "ready", 30),
}
# How many walks a change may run.
CHANGE = 3
# Walks that take much longer than a minute, to share them out evenly.
SECONDS = {"testSettingsPages": 184, "testConnectRetryDownloadAndAccount": 178, "testSeriesCompletion": 126,
           "testRelaunchDuringTransfer": 99, "testInterruptedTransfer": 90}
# XCTest waits this out silently when the app never stops drawing. A walk that passes can still have one.
STALL = 15


class Walks:
    """Resets the server for each walk and keeps what the last one left on it."""

    def __init__(self, server, out):
        self.server, self.out, self.walk, self.problems = server, out, None, {}
        server.on_walk = self.begin

    def begin(self, walk):
        # A walk says its name again when the answer was lost.
        if walk != self.walk:
            self.finish()
        _, start, titles = WALKS[walk]
        with self.server.lock:
            # Lets go of anything an earlier walk still holds.
            self.server.catalog_ready.set()
            self.server.transfer_released.set()
            self.server.reset(start, titles)
            self.server.hold_first_download = start == "reject"
        self.walk = walk

    def finish(self):
        server = self.server
        if self.walk == "testLoadingGridPlacement":
            if not (server.catalog_requested.is_set() and server.catalog_ready.is_set()):
                self.problems[self.walk] = "never held and released a catalog response"
        if self.walk == "testRelaunchDuringTransfer":
            if not server.transfer_released.is_set() or server.transfer_expired.is_set():
                self.problems[self.walk] = "the transfer was not held until the walk released it"
        if self.walk in ("testInterruptedTransfer", "testRelaunchDuringTransfer"):
            folder = self.out / self.walk
            folder.mkdir(exist_ok=True)
            (folder / "transfers.json").write_text(json.dumps(server.transfers, indent=2) + "\n")
        self.walk = None


def read_log(text):
    """Result, length and stalls of every walk in an xcodebuild log."""
    walks, name, last = {}, None, None
    for line in text.splitlines():
        if match := re.search(r"Test Case '-\[YabaiUITests\.\w+ (\w+)\]' (started|passed|failed)(?: \(([\d.]+) seconds\))?", line):
            name, last = match[1], None
            walk = walks.setdefault(name, {"result": "did not finish", "seconds": 0, "stalls": [], "errors": []})
            if match[2] != "started":
                walk.update(result=match[2], seconds=float(match[3]))
                name = None
        elif name and (match := re.match(r"\s*t =\s+([\d.]+)s\s+(.*)", line)):
            now = float(match[1])
            if last and now - last[0] >= STALL:
                walks[name]["stalls"].append([round(now - last[0], 1), last[1][:90]])
            last = now, match[2]
        elif name and (match := re.search(r"/(\w+\.swift:\d+): error: .*? : (.*)", line)):
            walks[name]["errors"].append(f"{match[1]} {match[2]}"[:240])
    return walks


def export(bundle, out):
    folder = out / f"attachments-{bundle.stem}"
    subprocess.run(["xcrun", "xcresulttool", "export", "attachments", "--path", bundle, "--output-path", folder],
                   check=True, stdout=subprocess.DEVNULL)
    for group in json.loads((folder / "manifest.json").read_text()):
        walk = re.sub(r"\(\)$", "", group.get("testIdentifier", "other").rsplit("/", 1)[-1])
        (out / walk).mkdir(exist_ok=True)
        for item in group["attachments"]:
            frame = folder / item["exportedFileName"]
            if frame.suffix.lower() == ".png":
                failed = "failure-" if item.get("isAssociatedWithFailure") else ""
                name = failed + item["suggestedHumanReadableName"].split("_")[0]
                shutil.copyfile(frame, out / walk / (name + ".png"))
    shutil.rmtree(folder)


def simctl(*arguments):
    return subprocess.run(["xcrun", "simctl", *arguments], check=True, capture_output=True, text=True).stdout.strip()


def simulator(number):
    """The kept simulator with this number, on and without the app an earlier run left there."""
    name = f"Loop QA walks {number}"
    known = json.loads(simctl("list", "devices", "available", "--json"))["devices"].values()
    device = next((d["udid"] for group in known for d in group if d["name"] == name), None)
    if device is None:
        device = simctl("create", name, "com.apple.CoreSimulator.SimDeviceType.iPhone-17")
    simctl("bootstatus", device, "-b")
    simctl("ui", device, "appearance", "dark")
    subprocess.run(["xcrun", "simctl", "uninstall", device, "com.example.unifiedreader"], check=False, capture_output=True)
    return device


def shares(walks, count):
    """The longest walks first, each to whoever has the least to do."""
    parts = [[0, []] for _ in range(min(count, len(walks)))]
    for walk in sorted(walks, key=lambda walk: -SECONDS.get(walk, 60)):
        part = min(parts, key=lambda part: part[0])
        part[0] += SECONDS.get(walk, 60)
        part[1].append(walk)
    return [walks for _, walks in parts]


def open_server(port):
    """The pretend server on this port, or on the next one that no program holds."""
    for candidate in range(port, port + 100):
        try:
            return Catalog(candidate, "ready")
        except OSError as error:
            if error.errno != errno.EADDRINUSE:
                raise
            print(f"Port {candidate} is taken; trying the next one.", flush=True)
    raise SystemExit(f"No free port from {port} to {port + 99}.")


def run(number, device, walks, server, product, out):
    """One start of the test tool. Returns the results of its walks."""
    log, bundle = out / f"xcode-{number}.log", out / f"tests-{number}.xcresult"
    with server, log.open("w") as stream:
        state = Walks(server, out)
        threading.Thread(target=server.serve_forever, daemon=True).start()
        code = subprocess.run(
            ["caffeinate", "-i", "xcodebuild", "test-without-building", "-xctestrun", str(product),
             "-destination", "platform=iOS Simulator,id=" + device, "-parallel-testing-enabled", "NO",
             "-test-timeouts-enabled", "YES", "-default-test-execution-time-allowance", "480",
             "-resultBundlePath", str(bundle),
             *(f"-only-testing:YabaiUITests/{WALKS[walk][0]}/{walk}" for walk in walks)],
            stdout=stream, stderr=subprocess.STDOUT,
            env={**os.environ, "TEST_RUNNER_LOOP_FIXTURE_PORT": str(server.server_address[1])}).returncode
        state.finish()
        server.shutdown()
    results = read_log(log.read_text(errors="replace"))
    for walk, problem in state.problems.items():
        if walk in results:
            results[walk]["errors"].append(problem)
            results[walk]["result"] = "failed"
    if bundle.is_dir():
        export(bundle, out)
    if code and all(results.get(walk, {}).get("result") == "passed" for walk in walks):
        raise RuntimeError(f"xcodebuild failed ({code}) though its walks passed: see {log}")
    return results


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--product", type=Path, required=True)
    parser.add_argument("--simulators", type=int, choices=range(1, 5), default=1,
                        help="how many share the walks (1; a second one overloads a Mac without a fan)")
    parser.add_argument("--device", type=uuid.UUID, action="append", default=[])
    parser.add_argument("--port", type=int, default=18785, help="the first simulator's server; the next ones follow")
    parser.add_argument("--only", choices=sorted(WALKS), action="append", metavar="WALK", help="one walk; up to three")
    parser.add_argument("--release", action="store_true", help="every walk, or more than three with --only")
    parser.add_argument("out", type=Path)
    args = parser.parse_args()
    if not args.release and len(set(args.only or WALKS)) > CHANGE:
        parser.error(f"Name one to {CHANGE} walks that open the screen you changed, with --only. All of them run only before a"
                     " new version goes on the user's iPhone: --release. See \"Which tests to run\" in CLAUDE.md.")
    given = [str(device).upper() for device in args.device]
    booted = json.loads(simctl("list", "devices", "booted", "--json"))["devices"].values()
    disposable = {d["udid"] for group in booted for d in group if d["name"].startswith("Loop QA ")}
    if not set(given) <= disposable:
        parser.error('Choose booted disposable simulators named "Loop QA …"')
    product = args.product.resolve(strict=True)
    if b"Release-iphonesimulator" in product.read_bytes():
        parser.error("This product is a Release build, where walks share one app. Build it with -configuration Debug.")
    # Two runs would use the same simulators and ports, and slow each other down until walks fail on time.
    lock = open(Path(tempfile.gettempdir()) / "loop-server-walks.lock", "w")
    try:
        fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
    except BlockingIOError:
        parser.error("Another run is going. Wait for it to end.")
    selected = list(dict.fromkeys(args.only or WALKS))
    parts = shares(selected, len(given) or args.simulators)
    # Every server is up before a simulator starts, so a port problem shows at once.
    servers, port = [], args.port
    for _ in parts:
        servers.append(open_server(port))
        port = servers[-1].server_address[1] + 1
    out = args.out.resolve()
    out.mkdir(parents=True, exist_ok=False)
    results, broken, start = {}, [], time.monotonic()
    with (out / "server.log").open("w") as requests, ThreadPoolExecutor(len(parts)) as pool:
        stdout, sys.stdout = sys.stdout, requests
        try:
            devices = given or list(pool.map(simulator, range(1, len(parts) + 1)))
            jobs = [pool.submit(run, n, device, walks, server, product, out)
                    for n, (device, walks, server) in enumerate(zip(devices, parts, servers), 1)]
            # One simulator's failure must not lose what the others ran.
            for number, job in enumerate(jobs, 1):
                try:
                    results |= job.result()
                except Exception as error:
                    broken.append(f"Simulator {number} broke off: {error}")
        finally:
            sys.stdout = stdout
            for number in range(1, 0 if given else len(parts) + 1):
                subprocess.run(["xcrun", "simctl", "shutdown", f"Loop QA walks {number}"], check=False, capture_output=True)
    (out / "summary.json").write_text(json.dumps(results, indent=2) + "\n")
    bad = [walk for walk in selected if results.get(walk, {}).get("result") != "passed"]
    for walk in selected:
        row = results.get(walk, {"result": "no result", "seconds": 0, "stalls": [], "errors": []})
        print(f"{row['result']:>14} {row['seconds']:6.0f} s  {walk}")
        for error in row["errors"]:
            print(f"{'':>26}{error}")
        for seconds, step in row["stalls"]:
            print(f"{'':>26}stood still for {seconds:.0f} s: {step}")
    print(f"{len(selected) - len(bad)} of {len(selected)} passed in {(time.monotonic() - start) / 60:.0f} min")
    for problem in broken:
        print(problem)
    raise SystemExit(1 if bad or broken else 0)


if __name__ == "__main__":
    main()
