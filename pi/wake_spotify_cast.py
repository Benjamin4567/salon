#!/usr/bin/env python3
"""Réveil Spotify Cast sur Nest + contrôle média Cast (toute source).

Usage:
  python3 wake_spotify_cast.py --list
  python3 wake_spotify_cast.py "Salon Benjamin"
  python3 wake_spotify_cast.py "Salon Benjamin" --token ACCESS --expires 3600
  python3 wake_spotify_cast.py status "Salon"
  python3 wake_spotify_cast.py pause "Salon"
  python3 wake_spotify_cast.py play_pause "Salon"
  python3 wake_spotify_cast.py next "Salon"
  python3 wake_spotify_cast.py volume "Salon" 0.4

Stdout JSON: {"ok":true,...}
"""
from __future__ import annotations

import json
import sys
import threading
import time

APP_SPOTIFY = "CC32E753"
NS_SPOTIFY = "urn:x-cast:com.spotify.chromecast.secure.v1"


def _emit(payload: dict) -> None:
    print(json.dumps(payload, ensure_ascii=False), flush=True)


def _discover(timeout: float = 10.0):
    import pychromecast
    from pychromecast.discovery import stop_discovery

    casts, browser = pychromecast.get_chromecasts(
        tries=3, retry_wait=1, timeout=timeout
    )
    return casts, browser, stop_discovery


def _match(casts, name: str):
    want = name.casefold().strip()
    matches = []
    for c in casts:
        n = (c.name or "").casefold()
        if not n:
            continue
        if n == want or want in n or n in want:
            matches.append(c)
    if not matches:
        words = [w for w in want.split() if len(w) >= 3]
        for c in casts:
            n = (c.name or "").casefold()
            if words and all(w in n for w in words):
                matches.append(c)
    return matches


def _cast_info(c) -> dict:
    info = getattr(c, "cast_info", None)
    name = ""
    host = ""
    uuid = ""
    model = ""
    cast_type = ""
    if info is not None:
        name = getattr(info, "friendly_name", None) or ""
        host = getattr(info, "host", None) or ""
        model = getattr(info, "model_name", None) or ""
        cast_type = str(getattr(info, "cast_type", "") or "")
        u = getattr(info, "uuid", None)
        uuid = str(u) if u is not None else ""
    if not name:
        name = c.name or ""
    return {
        "name": name,
        "host": host,
        "uuid": uuid,
        "model": model,
        "castType": cast_type,
    }


class _SpotifyCastController:
    """Controller minimal : setCredentials + getInfo pour deviceID."""

    def __init__(self, cast):
        from pychromecast.controllers import BaseController

        class Ctrl(BaseController):
            def __init__(self_inner):
                super().__init__(NS_SPOTIFY, supporting_app_id=APP_SPOTIFY)
                self_inner.device_id = None
                self_inner.last_error = None
                self_inner._event = threading.Event()

            def receive_message(self_inner, _message, data: dict):
                typ = data.get("type")
                if typ in ("getInfoResponse", "setCredentialsResponse"):
                    payload = data.get("payload") or data
                    device = (
                        payload.get("deviceID")
                        or payload.get("deviceId")
                        or data.get("deviceID")
                        or data.get("deviceId")
                    )
                    if device:
                        self_inner.device_id = str(device)
                    if data.get("spotifyError") not in (None, 0, "0"):
                        self_inner.last_error = str(data.get("spotifyError"))
                    self_inner._event.set()
                    return True
                if typ == "getInfo":
                    return True
                return False

            def wait_response(self_inner, timeout: float = 12.0) -> bool:
                self_inner._event.clear()
                return self_inner._event.wait(timeout)

        self._ctrl = Ctrl()
        cast.register_handler(self._ctrl)
        self.cast = cast

    @property
    def device_id(self):
        return self._ctrl.device_id

    def launch_and_auth(self, access_token: str, expires_in: int) -> None:
        self.cast.wait(timeout=15)
        # Lance l’app Spotify Cast (namespace secure).
        try:
            self._ctrl.launch()
        except Exception:
            if getattr(self.cast, "app_id", None) != APP_SPOTIFY:
                self.cast.start_app(APP_SPOTIFY)
        time.sleep(2.5)
        # Demande info + envoie les credentials du compte API.
        try:
            self._ctrl.send_message({"type": "getInfo", "payload": {}})
            self._ctrl.wait_response(8.0)
        except Exception:
            pass
        self._ctrl.send_message(
            {
                "type": "setCredentials",
                "credentials": access_token,
                "expiresIn": int(max(60, expires_in)),
            }
        )
        self._ctrl.wait_response(12.0)
        # Second getInfo : parfois le deviceID arrive après auth.
        if not self._ctrl.device_id:
            try:
                self._ctrl.send_message({"type": "getInfo", "payload": {}})
                self._ctrl.wait_response(8.0)
            except Exception:
                pass


def cmd_list() -> int:
    try:
        casts, browser, stop_discovery = _discover(timeout=12.0)
    except ImportError:
        _emit({"ok": False, "error": "INSTALL pychromecast"})
        return 2
    except Exception as e:
        _emit({"ok": False, "error": f"DISCOVERY:{e}"})
        return 1
    try:
        devices = []
        seen = set()
        for c in casts:
            d = _cast_info(c)
            key = (d["name"], d["host"])
            if not d["name"] or key in seen:
                continue
            seen.add(key)
            devices.append(d)
        devices.sort(key=lambda x: x["name"].casefold())
        _emit({"ok": True, "devices": devices})
        return 0
    finally:
        try:
            stop_discovery(browser)
        except Exception:
            pass


def cmd_wake(name_arg: str, token: str | None, expires: int) -> int:
    try:
        casts, browser, stop_discovery = _discover(timeout=12.0)
    except ImportError:
        _emit({"ok": False, "error": "INSTALL pychromecast"})
        return 2
    except Exception as e:
        _emit({"ok": False, "error": f"DISCOVERY:{e}"})
        return 1

    try:
        matches = _match(casts, name_arg)
        if not matches:
            names = sorted(
                {(c.name or "").strip() for c in casts if (c.name or "").strip()}
            )
            _emit(
                {
                    "ok": False,
                    "error": f"NOT_FOUND:{name_arg}",
                    "available": names,
                }
            )
            return 1
        cast = matches[0]
        cast.wait(timeout=15)
        friendly = cast.cast_info.friendly_name or cast.name or name_arg
        spotify_device_id = None
        auth_error = None

        if token:
            try:
                ctrl = _SpotifyCastController(cast)
                ctrl.launch_and_auth(token, expires)
                spotify_device_id = ctrl.device_id
                if ctrl._ctrl.last_error:
                    auth_error = ctrl._ctrl.last_error
            except Exception as e:
                auth_error = str(e)
                # Fallback : au moins ouvrir l’app Spotify.
                try:
                    if cast.app_id != APP_SPOTIFY:
                        cast.start_app(APP_SPOTIFY)
                        time.sleep(2.5)
                except Exception:
                    pass
        else:
            try:
                if cast.app_id != APP_SPOTIFY:
                    cast.start_app(APP_SPOTIFY)
                    time.sleep(2.5)
            except Exception as e:
                _emit({"ok": False, "error": f"start_app:{e}", "name": friendly})
                return 1

        out = {"ok": True, "name": friendly}
        if spotify_device_id:
            out["spotifyDeviceId"] = spotify_device_id
        if auth_error:
            out["authWarning"] = auth_error
        _emit(out)
        return 0
    finally:
        try:
            stop_discovery(browser)
        except Exception:
            pass


def _with_cast(name_arg: str, fn):
    try:
        casts, browser, stop_discovery = _discover(timeout=12.0)
    except ImportError:
        _emit({"ok": False, "error": "INSTALL pychromecast"})
        return 2
    except Exception as e:
        _emit({"ok": False, "error": f"DISCOVERY:{e}"})
        return 1
    try:
        matches = _match(casts, name_arg)
        if not matches:
            names = sorted(
                {(c.name or "").strip() for c in casts if (c.name or "").strip()}
            )
            _emit(
                {
                    "ok": False,
                    "error": f"NOT_FOUND:{name_arg}",
                    "available": names,
                }
            )
            return 1
        cast = matches[0]
        cast.wait(timeout=15)
        return fn(cast)
    finally:
        try:
            stop_discovery(browser)
        except Exception:
            pass


def cmd_status(name_arg: str) -> int:
    def run(cast) -> int:
        mc = cast.media_controller
        try:
            mc.update_status()
            time.sleep(0.35)
        except Exception:
            pass
        status = getattr(mc, "status", None)
        friendly = cast.cast_info.friendly_name or cast.name or name_arg
        player_state = (getattr(status, "player_state", None) or "").upper()
        playing = player_state == "PLAYING"
        title = getattr(status, "title", None) or getattr(status, "content_id", None)
        artist = getattr(status, "artist", None) or getattr(status, "subtitle", None)
        album = getattr(status, "album_name", None)
        images = getattr(status, "images", None) or []
        art = None
        if images:
            first = images[0]
            art = getattr(first, "url", None) or (first if isinstance(first, str) else None)
        duration = getattr(status, "duration", None)
        current = getattr(status, "current_time", None)
        vol = None
        try:
            vol = float(cast.status.volume_level) if cast.status else None
        except Exception:
            pass
        app = getattr(cast, "app_display_name", None) or getattr(cast, "app_id", None)
        active = player_state in ("PLAYING", "PAUSED", "BUFFERING") or bool(title)
        _emit(
            {
                "ok": True,
                "source": "cast",
                "playing": playing,
                "state": player_state.lower() or "unknown",
                "title": title,
                "artist": artist,
                "album": album,
                "deviceName": friendly,
                "volume": vol,
                "albumArtUrl": art,
                "progressMs": int(float(current) * 1000)
                if isinstance(current, (int, float))
                else None,
                "durationMs": int(float(duration) * 1000)
                if isinstance(duration, (int, float))
                else None,
                "appName": app,
                "onNest": active,
            }
        )
        return 0

    return _with_cast(name_arg, run)


def cmd_media(action: str, name_arg: str, volume: float | None = None) -> int:
    def run(cast) -> int:
        mc = cast.media_controller
        try:
            mc.update_status()
            time.sleep(0.2)
        except Exception:
            pass
        try:
            if action == "pause":
                mc.pause()
            elif action == "play":
                mc.play()
            elif action == "play_pause":
                st = (getattr(mc.status, "player_state", None) or "").upper()
                if st == "PLAYING":
                    mc.pause()
                else:
                    mc.play()
            elif action == "next":
                mc.queue_next()
            elif action == "previous":
                mc.queue_prev()
            elif action == "volume":
                cast.set_volume(max(0.0, min(1.0, float(volume or 0))))
            else:
                _emit({"ok": False, "error": f"UNKNOWN_ACTION:{action}"})
                return 2
            _emit({"ok": True, "action": action, "source": "cast"})
            return 0
        except Exception as e:
            _emit({"ok": False, "error": str(e), "action": action})
            return 1

    return _with_cast(name_arg, run)


def _parse_args(argv: list[str]):
    args = list(argv)
    token = None
    expires = 3600
    name = "Salon Benjamin"
    volume = None
    if args and args[0] in ("--list", "-l", "list"):
        return ("list", None, None, expires, None)
    media_cmds = {
        "--status",
        "status",
        "--pause",
        "pause",
        "--play",
        "play",
        "--play-pause",
        "play_pause",
        "--next",
        "next",
        "--previous",
        "previous",
        "--volume",
        "volume",
    }
    if args and args[0] in media_cmds:
        cmd = args[0].lstrip("-").replace("-", "_")
        rest = args[1:]
        if cmd == "volume":
            # volume NAME 0.4  OR volume 0.4
            if len(rest) >= 2:
                name = rest[0]
                volume = float(rest[1])
            elif len(rest) == 1:
                volume = float(rest[0])
            return (cmd, name, None, expires, volume)
        if rest:
            name = rest[0].strip() or name
        return (cmd, name, None, expires, None)
    # Flags anywhere.
    cleaned = []
    i = 0
    while i < len(args):
        a = args[i]
        if a == "--token" and i + 1 < len(args):
            token = args[i + 1]
            i += 2
            continue
        if a.startswith("--token="):
            token = a.split("=", 1)[1]
            i += 1
            continue
        if a == "--expires" and i + 1 < len(args):
            expires = int(args[i + 1])
            i += 2
            continue
        if a.startswith("--expires="):
            expires = int(a.split("=", 1)[1])
            i += 1
            continue
        cleaned.append(a)
        i += 1
    if cleaned:
        name = cleaned[0].strip() or name
    return ("wake", name, token, expires, None)


def main() -> int:
    mode, name, token, expires, volume = _parse_args(sys.argv[1:])
    if mode == "list":
        return cmd_list()
    if mode == "status":
        return cmd_status(name or "Salon")
    if mode in ("pause", "play", "play_pause", "next", "previous", "volume"):
        return cmd_media(mode, name or "Salon", volume)
    return cmd_wake(name or "Salon Benjamin", token, expires)


if __name__ == "__main__":
    raise SystemExit(main())
