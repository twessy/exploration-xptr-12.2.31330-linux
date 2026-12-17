#!/usr/bin/env python3
"""Host-side CDN fetcher for the offline sandbox.

Runs on the HOST (which has internet). Watches a shared requests directory and
fetches the requested Blizzard CDN paths (tpr/wow/...) into a shared mirror
directory. The isolated client never touches the network: the in-namespace
HTTP server (cdn_mirror_server.py) delegates misses here over the shared
filesystem.

Only anonymous, public CDN data files are fetched. No account, no identity, no
Battle.net auth. A generic User-Agent is used; nothing about the user is sent.
"""
import os, sys, time, urllib.request, urllib.error, tempfile, traceback

MIRROR = sys.argv[1] if len(sys.argv) > 1 else os.environ.get("CDN_MIRROR", "")
if not MIRROR:
    print("usage: cdn_host_fetcher.py <mirror-dir>", file=sys.stderr); sys.exit(2)

REQ = os.path.join(MIRROR, ".requests")
LOG = os.path.join(MIRROR, ".fetcher.log")
os.makedirs(REQ, exist_ok=True)

# Public CDN hosts to try, in order. Resolved normally on the host.
CDN_HOSTS = ["http://level3.blizzard.com", "http://us.cdn.blizzard.com"]
UA = "blizzard-agent/1.0"

def log(msg):
    line = f"{time.strftime('%H:%M:%S')} {msg}\n"
    try:
        with open(LOG, "a") as f:
            f.write(line)
    except Exception:
        pass
    print(line, end="", flush=True)

def fetch(path):
    """Fetch CDN path (begins with /tpr/...) from the first host that serves it.
    Returns bytes or None."""
    last = None
    for host in CDN_HOSTS:
        url = host + path
        try:
            req = urllib.request.Request(url, headers={"User-Agent": UA})
            with urllib.request.urlopen(req, timeout=60) as r:
                data = r.read()
            log(f"OK   {len(data):>10} bytes  {url}")
            return data
        except urllib.error.HTTPError as e:
            last = f"HTTP {e.code}"
            log(f"MISS {last:>14}  {url}")
        except Exception as e:
            last = str(e)
            log(f"ERR  {last[:14]:>14}  {url}")
    log(f"FAIL all hosts for {path} ({last})")
    return None

def mirror_path_for(path):
    # path like /tpr/wow/data/22/9b/<ekey>  -> MIRROR/tpr/wow/data/22/9b/<ekey>
    rel = path.lstrip("/")
    return os.path.join(MIRROR, rel)

def handle_request(reqfile):
    try:
        with open(reqfile) as f:
            path = f.read().strip()
    except FileNotFoundError:
        return
    if not path.startswith("/tpr/") or ".." in path:
        log(f"reject bad path {path!r}")
        try: os.remove(reqfile)
        except OSError: pass
        return
    dst = mirror_path_for(path)
    if os.path.exists(dst) and os.path.getsize(dst) > 0:
        try: os.remove(reqfile)
        except OSError: pass
        return
    data = fetch(path)
    os.makedirs(os.path.dirname(dst), exist_ok=True)
    if data is not None:
        fd, tmp = tempfile.mkstemp(dir=os.path.dirname(dst))
        with os.fdopen(fd, "wb") as f:
            f.write(data)
        os.replace(tmp, dst)  # atomic; server may be polling
    else:
        # Negative cache: the CDN genuinely lacks this file (e.g. the all-zeros
        # config sentinel). Mark it absent so the in-namespace server returns 404
        # instantly instead of stalling the client for the full poll timeout.
        try:
            open(dst + ".absent", "w").close()
        except OSError:
            pass
    try: os.remove(reqfile)
    except OSError: pass

def main():
    log(f"fetcher up, mirror={MIRROR}")
    while True:
        try:
            entries = sorted(os.listdir(REQ))
        except FileNotFoundError:
            os.makedirs(REQ, exist_ok=True); entries = []
        if not entries:
            time.sleep(0.2); continue
        for name in entries:
            rf = os.path.join(REQ, name)
            if os.path.isfile(rf):
                try:
                    handle_request(rf)
                except Exception:
                    log("exception:\n" + traceback.format_exc())
                    try: os.remove(rf)
                    except OSError: pass

if __name__ == "__main__":
    main()
