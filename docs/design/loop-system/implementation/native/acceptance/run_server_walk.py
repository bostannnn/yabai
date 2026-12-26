"""Run a real-app recovery walkthrough against an isolated loopback fixture.

Pass an iOS .xctestrun product, or an Android emulator serial with a fresh
Debug app and test APK already installed. No build, signing or external account
is required here. Captures are staged separately for visual inspection.
"""
import argparse
import contextlib
import hashlib
import http.client
import json
import os
from pathlib import Path
import re
import shutil
import socket
import subprocess
import threading
import time
import uuid

from kavita_fixture import BOOK, Catalog


COMMON_SCREENS = frozenset("""
    start connect signing-in failed connecting syncfailed connected catalog newlog
    downloads canceled downloaded account credentials cache defaults
    series-empty issues unread comic series
""".split())


SCENARIOS = {
    "compact": ("ready", "compactDownloadsAndActions", "testBrowseLibraryFromSeries"),
    "grid": ("hold-catalog", "loadingGridPlacement", "testLoadingGridPlacement"),
    "recovery": ("reject", "retrySignInAndSync", "testConnectRetryDownloadAndAccount"),
    "grimmory": ("ready", None, "testMagicShelf"),
    "progress": ("epub", "pendingProgress", "testPendingProgress"),
    "pending": ("drop-sync", "firstSyncInterrupted", "testFirstSyncInterrupted"),
    "write": ("ready", "rejectedListWrite", "testRejectedListWrite"),
    "defaults": ("ready", "readingDefaults", "testReadingDefaults"),
    "seriesEnd": ("ready", "seriesCompletion", "testSeriesCompletion"),
    "archive": ("ready", "emptyArchive", "testEmptyArchive"),
    "reader": ("epub", "remoteReaderFailures", "testRemoteReaderFailures"),
    "stopping": ("ready", "stopping", "testStopping"),
    "disconnected": ("ready", "disconnected", None),
    "damaged": ("epub", None, "testDamagedDownload"),
    "transfer": ("ready", "interruptedTransfer", "testInterruptedTransfer"),
    "resume": ("ready", "beginTransferRestart", "testRelaunchDuringTransfer"),
    "outage": ("ready", "offlineQueueAndRetry", "testOfflineQueueAndRetry"),
    "catalog": ("empty-slow", "emptyAndRefresh", "testEmptyAndRefresh"),
}


def check_captures(out, platform, scenario="recovery"):
    expected = COMMON_SCREENS | {"Android": {"clear"}, "iPhone": {"active-transfer"}}[platform]
    if scenario == "compact":
        # If both controls already fit, scrolling to them leaves the same frame.
        expected = {"browse-library"}
        expected.update({"library-filters", "clear", "quick"} if platform == "Android"
                        else {"series-queue", "series-close"})
    if scenario == "grid":
        expected = {"loading", "grid-ready", "grid-settled", "grid-actions"}
        expected.add("grid-details" if platform == "iPhone" else "grid-art")
    if scenario == "catalog":
        expected = {"loading", "vacant", "refresh", "synced", "coverfail", "serverlist", "shared"}
    if scenario == "grimmory":
        expected = {"magic"}
    if scenario == "progress":
        expected = {"sync", "unrated"} if platform == "Android" else {"sync"}
    if scenario == "defaults":
        expected = {"account", "credentials", "cache", "defaults"}
    if scenario == "pending":
        expected = {"pending", "unreachable"}
    if scenario == "write":
        expected = {"shelferror"}
    if scenario == "seriesEnd":
        expected = {"end", "next-issue"}
        if platform == "iPhone":
            expected.add("about")
    if scenario == "archive":
        expected = {"archived", "nopages"}
    if scenario == "reader":
        expected = {"signedout", "timeout", "reopened"}
        if platform == "Android":
            expected.add("chapters")
    if scenario == "damaged":
        expected = {"broken"}
    if scenario in ("disconnected", "stopping"):
        expected = {scenario}
    if scenario == "transfer":
        expected = {"transfer-broken", "transfer-ready", "transfer-read"}
        if platform == "iPhone":
            expected.update({"transfer-toolbar", "transfer-running", "transfer-relaunch"})
        else:
            expected.add("transfer-active")
    if scenario == "outage":
        expected = {"offline", "waiting", "checking", "restored"}
    if scenario == "resume":
        expected = {"resume-running", "resume-ready", "resume-read"}
        if platform == "iPhone":
            expected.update({"resume-queue", "resume-reconnect"})
    seen = {}
    missing = []
    for scene in sorted(expected):
        path = out / (scene + ".png")
        if not path.is_file():
            missing.append(scene)
            continue
        with path.open("rb") as stream:
            if stream.read(8) != b"\x89PNG\r\n\x1a\n":
                missing.append(scene)
                continue
            digest = hashlib.sha256(stream.read()).digest()
            # A restored page can be pixel-identical to the page before exit.
            restored_page = scenario == "transfer" and scene == "transfer-relaunch" and seen.get(digest) == "transfer-read"
            # The covers may be there from the first frame on. The Android walk
            # itself checks that every one of them has arrived by the last.
            still = {"grid-ready", "grid-settled", "grid-art"}
            stable_grid = scenario == "grid" and scene in still and seen.get(digest) in still
            if digest in seen and not (restored_page or stable_grid):
                raise RuntimeError(f"{platform} captured the same screen for {seen[digest]} and {scene}")
            seen[digest] = scene
    if missing:
        raise RuntimeError(f"{platform} missing or invalid screenshots in {out}: {', '.join(missing)}")
    print(f"{platform} captured all {len(expected)} expected frames. Visual comparison is still required.")


def run(*args):
    return subprocess.check_output(args, text=True, timeout=180).strip()


@contextlib.contextmanager
def fixture(port, scenario="recovery", out=None):
    with Catalog(port, SCENARIOS[scenario][0]) as server:
        server.hold_first_download = scenario == "recovery"
        thread = threading.Thread(target=server.serve_forever, daemon=True)
        thread.start()
        try:
            yield server
            if scenario == "grid" and not (server.catalog_requested.is_set() and server.catalog_ready.is_set()):
                raise RuntimeError("The grid test did not hold and release a catalog response")
            if scenario == "resume" and (not server.transfer_released.is_set() or server.transfer_expired.is_set()):
                raise RuntimeError("The transfer was not held until the driver released it")
        finally:
            server.shutdown()
            thread.join()
            if scenario in ("transfer", "resume") and out:
                (out / "transfers.json").write_text(json.dumps(server.transfers, indent=2) + "\n")


def check_transfer(out, scenario):
    if scenario not in ("transfer", "resume"):
        return
    attempts = json.loads((out / "transfers.json").read_text())
    interrupted = set()
    for attempt in attempts:
        key = (attempt["chapter"], attempt["expected"])
        if key[0] and 0 < attempt["written"] < key[1]:
            interrupted.add(key)
        elif key in interrupted and attempt["written"] == key[1]:
            print(f"Chapter {key[0]} retried after a short response, {key[1]} bytes written.")
            return
    raise RuntimeError(f"No interrupted chapter followed by a full retry in {out}")


def verify_android_archive(adb, package, out, *, finished):
    """Only the disposable single-chapter fixture should have a document here."""
    app = [*adb, "exec-out", "run-as", package]
    directory = "files/kavita-documents"
    names = run(*app, "ls", "-1", directory).splitlines()
    if not finished and not names:
        print("Temporary download removed at interruption.", flush=True)
        return
    suffix = ".cbz" if finished else ".cbz.tmp"
    if len(names) != 1 or not re.fullmatch(r"[a-zA-Z0-9._-]+" + re.escape(suffix), names[0]):
        raise RuntimeError(f"Expected only a single {suffix} file for the fixture")
    saved = subprocess.check_output([*app, "cat", directory + "/" + names[0]], timeout=15)
    book = BOOK.read_bytes()
    if not finished:
        if not 0 < len(saved) < len(book) or not book.startswith(saved):
            raise RuntimeError("Temporary file is not a prefix of the downloaded archive")
        print(f"Only {len(saved)} matching temporary bytes at interruption.", flush=True)
        return
    verify_completed_archive(saved, names[0], out)


def verify_completed_archive(data, name, out):
    if data != BOOK.read_bytes():
        raise RuntimeError("Recovered archive does not match the fixture")
    result = dict(bytes=len(data), sha256=hashlib.sha256(data).hexdigest(), files=[name])
    (out / "archive.json").write_text(json.dumps(result, indent=2) + "\n")


def replace_debug_app(adb, package, out):
    """Replace only the disposable emulator's Debug app. Keep its private storage."""
    if not re.fullmatch(r"loop_[0-9]+_[a-z0-9_]+", run(*adb, "emu", "avd", "name").splitlines()[0]):
        raise ValueError("Only a dedicated Loop QA emulator can receive a replacement")
    apk = Path(__file__).resolve().parents[6] / "app/build/outputs/apk/debug/app-debug.apk"
    candidates = (Path(os.environ["ANDROID_HOME"]) / "build-tools").glob("*/aapt")
    aapt = max(candidates, key=lambda tool: tuple(map(int, re.findall(r"\d+", tool.parent.name))))
    info = run(str(aapt), "dump", "badging", str(apk)).splitlines()
    if not info[0].startswith(f"package: name='{package}' ") or "application-debuggable" not in info:
        raise ValueError("Expected the Yabai debug APK")

    def installed():
        report = run(*adb, "shell", "dumpsys", "package", package)
        code = re.search(r"\bversionCode=(\d+)\b", report)
        if not code or "DEBUGGABLE" not in report:
            raise RuntimeError("Expected an installed debug build with a version code")
        path = run(*adb, "shell", "pm", "path", package).removeprefix("package:")
        if not re.fullmatch(r"/data/app/[a-zA-Z0-9./_~+=-]+/base.apk", path):
            raise RuntimeError("Expected one installed APK")
        digest = run(*adb, "shell", "sha256sum", path).split()[0]
        return dict(version=int(code.group(1)), sha256=digest)

    before = installed()
    version = re.search(r"versionCode='(\d+)'", info[0])
    if not version or int(version.group(1)) <= before["version"]:
        raise ValueError("The replacement must have a higher version code")
    expected = hashlib.sha256()
    with apk.open("rb") as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b""):
            expected.update(chunk)
    if "Success" not in run(*adb, "install", "-r", str(apk)).splitlines():
        raise RuntimeError("Package replacement failed")
    after = installed()
    if after != dict(version=int(version.group(1)), sha256=expected.hexdigest()):
        raise RuntimeError("The installed APK differs from the requested replacement")
    (out / "replacement.json").write_text(json.dumps(dict(before=before, after=after), indent=2) + "\n")


def free_port(first):
    """The first port from this one on that no other program holds, such as another session's fixture."""
    for port in range(first, first + 20):
        with contextlib.closing(socket.socket()) as probe:
            if probe.connect_ex(("127.0.0.1", port)) != 0:
                return port
    raise RuntimeError(f"No free port from {first} on")


def run_android(serial, out, scenario="recovery", replace_debug=False):
    if not re.fullmatch("emulator-[0-9]+", serial):
        raise ValueError("Use a disposable emulator")
    adb = [str(Path(os.environ["ANDROID_HOME"]) / "platform-tools/adb"), "-s", serial]
    if run(*adb, "shell", "getprop", "ro.kernel.qemu") != "1":
        raise RuntimeError("Not an emulator")
    package = "com.example.unifiedreader"
    test = package + ".LoopOfflineServerTest#" + SCENARIOS[scenario][1]
    runner = package + ".test/androidx.test.runner.AndroidJUnitRunner"
    files = [*adb, "shell", "run-as", package, "ls", "cache"]
    folders = run(*adb, "shell", "run-as", package, "ls", ".").splitlines()
    if "cache" in folders and any(name.startswith("server-") for name in run(*files).splitlines()):
        raise RuntimeError("Old server captures found. Use a fresh test install.")

    def instrument(method, log):
        flags = ["-e", "loopRestart", "true"] if scenario == "resume" else []
        with log.open("w") as stream:
            result = subprocess.run([*adb, "shell", "am", "instrument", "-w", "-e", "capture", "true",
                                     "-e", "loopOffline", "true", "-e", "loopPort", str(port), *flags, "-e", "class", method, runner],
                                    stdout=stream, stderr=subprocess.STDOUT, timeout=400)
        return result.returncode == 0 and "OK (1 test)" in log.read_text()

    # The PC's emulators reach this Mac at three ports each: 18786 on for the first, 18796 on for the second.
    port = free_port(18796 if serial == "emulator-5562" else 18786)
    log = out / "instrumentation.log"
    with fixture(port, scenario, out) as server:
        passed = instrument(test, log)
        if not passed and scenario == "resume":
            raise RuntimeError(f"Android did not reach the interruption. Inspect {log}")
        if scenario == "resume":
            # Leave the app's files and WorkManager state intact across a cold start.
            if not server.transfer_started.is_set() or server.transfer_expired.is_set():
                raise RuntimeError("No outstanding transfer when the first test ended")
            run(*adb, "shell", "am", "force-stop", package)
            processes = run(*adb, "shell", "ps", "-A", "-o", "NAME")
            if package in processes.splitlines():
                raise RuntimeError("The Android app is still running")
            verify_android_archive(adb, package, out, finished=False)
            with contextlib.closing(http.client.HTTPConnection("127.0.0.1", port, timeout=5)) as client:
                client.request("POST", "/fixture/ready")
                if client.getresponse().status != 200:
                    raise RuntimeError("The interrupted download was not released")
            if replace_debug:
                replace_debug_app(adb, package, out)
            print("Android app stopped and held response released. Restarting with retained data.", flush=True)
            log = out / "restart.log"
            passed = instrument(package + ".LoopOfflineServerTest#finishTransferRestart", log)
            if passed:
                verify_android_archive(adb, package, out, finished=True)
    for name in run(*files).splitlines():
        if re.fullmatch("server-[a-z-]+[.]png", name):
            frame = subprocess.check_output([*adb, "exec-out", "run-as", package, "cat", "cache/"+name])
            (out / name[7:]).write_bytes(frame)
    if not passed:
        raise RuntimeError(f"Android incomplete. Inspect {log}")
    check_captures(out, "Android", scenario)


def check_ios_archive(device, out):
    # Inspect only the test namespace used on both sides of the relaunch.
    ids = re.findall(r"Restarting fixture ([A-Fa-f0-9-]{36})", (out / "xcode.log").read_text())
    if len(set(ids)) != 1:
        raise RuntimeError("Missing or ambiguous simulator fixture identifier")
    root = Path(run("xcrun", "simctl", "get_app_container", device, "com.example.unifiedreader", "data"))
    namespace = "LoopOffline-" + str(uuid.UUID(ids[0])).upper()
    folder = root / "Library" / "Application Support" / namespace / "kavita-documents"
    files = [f for f in folder.iterdir() if f.is_file()]
    if len(files) != 1 or files[0].suffix != ".cbz":
        raise RuntimeError("Expected one completed archive and no temporary files")
    verify_completed_archive(files[0].read_bytes(), files[0].name, out)


def run_ios(product, out, scenario="recovery", booted=None):
    product = product.resolve(strict=True)
    if product.suffix != ".xctestrun":
        raise ValueError("Expected the simulator UI test .xctestrun file")
    if booted is None:
        device = run("xcrun", "simctl", "create", "Loop Offline " + str(time.time_ns()),
                     "com.apple.CoreSimulator.SimDeviceType.iPhone-17")
    else:
        device = str(booted).upper()
        groups = json.loads(run("xcrun", "simctl", "list", "devices", "booted", "--json"))["devices"]
        if not any(d["udid"] == device and re.fullmatch(r"Loop QA Catalog [0-9]+", d["name"])
                   for group in groups.values() for d in group):
            raise ValueError("Expected a booted disposable Loop QA Catalog simulator")
    log = out / "xcode.log"
    bundle = out / "tests.xcresult"
    try:
        if booted is None:
            run("xcrun", "simctl", "boot", device)
            run("xcrun", "simctl", "bootstatus", device, "-b")
            run("xcrun", "simctl", "ui", device, "appearance", "dark")
        with fixture(18785, scenario, out), log.open("w") as stream:
            result = subprocess.run(["xcodebuild", "test-without-building", "-xctestrun", str(product),
                                     "-destination", "platform=iOS Simulator,id="+device,
                                     "-parallel-testing-enabled", "NO", "-only-testing:YabaiUITests/LoopOfflineServerTests/" + SCENARIOS[scenario][2],
                                     "-resultBundlePath", str(bundle)], stdout=stream, stderr=subprocess.STDOUT, timeout=600)
        if scenario == "resume" and result.returncode == 0:
            check_ios_archive(device, out)
    finally:
        if booted is None:
            subprocess.run(["xcrun", "simctl", "shutdown", device], check=False)
            run("xcrun", "simctl", "delete", device)
    if bundle.is_dir():
        folder = out / "attachments"
        run("xcrun", "xcresulttool", "export", "attachments", "--path", bundle, "--output-path", folder)
        for group in json.loads((folder / "manifest.json").read_text()):
            for item in group["attachments"]:
                name = item["suggestedHumanReadableName"].split("_")[0]
                frame = folder / item["exportedFileName"]
                if re.fullmatch("[a-z-]+", name) and frame.suffix.lower() == ".png" and not item.get("isAssociatedWithFailure"):
                    shutil.copyfile(frame, out / (name + ".png"))
    if result.returncode:
        raise RuntimeError(f"iPhone incomplete. Inspect {log}")
    check_captures(out, "iPhone", scenario)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    platform = parser.add_mutually_exclusive_group(required=True)
    platform.add_argument("--android", metavar="EMULATOR")
    platform.add_argument("--ios", type=Path, metavar="XCTESTRUN")
    parser.add_argument("--booted", type=uuid.UUID, metavar="UUID",
                        help="Reuse a running disposable Loop QA Catalog iPhone and leave it running")
    parser.add_argument("--scenario", choices=SCENARIOS, default="recovery")
    parser.add_argument("--replace-debug", action="store_true",
                        help="Install the working tree's new Debug APK in place between the two resume phases")
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    if args.replace_debug and not (args.android and args.scenario == "resume"):
        parser.error("--replace-debug requires --android and --scenario resume")
    if args.booted and not args.ios:
        parser.error("--booted requires --ios")
    if args.android and SCENARIOS[args.scenario][1] is None:
        parser.error("This scenario uses the iPhone fixture. Android uses LoopInstalledCatalogWalkthrough.")
    if args.ios and SCENARIOS[args.scenario][2] is None:
        parser.error("This scenario uses the Android fixture.")
    args.output.mkdir(parents=True, exist_ok=False)
    if args.android:
        run_android(args.android, args.output, args.scenario, args.replace_debug)
    else:
        run_ios(args.ios, args.output, args.scenario, args.booted)
    check_transfer(args.output, args.scenario)
    print("Inspect before importing:", args.output)
