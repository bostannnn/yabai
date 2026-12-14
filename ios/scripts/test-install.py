#!/usr/bin/env python3
"""Exercise renewal decisions without connecting to a phone or Apple services."""
import argparse
import datetime as dt
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch
import sys

sys.dont_write_bytecode = True
import install


class InstallerTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.record = Path(tmp.name) / "installation.json"
        self.now = dt.datetime.now(install.UTC)
        self.expiry = self.now + dt.timedelta(hours=12)
        self.state = dict(device="phone", team="ABCDEFGHIJ", build=4, sources="v1", expires=self.expiry.isoformat())
        self.record.write_text(json.dumps(self.state))
        self.args = argparse.Namespace(renew=True, status=False, device=None, team=None)
        for key, value in {
            "STATE": self.record.parent, "CACHE": self.record.parent / "cache", "sources": lambda: "v1",
            "device_info": lambda *a: {"identifier": "phone", "hardwareProperties": {"deviceType": "iPhone", "udid": "test"}},
        }.items():
            p = patch.object(install, key, value)
            p.start()
            self.addCleanup(p.stop)
        for name in ("installed", "build", "verify", "subprocess.run"):
            p = patch("install." + name)
            setattr(self, "execute" if name == "subprocess.run" else name, p.start())
            self.addCleanup(p.stop)
        self.installed.side_effect = [4, 4, 5]
        self.verify.return_value = self.now + dt.timedelta(days=7)

    def test_window(self):
        self.assertTrue(install.due(self.now, self.now))
        self.assertTrue(install.due(self.now + dt.timedelta(hours=48), self.now))
        self.assertFalse(install.due(self.now + dt.timedelta(hours=49), self.now))

    def test_not_due_needs_no_phone(self):
        self.state["expires"] = (self.now + dt.timedelta(days=4)).isoformat()
        self.record.write_text(json.dumps(self.state))
        with patch.object(install, "device_info") as query:
            install.deploy(self.args)
            query.assert_not_called()
        self.build.assert_not_called()
        self.assertFalse((self.record.parent / "install.lock").exists())
        self.assertFalse(install.CACHE.exists())

    def test_changed_sources_or_phone(self):
        with patch.object(install, "sources", return_value="v2"), self.assertRaises(RuntimeError):
            install.deploy(self.args)
        self.installed.side_effect = [6]
        with self.assertRaises(RuntimeError):
            install.deploy(self.args)
        self.build.assert_not_called()

    def test_reused_or_expired_profile(self):
        for expiry in [self.expiry, self.now - dt.timedelta(days=1)]:
            self.verify.return_value = expiry
            with self.assertRaises(RuntimeError):
                install.deploy(self.args)
        self.execute.assert_not_called()
        self.assertEqual(self.state, json.loads(self.record.read_text()))

    def test_phone_changed_while_building(self):
        self.installed.side_effect = [4, 6]
        with self.assertRaises(RuntimeError):
            install.deploy(self.args)
        self.execute.assert_not_called()

    def test_failed_install_keeps_prior_record(self):
        self.installed.side_effect = [4, 4, 4]
        with self.assertRaises(RuntimeError):
            install.deploy(self.args)
        self.assertEqual(self.state, json.loads(self.record.read_text()))

    def test_refresh_verified_then_recorded(self):
        install.deploy(self.args)
        self.build.assert_called_once_with(self.state["team"], 5)
        self.assertEqual(self.execute.call_args.args[0][:5], ["xcrun", "devicectl", "device", "install", "app"])
        saved = json.loads(self.record.read_text())
        self.assertEqual(saved["build"], 5)
        self.assertEqual(saved["expires"], self.verify.return_value.isoformat())


if __name__ == "__main__":
    unittest.main()
