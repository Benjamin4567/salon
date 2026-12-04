#!/usr/bin/env python3
"""Contrôle Zigbee2MQTT pour Salon (status / appairage / devices).

Usage:
  zigbee_ctl.py status
  zigbee_ctl.py permit-join [seconds]
  zigbee_ctl.py permit-join-off
  zigbee_ctl.py devices
  zigbee_ctl.py restart
"""
from __future__ import annotations

import json
import os
import re
import subprocess
import sys
import time
from pathlib import Path

BASE = "zigbee2mqtt"
MQTT = os.environ.get("SALON_MQTT", "127.0.0.1")
DATA = Path(os.environ.get("ZIGBEE_DATA", "/opt/zigbee2mqtt/data"))


def _out(obj) -> None:
    print(json.dumps(obj, ensure_ascii=False))


def _run(cmd: list[str], timeout: float = 8) -> tuple[int, str]:
    try:
        p = subprocess.run(
            cmd,
            capture_output=True,
            text=True,
            timeout=timeout,
            check=False,
        )
        return p.returncode, (p.stdout or "") + (p.stderr or "")
    except Exception as e:
        return 1, str(e)


def _systemctl_active(unit: str) -> bool:
    code, out = _run(["systemctl", "is-active", unit], timeout=3)
    return code == 0 and out.strip() == "active"


def _docker_running(name: str) -> bool:
    code, out = _run(
        ["docker", "ps", "--filter", f"name={name}", "--format", "{{.Names}}"],
        timeout=4,
    )
    return code == 0 and name in (out or "")


def _mqtt_up() -> bool:
    if _docker_running("salon-mosquitto"):
        return True
    if _systemctl_active("mosquitto"):
        return True
    # Probe: empty subscribe with short wait
    code, _ = _run(
        ["mosquitto_sub", "-h", MQTT, "-t", "$SYS/broker/version", "-C", "1", "-W", "1"],
        timeout=3,
    )
    return code == 0


def _detect_dongle() -> dict:
    by_id = Path("/dev/serial/by-id")
    found = []
    if by_id.is_dir():
        for p in sorted(by_id.iterdir()):
            name = p.name
            if re.search(
                r"Zigbee|zigbee|ITead|ITEAD|Silicon_Labs|CC2652|zbdongle|ConBee",
                name,
                re.I,
            ):
                found.append(str(p))
    for p in ("/dev/ttyUSB0", "/dev/ttyACM0", "/dev/ttyUSB1", "/dev/ttyACM1"):
        if Path(p).exists() and p not in found:
            # only add generic if no zigbee-named device
            if not found:
                found.append(p)
    port = found[0] if found else None
    return {"present": bool(port), "port": port, "candidates": found}


def _mqtt_sub(topic: str, timeout: float = 2.5) -> str | None:
    code, out = _run(
        [
            "mosquitto_sub",
            "-h",
            MQTT,
            "-t",
            topic,
            "-C",
            "1",
            "-W",
            str(max(1, int(timeout))),
        ],
        timeout=timeout + 2,
    )
    text = (out or "").strip()
    if code != 0 or not text:
        return None
    # mosquitto_sub may print Timed out on stderr mixed — keep last JSON-ish line
    for line in reversed(text.splitlines()):
        line = line.strip()
        if not line or line.lower().startswith("timed out"):
            continue
        return line
    return None


def _mqtt_pub(topic: str, payload: str) -> bool:
    code, _ = _run(
        ["mosquitto_pub", "-h", MQTT, "-t", topic, "-m", payload],
        timeout=5,
    )
    return code == 0


def _parse_json(raw: str | None):
    if not raw:
        return None
    try:
        return json.loads(raw)
    except Exception:
        return None


def _devices_from_mqtt() -> list:
    raw = _mqtt_sub(f"{BASE}/bridge/devices", timeout=3)
    data = _parse_json(raw)
    if isinstance(data, list):
        return data
    return []


def _bridge_info() -> dict:
    raw = _mqtt_sub(f"{BASE}/bridge/info", timeout=2.5)
    data = _parse_json(raw)
    return data if isinstance(data, dict) else {}


def _bridge_state() -> str | None:
    raw = _mqtt_sub(f"{BASE}/bridge/state", timeout=2)
    if not raw:
        return None
    try:
        j = json.loads(raw)
        if isinstance(j, dict):
            return str(j.get("state") or j)
    except Exception:
        pass
    return raw.strip().strip('"')


def _lux_from_state(devices: list) -> dict | None:
    """Cherche un capteur d'illuminance dans state.json + devices."""
    state_path = DATA / "state.json"
    state = {}
    if state_path.exists():
        try:
            state = json.loads(state_path.read_text(encoding="utf-8"))
        except Exception:
            state = {}

    best = None
    for d in devices:
        if not isinstance(d, dict):
            continue
        if d.get("type") == "Coordinator":
            continue
        ieee = str(d.get("ieee_address") or d.get("ieeeAddr") or "")
        friendly = str(d.get("friendly_name") or ieee)
        defn = d.get("definition") or {}
        desc = str(defn.get("description") or "")
        model = str(defn.get("model") or "")
        expo = defn.get("exposes") or []
        exposes_lux = False
        for e in expo:
            if not isinstance(e, dict):
                continue
            if e.get("property") in ("illuminance", "illuminance_lux", "brightness"):
                exposes_lux = True
            features = e.get("features") or []
            if isinstance(features, list):
                for f in features:
                    if isinstance(f, dict) and f.get("property") in (
                        "illuminance",
                        "illuminance_lux",
                    ):
                        exposes_lux = True
        name_l = (friendly + " " + desc + " " + model).lower()
        looks_lux = exposes_lux or any(
            k in name_l
            for k in ("lumin", "lux", "illumin", "light sensor", "光照", "ldcg", "zc-qy")
        )
        st = state.get(friendly) or state.get(ieee) or {}
        if not isinstance(st, dict):
            st = {}
        lux = None
        for key in ("illuminance_lux", "illuminance", "brightness", "bright_value"):
            if key in st and isinstance(st[key], (int, float)):
                lux = float(st[key])
                break
        # MQTT live topic
        if lux is None and looks_lux:
            live = _parse_json(_mqtt_sub(f"{BASE}/{friendly}", timeout=1.5))
            if isinstance(live, dict):
                for key in ("illuminance_lux", "illuminance", "brightness", "bright_value"):
                    if key in live and isinstance(live[key], (int, float)):
                        lux = float(live[key])
                        st = live
                        break
        if looks_lux or lux is not None:
            battery = st.get("battery")
            entry = {
                "friendly_name": friendly,
                "ieee": ieee,
                "model": model,
                "description": desc,
                "lux": lux,
                "battery": battery if isinstance(battery, (int, float)) else None,
                "raw": {k: st[k] for k in list(st)[:12]} if st else {},
            }
            if lux is not None:
                return entry
            if best is None:
                best = entry
    return best


def cmd_status(_: list[str]) -> int:
    dongle = _detect_dongle()
    mosq = _mqtt_up()
    z2m_docker = _docker_running("salon-zigbee2mqtt")
    code, zstate = _run(["systemctl", "is-active", "zigbee2mqtt"], timeout=3)
    zstate = (zstate or "").strip() or "inactive"
    if z2m_docker and zstate != "active":
        zstate = "active"
    bridge_state = _bridge_state() if mosq else None
    info = _bridge_info() if mosq and bridge_state == "online" else {}
    devices = _devices_from_mqtt() if mosq and bridge_state == "online" else []
    # filter coordinator from count
    end_devices = [
        d
        for d in devices
        if isinstance(d, dict) and d.get("type") != "Coordinator"
    ]
    lux = _lux_from_state(devices) if devices else None
    permit = None
    if isinstance(info, dict):
        permit = info.get("permit_join")
    phase = "missing_dongle"
    if dongle["present"] and bridge_state == "online":
        phase = "ready"
    elif dongle["present"] and zstate in ("active", "activating"):
        phase = "starting"
    elif dongle["present"]:
        phase = "dongle_detected"
    elif zstate == "activating":
        phase = "waiting_dongle"
    elif not mosq:
        phase = "mosquitto_down"

    _out(
        {
            "ok": True,
            "phase": phase,
            "dongle": dongle,
            "mosquitto": mosq,
            "zigbee2mqtt": zstate,
            "bridge": bridge_state,
            "permit_join": permit,
            "device_count": len(end_devices),
            "coordinator": next(
                (
                    {
                        "ieee": d.get("ieee_address"),
                        "type": d.get("type"),
                    }
                    for d in devices
                    if isinstance(d, dict) and d.get("type") == "Coordinator"
                ),
                None,
            ),
            "lux_sensor": lux,
            "frontend": "http://127.0.0.1:8091",
            "hint": {
                "missing_dongle": "Branche la clé Zigbee USB (Sonoff ZBDongle-P) avec une rallonge.",
                "waiting_dongle": "En attente de la clé USB…",
                "dongle_detected": "Clé détectée — démarrage du gateway…",
                "starting": "Gateway en cours de démarrage…",
                "ready": "Gateway prêt — tu peux appairer tes appareils Zigbee.",
                "mosquitto_down": "Mosquitto est arrêté.",
            }.get(phase, ""),
        }
    )
    return 0


def _simplify_device(d: dict) -> dict:
    defn = d.get("definition") or {}
    return {
        "friendly_name": d.get("friendly_name"),
        "ieee": d.get("ieee_address") or d.get("ieeeAddr"),
        "type": d.get("type"),
        "supported": d.get("supported"),
        "model": defn.get("model"),
        "vendor": defn.get("vendor"),
        "description": defn.get("description"),
        "power_source": d.get("power_source"),
    }


def cmd_devices(_: list[str]) -> int:
    devices = _devices_from_mqtt()
    _out(
        {
            "ok": True,
            "devices": [_simplify_device(d) for d in devices if isinstance(d, dict)],
        }
    )
    return 0


def cmd_permit_join(args: list[str]) -> int:
    seconds = 120
    if args:
        try:
            seconds = int(args[0])
        except ValueError:
            seconds = 120
    payload = json.dumps({"value": True, "time": seconds})
    ok = _mqtt_pub(f"{BASE}/bridge/request/permit_join", payload)
    # legacy topic fallback
    if not ok:
        ok = _mqtt_pub(f"{BASE}/bridge/request/permit_join", "true")
    time.sleep(0.4)
    _out({"ok": ok, "permit_join": True, "seconds": seconds})
    return 0 if ok else 1


def cmd_permit_join_off(_: list[str]) -> int:
    payload = json.dumps({"value": False})
    ok = _mqtt_pub(f"{BASE}/bridge/request/permit_join", payload)
    _out({"ok": ok, "permit_join": False})
    return 0 if ok else 1


def cmd_restart(_: list[str]) -> int:
    code, out = _run(["systemctl", "restart", "zigbee2mqtt"], timeout=15)
    _out({"ok": code == 0, "output": (out or "").strip()[:300]})
    return 0 if code == 0 else 1


def main(argv: list[str]) -> int:
    if not argv:
        _out({"ok": False, "error": "usage: status|devices|permit-join|permit-join-off|restart"})
        return 2
    cmd = argv[0]
    args = argv[1:]
    if cmd == "status":
        return cmd_status(args)
    if cmd == "devices":
        return cmd_devices(args)
    if cmd in ("permit-join", "permit_join", "pair"):
        return cmd_permit_join(args)
    if cmd in ("permit-join-off", "permit_join_off"):
        return cmd_permit_join_off(args)
    if cmd == "restart":
        return cmd_restart(args)
    _out({"ok": False, "error": f"unknown command: {cmd}"})
    return 2


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
