#!/usr/bin/env python3
"""État imprimante Canon + routeur Synology SRM via Home Assistant.

Usage:
  python3 ha_lan_devices.py
Stdout JSON unique.
"""
from __future__ import annotations

import json
import os
import sys
import urllib.error
import urllib.request
from pathlib import Path

ENV_PATHS = (
    Path("/var/lib/salon/ha.env"),
    Path("/etc/salon/ha.env"),
)

PRINTER = {
    "state": "sensor.canon_mf650c_series",
    "toners": [
        ("black", "sensor.canon_mf650c_series_canon_cartridge_067_black_toner"),
        ("cyan", "sensor.canon_mf650c_series_canon_cartridge_067_cyan_toner"),
        ("magenta", "sensor.canon_mf650c_series_canon_cartridge_067_magenta_to"),
        ("yellow", "sensor.canon_mf650c_series_canon_cartridge_067_yellow_ton"),
    ],
}

ROUTER = {
    "wan": "sensor.synology_srm_etat_du_reseau_etendu_wan",
    "wan_binary": "binary_sensor.synology_srm_etat_du_reseau_etendu_wan",
    "ip": "sensor.synology_srm_ip_externe",
    "uptime_days": "sensor.synology_srm_temps_de_fonctionnement",
    "down": "sensor.synology_srm_vitesse_de_telechargement",
    "up": "sensor.synology_srm_vitesse_de_televersement",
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


def _get_states() -> dict[str, dict]:
    env = _load_env()
    token = (env.get("HA_TOKEN") or "").strip()
    if not token:
        raise RuntimeError("NO_TOKEN")
    url = (env.get("HA_URL") or "http://127.0.0.1:8123").rstrip("/")
    req = urllib.request.Request(
        f"{url}/api/states",
        headers={
            "Authorization": f"Bearer {token}",
            "Content-Type": "application/json",
        },
    )
    with urllib.request.urlopen(req, timeout=12) as resp:
        raw = json.loads(resp.read().decode())
    out: dict[str, dict] = {}
    if isinstance(raw, list):
        for st in raw:
            if isinstance(st, dict) and st.get("entity_id"):
                out[str(st["entity_id"])] = st
    return out


def _num(st: dict | None) -> float | None:
    if not st:
        return None
    try:
        return float(st.get("state"))
    except (TypeError, ValueError):
        return None


def _fmt_kib_s(v: float | None) -> str | None:
    if v is None:
        return None
    if v >= 1024:
        return f"{v / 1024:.1f} MiB/s"
    return f"{v:.0f} KiB/s"


def _fmt_uptime_days(days: float | None) -> str | None:
    if days is None:
        return None
    d = int(days)
    h = int((days - d) * 24)
    if d <= 0:
        return f"{h} h"
    return f"{d} j {h} h"


def _printer(states: dict[str, dict]) -> dict:
    st = states.get(PRINTER["state"])
    state = str((st or {}).get("state") or "unknown")
    toners = []
    for color, eid in PRINTER["toners"]:
        pct = _num(states.get(eid))
        toners.append(
            {
                "color": color,
                "percent": int(pct) if pct is not None else None,
            }
        )
    label = {
        "idle": "Inactif",
        "printing": "Impression",
        "stopped": "Arrêté",
        "unavailable": "Indisponible",
        "unknown": "Inconnu",
    }.get(state.lower(), state)
    ok = state.lower() not in ("unavailable", "unknown", "offline")
    return {
        "id": "canon_mf650",
        "name": "Canon MF650C",
        "kind": "printer",
        "state": state,
        "stateLabel": label,
        "ok": ok,
        "toners": toners,
    }


def _router(states: dict[str, dict]) -> dict:
    wan = str((states.get(ROUTER["wan"]) or {}).get("state") or "")
    wan_bin = str((states.get(ROUTER["wan_binary"]) or {}).get("state") or "")
    ip = str((states.get(ROUTER["ip"]) or {}).get("state") or "").strip()
    if ip in ("unknown", "unavailable", "None"):
        ip = ""
    down = _num(states.get(ROUTER["down"]))
    up = _num(states.get(ROUTER["up"]))
    uptime = _num(states.get(ROUTER["uptime_days"]))
    connected = wan.lower() == "connected" or wan_bin == "on"
    return {
        "id": "synology_srm",
        "name": "Synology SRM",
        "kind": "router",
        "ok": connected,
        "wan": wan or ("Connecté" if connected else "Coupé"),
        "wanConnected": connected,
        "externalIp": ip or None,
        "downloadKibs": down,
        "uploadKibs": up,
        "downloadLabel": _fmt_kib_s(down),
        "uploadLabel": _fmt_kib_s(up),
        "uptimeDays": uptime,
        "uptimeLabel": _fmt_uptime_days(uptime),
    }


def main() -> int:
    try:
        states = _get_states()
        _emit(
            {
                "ok": True,
                "printer": _printer(states),
                "router": _router(states),
            }
        )
        return 0
    except Exception as e:
        _emit({"ok": False, "error": str(e)})
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
