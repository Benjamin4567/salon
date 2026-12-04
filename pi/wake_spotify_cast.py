#!/usr/bin/env python3
"""Réveil / statut / contrôle Cast sur Nest (+ injection token Spotify Connect).

Usage:
  python3 wake_spotify_cast.py --list
  python3 wake_spotify_cast.py "Salon"
  python3 wake_spotify_cast.py "Salon" --token ACCESS --expires 3600
  python3 wake_spotify_cast.py --status "Salon" [--host 192.168.0.10]
  python3 wake_spotify_cast.py --control "Salon" pause [--host ...]
  python3 wake_spotify_cast.py --control "Salon" volume 55 [--host ...]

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
    port = 8009
    if info is not None:
        name = getattr(info, "friendly_name", None) or ""
        host = getattr(info, "host", None) or ""
        model = getattr(info, "model_name", None) or ""
        cast_type = str(getattr(info, "cast_type", "") or "")
        u = getattr(info, "uuid", None)
        uuid = str(u) if u is not None else ""
        port = int(getattr(info, "port", None) or 8009)
    if not name:
        name = c.name or ""
    return {
        "name": name,
        "host": host,
        "uuid": uuid,
        "model": model,
        "castType": cast_type,
        "port": port,
    }


def _connect_host(
    host: str,
    name: str = "",
    port: int = 8009,
    uuid: str | None = None,
    model: str | None = None,
):
    """Connexion directe (rapide) si on connaît déjà l'IP du Nest."""
    import pychromecast

    cast = pychromecast.get_chromecast_from_host(
        (
            host,
            int(port or 8009),
            uuid or None,
            model or None,
            name or None,
        )
    )
    cast.wait(timeout=10)
    return cast


def _resolve_cast(
    name: str,
    host: str | None = None,
    port: int = 8009,
    uuid: str | None = None,
    model: str | None = None,
):
    """Retourne (cast, browser_stop_fn_or_None, info_dict)."""
    if host:
        try:
            cast = _connect_host(
                host, name=name, port=port, uuid=uuid, model=model
            )
            info = _cast_info(cast)
            if not info.get("host"):
                info["host"] = host
            return cast, None, info
        except Exception:
            pass

    casts, browser, stop_discovery = _discover(timeout=10.0)

    def _stop():
        try:
            stop_discovery(browser)
        except Exception:
            pass

    matches = _match(casts, name)
    if not matches:
        names = sorted(
            {(c.name or "").strip() for c in casts if (c.name or "").strip()}
        )
        _stop()
        raise LookupError(f"NOT_FOUND:{name}|{','.join(names)}")
    cast = matches[0]
    cast.wait(timeout=12)
    return cast, _stop, _cast_info(cast)


def _snap_score(snap: dict) -> int:
    """Priorise une enceinte qui joue vraiment."""
    score = 0
    if snap.get("playing"):
        score += 100
    if snap.get("hasMedia"):
        score += 40
    if (snap.get("title") or "").strip():
        score += 20
    app_id = (snap.get("appId") or "").upper()
    if app_id == APP_SPOTIFY:
        score += 30
    return score


def _find_playing_cast(preferred_name: str | None = None):
    """
    Trouve une enceinte Cast avec média actif.
    Préfère [preferred_name] s'il joue, sinon n'importe laquelle qui joue.
    """
    casts, browser, stop_discovery = _discover(timeout=10.0)

    def _stop():
        try:
            stop_discovery(browser)
        except Exception:
            pass

    try:
        preferred = []
        others = []
        want = (preferred_name or "").casefold().strip()
        for c in casts:
            try:
                c.wait(timeout=8)
            except Exception:
                continue
            info = _cast_info(c)
            snap = _media_snapshot(c)
            # Spotify app ouverte sans metadata MediaController → quand même utile
            app_id = (snap.get("appId") or getattr(c, "app_id", None) or "")
            status_text = ""
            try:
                st = getattr(c, "status", None)
                status_text = str(getattr(st, "status_text", "") or "")
            except Exception:
                pass
            if app_id == APP_SPOTIFY and not snap.get("hasMedia"):
                # status_text ex. "Enviando contenido: TITRE" / "Sending…"
                # Sans indice de contenu → Nest idle, ne pas fake « playing ».
                low = status_text.casefold()
                title_guess = None
                if ":" in status_text:
                    title_guess = status_text.split(":", 1)[1].strip() or None
                transferring = any(
                    k in low
                    for k in (
                        "enviando",
                        "sending",
                        "contenu",
                        "content",
                        "casting",
                        "lecture",
                        "playing",
                    )
                )
                if title_guess or transferring:
                    snap = {
                        **snap,
                        "hasMedia": True,
                        "playing": True,
                        "title": snap.get("title") or title_guess,
                        "appId": APP_SPOTIFY,
                        "app": snap.get("app") or "Spotify",
                    }
            item = (c, info, snap)
            n = (info.get("name") or "").casefold()
            if want and (n == want or want in n or n in want):
                preferred.append(item)
            else:
                others.append(item)

        candidates = preferred + others
        best = None
        best_score = 0
        for item in candidates:
            sc = _snap_score(item[2])
            # À score égal, préfère le Nest configuré.
            bonus = 1 if preferred and item in preferred else 0
            if sc + bonus > best_score:
                best = item
                best_score = sc + bonus

        # Exige une vraie lecture (pas juste app Spotify ouverte / idle).
        if best is None or not best[2].get("playing") or _snap_score(best[2]) < 100:
            _stop()
            raise LookupError("NO_PLAYING")

        return best[0], _stop, best[1], best[2]
    except Exception:
        _stop()
        raise


def _media_snapshot(cast) -> dict:
    mc = cast.media_controller
    try:
        mc.update_status()
        # Laisse un court délai pour la réponse status.
        time.sleep(0.35)
    except Exception:
        pass
    st = getattr(mc, "status", None)
    playing = False
    title = None
    artist = None
    album = None
    art = None
    progress_ms = None
    duration_ms = None
    player_state = ""
    if st is not None:
        player_state = str(getattr(st, "player_state", "") or "")
        playing = player_state.upper() in ("PLAYING", "BUFFERING")
        title = getattr(st, "title", None) or None
        artist = getattr(st, "artist", None) or getattr(st, "subtitle", None) or None
        album = getattr(st, "album_name", None) or None
        images = getattr(st, "images", None) or []
        if images:
            first = images[0]
            art = getattr(first, "url", None) or (first if isinstance(first, str) else None)
        cur = getattr(st, "current_time", None)
        if cur is not None:
            try:
                progress_ms = int(float(cur) * 1000)
            except Exception:
                pass
        dur = getattr(st, "duration", None)
        if dur is not None:
            try:
                duration_ms = int(float(dur) * 1000)
            except Exception:
                pass
    vol = None
    try:
        vs = getattr(cast, "status", None)
        if vs is not None and getattr(vs, "volume_level", None) is not None:
            vol = float(vs.volume_level)
    except Exception:
        pass
    app_id = getattr(cast, "app_id", None) or ""
    app_name = getattr(cast, "app_display_name", None) or ""
    status_text = ""
    try:
        vs = getattr(cast, "status", None)
        if vs is not None:
            status_text = str(getattr(vs, "status_text", "") or "")
    except Exception:
        pass
    if not title and status_text and ":" in status_text:
        # ex. "Enviando contenido: TITRE" / "Casting: TITRE"
        maybe = status_text.split(":", 1)[1].strip()
        if maybe and maybe.casefold() not in ("default media receiver", "spotify"):
            title = maybe
    # Idle / écran d'accueil : pas de média utile.
    state_u = player_state.upper()
    has_media = bool(
        (title and str(title).strip())
        or state_u in ("PLAYING", "PAUSED", "BUFFERING")
        or app_id == APP_SPOTIFY
    )
    if app_id == APP_SPOTIFY:
        if state_u == "PAUSED":
            playing = False
        elif state_u in ("PLAYING", "BUFFERING"):
            playing = True
        elif title or (status_text and ":" in status_text):
            # Spotify Cast actif sans player_state fiable.
            playing = True
    return {
        "playing": bool(playing),
        "hasMedia": has_media,
        "title": title,
        "artist": artist,
        "album": album,
        "albumArtUrl": art,
        "progressMs": progress_ms,
        "durationMs": duration_ms,
        "volume": vol,
        "playerState": player_state,
        "appId": app_id,
        "app": app_name,
        "statusText": status_text,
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


def cmd_wake(
    name_arg: str,
    token: str | None,
    expires: int,
    host: str | None = None,
) -> int:
    stop = None
    try:
        try:
            cast, stop, info = _resolve_cast(name_arg, host=host)
        except ImportError:
            _emit({"ok": False, "error": "INSTALL pychromecast"})
            return 2
        except LookupError as e:
            msg = str(e)
            avail = []
            if "|" in msg:
                _, rest = msg.split("|", 1)
                avail = [x for x in rest.split(",") if x]
            _emit(
                {
                    "ok": False,
                    "error": msg.split("|", 1)[0],
                    "available": avail,
                }
            )
            return 1
        except Exception as e:
            _emit({"ok": False, "error": f"DISCOVERY:{e}"})
            return 1

        friendly = info.get("name") or name_arg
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

        out = {"ok": True, "name": friendly, "host": info.get("host") or ""}
        if spotify_device_id:
            out["spotifyDeviceId"] = spotify_device_id
        if auth_error:
            out["authWarning"] = auth_error
        _emit(out)
        return 0
    finally:
        if stop:
            stop()


def cmd_status(
    name_arg: str,
    host: str | None = None,
    uuid: str | None = None,
) -> int:
    stop = None
    try:
        # Host connu (dernier Nest actif) → rapide
        if host:
            try:
                cast, stop, info = _resolve_cast(
                    name_arg or "Salon", host=host, uuid=uuid
                )
                snap = _media_snapshot(cast)
                # Un Nest avec app Spotify ouverte mais idle (score ~30)
                # ne doit PAS court-circuiter le scan des autres enceintes.
                if _snap_score(snap) >= 100 or (
                    snap.get("playing") and (snap.get("hasMedia") or snap.get("title"))
                ):
                    _emit(
                        {
                            "ok": True,
                            "name": info.get("name") or name_arg,
                            "host": info.get("host") or host,
                            "uuid": info.get("uuid") or uuid or "",
                            **snap,
                        }
                    )
                    return 0
            except Exception:
                if stop:
                    stop()
                    stop = None

        # Sinon : scan toutes les enceintes, prends celle qui joue
        # (ex. « Chambre Benjamin » alors que le Nest configuré est « Salon »)
        try:
            cast, stop, info, snap = _find_playing_cast(name_arg)
        except ImportError:
            _emit({"ok": False, "error": "INSTALL pychromecast"})
            return 2
        except LookupError as e:
            _emit({"ok": True, "name": name_arg, "host": "", "playing": False, "hasMedia": False})
            return 0
        except Exception as e:
            _emit({"ok": False, "error": f"DISCOVERY:{e}"})
            return 1

        _emit(
            {
                "ok": True,
                "name": info.get("name") or name_arg,
                "host": info.get("host") or "",
                "uuid": info.get("uuid") or "",
                **snap,
            }
        )
        return 0
    finally:
        if stop:
            stop()


def cmd_control(
    name_arg: str,
    action: str,
    value: float | None = None,
    host: str | None = None,
    uuid: str | None = None,
) -> int:
    stop = None
    try:
        try:
            if host:
                cast, stop, info = _resolve_cast(
                    name_arg, host=host, uuid=uuid
                )
            else:
                cast, stop, info, _snap = _find_playing_cast(name_arg)
        except ImportError:
            _emit({"ok": False, "error": "INSTALL pychromecast"})
            return 2
        except LookupError as e:
            msg = str(e).split("|", 1)[0]
            _emit({"ok": False, "error": msg})
            return 1
        except Exception as e:
            _emit({"ok": False, "error": f"DISCOVERY:{e}"})
            return 1

        act = (action or "").strip().lower()
        mc = cast.media_controller
        try:
            if act in ("play", "resume"):
                mc.play()
            elif act == "pause":
                mc.pause()
            elif act in ("play_pause", "toggle"):
                st = getattr(mc, "status", None)
                state = str(getattr(st, "player_state", "") or "").upper()
                if state == "PLAYING":
                    mc.pause()
                else:
                    mc.play()
            elif act in ("next", "skip"):
                mc.queue_next()
            elif act in ("previous", "prev"):
                mc.queue_prev()
            elif act == "stop":
                try:
                    mc.stop()
                except Exception:
                    mc.pause()
            elif act == "volume":
                if value is None:
                    raise ValueError("volume percent manquant")
                # value = 0..100
                lvl = max(0.0, min(1.0, float(value) / 100.0))
                cast.set_volume(lvl)
            else:
                _emit({"ok": False, "error": f"UNKNOWN_ACTION:{act}"})
                return 1
        except Exception as e:
            _emit({"ok": False, "error": f"CONTROL:{e}"})
            return 1

        time.sleep(0.25)
        snap = _media_snapshot(cast)
        _emit(
            {
                "ok": True,
                "name": info.get("name") or name_arg,
                "host": info.get("host") or host or "",
                "uuid": info.get("uuid") or uuid or "",
                "action": act,
                **snap,
            }
        )
        return 0
    finally:
        if stop:
            stop()


def _parse_args(argv: list[str]):
    args = list(argv)
    token = None
    expires = 3600
    host = None
    uuid = None
    name = "Salon"
    mode = "wake"
    control_action = None
    control_value = None

    if args and args[0] in ("--list", "-l", "list"):
        return {
            "mode": "list",
            "name": None,
            "token": None,
            "expires": expires,
            "host": None,
            "uuid": None,
            "action": None,
            "value": None,
        }

    cleaned = []
    i = 0
    while i < len(args):
        a = args[i]
        if a in ("--status", "status"):
            mode = "status"
            i += 1
            continue
        if a in ("--control", "control"):
            mode = "control"
            i += 1
            if i < len(args) and not args[i].startswith("--"):
                # Optional: --control pause Name  OR --control Name pause
                # Prefer action keywords first.
                nxt = args[i].strip().lower()
                if nxt in (
                    "play",
                    "pause",
                    "play_pause",
                    "toggle",
                    "next",
                    "previous",
                    "prev",
                    "skip",
                    "stop",
                    "resume",
                    "volume",
                ):
                    control_action = nxt
                    i += 1
                    if control_action == "volume" and i < len(args):
                        try:
                            control_value = float(args[i])
                            i += 1
                        except Exception:
                            pass
                else:
                    cleaned.append(args[i])
                    i += 1
            continue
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
        if a == "--host" and i + 1 < len(args):
            host = args[i + 1].strip()
            i += 2
            continue
        if a.startswith("--host="):
            host = a.split("=", 1)[1].strip()
            i += 1
            continue
        if a == "--uuid" and i + 1 < len(args):
            uuid = args[i + 1].strip()
            i += 2
            continue
        if a.startswith("--uuid="):
            uuid = a.split("=", 1)[1].strip()
            i += 1
            continue
        cleaned.append(a)
        i += 1

    # control: name + action remaining
    if mode == "control":
        rest = list(cleaned)
        # Formes : Name pause | pause | Name volume 40
        if control_action is None and rest:
            # If first token is action
            if rest[0].strip().lower() in (
                "play",
                "pause",
                "play_pause",
                "toggle",
                "next",
                "previous",
                "prev",
                "skip",
                "stop",
                "resume",
                "volume",
            ):
                control_action = rest.pop(0).strip().lower()
                if control_action == "volume" and rest:
                    try:
                        control_value = float(rest.pop(0))
                    except Exception:
                        pass
            elif len(rest) >= 2:
                name = rest.pop(0).strip() or name
                control_action = rest.pop(0).strip().lower()
                if control_action == "volume" and rest:
                    try:
                        control_value = float(rest.pop(0))
                    except Exception:
                        pass
            else:
                name = rest[0].strip() or name
        elif rest:
            name = rest[0].strip() or name
    elif cleaned:
        name = cleaned[0].strip() or name

    return {
        "mode": mode,
        "name": name,
        "token": token,
        "expires": expires,
        "host": host,
        "uuid": uuid,
        "action": control_action,
        "value": control_value,
    }


def main() -> int:
    opts = _parse_args(sys.argv[1:])
    mode = opts["mode"]
    if mode == "list":
        return cmd_list()
    if mode == "status":
        return cmd_status(
            opts["name"] or "Salon",
            host=opts["host"],
            uuid=opts.get("uuid"),
        )
    if mode == "control":
        if not opts["action"]:
            _emit({"ok": False, "error": "ACTION_REQUIRED"})
            return 1
        return cmd_control(
            opts["name"] or "Salon",
            opts["action"],
            value=opts["value"],
            host=opts["host"],
            uuid=opts.get("uuid"),
        )
    return cmd_wake(
        opts["name"] or "Salon",
        opts["token"],
        opts["expires"],
        host=opts["host"],
    )


if __name__ == "__main__":
    raise SystemExit(main())
