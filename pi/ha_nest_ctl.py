#!/usr/bin/env python3
"""Contrôle media_player Nest via Home Assistant (REST).

Lit HA_URL / HA_TOKEN depuis /etc/salon/ha.env (ou l'environnement).

Usage:
  python3 ha_nest_ctl.py status [Salon]
  python3 ha_nest_ctl.py pause [Salon]
  python3 ha_nest_ctl.py play [Salon]
  python3 ha_nest_ctl.py play_pause [Salon]
  python3 ha_nest_ctl.py next [Salon]
  python3 ha_nest_ctl.py previous [Salon]
  python3 ha_nest_ctl.py volume [Salon] 0.42
"""
from __future__ import annotations

import json
import os
import sys
import urllib.error
import urllib.request
from pathlib import Path

ENV_PATHS = (
    Path("/etc/salon/ha.env"),
    Path("/var/lib/salon/ha.env"),
)


def _emit(payload: dict) -> None:
    print(json.dumps(payload, ensure_ascii=False), flush=True)


def _load_env() -> dict[str, str]:
    out: dict[str, str] = {}
    for p in ENV_PATHS:
        if not p.is_file():
            continue
        for line in p.read_text(encoding="utf-8").splitlines():
            s = line.strip()
            if not s or s.startswith("#") or "=" not in s:
                continue
            k, v = s.split("=", 1)
            out[k.strip()] = v.strip().strip('"').strip("'")
    for k in ("HA_URL", "HA_TOKEN", "HA_ENTITY"):
        if os.environ.get(k):
            out[k] = os.environ[k].strip()
    return out


def _cfg() -> tuple[str, str, str]:
    env = _load_env()
    url = (env.get("HA_URL") or "http://127.0.0.1:8123").rstrip("/")
    token = (env.get("HA_TOKEN") or "").strip()
    entity = (env.get("HA_ENTITY") or "media_player.salon").strip()
    if not token:
        raise SystemExit(
            json.dumps(
                {
                    "ok": False,
                    "error": "NO_TOKEN",
                    "hint": "Crée /etc/salon/ha.env avec HA_TOKEN=…",
                },
                ensure_ascii=False,
            )
        )
    return url, token, entity


def _req(method: str, path: str, body: dict | None = None) -> dict | list | None:
    url, token, _ = _cfg()
    data = None
    headers = {
        "Authorization": f"Bearer {token}",
        "Content-Type": "application/json",
    }
    if body is not None:
        data = json.dumps(body).encode("utf-8")
    req = urllib.request.Request(
        f"{url}{path}",
        data=data,
        headers=headers,
        method=method,
    )
    try:
        with urllib.request.urlopen(req, timeout=12) as resp:
            raw = resp.read().decode("utf-8", errors="replace").strip()
            if not raw:
                return None
            return json.loads(raw)
    except urllib.error.HTTPError as e:
        err = e.read().decode("utf-8", errors="replace")
        raise RuntimeError(f"HTTP {e.code}: {err[:240]}") from e


def _resolve_entity(name_hint: str | None) -> str:
    _, _, default = _cfg()
    hint = (name_hint or "").strip()
    if not hint:
        return default
    if hint.startswith("media_player."):
        return hint
    # Match friendly name / entity suffix.
    states = _req("GET", "/api/states")
    if not isinstance(states, list):
        return default
    want = hint.casefold()
    best = None
    for st in states:
        if not isinstance(st, dict):
            continue
        eid = str(st.get("entity_id") or "")
        if not eid.startswith("media_player."):
            continue
        attrs = st.get("attributes") or {}
        fname = str(attrs.get("friendly_name") or "")
        if eid == f"media_player.{want.replace(' ', '_')}":
            return eid
        if fname.casefold() == want or want in fname.casefold() or want in eid:
            # Prefer exact Salon over chambre.
            if want == "salon" and "chambre" in eid:
                continue
            best = eid
            if fname.casefold() == want:
                return eid
    return best or default


def _state_to_playback(st: dict) -> dict:
    attrs = st.get("attributes") or {}
    state = str(st.get("state") or "").lower()
    playing = state == "playing"
    title = (
        attrs.get("media_title")
        or attrs.get("media_content_id")
        or attrs.get("app_name")
    )
    artist = attrs.get("media_artist") or attrs.get("media_series_title")
    album = attrs.get("media_album_name")
    art = attrs.get("entity_picture") or attrs.get("entity_picture_local")
    vol = attrs.get("volume_level")
    duration = attrs.get("media_duration")
    position = attrs.get("media_position")
    name = attrs.get("friendly_name") or "Salon"
    # entity_picture is often a relative HA path
    art_url = None
    if isinstance(art, str) and art.strip():
        art_s = art.strip()
        if art_s.startswith("http"):
            art_url = art_s
        else:
            url, _, _ = _cfg()
            art_url = f"{url}{art_s}" if art_s.startswith("/") else f"{url}/{art_s}"
    return {
        "ok": True,
        "source": "ha",
        "entityId": st.get("entity_id"),
        "playing": playing,
        "state": state,
        "title": title,
        "artist": artist,
        "album": album,
        "deviceName": name,
        "volume": float(vol) if isinstance(vol, (int, float)) else None,
        "albumArtUrl": art_url,
        "progressMs": int(float(position) * 1000) if isinstance(position, (int, float)) else None,
        "durationMs": int(float(duration) * 1000) if isinstance(duration, (int, float)) else None,
        "appName": attrs.get("app_name"),
        "onNest": state in ("playing", "paused", "buffering", "idle"),
    }


def cmd_status(name: str | None) -> int:
    try:
        entity = _resolve_entity(name)
        st = _req("GET", f"/api/states/{entity}")
        if not isinstance(st, dict):
            _emit({"ok": False, "error": "EMPTY_STATE", "entityId": entity})
            return 1
        out = _state_to_playback(st)
        # idle/off without media → still ok but not "active session"
        state = str(st.get("state") or "").lower()
        if state in ("off", "unavailable", "unknown"):
            out["onNest"] = False
            out["playing"] = False
        _emit(out)
        return 0
    except Exception as e:
        _emit({"ok": False, "error": str(e)})
        return 1


def _service(service: str, entity: str, extra: dict | None = None) -> int:
    try:
        body = {"entity_id": entity}
        if extra:
            body.update(extra)
        _req("POST", f"/api/services/media_player/{service}", body)
        _emit({"ok": True, "service": service, "entityId": entity})
        return 0
    except Exception as e:
        _emit({"ok": False, "error": str(e), "service": service})
        return 1


def main(argv: list[str]) -> int:
    if len(argv) < 1 or argv[0] in ("-h", "--help", "help"):
        print(__doc__.strip(), file=sys.stderr)
        return 2
    cmd = argv[0].strip().lower().replace("-", "_")
    name = argv[1] if len(argv) > 1 else None
    if cmd == "status":
        return cmd_status(name)
    try:
        entity = _resolve_entity(name if cmd != "volume" else (argv[1] if len(argv) > 1 else None))
    except SystemExit as e:
        print(str(e), flush=True)
        return 1
    except Exception as e:
        _emit({"ok": False, "error": str(e)})
        return 1

    if cmd in ("pause", "media_pause"):
        return _service("media_pause", entity)
    if cmd in ("play", "media_play"):
        return _service("media_play", entity)
    if cmd in ("play_pause", "media_play_pause"):
        return _service("media_play_pause", entity)
    if cmd in ("next", "media_next_track"):
        return _service("media_next_track", entity)
    if cmd in ("previous", "prev", "media_previous_track"):
        return _service("media_previous_track", entity)
    if cmd in ("volume", "volume_set"):
        # volume <name> <0..1>  OR  volume <0..1>
        vol_raw = argv[2] if len(argv) > 2 else (argv[1] if len(argv) > 1 else None)
        if name and name.replace(".", "", 1).isdigit():
            vol_raw = name
            entity = _resolve_entity(None)
        try:
            level = float(vol_raw)  # type: ignore[arg-type]
        except (TypeError, ValueError):
            _emit({"ok": False, "error": "VOLUME_REQUIRED"})
            return 1
        return _service("volume_set", entity, {"volume_level": max(0.0, min(1.0, level))})
    _emit({"ok": False, "error": f"UNKNOWN_CMD:{cmd}"})
    return 2


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
