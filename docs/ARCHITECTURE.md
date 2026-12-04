# Architecture

## Vue d’ensemble

Salon est une app **Flutter** qui tourne en kiosque sur le Pi via **flutter-pi** (pas d’Android Embedded). Un petit serveur HTTP intégré (`AdminServer`, port **8080**) expose :

- l'API de statut / contrôle
- le portail HTML de réglages
- upload photos, fichiers, rapports chauffage

## Couches principales (`lib/`)

| Module | Rôle |
|--------|------|
| `screens/dashboard_screen.dart` | Tableau principal + idle → veille |
| `screens/rest_classic_screen.dart` | Veille classique (horloge, météo, agenda, musique) |
| `services/home_service.dart` | Lumières Tuya, température |
| `services/nest_music_service.dart` | Spotify Connect + détection Cast (tout Nest) |
| `services/calendar_service.dart` | Agendas iCal + messages d’erreur FR |
| `services/admin_server.dart` | HTTP API + portail |
| `services/climate_history_store.dart` | Historique temp. (disque) |
| `services/heating_report_service.dart` | Synthèse + PDF (matplotlib si dispo) |
| `services/hockey_service.dart` / `ls_match_service.dart` | Sports |
| `widgets/*` | UI verre / panneaux |

## Données persistantes (Pi)

| Chemin | Contenu |
|--------|---------|
| `/var/lib/salon/config.enc` | Config chiffrée |
| `/var/lib/salon/photos/` | Photos / fonds |
| `/var/lib/salon/reports/` | PDF chauffage |
| `/opt/salon/` | Bundle flutter-pi + scripts |

## Déploiement

1. `scripts/build-pi.ps1` → `flutter build bundle` → `dist/salon`
2. `scripts/push-pi.ps1` → SCP + restart service `salon`

Le pin Flutter (`.flutter-version`) doit correspondre à l’engine flutter-pi du Pi.
