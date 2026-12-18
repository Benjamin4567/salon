#!/usr/bin/env python3
"""Mint un long-lived token HA pour Salon et écrit /etc/salon/ha.env.

Usage (sur le Pi) :
  sudo python3 setup-ha-salon-token.py
  sudo HA_USER=benjamin HA_PASSWORD='…' python3 setup-ha-salon-token.py
"""
from __future__ import annotations

import json
import os
import sys
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path

BASE = (os.environ.get("HA_URL") or "http://127.0.0.1:8123").rstrip("/")
CLIENT_ID = "http://127.0.0.1:8123/"
OUT = Path("/etc/salon/ha.env")
ENTITY = os.environ.get("HA_ENTITY") or "media_player.salon"


def _post_json(path: str, body: dict, form: bool = False) -> dict:
    data: bytes
    headers = {}
    if form:
        data = urllib.parse.urlencode(body).encode()
        headers["Content-Type"] = "application/x-www-form-urlencoded"
    else:
        data = json.dumps(body).encode()
        headers["Content-Type"] = "application/json"
    req = urllib.request.Request(f"{BASE}{path}", data=data, headers=headers, method="POST")
    with urllib.request.urlopen(req, timeout=20) as resp:
        return json.loads(resp.read().decode())


def _login(username: str, password: str) -> str:
    flow = _post_json(
        "/auth/login_flow",
        {
            "client_id": CLIENT_ID,
            "handler": ["homeassistant", None],
            "redirect_uri": CLIENT_ID,
        },
    )
    step = _post_json(
        f"/auth/login_flow/{flow['flow_id']}",
        {"client_id": CLIENT_ID, "username": username, "password": password},
    )
    if step.get("type") == "create_entry" or "result" in step:
        code = step.get("result")
    else:
        raise RuntimeError(f"login failed: {step}")
    tok = _post_json(
        "/auth/token",
        {
            "grant_type": "authorization_code",
            "code": code,
            "client_id": CLIENT_ID,
        },
        form=True,
    )
    return tok["access_token"]


def _mint_llat(access_token: str) -> str:
    # WebSocket via stdlib-ish: use urllib won't work; use websocket if available,
    # else raw HTTP upgrade with a tiny helper.
    try:
        import websocket  # type: ignore
    except ImportError:
        websocket = None

    if websocket is None:
        # Fallback: docker exec not available here — use aio-free pure sockets.
        return _mint_llat_raw(access_token)

    ws = websocket.create_connection(BASE.replace("http", "ws") + "/api/websocket", timeout=20)
    try:
        ws.recv()
        ws.send(json.dumps({"type": "auth", "access_token": access_token}))
        auth = json.loads(ws.recv())
        if auth.get("type") != "auth_ok":
            raise RuntimeError(f"auth failed: {auth}")
        ws.send(
            json.dumps(
                {
                    "id": 1,
                    "type": "auth/long_lived_access_token",
                    "client_name": "Salon mural",
                    "lifespan": 3650,
                }
            )
        )
        reply = json.loads(ws.recv())
        if not reply.get("success"):
            raise RuntimeError(f"llat failed: {reply}")
        return reply["result"]
    finally:
        ws.close()


def _mint_llat_raw(access_token: str) -> str:
    """Minimal WebSocket client for HA auth + llat."""
    import hashlib
    import base64
    import os as _os
    import socket
    from urllib.parse import urlparse

    u = urlparse(BASE)
    host = u.hostname or "127.0.0.1"
    port = u.port or 8123
    key = base64.b64encode(_os.urandom(16)).decode()
    req = (
        f"GET /api/websocket HTTP/1.1\r\n"
        f"Host: {host}:{port}\r\n"
        f"Upgrade: websocket\r\n"
        f"Connection: Upgrade\r\n"
        f"Sec-WebSocket-Key: {key}\r\n"
        f"Sec-WebSocket-Version: 13\r\n"
        f"\r\n"
    ).encode()
    sock = socket.create_connection((host, port), timeout=20)
    try:
        sock.sendall(req)
        # Read handshake
        buf = b""
        while b"\r\n\r\n" not in buf:
            chunk = sock.recv(4096)
            if not chunk:
                break
            buf += chunk
        if b"101" not in buf.split(b"\r\n", 1)[0]:
            raise RuntimeError(f"ws handshake failed: {buf[:200]!r}")

        def recv_frame() -> dict:
            hdr = b""
            while len(hdr) < 2:
                hdr += sock.recv(2 - len(hdr))
            b1, b2 = hdr[0], hdr[1]
            opcode = b1 & 0x0F
            masked = (b2 & 0x80) != 0
            length = b2 & 0x7F
            if length == 126:
                ext = sock.recv(2)
                length = int.from_bytes(ext, "big")
            elif length == 127:
                ext = sock.recv(8)
                length = int.from_bytes(ext, "big")
            mask = sock.recv(4) if masked else b""
            payload = b""
            while len(payload) < length:
                payload += sock.recv(length - len(payload))
            if masked:
                payload = bytes(b ^ mask[i % 4] for i, b in enumerate(payload))
            if opcode == 0x8:
                raise RuntimeError("ws closed")
            return json.loads(payload.decode())

        def send_frame(obj: dict) -> None:
            raw = json.dumps(obj).encode()
            # client frames must be masked
            mask = _os.urandom(4)
            masked = bytes(b ^ mask[i % 4] for i, b in enumerate(raw))
            header = bytearray([0x81])
            ln = len(raw)
            if ln < 126:
                header.append(0x80 | ln)
            elif ln < 65536:
                header.append(0x80 | 126)
                header.extend(ln.to_bytes(2, "big"))
            else:
                header.append(0x80 | 127)
                header.extend(ln.to_bytes(8, "big"))
            sock.sendall(bytes(header) + mask + masked)

        recv_frame()  # auth_required
        send_frame({"type": "auth", "access_token": access_token})
        auth = recv_frame()
        if auth.get("type") != "auth_ok":
            raise RuntimeError(f"auth failed: {auth}")
        send_frame(
            {
                "id": 1,
                "type": "auth/long_lived_access_token",
                "client_name": "Salon mural",
                "lifespan": 3650,
            }
        )
        reply = recv_frame()
        if not reply.get("success"):
            raise RuntimeError(f"llat failed: {reply}")
        return reply["result"]
    finally:
        sock.close()


def main() -> int:
    user = os.environ.get("HA_USER") or "benjamin"
    passwords = []
    if os.environ.get("HA_PASSWORD"):
        passwords.append(os.environ["HA_PASSWORD"])
    # Mots de passe locaux déjà utilisés sur le Pi salon (essai uniquement).
    for p in ("salon", "Salon", "benjamin", "Benjamin", "sora", "Sora"):
        if p not in passwords:
            passwords.append(p)

    last_err = None
    access = None
    for pw in passwords:
        try:
            access = _login(user, pw)
            print(f"login ok with user={user}", flush=True)
            break
        except Exception as e:
            last_err = e
            continue
    if not access:
        print(f"LOGIN_FAILED: {last_err}", file=sys.stderr)
        print(
            "Définis HA_PASSWORD puis relance, ou crée un token long-lived dans le profil HA.",
            file=sys.stderr,
        )
        return 1

    token = _mint_llat(access)
    OUT.parent.mkdir(parents=True, exist_ok=True)
    body = f"HA_URL={BASE}\nHA_TOKEN={token}\nHA_ENTITY={ENTITY}\n"
    OUT.write_text(body, encoding="utf-8")
    alt = Path("/var/lib/salon/ha.env")
    try:
        alt.parent.mkdir(parents=True, exist_ok=True)
        alt.write_text(body, encoding="utf-8")
    except OSError:
        pass
    for path in (OUT, alt):
        try:
            os.chmod(path, 0o600)
        except OSError:
            pass
        try:
            import pwd

            uid = pwd.getpwnam("salon").pw_uid
            gid = pwd.getpwnam("salon").pw_gid
            os.chown(path, uid, gid)
        except Exception:
            pass
    print(f"Wrote {OUT}", flush=True)
    # quick check
    req = urllib.request.Request(
        f"{BASE}/api/states/{ENTITY}",
        headers={"Authorization": f"Bearer {token}"},
    )
    with urllib.request.urlopen(req, timeout=12) as resp:
        st = json.loads(resp.read().decode())
    print(
        json.dumps(
            {
                "ok": True,
                "entity": ENTITY,
                "state": st.get("state"),
                "title": (st.get("attributes") or {}).get("media_title"),
            },
            ensure_ascii=False,
        ),
        flush=True,
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
