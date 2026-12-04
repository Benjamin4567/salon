#!/usr/bin/env python3
"""Contrôle local Tuya / Smart Life (LAN) — sans quota cloud.

Usage:
  tuya_local.py switch <deviceId> <localKey> [ip] on|off
  tuya_local.py status <deviceId> <localKey> [ip]
  tuya_local.py scan
  tuya_local.py find-ip <deviceId>
  tuya_local.py cloud-keys <accessId> <accessSecret> [region]

Requires: pip3 install tinytuya
"""
from __future__ import annotations

import json
import sys


def _out(obj) -> None:
    print(json.dumps(obj, ensure_ascii=False))


def _find_ip(dev_id: str) -> str | None:
    """Scan UDP LAN et retrouve l'IP courante du device."""
    import tinytuya

    want = (dev_id or "").strip()
    if not want:
        return None
    try:
        devices = tinytuya.deviceScan(maxretry=2, verbose=False) or {}
    except Exception:
        return None
    if isinstance(devices, dict):
        for ip, meta in devices.items():
            if not isinstance(meta, dict):
                continue
            gid = (meta.get("gwId") or meta.get("id") or "").strip()
            if gid == want:
                return str(ip)
    return None


def _resolve_ip(dev_id: str, ip: str | None) -> str:
    ip = (ip or "").strip()
    if ip and ip not in ("0.0.0.0", "127.0.0.1"):
        return ip
    found = _find_ip(dev_id)
    return found or "0.0.0.0"


def _device(dev_id: str, key: str, ip: str | None, *, rescan_on_fail: bool = True):
    import tinytuya

    resolved = _resolve_ip(dev_id, ip)
    # Device générique : lampes + capteurs (BulbDevice casse certains sensors).
    d = tinytuya.Device(dev_id.strip(), resolved, key.strip())
    d.set_socketTimeout(4)
    d.set_socketRetryLimit(1)

    last_st = None
    last_ver = 3.4
    for ver in (3.4, 3.5, 3.3, 3.1):
        try:
            d.set_version(ver)
            st = d.status()
            last_st, last_ver = st, ver
            if isinstance(st, dict) and "dps" in st:
                return d, st, ver, resolved
            if isinstance(st, dict) and (st.get("Error") or st.get("Err")):
                continue
            if isinstance(st, dict):
                return d, st, ver, resolved
        except Exception as e:
            last_st = {"Error": str(e)}
            continue

    if rescan_on_fail:
        fresh = _find_ip(dev_id)
        if fresh and fresh != resolved:
            return _device(dev_id, key, fresh, rescan_on_fail=False)

    d.set_version(last_ver)
    return d, last_st if isinstance(last_st, dict) else d.status(), last_ver, resolved


def _as_num(v):
    try:
        if isinstance(v, bool):
            return None
        return float(v)
    except Exception:
        return None


def _norm_temp(n):
    if n is None:
        return None
    if abs(n) > 800:
        n = n / 100.0
    elif abs(n) > 80:
        n = n / 10.0
    if n < -40 or n > 80:
        return None
    return round(n, 1)


def _norm_hum(n):
    if n is None:
        return None
    if n > 1000:
        n = n / 100.0
    elif n > 100:
        n = n / 10.0
    if n < 0 or n > 100:
        return None
    return round(n, 1)


def _parse_climate(dps) -> dict:
    """Extrait température / humidité depuis les DPS locaux."""
    if not isinstance(dps, dict):
        return {"temperature": None, "humidity": None}

    temp = None
    humidity = None

    # Clés nominales + DP ids fréquents sur capteurs Smart Life
    temp_keys = (
        "temp_current",
        "va_temperature",
        "temperature",
        "temp_value",
        "temp_current_external",
        "temp_indoor",
        "TempCurrent",
        "temp",
        "1",
        "8",
        "10",
        "18",
        "19",
        "101",
        "102",
        "103",
        "108",
        "109",
        "110",
        "111",
        "112",
        "113",
        "114",
        "115",
        "116",
        "117",
        "118",
        "119",
        "120",
        "121",
        "122",
        "123",
        "124",
        "125",
        "126",
        "127",
        "128",
        "129",
        "130",
    )
    hum_keys = (
        "humidity_value",
        "va_humidity",
        "humidity",
        "humid",
        "rh_value",
        "Humidity",
        "2",
        "9",
        "104",
        "105",
        "106",
        "107",
    )

    for k in temp_keys:
        if k in dps:
            temp = _norm_temp(_as_num(dps[k]))
            if temp is not None:
                break
    if temp is None:
        for k, v in dps.items():
            lk = str(k).lower()
            if "temp" not in lk:
                continue
            if any(x in lk for x in ("set", "calibr", "unit", "alarm", "period", "sensit")):
                continue
            temp = _norm_temp(_as_num(v))
            if temp is not None:
                break

    for k in hum_keys:
        if k in dps:
            humidity = _norm_hum(_as_num(dps[k]))
            if humidity is not None:
                break
    if humidity is None:
        for k, v in dps.items():
            lk = str(k).lower()
            if "humid" not in lk and "rh" not in lk:
                continue
            humidity = _norm_hum(_as_num(v))
            if humidity is not None:
                break

    # Heuristique : si un seul int type 215 / 45, tenter temp / humidité
    if temp is None:
        for k, v in dps.items():
            n = _as_num(v)
            if n is None:
                continue
            t = _norm_temp(n)
            if t is not None and 5 <= t <= 45:
                temp = t
                break

    return {"temperature": temp, "humidity": humidity}


def _parse_battery(dps) -> dict:
    """Extrait état / % piles depuis les DPS locaux."""
    if not isinstance(dps, dict):
        return {"battery_state": None, "battery_percent": None}
    state = None
    percent = None
    for k in ("battery_state", "battery_status", "va_battery", "battery"):
        if k not in dps:
            continue
        v = dps[k]
        if isinstance(v, str) and v.strip():
            state = v.strip().lower()
            break
        n = _as_num(v)
        if n is not None and 0 <= n <= 100:
            percent = int(round(n))
            break
    for k in ("battery_percentage", "battery_percent", "residual_electricity", "3", "4"):
        if k not in dps:
            continue
        n = _as_num(dps[k])
        if n is None:
            continue
        if n > 100:
            n = n / 10.0 if n <= 1000 else n / 100.0
        if 0 <= n <= 100:
            percent = int(round(n))
            break
    if state is None and percent is not None:
        if percent <= 20:
            state = "low"
        elif percent <= 50:
            state = "middle"
        else:
            state = "high"
    return {"battery_state": state, "battery_percent": percent}


def _switch_candidates(preferred: str | None = None) -> list[str]:
    """Ordre des DP interrupteur. Ne jamais caster un int (ex. voltage DP20) en bool."""
    # Codes cloud fréquents → DP locaux typiques
    aliases = {
        "switch_led": "20",
        "switch_1": "1",
        "switch": "1",
        "led": "20",
    }
    out: list[str] = []
    pref = (preferred or "").strip()
    if pref:
        out.append(aliases.get(pref, pref))
        if pref in aliases:
            out.append(pref)
    # Prises / relays : DP 1 en bool. Ampoules : DP 20 en bool.
    for k in ("1", "20", "101", "102", "switch_led", "switch_1"):
        if k not in out:
            out.append(k)
    return out


def _read_switch_dp(dps: dict, preferred: str | None = None) -> str | None:
    if not isinstance(dps, dict):
        return None
    for k in _switch_candidates(preferred):
        if k in dps and isinstance(dps[k], bool):
            return k
    for k, v in dps.items():
        if isinstance(v, bool) and str(k).isdigit():
            return str(k)
    return None


def _read_on(dps: dict, preferred: str | None = None) -> bool | None:
    dp = _read_switch_dp(dps, preferred)
    if dp is None:
        return None
    return bool(dps[dp])


def cmd_switch(args: list[str]) -> int:
    if len(args) < 3:
        _out({"ok": False, "error": "usage: switch id key [ip] on|off [switchCode]"})
        return 2
    dev_id, key = args[0], args[1]
    preferred = None
    if args[2] in ("on", "off"):
        ip, state = None, args[2]
        preferred = args[3] if len(args) > 3 else None
    else:
        if len(args) < 4:
            _out({"ok": False, "error": "usage: switch id key [ip] on|off [switchCode]"})
            return 2
        ip, state = args[2], args[3]
        preferred = args[4] if len(args) > 4 else None
    on = state == "on"
    try:
        d, st, ver, resolved = _device(dev_id, key, ip)
        if isinstance(st, dict) and (st.get("Error") or st.get("Err")):
            _out(
                {
                    "ok": False,
                    "error": st.get("Error") or st.get("Err") or st,
                    "ip": resolved,
                    "mode": "local",
                }
            )
            return 1
        # Prefer set_status DP bool, fallback turn_on/off
        dps = st.get("dps") if isinstance(st, dict) else None
        switch_dp = _read_switch_dp(dps or {}, preferred)
        if switch_dp is not None:
            try:
                dp = int(switch_dp) if str(switch_dp).isdigit() else switch_dp
                d.set_value(dp, on)
            except Exception:
                if on:
                    d.turn_on()
                else:
                    d.turn_off()
        elif on:
            d.turn_on()
        else:
            d.turn_off()
        _out({"ok": True, "on": on, "version": ver, "ip": resolved, "mode": "local"})
        return 0
    except Exception as e:
        _out({"ok": False, "error": str(e), "mode": "local"})
        return 1


def cmd_status(args: list[str]) -> int:
    if len(args) < 2:
        _out({"ok": False, "error": "usage: status id key [ip] [switchCode]"})
        return 2
    dev_id, key = args[0], args[1]
    ip = args[2] if len(args) > 2 else None
    preferred = args[3] if len(args) > 3 else None
    # Si le 3e arg ressemble à un code switch (pas une IP), le traiter comme preferred.
    if ip and not any(c.isdigit() for c in ip.split(".")[0:1]) and "." not in (ip or ""):
        # ex: status id key switch_led
        preferred, ip = ip, None
    elif ip and ip in ("switch_led", "switch_1", "switch", "1", "20"):
        preferred, ip = ip, None
    try:
        _, st, ver, resolved = _device(dev_id, key, ip)
        if isinstance(st, dict) and (st.get("Error") or st.get("Err")):
            _out(
                {
                    "ok": False,
                    "error": st.get("Error") or st.get("Err") or st,
                    "ip": resolved,
                }
            )
            return 1
        dps = st.get("dps") if isinstance(st, dict) else None
        on = _read_on(dps, preferred) if isinstance(dps, dict) else None
        switch_dp = _read_switch_dp(dps, preferred) if isinstance(dps, dict) else None
        climate = _parse_climate(dps)
        battery = _parse_battery(dps)
        _out(
            {
                "ok": True,
                "on": on,
                "switch_dp": switch_dp,
                "dps": dps,
                "temperature": climate["temperature"],
                "humidity": climate["humidity"],
                "battery_state": battery["battery_state"],
                "battery_percent": battery["battery_percent"],
                "version": ver,
                "ip": resolved,
                "raw": st,
            }
        )
        return 0
    except Exception as e:
        _out({"ok": False, "error": str(e)})
        return 1


def cmd_scan(_: list[str]) -> int:
    try:
        import tinytuya

        devices = tinytuya.deviceScan(maxretry=2, verbose=False)
        _out({"ok": True, "devices": devices})
        return 0
    except Exception as e:
        _out({"ok": False, "error": str(e)})
        return 1


def cmd_find_ip(args: list[str]) -> int:
    if len(args) < 1:
        _out({"ok": False, "error": "usage: find-ip deviceId"})
        return 2
    ip = _find_ip(args[0])
    if not ip:
        _out({"ok": False, "error": "device not found on LAN"})
        return 1
    _out({"ok": True, "ip": ip, "id": args[0].strip()})
    return 0


def cmd_cloud_keys(args: list[str]) -> int:
    """Récupère les local keys via cloud (une fois). Besoin d'un quota Trial/IoT OK."""
    if len(args) < 2:
        _out({"ok": False, "error": "usage: cloud-keys accessId accessSecret [eu|us|cn]"})
        return 2
    access_id, secret = args[0], args[1]
    region = args[2] if len(args) > 2 else "eu"
    try:
        import tinytuya

        c = tinytuya.Cloud(
            apiKey=access_id,
            apiSecret=secret,
            apiRegion=region,
        )
        tok = getattr(c, "token", None) or getattr(c, "access_token", None)
        err = getattr(c, "error", None)
        if err:
            _out({"ok": False, "error": str(err), "hint": "Quota Trial ou credentials"})
            return 1

        devices = c.getdevices()
        if isinstance(devices, dict) and devices.get("success") is False:
            _out(
                {
                    "ok": False,
                    "error": devices.get("msg") or devices.get("code") or devices,
                    "hint": "Sur iot.tuya.com → Cloud → My Cloud Services → Extend Trial, puis réessaie.",
                }
            )
            return 1
        if not devices:
            _out(
                {
                    "ok": False,
                    "error": "Liste devices vide (quota Trial épuisé ou compte non lié)",
                    "hint": "iot.tuya.com → Extend Trial Period, link Smart Life, puis réessaie.",
                    "token": bool(tok),
                }
            )
            return 1

        try:
            snapshot = tinytuya.deviceScan(maxretry=1, verbose=False) or {}
        except Exception:
            snapshot = {}
        by_id = {}
        if isinstance(snapshot, dict):
            # scan returns {ip: {gwId, ...}}
            for ip, meta in snapshot.items():
                if isinstance(meta, dict):
                    gid = meta.get("gwId") or meta.get("id")
                    if gid:
                        by_id[gid] = {**meta, "ip": ip}
        elif isinstance(snapshot, list):
            for item in snapshot:
                if isinstance(item, dict) and item.get("id"):
                    by_id[item["id"]] = item

        out = []
        keys_ok = 0
        for d in devices or []:
            if not isinstance(d, dict):
                continue
            did = d.get("id") or d.get("deviceId")
            key = d.get("key") or d.get("local_key") or ""
            name = (d.get("name") or "").strip()
            category = (d.get("category") or d.get("product_name") or "").strip()
            ip = None
            snap = by_id.get(did) if did else None
            if isinstance(snap, dict):
                ip = snap.get("ip")
            if key:
                keys_ok += 1
            # Heuristique type pour le portail
            low = f"{name} {category}".lower()
            if any(x in low for x in ("temp", "humid", "capteur", "sensor", "sjm", "climate")):
                kind = "sensor"
            elif any(x in low for x in ("lampe", "light", "bulb", "led", "lamp")):
                kind = "light"
            elif any(x in low for x in ("plug", "prise", "socket", "switch")):
                kind = "switch"
            else:
                kind = "light"
            out.append(
                {
                    "id": did,
                    "name": name or did,
                    "localKey": key,
                    "ip": ip,
                    "category": category,
                    "kind": kind,
                }
            )
        if keys_ok == 0:
            _out(
                {
                    "ok": False,
                    "error": "Devices trouvés mais sans local_key (quota / permissions cloud)",
                    "devices": out,
                    "hint": "Étends le Trial IoT Core sur iot.tuya.com puis reclique le bouton.",
                }
            )
            return 1
        _out({"ok": True, "devices": out, "count": len(out), "withKey": keys_ok})
        return 0
    except Exception as e:
        _out(
            {
                "ok": False,
                "error": str(e),
                "hint": "Vérifie tinytuya + credentials. Si 28841004: étends le Trial.",
            }
        )
        return 1


def main() -> int:
    if len(sys.argv) < 2:
        _out(
            {
                "ok": False,
                "error": "commands: switch|status|scan|find-ip|cloud-keys",
            }
        )
        return 2
    cmd = sys.argv[1]
    args = sys.argv[2:]
    if cmd == "switch":
        return cmd_switch(args)
    if cmd == "status":
        return cmd_status(args)
    if cmd == "scan":
        return cmd_scan(args)
    if cmd == "find-ip":
        return cmd_find_ip(args)
    if cmd == "cloud-keys":
        return cmd_cloud_keys(args)
    _out({"ok": False, "error": f"unknown command {cmd}"})
    return 2


if __name__ == "__main__":
    raise SystemExit(main())
