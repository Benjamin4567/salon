# Architecture

## Vue d’ensemble

Salon est une app **Flutter** qui tourne en kiosque sur le Pi via **flutter-pi** (pas d’Android Embedded). Un petit serveur HTTP intégré (`AdminServer`) expose :

- **:8080** — portail HTML / API derrière nginx (login **Active Directory**)
- **:18080** — même API en local (Home Assistant, scripts) sans 401

À côté : **Home Assistant** Docker (`:8123`) pour Roomba, Nest, Canon, SRM, Prusa MK4 et automations maison. Zigbee2MQTT + Mosquitto tournent aussi en Docker.

Version actuelle : **0.4.61**.

## Couches principales (`lib/`)

| Module | Rôle |
|--------|------|
| `screens/dashboard_screen.dart` | Tableau + pages + idle → veille ; réveil → **accueil** |
| `screens/rest_classic_screen.dart` | Veille (horloge, météo, agenda, musique, matchs) |
| `widgets/dash_pages.dart` | Pages Accueil, Agenda, Météo, Musique, Sports, Nala, Annonces, Services, Imprimante 3D |
| `services/home_service.dart` | Lumières Tuya LAN |
| `services/nest_music_service.dart` | Spotify Connect + Nest (HA d’abord, Cast en secours) |
| `services/calendar_service.dart` | Agendas iCal (année en cours + horizon, sans couper les rendez-vous actuels) |
| `services/travel_service.dart` | Itinéraire routier d’un événement agenda |
| `services/admin_server.dart` | HTTP API + portail |
| `services/ldap_auth_service.dart` | Login portail Active Directory |
| `services/salon_notify.dart` | Modèle notifications murales |
| `services/roomba_status.dart` / `roomba_cache.dart` | État aspirateur + cache disque |
| `services/ha_lan_devices.dart` | Canon + Synology SRM via HA |
| `services/ha_3d_printer.dart` | Prusa MK4 via HA / PrusaLink |
| `services/nala_feed_store.dart` | Planning repas Nala |
| `services/ntfy_inbox_service.dart` | Écoute ntfy (optionnel) |
| `widgets/roomba_strip.dart` | Carte accueil (entre LS et Fribourg) |
| `widgets/roomba_detail_sheet.dart` | Fiche détail paysage |
| `widgets/house_control_sheet.dart` | Long-clic lumière → popup tous appareils |
| `widgets/notify_overlay.dart` | Bandeau notif 10 s |
| `widgets/live_match_ticker.dart` | Popup ticker live LS / Fribourg / Nati |
| `widgets/doorbell_overlay.dart` | Overlay sonnette / aperçu porte |
| `widgets/osm_mini_map.dart` | Mini-carte OSM (fiche événement) |
| `services/hockey_service.dart` / `ls_match_service.dart` / `alpine_ski_service.dart` / `swiss_national_service.dart` / `super_league_service.dart` | Sports |

## Accueil (layout)

```text
[ musique ]
[ lumières ]     [ agenda … ]
[ météo 4 j ]
────────────────────────────────
[ Lausanne ] [ Roomba ] [ Fribourg ]
```

- Menu pages : Accueil, Agenda, Météo, Musique, Sports, Nala, Annonces, Services, Imprimante 3D.
- Long-clic tuile lumière → popup **Maison** (Smart Life + appareils écran).
- Météo accueil : **4 prochains jours**.
- Fiche événement : itinéraire + carte zoomable.
- Veille : dialogues / menu système **fermés** ; au réveil → page **accueil**.
- Sports live : ticker, overlays GOAL / cartons, ski alpin, Nati.

## Données persistantes (Pi)

| Chemin | Contenu |
|--------|---------|
| `/var/lib/salon/config.enc` | Config chiffrée |
| `/var/lib/salon/photos/` | Photos / fonds |
| `/var/lib/salon/reports/` | PDF chauffage |
| `/var/lib/salon/roomba_status.json` | Dernier statut Roomba |
| `/opt/salon/` | Bundle flutter-pi + scripts HA / Cast / Zigbee |
| `/var/lib/homeassistant/` | Config HA + `ha_roomba_sync.py` |
| `/etc/salon/ldap.env` | Auth portail AD |
| `/etc/salon/ha.env` | Token HA pour le Nest |

## Déploiement

1. `scripts/build-pi.ps1` → `flutter build bundle` → `dist/salon` (~1–2 min)
2. `scripts/push-pi.ps1` → SCP + `apply.sh` + restart `salon` (+ health check)

Sans changement de sources, le build est sauté (sauf `-Force`).  
Le pin Flutter (`.flutter-version`) doit correspondre à l’engine flutter-pi du Pi.

Voir aussi [HOME-ASSISTANT.md](HOME-ASSISTANT.md) et [PORTAIL.md](PORTAIL.md).
