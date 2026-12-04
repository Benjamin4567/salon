# Architecture

## Vue d’ensemble

Salon est une app **Flutter** qui tourne en kiosque sur le Pi via **flutter-pi** (pas d’Android Embedded). Un petit serveur HTTP intégré (`AdminServer`, port **8080**) expose :

- l’API de statut / contrôle (app remote)
- le portail HTML de réglages
- upload photos, fichiers, rapports chauffage, OTA APK

## Couches principales (`lib/`)

| Module | Rôle |
|--------|------|
| `screens/dashboard_screen.dart` | Tableau principal + idle → veille |
| `screens/rest_frameo_screen.dart` | Veille photos (swipe, zoom, tap) |
| `screens/rest_classic_screen.dart` | Veille classique |
| `services/home_service.dart` | Lumières, scènes, température |
| `services/admin_server.dart` | HTTP API + portail |
| `services/climate_history_store.dart` | Historique temp. (disque) |
| `services/heating_report_service.dart` | Synthèse + PDF (matplotlib si dispo) |
| `services/photo_library*.dart` | Photos Frameo |
| `widgets/*` | UI verre / panneaux |

## Données persistantes (Pi)

| Chemin | Contenu |
|--------|---------|
| `/var/lib/salon/` | Config JSON, version |
| `/var/lib/salon/photos/` | Images Frameo |
| `/var/lib/salon/reports/` | PDF chauffage |
| `/var/lib/salon/remote/` | APK OTA + `version.json` |

## App Android (`android-remote/`)

- Kotlin + Jetpack Compose
- Auth Basic (mêmes identifiants que le portail)
- Navigation : Écran, Lumières, Musique, Photos, Chauffage, Réglages
- Intent `SEND` / `SEND_MULTIPLE` pour importer des photos

## Déploiement

1. `scripts/build-pi.ps1` → `flutter build bundle` → `dist/salon`
2. `scripts/push-pi.ps1` → SCP + restart service `salon`
3. `scripts/push-remote-apk.ps1` → APK debug vers `/var/lib/salon/remote`

Le pin Flutter (`.flutter-version`) doit correspondre à l’engine flutter-pi du Pi.
