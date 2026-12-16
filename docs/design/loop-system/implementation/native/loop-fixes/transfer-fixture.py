"""Loopback only. Print the ephemeral port, then serve synthetic file bodies until stopped."""
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import time


class Transfer(BaseHTTPRequestHandler):
    def do_GET(self):
        if self.path not in ("/short", "/known", "/unknown"):
            self.send_error(404)
            return
        self.send_response(200)
        self.send_header("Content-Type", "application/octet-stream")
        if self.path != "/unknown":
            self.send_header("Content-Length", "65536")
        self.send_header("Connection", "close")
        self.end_headers()
        for index in range(4 if self.path == "/short" else 8):
            try:
                self.wfile.write(bytes([index]) * 8192)
                self.wfile.flush()
            except (BrokenPipeError, ConnectionResetError):
                return  # The cancellation test closes the socket during the response.
            time.sleep(0.08)


if __name__ == "__main__":
    with ThreadingHTTPServer(("127.0.0.1", 0), Transfer) as server:
        print(server.server_port, flush=True)
        try:
            server.serve_forever()
        except KeyboardInterrupt:
            pass
