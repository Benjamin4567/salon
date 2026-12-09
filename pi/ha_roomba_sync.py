#!/usr/bin/env python3
"""Lit les états Roomba dans la DB Home Assistant et les pousse vers Salon."""
from __future__ import annotations

import json
import sqlite3
import sys
import urllib.request
from datetime import datetime, timezone
from pathlib import Path

DB_CANDIDATES = [
    Path("/config/home-assistant_v2.db"),  # dans le conteneur HA
    Path("/var/lib/homeassistant/home-assistant_v2.db"),  # hôte
]
SALON_URL = "http://127.0.0.1:18080/api/roomba/status"
CACHE_PATHS = [
    Path("/var/lib/salon/roomba_status.json"),  # hôte
    Path("/config/www/roomba_status.json"),  # fallback conteneur
]

ENTITIES = [
    "vacuum.salon_roomba",
    "sensor.salon_roomba_batterie",
    "binary_sensor.salon_roomba_bac_plein",
    "binary_sensor.salon_roomba_en_charge",
    "sensor.salon_roomba_cycles_de_la_batterie",
    "sensor.salon_roomba_duree_moyenne_d_une_mission",
    "sensor.salon_roomba_missions_annulees",
    "sensor.salon_roomba_missions_echouees",
    "sensor.salon_roomba_missions_reussies",
    "sensor.salon_roomba_niveau_du_reservoir",
    "sensor.salon_roomba_niveau_du_reservoir_de_la_station",
    "sensor.salon_roomba_nombre_total_de_missions",
    "sensor.salon_roomba_temps_total_de_nettoyage",
]

STATE_LABELS = {
    "cleaning": "Nettoyage",
    "paused": "En pause",
    "docked": "Sur base",
    "returning": "Retour base",
    "idle": "Inactif",
    "error": "Erreur",
    "unavailable": "Indisponible",
    "on": "Oui",
    "off": "Non",
}


def _db_path() -> Path:
    for p in DB_CANDIDATES:
        if p.is_file():
            return p
    raise SystemExit("DB Home Assistant introuvable")


def _connect(db: Path) -> sqlite3.Connection:
    con = sqlite3.connect(f"file:{db}?mode=ro", uri=True, timeout=5)
    con.row_factory = sqlite3.Row
    return con


def _latest_states(con: sqlite3.Connection) -> dict[str, sqlite3.Row]:
    out: dict[str, sqlite3.Row] = {}
    sql = """
      SELECT sm.entity_id AS entity_id, s.state AS state,
             s.last_updated_ts AS ts, s.attributes_id AS attributes_id
      FROM states s
      JOIN states_meta sm ON sm.metadata_id = s.metadata_id
      WHERE sm.entity_id = ?
      ORDER BY s.last_updated_ts DESC
      LIMIT 1
    """
    for eid in ENTITIES:
        row = con.execute(sql, (eid,)).fetchone()
        if row is not None:
            out[eid] = row
    return out


def _attrs(con: sqlite3.Connection, attributes_id) -> dict:
    if not attributes_id:
        return {}
    row = con.execute(
        "SELECT shared_attrs FROM state_attributes WHERE attributes_id = ?",
        (attributes_id,),
    ).fetchone()
    if not row or not row[0]:
        return {}
    try:
        data = json.loads(row[0])
        return data if isinstance(data, dict) else {}
    except json.JSONDecodeError:
        return {}


def _num(raw) -> float | None:
    if raw is None:
        return None
    s = str(raw).strip().lower()
    if s in ("", "unknown", "unavailable", "none", "null"):
        return None
    try:
        return float(s.replace("%", "").replace(",", "."))
    except ValueError:
        return None


def _int(raw) -> int | None:
    n = _num(raw)
    return None if n is None else int(round(n))


def _bool_on(raw) -> bool:
    return str(raw).strip().lower() in ("on", "true", "1", "yes")


def _label(state: str) -> str:
    return STATE_LABELS.get(state.lower(), state or "—")


def _ts_iso(ts) -> str:
    if ts is None:
        return ""
    try:
        return datetime.fromtimestamp(float(ts), tz=timezone.utc).isoformat()
    except (TypeError, ValueError, OSError):
        return str(ts)


def _activity(con: sqlite3.Connection, limit: int = 40) -> list[dict]:
    rows = con.execute(
        """
        SELECT s.state AS state, s.last_updated_ts AS ts
        FROM states s
        JOIN states_meta sm ON sm.metadata_id = s.metadata_id
        WHERE sm.entity_id = 'vacuum.salon_roomba'
        ORDER BY s.last_updated_ts DESC
        LIMIT ?
        """,
        (limit * 3,),
    ).fetchall()
    activity: list[dict] = []
    prev = None
    for row in rows:
        state = str(row["state"] or "").strip()
        if not state or state == prev:
            continue
        prev = state
        activity.append(
            {
                "at": _ts_iso(row["ts"]),
                "name": "Roomba",
                "state": state,
                "label": _label(state),
                "message": "",
            }
        )
        if len(activity) >= limit:
            break
    return activity


def build_payload(con: sqlite3.Connection) -> dict:
    states = _latest_states(con)
    vac = states.get("vacuum.salon_roomba")
    if vac is None:
        raise SystemExit("vacuum.salon_roomba introuvable dans la DB")
    attrs = _attrs(con, vac["attributes_id"])
    bat = _int((states.get("sensor.salon_roomba_batterie") or {"state": None})["state"])
    if bat is None:
        bat = _int(attrs.get("battery_level"))

    def st(eid: str):
        row = states.get(eid)
        return None if row is None else row["state"]

    return {
        "name": attrs.get("friendly_name") or "Roomba",
        "state": str(vac["state"] or "").strip(),
        "battery": bat,
        "binFull": _bool_on(st("binary_sensor.salon_roomba_bac_plein")),
        "charging": _bool_on(st("binary_sensor.salon_roomba_en_charge")),
        "batteryCycles": _int(st("sensor.salon_roomba_cycles_de_la_batterie")),
        "avgMissionMin": _int(st("sensor.salon_roomba_duree_moyenne_d_une_mission")),
        "missionsCancelled": _int(st("sensor.salon_roomba_missions_annulees")),
        "missionsFailed": _int(st("sensor.salon_roomba_missions_echouees")),
        "missionsSuccessful": _int(st("sensor.salon_roomba_missions_reussies")),
        "missionsTotal": _int(st("sensor.salon_roomba_nombre_total_de_missions")),
        "tankLevel": _int(st("sensor.salon_roomba_niveau_du_reservoir")),
        "dockTankLevel": _int(
            st("sensor.salon_roomba_niveau_du_reservoir_de_la_station")
        ),
        "totalCleaningHours": _num(st("sensor.salon_roomba_temps_total_de_nettoyage")),
        "activity": _activity(con),
        "updatedAt": _ts_iso(vac["ts"]),
    }


def post_salon(payload: dict) -> None:
    data = json.dumps(payload, ensure_ascii=False).encode()
    req = urllib.request.Request(
        SALON_URL,
        data=data,
        headers={"Content-Type": "application/json"},
        method="POST",
    )
    with urllib.request.urlopen(req, timeout=8) as resp:
        print(resp.read().decode())


def write_cache(payload: dict) -> None:
    raw = json.dumps(payload, ensure_ascii=False, indent=2)
    for path in CACHE_PATHS:
        try:
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text(raw + "\n", encoding="utf-8")
        except OSError as exc:
            print(f"warn cache {path}: {exc}", file=sys.stderr)


def main() -> int:
    db = _db_path()
    con = _connect(db)
    try:
        payload = build_payload(con)
    finally:
        con.close()
    write_cache(payload)
    post_salon(payload)
    return 0


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except Exception as exc:  # noqa: BLE001
        print(f"ha_roomba_sync: {exc}", file=sys.stderr)
        raise SystemExit(1)
