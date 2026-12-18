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
import urllib.request
from pathlib import Path

ENV_PATHS = (
    Path("/var/lib/salon/ha.env"),
    Path("/etc/salon/ha.env"),
)

PRINTER_STATE = "sensor.canon_mf650c_series"
PRINTER_UPTIME = "sensor.canon_mf650c_series_temps_de_fonctionnement"
PRINTER_TONERS = [
    ("Noir", "black", "sensor.canon_mf650c_series_canon_cartridge_067_black_toner"),
    ("Cyan", "cyan", "sensor.canon_mf650c_series_canon_cartridge_067_cyan_toner"),
    ("Magenta", "magenta", "sensor.canon_mf650c_series_canon_cartridge_067_magenta_to"),
    ("Jaune", "yellow", "sensor.canon_mf650c_series_canon_cartridge_067_yellow_ton"),
]

ROUTER_ENTITIES = [
    ("État WAN", "sensor.synology_srm_etat_du_reseau_etendu_wan", None),
    ("WAN (binaire)", "binary_sensor.synology_srm_etat_du_reseau_etendu_wan", "connectivity"),
    ("IP externe", "sensor.synology_srm_ip_externe", None),
    ("Uptime", "sensor.synology_srm_temps_de_fonctionnement", "uptime"),
    ("↓ Débit", "sensor.synology_srm_vitesse_de_telechargement", "kib"),
    ("↑ Débit", "sensor.synology_srm_vitesse_de_televersement", "kib"),
    ("↓ sans QoS", "sensor.synology_srm_vitesse_de_telechargement_sans_gestion_des_depassements", "kib"),
    ("↑ sans QoS", "sensor.synology_srm_vitesse_de_televersement_sans_gestion_des_depassements", "kib"),
    ("Données reçues", "sensor.synology_srm_donnees_recues", "bytes"),
    ("Données envoyées", "sensor.synology_srm_donnees_envoyees", "bytes"),
    ("Paquets reçus", "sensor.synology_srm_paquets_recus", "packets"),
    ("Paquets envoyés", "sensor.synology_srm_paquets_envoyes", "packets"),
    ("↓ paquets/s", "sensor.synology_srm_vitesse_de_telechargement_des_paquets", "pps"),
    ("↑ paquets/s", "sensor.synology_srm_vitesse_de_televersement_des_paquets", "pps"),
    ("↓ paquets/s sans QoS", "sensor.synology_srm_vitesse_de_telechargement_des_paquets_sans_gestion_des_depassements", "pps"),
    ("↑ paquets/s sans QoS", "sensor.synology_srm_vitesse_de_televersement_des_paquets_sans_gestion_des_depassements", "pps"),
]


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


def _fmt_kib_s(v: float | None) -> str:
    if v is None:
        return "—"
    if v >= 1024:
        return f"{v / 1024:.1f} MiB/s"
    return f"{v:.0f} KiB/s"


def _fmt_bytes(v: float | None) -> str:
    if v is None:
        return "—"
    units = ["B", "KiB", "MiB", "GiB", "TiB"]
    x = float(v)
    i = 0
    while x >= 1024 and i < len(units) - 1:
        x /= 1024
        i += 1
    if i == 0:
        return f"{int(x)} {units[i]}"
    return f"{x:.1f} {units[i]}"


def _fmt_packets(v: float | None) -> str:
    if v is None:
        return "—"
    return f"{int(v):,}".replace(",", " ")


def _fmt_pps(v: float | None) -> str:
    if v is None:
        return "—"
    return f"{v:.0f} /s"


def _fmt_uptime_days(days: float | None) -> str:
    if days is None:
        return "—"
    d = int(days)
    h = int((days - d) * 24)
    if d <= 0:
        return f"{h} h"
    return f"{d} j {h} h"


def _fmt_ts(raw: str | None) -> str:
    if not raw or raw in ("unknown", "unavailable"):
        return "—"
    # 2026-10-08T15:41:59+00:00 → date courte
    try:
        return raw.replace("T", " ")[:19]
    except Exception:
        return raw


def _detail(label: str, value: str, *, icon: str | None = None) -> dict:
    out = {"label": label, "value": value}
    if icon:
        out["icon"] = icon
    return out


def _printer(states: dict[str, dict]) -> dict:
    st = states.get(PRINTER_STATE)
    state = str((st or {}).get("state") or "unknown")
    attrs = (st or {}).get("attributes") or {}
    info = str(attrs.get("info") or "Canon MF650C Series")
    toners = []
    state_label = {
        "idle": "Inactif",
        "printing": "Impression",
        "stopped": "Arrêté",
        "unavailable": "Indisponible",
        "unknown": "Inconnu",
    }.get(state.lower(), state)
    details = [
        _detail("Modèle", info, icon="print"),
        _detail("État", state_label, icon="info"),
        _detail(
            "Temps de fonctionnement",
            _fmt_ts(str((states.get(PRINTER_UPTIME) or {}).get("state") or "")),
            icon="schedule",
        ),
        _detail("Intégration", "IPP (Home Assistant)", icon="link"),
    ]
    for label, color, eid in PRINTER_TONERS:
        sensor = states.get(eid) or {}
        pct = _num(sensor)
        sattrs = sensor.get("attributes") or {}
        low = sattrs.get("marker_low_level")
        toners.append(
            {
                "color": color,
                "label": label,
                "percent": int(pct) if pct is not None else None,
                "lowLevel": int(low) if isinstance(low, (int, float)) else 7,
            }
        )
        details.append(
            _detail(
                f"Toner {label}",
                f"{int(pct)} %" if pct is not None else "—",
                icon="toner",
            )
        )
        if isinstance(low, (int, float)):
            details.append(
                _detail(f"Seuil bas {label}", f"{int(low)} %", icon="warning")
            )

    ok = state.lower() not in ("unavailable", "unknown", "offline")
    return {
        "id": "canon_mf650",
        "name": "Canon MF650C",
        "kind": "printer",
        "state": state,
        "stateLabel": state_label,
        "ok": ok,
        "subtitle": info,
        "toners": toners,
        "details": details,
    }


def _router(states: dict[str, dict]) -> dict:
    wan = str((states.get("sensor.synology_srm_etat_du_reseau_etendu_wan") or {}).get("state") or "")
    wan_bin = str(
        (states.get("binary_sensor.synology_srm_etat_du_reseau_etendu_wan") or {}).get("state") or ""
    )
    ip = str((states.get("sensor.synology_srm_ip_externe") or {}).get("state") or "").strip()
    if ip in ("unknown", "unavailable", "None"):
        ip = ""
    down = _num(states.get("sensor.synology_srm_vitesse_de_telechargement"))
    up = _num(states.get("sensor.synology_srm_vitesse_de_televersement"))
    uptime = _num(states.get("sensor.synology_srm_temps_de_fonctionnement"))
    connected = wan.lower() == "connected" or wan_bin == "on"

    details = []
    for label, eid, kind in ROUTER_ENTITIES:
        st = states.get(eid)
        raw = str((st or {}).get("state") or "")
        if kind == "kib":
            value = _fmt_kib_s(_num(st))
        elif kind == "bytes":
            value = _fmt_bytes(_num(st))
        elif kind == "packets":
            value = _fmt_packets(_num(st))
        elif kind == "pps":
            value = _fmt_pps(_num(st))
        elif kind == "uptime":
            value = _fmt_uptime_days(_num(st))
        elif kind == "connectivity":
            value = "Connecté" if raw == "on" else ("Coupé" if raw == "off" else raw or "—")
        else:
            value = raw if raw and raw not in ("unknown", "unavailable") else "—"
            if label == "État WAN" and value.lower() == "connected":
                value = "Connecté"
        details.append(_detail(label, value))

    return {
        "id": "synology_srm",
        "name": "Synology SRM",
        "kind": "router",
        "ok": connected,
        "wan": "Connecté" if connected else (wan or "Coupé"),
        "wanConnected": connected,
        "externalIp": ip or None,
        "downloadKibs": down,
        "uploadKibs": up,
        "downloadLabel": _fmt_kib_s(down),
        "uploadLabel": _fmt_kib_s(up),
        "uptimeDays": uptime,
        "uptimeLabel": _fmt_uptime_days(uptime),
        "subtitle": "Synology Inc. · UPnP/IGD",
        "details": details,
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
