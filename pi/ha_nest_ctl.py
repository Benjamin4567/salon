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
import time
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
    # Raccourci Salon → entité configurée (évite GET /api/states à chaque clic).
    want = hint.casefold()
    if want in ("salon", "nest", "nest salon", "google nest salon"):
        return default
    if default.endswith(f".{want.replace(' ', '_')}"):
        return default
    states = _req("GET", "/api/states")
    if not isinstance(states, list):
        return default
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
            if want == "salon" and "chambre" in eid:
                continue
            best = eid
            if fname.casefold() == want:
                return eid
    return best or default


def _get_state(entity: str) -> dict | None:
    st = _req("GET", f"/api/states/{entity}")
    return st if isinstance(st, dict) else None


def _extrapolate_position_sec(attrs: dict, playing: bool) -> float | None:
    """HA fige media_position ; on avance avec media_position_updated_at."""
    position = attrs.get("media_position")
    if not isinstance(position, (int, float)):
        return None
    pos = float(position)
    if not playing:
        return pos
    updated = attrs.get("media_position_updated_at")
    if not isinstance(updated, str) or not updated.strip():
        return pos
    try:
        # 2024-01-01T12:00:00+00:00 / ...Z
        raw = updated.strip().replace("Z", "+00:00")
        from datetime import datetime, timezone

        ts = datetime.fromisoformat(raw)
        if ts.tzinfo is None:
            ts = ts.replace(tzinfo=timezone.utc)
        elapsed = (datetime.now(timezone.utc) - ts).total_seconds()
        if elapsed > 0:
            pos += elapsed
        duration = attrs.get("media_duration")
        if isinstance(duration, (int, float)) and duration > 0:
            pos = min(pos, float(duration))
    except Exception:
        pass
    return pos


# Apps / titres Cast fantômes (connexion vide, pas de vraie musique).
_PHANTOM_MEDIA = frozenset(
    {
        "default media receiver",
        "backdrop",
        "google cast",
        "chromecast",
        "nest hub",
        "nest mini",
        "google nest mini",
        "cast",
    }
)


def _is_phantom_media(value: object) -> bool:
    s = str(value or "").strip().casefold()
    return not s or s in _PHANTOM_MEDIA


def _real_media_title(attrs: dict) -> str | None:
    """Titre piste réel — jamais app_name (ex. Default Media Receiver)."""
    for key in ("media_title", "media_content_id"):
        raw = attrs.get(key)
        if raw is None:
            continue
        text = str(raw).strip()
        if text and not _is_phantom_media(text):
            return text
    return None


def _state_to_playback(st: dict) -> dict:
    attrs = st.get("attributes") or {}
    state = str(st.get("state") or "").lower()
    app_name = attrs.get("app_name")
    title = _real_media_title(attrs)
    # Session Cast vide : app = Default Media Receiver sans piste.
    phantom_app = _is_phantom_media(app_name)
    playing = state == "playing" and (title is not None or not phantom_app)
    artist = attrs.get("media_artist") or attrs.get("media_series_title")
    album = attrs.get("media_album_name")
    art = attrs.get("entity_picture") or attrs.get("entity_picture_local")
    vol = attrs.get("volume_level")
    duration = attrs.get("media_duration")
    position = _extrapolate_position_sec(attrs, playing)
    name = attrs.get("friendly_name") or "Salon"
    art_url = None
    if isinstance(art, str) and art.strip():
        art_s = art.strip()
        if art_s.startswith("http"):
            art_url = art_s
        else:
            url, _, _ = _cfg()
            art_url = f"{url}{art_s}" if art_s.startswith("/") else f"{url}/{art_s}"
    # Vraie session : lecture/pause avec piste, ou app musique connue + état actif.
    active_state = state in ("playing", "paused", "buffering")
    on_nest = bool(title) and active_state
    if not on_nest and active_state and not phantom_app and app_name:
        # Spotify / YouTube etc. en pause sans titre HA encore rempli.
        on_nest = True
    if phantom_app and not title:
        on_nest = False
        playing = False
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
        "progressMs": int(position * 1000) if position is not None else None,
        "durationMs": int(float(duration) * 1000)
        if isinstance(duration, (int, float))
        else None,
        "appName": app_name,
        "onNest": on_nest,
        "progressReliable": True,
    }


def cmd_status(name: str | None) -> int:
    try:
        entity = _resolve_entity(name)
        st = _get_state(entity)
        if not isinstance(st, dict):
            _emit({"ok": False, "error": "EMPTY_STATE", "entityId": entity})
            return 1
        out = _state_to_playback(st)
        state = str(st.get("state") or "").lower()
        if state in ("off", "unavailable", "unknown"):
            out["onNest"] = False
            out["playing"] = False
        _emit(out)
        return 0
    except Exception as e:
        _emit({"ok": False, "error": str(e)})
        return 1


def _call_service(service: str, entity: str, extra: dict | None = None) -> None:
    body = {"entity_id": entity}
    if extra:
        body.update(extra)
    _req("POST", f"/api/services/media_player/{service}", body)


def _wait_playing(entity: str, want_playing: bool, timeout: float = 2.8) -> bool:
    """Attend que l'état HA reflète la commande (Cast est asynchrone)."""
    deadline = time.time() + timeout
    while time.time() < deadline:
        st = _get_state(entity)
        if isinstance(st, dict):
            state = str(st.get("state") or "").lower()
            if want_playing and state == "playing":
                return True
            if (not want_playing) and state in ("paused", "idle", "off"):
                return True
        time.sleep(0.28)
    return False


def _wait_volume(entity: str, level: float, timeout: float = 2.5) -> bool:
    deadline = time.time() + timeout
    while time.time() < deadline:
        st = _get_state(entity)
        if isinstance(st, dict):
            vol = (st.get("attributes") or {}).get("volume_level")
            if isinstance(vol, (int, float)) and abs(float(vol) - level) < 0.04:
                return True
        time.sleep(0.25)
    return False


def _service_verified(
    service: str,
    entity: str,
    *,
    expect_playing: bool | None = None,
    expect_volume: float | None = None,
    extra: dict | None = None,
    alt_service: str | None = None,
) -> int:
    """Envoie la commande, vérifie l'effet, réessaie 1× (Cast flaky)."""
    try:
        before = _get_state(entity)
        before_playing = (
            str((before or {}).get("state") or "").lower() == "playing"
        )

        def once(svc: str) -> bool:
            _call_service(svc, entity, extra)
            if expect_volume is not None:
                return _wait_volume(entity, expect_volume)
            if expect_playing is not None:
                return _wait_playing(entity, expect_playing)
            # next / previous : juste un court délai
            time.sleep(0.45)
            return True

        ok = once(service)
        if not ok:
            # 2e essai : même service, ou play_pause si play/pause a raté
            retry = alt_service or service
            ok = once(retry)
        if not ok and expect_playing is not None and alt_service is None:
            # Dernier recours : play_pause si l'état n'a pas bougé
            if before_playing != expect_playing:
                ok = once("media_play_pause")

        st = _get_state(entity)
        out = {
            "ok": bool(ok),
            "service": service,
            "entityId": entity,
            "verified": bool(ok),
        }
        if isinstance(st, dict):
            out["state"] = st.get("state")
            out["playing"] = str(st.get("state") or "").lower() == "playing"
        if not ok:
            out["error"] = "NOT_APPLIED"
        _emit(out)
        return 0 if ok else 1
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
        entity = _resolve_entity(
            name if cmd != "volume" else (argv[1] if len(argv) > 1 else None)
        )
    except SystemExit as e:
        print(str(e), flush=True)
        return 1
    except Exception as e:
        _emit({"ok": False, "error": str(e)})
        return 1

    if cmd in ("pause", "media_pause"):
        return _service_verified(
            "media_pause",
            entity,
            expect_playing=False,
            alt_service="media_play_pause",
        )
    if cmd in ("play", "media_play"):
        return _service_verified(
            "media_play",
            entity,
            expect_playing=True,
            alt_service="media_play_pause",
        )
    if cmd in ("play_pause", "media_play_pause"):
        before = _get_state(entity)
        was_playing = str((before or {}).get("state") or "").lower() == "playing"
        return _service_verified(
            "media_play_pause",
            entity,
            expect_playing=not was_playing,
        )
    if cmd in ("next", "media_next_track"):
        return _service_verified("media_next_track", entity)
    if cmd in ("previous", "prev", "media_previous_track"):
        return _service_verified("media_previous_track", entity)
    if cmd in ("volume", "volume_set"):
        vol_raw = argv[2] if len(argv) > 2 else (argv[1] if len(argv) > 1 else None)
        if name and name.replace(".", "", 1).isdigit():
            vol_raw = name
            entity = _resolve_entity(None)
        try:
            level = float(vol_raw)  # type: ignore[arg-type]
        except (TypeError, ValueError):
            _emit({"ok": False, "error": "VOLUME_REQUIRED"})
            return 1
        level = max(0.0, min(1.0, level))
        return _service_verified(
            "volume_set",
            entity,
            expect_volume=level,
            extra={"volume_level": level},
        )
    _emit({"ok": False, "error": f"UNKNOWN_CMD:{cmd}"})
    return 2


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
