# Architecture

## Vue d’ensemble

Salon est une app **Flutter** qui tourne en kiosque sur le Pi via **flutter-pi** (pas d’Android Embedded). Un petit serveur HTTP intégré (`AdminServer`) expose :

- **:8080** — portail HTML / API derrière nginx (page `/login` + MFA)
- **:18080** — même API en local (Home Assistant, scripts) sans 401

À côté : **Home Assistant** Docker (`:8123`) pour Roomba et automations maison.

## Couches principales (`lib/`)

| Module | Rôle |
|--------|------|
| `screens/dashboard_screen.dart` | Tableau + idle → veille ; réveil → **accueil** ; menus fermés en veille |
| `screens/rest_classic_screen.dart` | Veille (horloge, météo, agenda, musique) |
| `services/home_service.dart` | Lumières Tuya LAN |
| `services/nest_music_service.dart` | Spotify Connect + Nest Cast |
| `services/calendar_service.dart` | Agendas iCal |
| `services/admin_server.dart` | HTTP API + portail |
| `services/salon_notify.dart` | Modèle notifications murales |
| `services/roomba_status.dart` / `roomba_cache.dart` | État aspirateur + cache disque |
| `services/ntfy_inbox_service.dart` | Écoute ntfy (optionnel) |
| `widgets/roomba_strip.dart` | Carte accueil (entre LS et Fribourg) |
| `widgets/roomba_detail_sheet.dart` | Fiche détail paysage |
| `widgets/house_control_sheet.dart` | Long-clic lumière → popup tous appareils |
| `widgets/notify_overlay.dart` | Bandeau notif 10 s |
| `services/hockey_service.dart` / `ls_match_service.dart` / `alpine_ski_service.dart` | Sports (LS, Fribourg, ski alpin) |

## Accueil (layout)

```text
[ musique ]
[ lumières ]     [ agenda … ]
[ météo 4 j ]
────────────────────────────────
[ Lausanne ] [ Roomba ] [ Fribourg ]
```

- Long-clic tuile lumière → popup **Maison** (Smart Life + appareils écran).
- Météo : **4 prochains jours** seulement.
- Veille : dialogues / menu système **fermés** ; au réveil → page **accueil**.

## Données persistantes (Pi)

| Chemin | Contenu |
|--------|---------|
| `/var/lib/salon/config.enc` | Config chiffrée |
| `/var/lib/salon/photos/` | Photos / fonds |
| `/var/lib/salon/reports/` | PDF chauffage |
| `/var/lib/salon/roomba_status.json` | Dernier statut Roomba |
| `/opt/salon/` | Bundle flutter-pi + `ha_roomba_sync.py` |
| `/var/lib/homeassistant/` | Config HA + `ha_roomba_sync.py` |

## Déploiement

1. `scripts/build-pi.ps1` → `flutter build bundle` → `dist/salon` (~1–2 min)
2. `scripts/push-pi.ps1` → SCP + `apply.sh` + restart `salon` (+ health check)

Sans changement de sources, le build est sauté (sauf `-Force`).  
Le pin Flutter (`.flutter-version`) doit correspondre à l’engine flutter-pi du Pi.

Voir aussi [HOME-ASSISTANT.md](HOME-ASSISTANT.md).
