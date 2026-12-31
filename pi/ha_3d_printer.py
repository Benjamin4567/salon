#!/usr/bin/env python3
"""État + commandes de l'imprimante 3D Prusa MK4 via Home Assistant.

Usage:
  python3 ha_3d_printer.py
  python3 ha_3d_printer.py enable
  python3 ha_3d_printer.py press button.prusa_mk4_mettre_en_pause_la_tache
Stdout JSON unique. Aucun token n'est affiché.
"""
from __future__ import annotations

import base64
import hashlib
import json
import os
import socket
import struct
import sys
import time
import urllib.error
import urllib.request
from pathlib import Path

ENV_PATHS = (
    Path("/var/lib/salon/ha.env"),
    Path("/etc/salon/ha.env"),
)
REGISTRY_PATHS = (
    Path("/var/lib/homeassistant/.storage/core.entity_registry"),
    Path("/config/.storage/core.entity_registry"),
)
PREVIEW_PATH = Path("/var/lib/salon/prusa_preview.jpg")
PLATFORM = "prusalink"
DEVICE_PREFIX = "prusa_mk4"

STATE_LABELS = {
    "idle": "Au repos",
    "busy": "Occupée",
    "printing": "Impression",
    "paused": "En pause",
    "finished": "Terminée",
    "stopped": "Arrêtée",
    "error": "Erreur",
    "attention": "Attention",
    "ready": "Prête",
    "unavailable": "Indisponible",
    "unknown": "Inconnu",
}


def _emit(payload: dict) -> None:
    print(json.dumps(payload, ensure_ascii=False), flush=True)


def _load_env() -> dict[str, str]:
    out: dict[str, str] = {}
    for p in ENV_PATHS:
        try:
            if not p.is_file():
                continue
            for line in p.read_text(encoding="utf-8").splitlines():
                s = line.strip()
                if not s or s.startswith("#") or "=" not in s:
                    continue
                k, v = s.split("=", 1)
                out[k.strip()] = v.strip().strip('"').strip("'")
        except PermissionError:
            continue
    for k in ("HA_URL", "HA_TOKEN"):
        if os.environ.get(k):
            out[k] = os.environ[k].strip()
    return out


def _ha() -> tuple[str, str]:
    env = _load_env()
    token = (env.get("HA_TOKEN") or "").strip()
    if not token:
        raise RuntimeError("NO_TOKEN")
    url = (env.get("HA_URL") or "http://127.0.0.1:8123").rstrip("/")
    return url, token


def _request(path: str, *, data: bytes | None = None, method: str | None = None, timeout: int = 12):
    url, token = _ha()
    req = urllib.request.Request(
        f"{url}{path}",
        data=data,
        method=method or ("POST" if data is not None else "GET"),
        headers={
            "Authorization": f"Bearer {token}",
            "Content-Type": "application/json",
        },
    )
    with urllib.request.urlopen(req, timeout=timeout) as resp:
        raw = resp.read()
        ctype = resp.headers.get("Content-Type") or ""
        return resp.status, raw, ctype


def _get_states() -> dict[str, dict]:
    _, raw, _ = _request("/api/states")
    parsed = json.loads(raw.decode())
    out: dict[str, dict] = {}
    if isinstance(parsed, list):
        for st in parsed:
            if isinstance(st, dict) and st.get("entity_id"):
                out[str(st["entity_id"])] = st
    return out


def _registry_entities() -> list[dict]:
    for path in REGISTRY_PATHS:
        try:
            if not path.is_file():
                continue
            data = json.loads(path.read_text(encoding="utf-8"))
            ents = ((data.get("data") or {}).get("entities")) or []
            return [e for e in ents if isinstance(e, dict) and e.get("platform") == PLATFORM]
        except (PermissionError, OSError, json.JSONDecodeError):
            continue
    return []


def _is_printer_entity(entity_id: str) -> bool:
    eid = entity_id.lower()
    return DEVICE_PREFIX in eid or eid.endswith(DEVICE_PREFIX)


# --- WebSocket HA (stdlib) pour activer les entités désactivées ---

class _HaWs:
    def __init__(self, sock: socket.socket, rest: bytes = b"") -> None:
        self.sock = sock
        self.rest = rest

    def close(self) -> None:
        try:
            self.sock.close()
        except OSError:
            pass

    def send(self, payload: str) -> None:
        data = payload.encode()
        mask = os.urandom(4)
        header = bytearray([0x81])
        n = len(data)
        if n < 126:
            header.append(0x80 | n)
        elif n < 65536:
            header.append(0x80 | 126)
            header.extend(struct.pack("!H", n))
        else:
            header.append(0x80 | 127)
            header.extend(struct.pack("!Q", n))
        header.extend(mask)
        masked = bytes(b ^ mask[i % 4] for i, b in enumerate(data))
        self.sock.sendall(bytes(header) + masked)

    def recv(self) -> str:
        def read_exact(n: int) -> bytes:
            while len(self.rest) < n:
                chunk = self.sock.recv(max(4096, n - len(self.rest)))
                if not chunk:
                    raise RuntimeError("WS_CLOSED")
                self.rest += chunk
            out, self.rest = self.rest[:n], self.rest[n:]
            return out

        while True:
            hdr = read_exact(2)
            opcode = hdr[0] & 0x0F
            masked = (hdr[1] & 0x80) != 0
            n = hdr[1] & 0x7F
            if n == 126:
                n = struct.unpack("!H", read_exact(2))[0]
            elif n == 127:
                n = struct.unpack("!Q", read_exact(8))[0]
            mask = read_exact(4) if masked else b""
            payload = read_exact(n)
            if masked:
                payload = bytes(b ^ mask[i % 4] for i, b in enumerate(payload))
            if opcode == 0x8:
                raise RuntimeError("WS_CLOSE")
            if opcode == 0x9:
                continue
            if opcode in (0x1, 0x2):
                return payload.decode()


def _ws_connect(host: str, port: int, path: str) -> _HaWs:
    key = base64.b64encode(os.urandom(16)).decode()
    sock = socket.create_connection((host, port), timeout=12)
    req = (
        f"GET {path} HTTP/1.1\r\n"
        f"Host: {host}:{port}\r\n"
        "Upgrade: websocket\r\n"
        "Connection: Upgrade\r\n"
        f"Sec-WebSocket-Key: {key}\r\n"
        "Sec-WebSocket-Version: 13\r\n"
        "\r\n"
    )
    sock.sendall(req.encode())
    buf = b""
    while b"\r\n\r\n" not in buf:
        chunk = sock.recv(4096)
        if not chunk:
            raise RuntimeError("WS_HANDSHAKE")
        buf += chunk
    header, rest = buf.split(b"\r\n\r\n", 1)
    if b"101" not in header.split(b"\r\n", 1)[0]:
        raise RuntimeError("WS_UPGRADE")
    sock.settimeout(12)
    return _HaWs(sock, rest)


def _ha_host_port() -> tuple[str, int]:
    url, _ = _ha()
    host = "127.0.0.1"
    port = 8123
    try:
        from urllib.parse import urlparse

        parsed = urlparse(url)
        host = parsed.hostname or host
        port = parsed.port or (443 if parsed.scheme == "https" else 80)
        if parsed.port is None and parsed.scheme in ("http", ""):
            port = 8123 if host in ("127.0.0.1", "localhost") else 80
            if ":8123" in url:
                port = 8123
    except Exception:
        pass
    return host, port


def _reload_prusalink() -> None:
    try:
        _, raw, _ = _request("/api/config/config_entries/entry")
        entries = json.loads(raw.decode())
        if not isinstance(entries, list):
            return
        for entry in entries:
            if not isinstance(entry, dict) or entry.get("domain") != PLATFORM:
                continue
            entry_id = str(entry.get("entry_id") or "").strip()
            if not entry_id:
                continue
            try:
                _request(
                    f"/api/config/config_entries/entry/{entry_id}/reload",
                    data=b"{}",
                    timeout=20,
                )
            except Exception:
                pass
    except Exception:
        pass


def enable_disabled_entities() -> dict:
    _, token = _ha()
    registry = _registry_entities()
    disabled = [
        e.get("entity_id")
        for e in registry
        if e.get("disabled_by") and e.get("entity_id")
    ]
    hidden = [
        e.get("entity_id")
        for e in registry
        if e.get("hidden_by") and e.get("entity_id")
    ]
    if not disabled and not hidden:
        return {"enabled": 0, "unhidden": 0, "ids": []}

    host, port = _ha_host_port()
    ws = _ws_connect(host, port, "/api/websocket")
    try:
        hello = json.loads(ws.recv())
        if hello.get("type") != "auth_required":
            raise RuntimeError("WS_AUTH_REQUIRED")
        ws.send(json.dumps({"type": "auth", "access_token": token}))
        auth = json.loads(ws.recv())
        if auth.get("type") != "auth_ok":
            raise RuntimeError("WS_AUTH")

        msg_id = 1
        enabled_ids: list[str] = []
        for eid in disabled:
            ws.send(
                json.dumps(
                    {
                        "id": msg_id,
                        "type": "config/entity_registry/update",
                        "entity_id": eid,
                        "disabled_by": None,
                    }
                )
            )
            reply = json.loads(ws.recv())
            msg_id += 1
            if reply.get("success"):
                enabled_ids.append(str(eid))
        unhidden = 0
        for eid in hidden:
            ws.send(
                json.dumps(
                    {
                        "id": msg_id,
                        "type": "config/entity_registry/update",
                        "entity_id": eid,
                        "hidden_by": None,
                    }
                )
            )
            reply = json.loads(ws.recv())
            msg_id += 1
            if reply.get("success"):
                unhidden += 1
        return {"enabled": len(enabled_ids), "unhidden": unhidden, "ids": enabled_ids}
    finally:
        ws.close()


def _press(entity_id: str) -> None:
    if not entity_id.startswith("button.") or not _is_printer_entity(entity_id):
        raise RuntimeError("BOUTON_INVALIDE")
    body = json.dumps({"entity_id": entity_id}).encode()
    _request("/api/services/button/press", data=body, timeout=15)


def _save_preview(camera_id: str | None) -> bool:
    if not camera_id:
        return False
    try:
        _, raw, ctype = _request(f"/api/camera_proxy/{camera_id}", timeout=8)
        if not raw or len(raw) < 32:
            return False
        if "json" in ctype or raw[:1] in (b"{", b"["):
            return False
        PREVIEW_PATH.parent.mkdir(parents=True, exist_ok=True)
        tmp = PREVIEW_PATH.with_suffix(".tmp")
        tmp.write_bytes(raw)
        tmp.replace(PREVIEW_PATH)
        return True
    except (urllib.error.URLError, TimeoutError, OSError, RuntimeError):
        return False


def _fmt_state(st: dict | None) -> str:
    if not st:
        return "—"
    raw = str(st.get("state") or "").strip()
    if raw in ("", "unknown", "unavailable", "none"):
        return "—"
    unit = str((st.get("attributes") or {}).get("unit_of_measurement") or "").strip()
    if not unit and raw in STATE_LABELS:
        return STATE_LABELS[raw]
    if raw in ("on", "off") and not unit:
        return "Oui" if raw == "on" else "Non"
    if unit and not raw.endswith(unit):
        return f"{raw} {unit}"
    return raw


def _entity_name(st: dict | None, registry_name: str | None, entity_id: str) -> str:
    if st:
        fname = str((st.get("attributes") or {}).get("friendly_name") or "").strip()
        if fname:
            return fname.replace("prusa-mk4 ", "").replace("prusa-mk4", "Prusa MK4")
    if registry_name:
        return registry_name
    return entity_id.split(".", 1)[-1].replace("_", " ")


def snapshot(*, enable: bool = True) -> dict:
    enable_info = {"enabled": 0, "unhidden": 0, "ids": []}
    if enable:
        try:
            enable_info = enable_disabled_entities()
            if enable_info.get("enabled"):
                _reload_prusalink()
                time.sleep(2.5)
        except Exception as e:
            enable_info = {"enabled": 0, "unhidden": 0, "ids": [], "error": str(e)}

    states = _get_states()
    registry = _registry_entities()
    by_id = {str(e.get("entity_id")): e for e in registry if e.get("entity_id")}

    ids = sorted(
        {
            *(by_id.keys()),
            *(eid for eid in states if _is_printer_entity(eid)),
        }
    )
    entities = []
    camera_id = None
    buttons = []
    for eid in ids:
        st = states.get(eid)
        meta = by_id.get(eid) or {}
        domain = eid.split(".", 1)[0]
        name = _entity_name(st, meta.get("original_name") or meta.get("name"), eid)
        raw = None if not st else str(st.get("state") or "")
        unit = ""
        if st:
            unit = str((st.get("attributes") or {}).get("unit_of_measurement") or "")
        entities.append(
            {
                "id": eid,
                "domain": domain,
                "name": name,
                "state": raw if raw not in (None, "") else "unavailable",
                "display": _fmt_state(st),
                "unit": unit,
                "disabled": bool(meta.get("disabled_by")),
            }
        )
        if domain == "camera":
            camera_id = eid
        if domain == "button":
            buttons.append(
                {
                    "id": eid,
                    "name": name,
                    "available": bool(st) and str(st.get("state")) not in ("unavailable", "unknown"),
                }
            )

    main = states.get("sensor.prusa_mk4") or {}
    state = str(main.get("state") or "unavailable")
    progress_st = states.get("sensor.prusa_mk4_avancement")
    progress = None
    if progress_st:
        try:
            progress = float(str(progress_st.get("state")))
        except (TypeError, ValueError):
            progress = None

    preview_ok = _save_preview(camera_id)
    printing = state in ("printing", "paused", "busy")
    ok = state not in ("unavailable", "unknown", "error", "")

    def ent_display(eid: str) -> str:
        return _fmt_state(states.get(eid))

    return {
        "ok": True,
        "name": "Prusa MK4",
        "state": state,
        "stateLabel": STATE_LABELS.get(state, state),
        "printerOk": ok,
        "printing": printing,
        "progress": progress,
        "filename": ent_display("sensor.prusa_mk4_nom_de_fichier"),
        "material": ent_display("sensor.prusa_mk4_materiau"),
        "started": ent_display("sensor.prusa_mk4_debut_de_l_impression"),
        "finished": ent_display("sensor.prusa_mk4_fin_de_l_impression"),
        "speed": ent_display("sensor.prusa_mk4_vitesse_d_impression"),
        "flow": ent_display("sensor.prusa_mk4_debit_d_impression"),
        "nozzle": ent_display("sensor.prusa_mk4_temperature_de_la_buse"),
        "nozzleTarget": ent_display("sensor.prusa_mk4_temperature_cible_de_la_buse"),
        "bed": ent_display("sensor.prusa_mk4_temperature_du_plateau_chauffant"),
        "bedTarget": ent_display("sensor.prusa_mk4_temperature_cible_du_plateau_chauffant"),
        "fanHotend": ent_display("sensor.prusa_mk4_ventilateur_de_buse"),
        "fanPrint": ent_display("sensor.prusa_mk4_ventilateur_d_impression"),
        "x": ent_display("sensor.prusa_mk4_position_x"),
        "y": ent_display("sensor.prusa_mk4_position_y"),
        "z": ent_display("sensor.prusa_mk4_hauteur_z"),
        "nozzleDiameter": ent_display("sensor.prusa_mk4_diametre_de_la_buse"),
        "minExtrusion": ent_display("sensor.prusa_mk4_temperature_minimale_d_extrusion"),
        "mmu": ent_display("binary_sensor.prusa_mk4_mmu"),
        "previewPath": str(PREVIEW_PATH) if preview_ok else None,
        "previewOk": preview_ok,
        "buttons": buttons,
        "entities": entities,
        "enabledNow": enable_info,
    }


def main() -> int:
    args = sys.argv[1:]
    try:
        if args and args[0] == "enable":
            info = enable_disabled_entities()
            time.sleep(1.0)
            snap = snapshot(enable=False)
            snap["enabledNow"] = info
            _emit(snap)
            return 0
        if args and args[0] == "press":
            if len(args) < 2:
                raise RuntimeError("BOUTON_MANQUANT")
            _press(args[1])
            time.sleep(0.6)
            _emit(snapshot(enable=False))
            return 0
        _emit(snapshot(enable=True))
        return 0
    except Exception as e:
        _emit({"ok": False, "error": str(e)})
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
