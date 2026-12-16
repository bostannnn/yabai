"""Offline regression checks for the evidence collected by --scenario resume."""
from contextlib import closing
import hashlib
import http.client
import json
import os
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

import run_server_walk as walk


class TransferEvidenceTests(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.out = Path(folder.name)
        self.book = walk.BOOK.read_bytes()

    def test_release_requires_live_transfer_and_next_request_is_complete(self):
        with walk.fixture(0, "resume", self.out) as server:
            def connect():
                return http.client.HTTPConnection("127.0.0.1", server.server_port, timeout=5)

            def mode(name):
                with closing(connect()) as control:
                    control.request("POST", "/fixture/" + name)
                    with control.getresponse() as response:
                        response.read()
                        return response.status

            self.assertEqual(mode("hold-transfer"), 200)
            self.assertEqual(mode("ready"), 409)
            url = "/api/download/chapter?chapterId=21"
            with closing(connect()) as first:
                first.request("GET", url)
                with first.getresponse() as response:
                    self.assertTrue(server.transfer_started.wait(3))
                    self.assertEqual(response.length, len(self.book))
                    prefix = response.read(8192)
                    self.assertEqual(prefix, self.book[:8192])
                    self.assertFalse(server.transfer_released.is_set())
            self.assertEqual(mode("ready"), 200)
            with closing(connect()) as second:
                second.request("GET", url)
                with second.getresponse() as response:
                    self.assertEqual(response.read(), self.book)
        walk.check_transfer(self.out, "resume")

    def test_wrong_chapter_or_out_of_order_retry_is_rejected(self):
        partial = dict(chapter="21", written=8192, expected=len(self.book))
        saved = dict(partial, written=len(self.book))
        for attempts in ([partial], [saved, partial], [partial, dict(saved, chapter="11")]):
            with self.subTest(attempts=attempts):
                (self.out / "transfers.json").write_text(json.dumps(attempts))
                with self.assertRaises(RuntimeError):
                    walk.check_transfer(self.out, "resume")

    def test_android_rejects_exposed_partial_or_leftover_temporary_file(self):
        for finished, files in ((False, "book.cbz"), (True, "book.cbz.tmp"), (True, "book.cbz\nbook.cbz.tmp")):
            with self.subTest(files=files), patch.object(walk, "run", return_value=files):
                with self.assertRaises(RuntimeError):
                    walk.verify_android_archive([], "demo", self.out, finished=finished)

    def test_package_replacement_refuses_unrelated_emulators_before_install(self):
        with patch.object(walk, "run", return_value="Pixel_7\nOK") as run:
            with self.assertRaises(ValueError):
                walk.replace_debug_app(["adb"], "demo", self.out)
            run.assert_called_once_with("adb", "emu", "avd", "name")

    def test_replacement_refuses_release_or_non_increasing_version_before_install(self):
        tool = self.out / "build-tools/36.1.0/aapt"
        tool.parent.mkdir(parents=True)
        tool.touch()
        for version, debug in ((55, False), (54, True), (53, True)):
            info = f"package: name='demo' versionCode='{version}'"
            if debug:
                info += "\napplication-debuggable"
            replies = ["loop_110_upgrade\nOK", info, "versionCode=54 DEBUGGABLE",
                       "package:/data/app/demo/base.apk", "a" * 64]
            with self.subTest(version=version, debug=debug), patch.dict(os.environ, ANDROID_HOME=str(self.out)), \
                    patch.object(walk, "run", side_effect=replies) as run:
                with self.assertRaises(ValueError):
                    walk.replace_debug_app(["adb"], "demo", self.out)
                self.assertFalse(any("install" in call.args for call in run.call_args_list))

    def test_completion_requires_exact_bytes_even_when_size_matches(self):
        with self.assertRaises(RuntimeError):
            walk.verify_completed_archive(self.book[::-1], "book.cbz", self.out)
        self.assertFalse((self.out / "archive.json").exists())
        walk.verify_completed_archive(self.book, "book.cbz", self.out)
        record = json.loads((self.out / "archive.json").read_text())
        self.assertEqual(record["sha256"], hashlib.sha256(self.book).hexdigest())


if __name__ == "__main__":
    unittest.main()
