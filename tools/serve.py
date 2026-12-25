"""Serves dist/ with HTTP Range support, for trying downloads from a phone.

  python tools/serve.py dist            then: adb reverse tcp:8000 tcp:8000
  catalog URL in the app: http://127.0.0.1:8000/catalog.json
"""
import functools
import http.server
import os
import re
import sys


class RangeHandler(http.server.SimpleHTTPRequestHandler):
    def send_head(self):
        match = re.fullmatch(r"bytes=(\d+)-", self.headers.get("Range", ""))
        path = self.translate_path(self.path)
        if not match or not os.path.isfile(path):
            return super().send_head()
        size, start = os.path.getsize(path), int(match.group(1))
        if start >= size:
            self.send_error(416)
            return None
        f = open(path, "rb")
        f.seek(start)
        self.send_response(206)
        self.send_header("Content-Type", self.guess_type(path))
        self.send_header("Content-Range", f"bytes {start}-{size - 1}/{size}")
        self.send_header("Content-Length", str(size - start))
        self.end_headers()
        return f


if __name__ == "__main__":
    folder = sys.argv[1] if len(sys.argv) > 1 else "dist"
    handler = functools.partial(RangeHandler, directory=folder)
    # Localhost only; phones reach it through adb reverse.
    http.server.ThreadingHTTPServer(("127.0.0.1", 8000), handler).serve_forever()
