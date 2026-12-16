"""Exercise both native clients with a disposable loopback Kavita and a real chapter.

The server and test-only credentials must already exist. The proxy accepts only a login
and the supplied chapter. It deliberately cuts the first download and forwards the retry.
"""
import argparse
import hashlib
from http.client import HTTPConnection
from http.server import BaseHTTPRequestHandler, HTTPServer
import os
from pathlib import Path
import subprocess
import threading
import time
from urllib.parse import parse_qs, urlsplit


class CutOnce(BaseHTTPRequestHandler):
    def log_message(self, *_):
        # The request query can contain a Kavita API key.
        pass

    def do_POST(self):
        if self.path.lower() != "/api/account/login":
            return self.send_error(404)
        length = int(self.headers.get("Content-Length", 0))
        if not 0 < length < 8192:
            return self.send_error(400)
        self.forward(self.rfile.read(length))

    def do_GET(self):
        url = urlsplit(self.path)
        if url.path.lower() != "/api/download/chapter" or (
            parse_qs(url.query).get("chapterId") != [str(self.server.chapter)]
        ):
            return self.send_error(404)
        self.forward(None)

    def forward(self, body):
        headers = {key: self.headers[key] for key in ("Content-Type", "Authorization", "x-api-key")
                   if key in self.headers}
        client = HTTPConnection("127.0.0.1", self.server.upstream, timeout=15)
        try:
            client.request(self.command, self.path, body, headers)
            with client.getresponse() as response:
                self.send_response(response.status)
                self.send_header("Content-Type", response.getheader("Content-Type", "application/octet-stream"))
                self.send_header("Connection", "close")
                if response.status != 200:
                    self.end_headers()
                    print(self.command, response.status, flush=True)
                    return
                if body is not None:
                    self.end_headers()
                    self.wfile.write(response.read())
                    self.server.logins += 1
                    return
                expected = self.server.book.stat().st_size
                declared = response.getheader("Content-Length")
                if declared != str(expected):
                    raise ValueError("Kavita must serve the original chapter with its exact length")
                self.send_header("Content-Length", declared)
                self.end_headers()
                limit = min(65536, expected // 2) if not self.server.sent else expected
                sent = 0
                while sent < limit:
                    chunk = response.read(min(8192, limit - sent))
                    if not chunk:
                        break
                    self.wfile.write(chunk)
                    sent += len(chunk)
                if limit < expected:
                    # Let both clients consume a real, slow response before cutting
                    # the connection. An immediate reset can discard buffered bytes.
                    self.wfile.flush()
                    time.sleep(1)
                self.server.sent.append(sent)
                print(f"Chapter {self.server.chapter} · {sent} of {expected} bytes", flush=True)
        finally:
            client.close()


def exercise(args, platform):
    command = (["./gradlew", "--offline", "--max-workers=2", ":data:kavita:test", "--rerun",
                "--tests", "*.LoopKavitaInterruptionTest"] if platform == "Android"
               else ["ios/scripts/kit-test.sh", "--filter", "LoopKavitaInterruptionTest"])
    with HTTPServer(("127.0.0.1", 0), CutOnce) as server:
        server.book, server.chapter, server.upstream = args.book, args.chapter, args.port
        server.logins, server.sent = 0, []
        thread = threading.Thread(target=server.serve_forever, daemon=True)
        thread.start()
        try:
            env = dict(os.environ, YABAI_KAVITA_QA_PORT=str(server.server_port),
                       YABAI_KAVITA_QA_CHAPTER=str(args.chapter), YABAI_KAVITA_QA_AUTH=str(args.auth.resolve()),
                       YABAI_KAVITA_QA_BOOK=str(args.book.resolve()))
            subprocess.run(command, env=env, cwd=Path(__file__).resolve().parents[6], check=True, timeout=600)
        finally:
            server.shutdown()
            thread.join()
    size = args.book.stat().st_size
    if server.logins != 1 or server.sent != [min(65536, size // 2), size]:
        raise RuntimeError(f"{platform} did not complete the required login, interrupted chapter and retry")
    print(platform, "verified", size, "bytes", hashlib.sha256(args.book.read_bytes()).hexdigest(), flush=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--port", type=int, required=True)
    parser.add_argument("--chapter", type=int, required=True)
    parser.add_argument("--auth", type=Path, required=True, help="Private JSON file for the disposable user")
    parser.add_argument("--book", type=Path, required=True, help="Original generated chapter file")
    parser.add_argument("--platform", choices=("Android", "iOS"), action="append")
    args = parser.parse_args()
    if args.auth.stat().st_mode & 0o077:
        parser.error("Use a private credentials file")
    if args.book.stat().st_size < 16384:
        parser.error("Use a chapter of at least 16 KiB for the partial read")
    for platform in args.platform or ("Android", "iOS"):
        exercise(args, platform)
