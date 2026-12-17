#!/usr/bin/env python3
"""In-namespace CDN mirror server for the offline sandbox.

Runs INSIDE the isolated network namespace on 127.0.0.1:80 (the sandbox pins
the Blizzard CDN hostnames to 127.0.0.1 via a private /etc/hosts). It serves
files from the shared mirror directory. On a cache miss it has NO internet, so
it drops a request into <mirror>/.requests/ for the host-side fetcher
(cdn_host_fetcher.py) and polls the mirror for the file to appear, then serves
it. This keeps the client network-isolated: it only ever talks to 127.0.0.1.
"""
import os, sys, time, base64
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

MIRROR = sys.argv[1] if len(sys.argv) > 1 else os.environ.get("CDN_MIRROR", "")
PORT = int(sys.argv[2]) if len(sys.argv) > 2 else 80
if not MIRROR:
    print("usage: cdn_mirror_server.py <mirror-dir> [port]", file=sys.stderr); sys.exit(2)

REQ = os.path.join(MIRROR, ".requests")
LOG = os.path.join(MIRROR, ".server.log")
os.makedirs(REQ, exist_ok=True)
WAIT_SECS = 30.0   # how long to wait for the host fetcher to supply a miss

def log(msg):
    try:
        with open(LOG, "a") as f:
            f.write(f"{time.strftime('%H:%M:%S')} {msg}\n")
    except Exception:
        pass

def mirror_path_for(path):
    rel = path.lstrip("/")
    return os.path.normpath(os.path.join(MIRROR, rel))

def request_fetch(path):
    name = base64.urlsafe_b64encode(path.encode()).decode()
    tmp = os.path.join(REQ, "." + name)
    fin = os.path.join(REQ, name)
    try:
        with open(tmp, "w") as f:
            f.write(path)
        os.replace(tmp, fin)
    except Exception as e:
        log(f"request_fetch error {e}")

class H(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"
    def log_message(self, *a):  # silence default stderr logging
        pass

    def _resolve(self):
        path = self.path.split("?", 1)[0]
        if not path.startswith("/tpr/") or ".." in path:
            return None, path
        dst = mirror_path_for(path)
        if not dst.startswith(os.path.abspath(MIRROR)):
            return None, path
        return dst, path

    def _ensure(self, dst, path):
        """Return 'ok' (file present), 'absent' (CDN 404 -> negative cached),
        or 'timeout' (fetch not finished in time)."""
        if os.path.exists(dst) and os.path.getsize(dst) > 0:
            return "ok"
        if os.path.exists(dst + ".absent"):
            return "absent"
        request_fetch(path)
        deadline = time.time() + WAIT_SECS
        while time.time() < deadline:
            if os.path.exists(dst) and os.path.getsize(dst) > 0:
                return "ok"
            if os.path.exists(dst + ".absent"):
                return "absent"
            time.sleep(0.1)
        return "ok" if (os.path.exists(dst) and os.path.getsize(dst) > 0) else "timeout"

    def _serve(self, head_only=False):
        dst, path = self._resolve()
        if dst is None:
            self.send_error(400, "bad path"); return
        if os.path.exists(dst) and os.path.getsize(dst) > 0:
            state = "ok"; hit = True
        else:
            hit = False; state = self._ensure(dst, path)
        if state == "absent":
            log(f"404 {path}")
            self.send_error(404, "not found"); return
        if state != "ok":
            log(f"503 {path}")
            self.send_error(503, "cdn file unavailable"); return
        size = os.path.getsize(dst)
        rng = self.headers.get("Range")
        start, end = 0, size - 1
        partial = False
        if rng and rng.startswith("bytes="):
            try:
                s, e = rng[6:].split("-", 1)
                start = int(s) if s else 0
                end = int(e) if e else size - 1
                end = min(end, size - 1)
                partial = True
            except ValueError:
                partial = False
        length = end - start + 1
        self.send_response(206 if partial else 200)
        self.send_header("Content-Type", "application/octet-stream")
        self.send_header("Content-Length", str(length))
        self.send_header("Accept-Ranges", "bytes")
        if partial:
            self.send_header("Content-Range", f"bytes {start}-{end}/{size}")
        self.end_headers()
        log(f"{'HIT ' if hit else 'FILL'} {206 if partial else 200} {length:>9} {path}")
        if head_only:
            return
        with open(dst, "rb") as f:
            f.seek(start)
            remaining = length
            while remaining > 0:
                chunk = f.read(min(65536, remaining))
                if not chunk:
                    break
                try:
                    self.wfile.write(chunk)
                except (BrokenPipeError, ConnectionResetError):
                    return
                remaining -= len(chunk)

    def do_GET(self):
        try:
            self._serve(head_only=False)
        except (BrokenPipeError, ConnectionResetError):
            self.close_connection = True
    def do_HEAD(self):
        try:
            self._serve(head_only=True)
        except (BrokenPipeError, ConnectionResetError):
            self.close_connection = True

def main():
    srv = ThreadingHTTPServer(("127.0.0.1", PORT), H)
    srv.daemon_threads = True
    log(f"server up on 127.0.0.1:{PORT} mirror={MIRROR}")
    srv.serve_forever()

if __name__ == "__main__":
    main()
