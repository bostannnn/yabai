"""Loopback-only Kavita and Grimmory subset for the installed app walkthrough.

Start one process per clean simulator (18785) or emulator (18786). The first
login fails and the first catalog read fails. Retrying exercises real app
recovery. No requests are forwarded, and no credentials are saved or logged.
A separate invocation with --mode switches a running fixture.
"""
import argparse
import http.client
import json
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
import threading
import time
from urllib.parse import parse_qs, urlsplit
import zipfile

MODES = ("ready", "offline", "slow", "empty", "no-art", "paused", "partial", "hold-transfer", "empty-slow", "slow-no-art", "unreachable", "checking", "expired", "bad-file", "no-pages", "write-failed")
BOOK = Path(__file__).resolve().parent.parent / "fixtures" / "Tidal Atlas.cbz"
SERIES = ("Tidal Atlas", "Island Notes", "Small Craft", "Offshore", "Northern Passage")
USER = dict(id=1, username="reader", token="loop-local", refreshToken="loop-refresh", apiKey="loop-local")


class Catalog(ThreadingHTTPServer):
    # Concurrent cover requests must not starve the test control connection.
    request_queue_size = 64

    def __init__(self, port, mode):
        super().__init__(("127.0.0.1", port), Handler)
        self.lock = threading.Lock()
        # Called with a walk's name when it starts, by a runner that gives several walks one server.
        self.on_walk = None
        self.reset(mode)
        self.book = BOOK.read_bytes()
        with zipfile.ZipFile(BOOK) as archive:
            pages = sorted(n for n in archive.namelist() if n.lower().endswith((".png", ".jpg", ".jpeg")))
            self.pages = [archive.read(page) for page in pages]
        assert len(self.pages) == 4

    def reset(self, mode, titles=0):
        """A server as it is at its start, with `titles` more series."""
        self.epub = mode == "epub"
        self.mode = mode
        self.series = SERIES + tuple(f"Coastal chart {n}" for n in range(1, titles + 1))
        self.hold_first_download = False
        self.catalog_requested = threading.Event()
        self.catalog_ready = threading.Event()
        self.transfer_started = threading.Event()
        self.transfer_released = threading.Event()
        self.transfer_expired = threading.Event()
        self.transfers = []


class Handler(BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def send(self, value, status=200, mime="application/json"):
        body = value if isinstance(value, bytes) else json.dumps(value).encode()
        self.send_response(status)
        self.send_header("Content-Type", mime)
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Cache-Control", "no-store")
        self.end_headers()
        try:
            self.wfile.write(body)
        except (BrokenPipeError, ConnectionResetError):
            pass

    def transfer(self, chapter, partial, hold=False):
        # Advertise the actual archive size. A premature EOF exercises the
        # transport's short-read path, distinct from a complete but bad archive.
        srv = self.server
        data = srv.book
        # Leave at least one full 8 KiB buffer for the stream progress callback.
        prefix = min(len(data) - 1, max(8192, len(data) // 2))
        sent = data[:prefix] if partial else data
        self.send_response(200)
        self.send_header("Content-Type", "application/octet-stream")
        self.send_header("Content-Length", str(len(data)))
        self.send_header("Cache-Control", "no-store")
        self.end_headers()
        try:
            self.wfile.write(sent)
            self.wfile.flush()
        except (BrokenPipeError, ConnectionResetError):
            return
        with srv.lock:
            srv.transfers.append(dict(chapter=chapter, written=len(sent), expected=len(data)))
        if hold:
            srv.transfer_started.set()
            if not srv.transfer_released.wait(60):
                srv.transfer_expired.set()
            self.close_connection = True
        elif partial:
            # Give both UI drivers time to open the queue and inspect progress.
            time.sleep(12)
            self.close_connection = True

    def do_POST(self):
        self.rfile.read(int(self.headers.get("Content-Length", "0")))
        self.do_GET()

    def do_PUT(self):
        self.do_POST()

    def do_GET(self):
        path = urlsplit(self.path)
        route = path.path.lower()
        params = parse_qs(path.query)
        srv = self.server
        if self.command == "POST" and route.startswith("/fixture/walk/"):
            if srv.on_walk:
                srv.on_walk(path.path.rsplit("/", 1)[-1])
            return self.send({})
        if self.command == "POST" and route == "/fixture/ready" and srv.mode == "hold-catalog":
            # Do not let a quick UI driver release an as-yet unstarted sync.
            if not srv.catalog_requested.wait(4):
                return self.send({"message": "No catalog request to release"}, 409)
        with srv.lock:
            if self.command == "POST" and route.startswith("/fixture/"):
                mode = route.split("/")[-1]
                if mode not in MODES:
                    return self.send({}, 400)
                if mode == "ready" and srv.mode == "hold-transfer":
                    if not srv.transfer_started.is_set() or srv.transfer_expired.is_set():
                        return self.send({"message": "No active transfer to release"}, 409)
                    srv.transfer_released.set()
                srv.mode = mode
                if mode == "ready":
                    srv.catalog_ready.set()
                return self.send({"mode": mode})
            mode = srv.mode
            if route == "/api/download/chapter" and srv.hold_first_download and mode == "ready":
                srv.hold_first_download = False
                mode = "paused"
            if route == "/api/account/login" and mode == "reject":
                srv.mode = "sync-error"
            if route == "/api/series/all-v2" and mode == "sync-error":
                srv.mode = "ready"
        print(self.command, route, mode, flush=True)
        if mode == "drop-sync" and route == "/api/series/all-v2":
            with srv.lock:
                srv.mode = "unreachable"
            mode = "unreachable"
        if mode == "unreachable":
            self.close_connection = True
            return
        if mode == "checking" and route in ("/api/account", "/api/account/login", "/api/library/libraries"):
            time.sleep(2.8)
        if mode == "expired":
            return self.send({"message": "Session expired"}, 401)
        if mode == "write-failed" and self.command in ("POST", "PUT") and route not in ("/api/readinglist/lists", "/api/series/all-v2"):
            return self.send({}, 503)
        if mode == "offline":
            return self.send({}, 503)
        if route in ("/api/v1/auth/login", "/api/v1/auth/refresh"):
            return self.send(dict(accessToken="loop-local", refreshToken="loop-refresh"))
        if route == "/api/v1/users/me":
            return self.send(dict(id=1))
        if route == "/api/v1/libraries":
            return self.send([dict(id=1, name="Test voyage")])
        if route == "/api/magic-shelves":
            return self.send([dict(id=42, name="Short crossings", filterJson="{}", isPublic=False)])
        if route == "/api/v1/app/books/ids":
            return self.send([1, 2, 4, 5])
        if route == "/api/v1/shelves":
            return self.send([dict(id=19, name="Sea routes", userId=1, isPublic=False)])
        if route == "/api/v1/shelves/19/books":
            return self.send([dict(id=i) for i in (1, 2, 3)])
        if route in ("/api/v1/books", "/api/v1/libraries/1/book") or route.startswith("/api/v1/books/"):
            if route.endswith("/content"):
                return self.send(BOOK.with_name("Island Hours.epub").read_bytes(), mime="application/epub+zip")
            if "cover" in route or "thumbnail" in route:
                return self.send(srv.pages[0], mime="image/png" if srv.pages[0].startswith(b"\x89PNG") else "image/jpeg")
            books = [dict(id=i, libraryId=1, primaryFile=dict(id=10+i, bookType="EPUB", fileName=name+".epub"),
                          metadata=dict(title=name, authors=["E. North"], pageCount=100+i, genres=["Travel"],
                                        description="An island journey.")) for i, name in enumerate(srv.series, 1)]
            identifier = route.rsplit("/", 1)[-1]
            return self.send(books[int(identifier)-1] if identifier in {"1","2","3","4","5"} else books)
        if route == "/api/readinglist":
            return self.send(dict(id=41, title="Harbor crossing", ownerUserName="reader", itemCount=3))
        if route == "/api/account/login":
            if mode == "reject":
                time.sleep(3)
                return self.send({"message": "Sign-in failed"}, 401)
            return self.send(USER)
        if route in ("/api/account", "/api/account/refresh-token", "/api/plugin/authenticate"):
            return self.send(USER)
        if route == "/api/library/libraries":
            return self.send([dict(id=1, name="Local Test", type=0)])
        if route == "/api/series/all-v2":
            # The grid test releases the first catalog only after inspecting
            # the real loading UI. Never strand a request if the test fails.
            if mode == "hold-catalog":
                srv.catalog_requested.set()
                if not srv.catalog_ready.wait(25):
                    return self.send({}, 503)
            if mode == "sync-error":
                time.sleep(3.5)
                return self.send({}, 503)
            if mode in ("slow", "empty-slow", "slow-no-art"):
                time.sleep(4)
            return self.send([] if mode in ("empty", "empty-slow") else [
                dict(id=i, name=name, libraryId=1, libraryName="Local Test", format=3 if srv.epub and i in (2, 3) else 1,
                     pages=12 if i == 1 else 4, writers=[dict(name="E. North")],
                     genres=[dict(title="Travel")], tags=[dict(title="Coastal")])
                for i, name in enumerate(srv.series, 1)])
        if route == "/api/readinglist/lists":
            return self.send([dict(id=41, title="Harbor crossing", ownerUserName="reader",
                                   promoted=False, itemCount=3)])
        if route == "/api/readinglist/items":
            return self.send([dict(id=501+i, order=i, chapterId=chapter)
                              for i, chapter in enumerate((11, 12, 13))])
        if route == "/api/collection":
            return self.send([dict(id=51, title="Coastal paths", owner="librarian", promoted=True,
                                   source=0, itemCount=2)])
        if route == "/api/series/series-by-collection":
            return self.send([dict(id=i, name=srv.series[i-1], libraryId=1, libraryName="Local Test", format=1)
                              for i in (1, 2)])
        if route == "/api/series/series-detail":
            i = int(params.get("seriesId", ["1"])[0])
            epub = srv.epub and i in (2, 3)
            suffix = ".epub" if epub else ".cbz"
            return self.send(dict(chapters=[
                dict(id=i*10+j, title=name, number=str(j), range=str(j),
                     minNumber=j, maxNumber=j, volumeId=i, pages=4, pagesRead=0,
                     summary="A journey through the islands.", writers=[dict(name="E. North")],
                     files=[dict(fileName=name+suffix, filePath="/books/"+name+suffix, extension=suffix, format=3 if epub else 1)])
                for j, name in enumerate(("Arrival", "Headlands", "Crossing") if i == 1 else [srv.series[i-1]], 1)]))
        if route.startswith("/api/image/") or route in ("/api/reader/image", "/api/reader/thumbnail"):
            if mode in ("no-art", "slow-no-art"):
                return self.send({}, 404)
            page = int(params.get("page", params.get("pageNum", ["0"]))[0]) % len(srv.pages)
            data = srv.pages[page]
            return self.send(data, mime="image/png" if data.startswith(b"\x89PNG") else "image/jpeg")
        if route == "/api/download/chapter":
            if mode == "bad-file":
                return self.send(b"Damaged test archive", mime="application/octet-stream")
            if mode == "no-pages":
                import io
                with io.BytesIO() as data:
                    with zipfile.ZipFile(data, "w") as archive:
                        archive.writestr("description.txt", "No images in this archive")
                    return self.send(data.getvalue(), mime="application/octet-stream")
            if mode == "paused":
                time.sleep(30)
            if srv.epub and params.get("chapterId", [""])[0] in ("21", "31"):
                return self.send(BOOK.with_name("Island Hours.epub").read_bytes(), mime="application/epub+zip")
            return self.transfer(params.get("chapterId", [""])[0], mode in ("partial", "hold-transfer"),
                                 hold=mode == "hold-transfer")
        if route in ("/api/reader/get-progress", "/api/reader/chapter-info", "/api/series/metadata",
                     "/api/chapter/chapter-detail-plus"):
            return self.send({})
        return self.send([])


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--port", type=int, choices=(18785, 18786), default=18785)
    parser.add_argument("--mode", choices=MODES, help="Change a running fixture")
    parser.add_argument("--ready", action="store_true", help="Skip initial login and sync errors")
    args = parser.parse_args()
    if args.mode:
        client = http.client.HTTPConnection("127.0.0.1", args.port, timeout=5)
        client.request("POST", "/fixture/"+args.mode)
        result = client.getresponse()
        assert result.status == 200 and json.load(result)["mode"] == args.mode
    else:
        with Catalog(args.port, "ready" if args.ready else "reject") as catalog:
            catalog.serve_forever()
