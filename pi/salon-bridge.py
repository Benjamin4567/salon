#!/usr/bin/env python3
"""Pont local — le bascule Chromium est désactivé (DRM conflict avec flutter-pi).

Les routes /ls et /home restent pour compat, mais /ls ne tue plus le mural :
on renvoie un hint pour utiliser la page Flutter intégrée.
"""
from __future__ import annotations

import json
import subprocess
from http.server import BaseHTTPRequestHandler, HTTPServer

HOST = "127.0.0.1"
PORT = 8099


def _run(cmd: list[str]) -> None:
    subprocess.Popen(
        cmd,
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
        start_new_session=True,
    )


class Handler(BaseHTTPRequestHandler):
    def log_message(self, fmt: str, *args) -> None:  # noqa: A003
        return

    def _json(self, code: int, payload: dict) -> None:
        body = json.dumps(payload).encode("utf-8")
        self.send_response(code)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Access-Control-Allow-Origin", "*")
        self.end_headers()
        self.wfile.write(body)

    def do_OPTIONS(self) -> None:  # noqa: N802
        self.send_response(204)
        self.send_header("Access-Control-Allow-Origin", "*")
        self.send_header("Access-Control-Allow-Methods", "GET, POST, OPTIONS")
        self.send_header("Access-Control-Allow-Headers", "*")
        self.end_headers()

    def do_GET(self) -> None:  # noqa: N802
        path = self.path.split("?", 1)[0]
        if path in ("/ls", "/lausanne"):
            # Ne plus basculer vers Chromium : ça plantait (drmSetMaster busy).
            self._json(
                200,
                {
                    "ok": True,
                    "mode": "embedded",
                    "hint": "Utilise la page Flutter Lausanne-Sport (rail ballon)",
                },
            )
            return
        if path in ("/home", "/salon", "/back"):
            _run(["systemctl", "start", "salon.service"])
            self._json(200, {"ok": True, "mode": "salon"})
            return
        if path == "/status":
            self._json(200, {"ok": True, "service": "salon-bridge", "ls": "embedded"})
            return
        self._json(404, {"ok": False, "error": "not found"})

    def do_POST(self) -> None:  # noqa: N802
        self.do_GET()


def main() -> None:
    httpd = HTTPServer((HOST, PORT), Handler)
    httpd.serve_forever()


if __name__ == "__main__":
    main()
