"""Minimal SPA static server for staging Flutter Web testing on port 4173."""

from __future__ import annotations

import functools
import http.server
import sys
from pathlib import Path

ROOT = Path(sys.argv[1]).resolve() if len(sys.argv) > 1 else Path("build/web").resolve()
PORT = int(sys.argv[2]) if len(sys.argv) > 2 else 4173


class SPAHandler(http.server.SimpleHTTPRequestHandler):
    def do_GET(self) -> None:
        clean_path = self.path.split("?", 1)[0].split("#", 1)[0].lstrip("/")
        candidate = ROOT / clean_path
        if candidate.is_file():
            return super().do_GET()
        if candidate.is_dir() and (candidate / "index.html").is_file():
            self.path = f"/{clean_path}/index.html" if clean_path else "/index.html"
            return super().do_GET()
        self.path = "/index.html"
        return super().do_GET()

    def log_message(self, format: str, *args: object) -> None:
        pass


if __name__ == "__main__":
    handler = functools.partial(SPAHandler, directory=str(ROOT))
    server = http.server.ThreadingHTTPServer(("127.0.0.1", PORT), handler)
    print(f"Serving SPA {ROOT} at http://127.0.0.1:{PORT}", flush=True)
    server.serve_forever()
