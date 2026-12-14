"""Install a development-signed Yabai build and verify it on the paired iPhone."""
import argparse
import datetime as dt
import fcntl
import hashlib
import json
import os
from pathlib import Path
import plistlib
import re
import subprocess
import sys
import tempfile

BUNDLE = "com.example.unifiedreader"
HOME = Path.home() / "Library"
STATE = HOME / "Application Support/YabaiInstaller"
CACHE = HOME / "Caches/yabai-installer"
WINDOW = dt.timedelta(hours=48)
UTC = dt.timezone.utc


def require(condition, message):
    if not condition:
        raise RuntimeError(message)


def sources():
    # Include the Android font resources copied by the iOS app, even for local edits.
    paths = subprocess.check_output([
        "git", "ls-files", "-z", "--cached", "--others", "--exclude-standard", "--",
        "ios/Yabai", "ios/YabaiKit/Sources", "ios/YabaiKit/Package.swift",
        "ios/YabaiKit/Package.resolved", "ios/Yabai.xcodeproj", "feature/reader-epub/src/main/assets/fonts",
    ]).split(b"\0")
    digest = hashlib.sha256()
    for name in sorted(filter(None, paths)):
        path = Path(os.fsdecode(name))
        digest.update(name + b"\0")
        digest.update(hashlib.sha256(path.read_bytes()).digest())
    return digest.hexdigest()


def device_info(device, query):
    with tempfile.TemporaryDirectory() as tmp:
        path = Path(tmp) / "device.json"
        args = ["xcrun", "devicectl", "device", "info", query, "--device", device,
                "--timeout", "45", "--json-output", str(path)]
        if query == "apps":
            args += ["--bundle-id", BUNDLE]
        subprocess.run(args, check=True, stdout=subprocess.DEVNULL)
        return json.loads(path.read_text())["result"]


def installed(device):
    apps = device_info(device, "apps")["apps"]
    if not apps:
        return None
    require(len(apps) == 1 and apps[0]["bundleIdentifier"] == BUNDLE, "Unexpected app inventory.")
    return int(apps[0]["bundleVersion"])


def build(team, number):
    log = CACHE / "build.log"
    print(f"Building Release {number}. Log at {log}", flush=True)
    with log.open("w") as out:
        result = subprocess.run([
            "xcodebuild", "-project", "ios/Yabai.xcodeproj", "-scheme", "YabaiUITests",
            "-configuration", "Release", "-destination", "generic/platform=iOS",
            "-derivedDataPath", str(CACHE / "dd"), "-clonedSourcePackagesDirPath", str(CACHE / "packages"),
            "-disableAutomaticPackageResolution", "-allowProvisioningUpdates", "-jobs", "4",
            f"DEVELOPMENT_TEAM={team}", f"CURRENT_PROJECT_VERSION={number}", "build"
        ], stdout=out, stderr=subprocess.STDOUT)
    if result.returncode:
        for line in log.read_text(errors="replace").splitlines():
            if "error:" in line:
                print(line[:280], file=sys.stderr)
        raise RuntimeError(f"Xcode failed. Check your Apple account and {log}.")
    return CACHE / "dd/Build/Products/Release-iphoneos/Yabai.app"


def verify(app, team, udid, number):
    subprocess.run(["codesign", "--verify", "--deep", "--strict", str(app)], check=True)
    info = plistlib.loads((app / "Info.plist").read_bytes())
    require(info["CFBundleIdentifier"] == BUNDLE and info["CFBundleVersion"] == str(number),
            "Wrong app or build number.")
    raw = subprocess.check_output(["security", "cms", "-D", "-i", str(app / "embedded.mobileprovision")])
    profile = plistlib.loads(raw)
    require(team in profile["TeamIdentifier"] and udid in profile["ProvisionedDevices"],
            "Provisioning profile does not cover this team and iPhone. Pair in Xcode first.")
    return profile["ExpirationDate"].replace(tzinfo=UTC)


def due(expiry, now):
    return expiry - now <= WINDOW


def check_expiry(expiry, previous, now, renew):
    require(expiry > now, "Xcode produced an expired profile.")
    if previous:
        require(expiry >= previous, "New profile expires earlier than the installed profile.")
        if renew:
            require(expiry > previous, "Xcode reused the current profile. No install. Retry later.")


def show(state):
    expiry = dt.datetime.fromisoformat(state["expires"])
    print(f"Last verified Yabai build {state['build']}. Profile expires {expiry.astimezone():%Y-%m-%d %H:%M:%S %Z}.")
    return expiry


def deploy(args):
    record = STATE / "installation.json"
    state = json.loads(record.read_text()) if record.exists() else {}
    if args.status or args.renew:
        require(state, "No verified installation yet. Run install.sh with --device and --team first.")
        expiry = show(state)
        if args.status or not due(expiry, dt.datetime.now(UTC)):
            return
    for folder in (STATE, CACHE):
        folder.mkdir(parents=True, exist_ok=True)
    with (STATE / "install.lock").open("a") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        current_record = json.loads(record.read_text()) if record.exists() else {}
        require(state == current_record, "Installation changed during the check. Retry.")
        install_on_phone(args, state, record)


def install_on_phone(args, state, record):
    device = args.device or state.get("device")
    team = args.team or state.get("team")
    require(device and team and re.fullmatch("[A-Z0-9]{10}", team),
            "Pass --device <CoreDevice identifier> and --team <10-character Apple team ID>.")
    if state:
        require((device, team) == (state["device"], state["team"]), "Device or team differs from saved installation.")
    original = sources()
    if args.renew:
        require(state["sources"] == original, "App sources changed. Review them and run install.sh manually.")
    phone = device_info(device, "details")
    require(phone["identifier"] == device and phone["hardwareProperties"]["deviceType"] == "iPhone",
            "Use the paired iPhone identifier from xcrun devicectl list devices.")
    current = installed(device)
    if args.renew:
        require(current == state["build"], "Phone build changed or missing. No automatic replacement.")
    number = max(current or 0, state.get("build", 0)) + 1
    app = build(team, number)
    expiry = verify(app, team, phone["hardwareProperties"]["udid"], number)
    previous = dt.datetime.fromisoformat(state["expires"]) if state and current == state["build"] else None
    check_expiry(expiry, previous, dt.datetime.now(UTC), args.renew)
    require(original == sources(), "App sources changed during build. Retry.")
    require(installed(device) == current, "The installed app changed during the build. Retry.")
    print("Installing in place…", flush=True)
    result = subprocess.run(["xcrun", "devicectl", "device", "install", "app", "--device", device,
                             str(app), "--timeout", "120"], stdout=subprocess.DEVNULL)
    # A transport timeout can occur after the phone has accepted the update.
    require(installed(device) == number, f"Could not verify build {number} (installer exit {result.returncode}).")
    state = dict(device=device, team=team, sources=original, build=number, expires=expiry.isoformat())
    pending = record.with_suffix(".tmp")
    pending.write_text(json.dumps(state) + "\n")
    pending.replace(record)
    show(state)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--device", help="paired iPhone CoreDevice identifier (first install)")
    parser.add_argument("--team", help="Apple team ID (first install)")
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--status", action="store_true", help="show saved installation and expiry without connecting")
    mode.add_argument("--renew", action="store_true", help="refresh within 48 hours of expiry if the application is unchanged")
    args = parser.parse_args()
    os.umask(0o077)
    deploy(args)


if __name__ == "__main__":
    try:
        main()
    except (RuntimeError, ValueError, KeyError, OSError, subprocess.CalledProcessError) as error:
        sys.exit(f"Yabai installation stopped. {error}")
