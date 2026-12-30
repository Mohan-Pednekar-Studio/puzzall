"""Test-only static mount mirroring the public /web/ URL and exact generated Pages headers."""
import re
from functools import partial
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import urlsplit

ROOT = Path("dist").resolve()
HEADERS = []
for line in (ROOT / "_headers").read_text(encoding="utf-8").splitlines():
    if line.startswith("  "):
        key, value = line.strip().split(":", 1)
        HEADERS.append((key, value.strip()))


# Reproduce only the previous worker's faulty response behavior using the same
# verified runtime inventory. This fixture is never part of a deployment.
LEGACY_WORKER = (ROOT / "service-worker.js").read_text(encoding="utf-8")
version_match = re.search(r'^const VERSION="([a-f0-9]{20})"', LEGACY_WORKER, re.MULTILINE)
assert version_match is not None
current_version = version_match.group(1)
legacy_version = ("1" if current_version[0] == "0" else "0") + current_version[1:]
LEGACY_WORKER = LEGACY_WORKER.replace('const VERSION="' + current_version + '"', 'const VERSION="' + legacy_version + '"', 1)
old_request = "const request=new Request(url,{cache:'reload',redirect:'error'})"
old_navigation = "e.respondWith(navigationResponse())"
assert LEGACY_WORKER.count(old_request) == LEGACY_WORKER.count(old_navigation) == 1
LEGACY_WORKER = LEGACY_WORKER.replace(old_request, "const request=new Request(new URL(path,scope),{cache:'reload'})")
LEGACY_WORKER = LEGACY_WORKER.replace(old_navigation, "e.respondWith(verifiedAsset('./index.html'))")


class NestedPreview(SimpleHTTPRequestHandler):
    def do_GET(self):
        # The test toggles only the worker script response through a test-only
        # cookie. The URL and registration scope stay identical across updates.
        path = urlsplit(self.path).path
        if path == "/web/service-worker.js" and "pentastellar-test-worker=legacy" in self.headers.get("Cookie", "").split("; "):
            data = LEGACY_WORKER.encode("utf-8")
            self.send_response(200)
            self.send_header("Content-Type", "text/javascript; charset=utf-8")
            self.send_header("Content-Length", str(len(data)))
            self.end_headers()
            self.wfile.write(data)
            return
        if path == "/upgrade-probe":
            # Same origin but outside the worker scope: observe activation after
            # the old client closes without creating another controlled client.
            data = b'<!doctype html><title>Worker update probe</title>'
            self.send_response(200)
            self.send_header("Content-Type", "text/html; charset=utf-8")
            self.send_header("Content-Length", str(len(data)))
            self.end_headers()
            self.wfile.write(data)
            return
        # Match Pages' clean URL behavior: actual directory indexes are served
        # at the canonical slash, not an index.html URL.
        if path in ("/web", "/web/index.html"):
            self.send_response(308)
            self.send_header("Location", "/web/")
            self.send_header("Content-Length", "0")
            self.end_headers()
            return
        # Reproduce the actual custom-host Cloudflare Analytics HTML mutation
        # during a worker upgrade. Nothing here is staged or deployed.
        if path == "/web/" and "pentastellar-test-transform=beacon" in self.headers.get("Cookie", "").split("; "):
            data = (ROOT / "index.html").read_bytes()
            marker = b"</body></html>"
            assert data.count(marker) == 1
            beacon = b'<script type="module" src="https://static.cloudflareinsights.com/beacon.min.js" data-cf-beacon=\'{"token":"fixture-only"}\' crossorigin="anonymous"></script>\n'
            data = data.replace(marker, beacon + marker)
            self.send_response(200)
            self.send_header("Content-Type", "text/html; charset=utf-8")
            self.send_header("Content-Length", str(len(data)))
            self.end_headers()
            self.wfile.write(data)
            return
        # Test-only document with a script not in the exact deployment CSP hashes.
        if urlsplit(self.path).path == "/web/csp-probe":
            data = b'<!doctype html><p id="probe">Not executed</p><script>document.getElementById("probe").textContent="Unexpected execution"</script>'
            self.send_response(200)
            self.send_header("Content-Type", "text/html; charset=utf-8")
            self.send_header("Content-Length", str(len(data)))
            self.end_headers()
            self.wfile.write(data)
            return
        super().do_GET()

    def translate_path(self, path):
        if path == "/web" or path.startswith("/web/"):
            path = path[4:] or "/"
        return super().translate_path(path)

    def end_headers(self):
        if urlsplit(self.path).path.startswith("/web/"):
            for key, value in HEADERS:
                self.send_header(key, value)
        super().end_headers()


if __name__ == "__main__":
    ThreadingHTTPServer(("127.0.0.1", 4173), partial(NestedPreview, directory=str(ROOT))).serve_forever()
