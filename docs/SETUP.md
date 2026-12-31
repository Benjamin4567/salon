# Installation complète

## 1. Raspberry Pi

1. Installe Raspberry Pi OS (ou utilise l’[image Salon](../FLASH.md)).
2. Active SSH, connecte le Pi au Wi‑Fi.
3. Note l’IP ou configure `salon.local` (mDNS).
4. Crée l’utilisateur système prévu par les scripts (souvent `salon`) ou adapte `SALON_SSH_USER`.

Dossiers utiles sur le Pi (créés au déploiement) :

- `/opt/salon` — bundle Flutter
- `/var/lib/salon` — data (config **chiffrée**, photos, rapports)
- `/etc/salon/master.key` — clé AES-256 (hors backups data)
- `/var/lib/salon/config.enc` — config AES-GCM
- `/etc/salon/ldap.env` — login portail Active Directory
- `/etc/salon/ha.env` — token Home Assistant (Nest)

## 2. PC de développement (Windows)

1. Installe [Flutter](https://docs.flutter.dev/get-started/install/windows) — version alignée sur `.flutter-version`.
2. Vérifie : `flutter doctor`
3. OpenSSH client Windows (Paramètres → Applications → Fonctionnalités optionnelles).
4. Clone ce dépôt.

## 3. Premier déploiement mur

```powershell
copy scripts\ssh-askpass.cmd.example scripts\ssh-askpass.cmd
# mot de passe SSH dedans

$env:SALON_SUDO_PASS = "ton_mdp_sudo"

powershell -ExecutionPolicy Bypass -File .\scripts\push-pi.ps1 192.168.x.x -Force
```

Ouvre `http://192.168.x.x:8080` → login **Active Directory** (groupe `salon`).  
Voir [PORTAIL.md](PORTAIL.md).

## 4. Photos / fond d’écran

- Portail → **Fond d’écran** (galerie + uploads)

## 5. Home Assistant + Roomba + Nest

Sur le même Pi (Docker) : voir [HOME-ASSISTANT.md](HOME-ASSISTANT.md).

- HA `:8123` — Salon local `:18080` pour `POST /api/notify` et `/api/roomba/status`
- Sync Roomba : `pi/ha_roomba_sync.py` + timer `salon-roomba-sync.timer`
- Carte Roomba sur l’accueil (entre LS et Fribourg) ; aussi sur la page **Services**
- Nest hors Spotify Connect : token HA dans `/etc/salon/ha.env` (`media_player.salon`)
- Page **Services** : Canon MF650C + Synology SRM
- Page **Imprimante 3D** : Prusa MK4 (PrusaLink / Home Assistant)

## 6. Chauffage / PDF

Le déploiement peut installer `python3-matplotlib` pour des PDF soignés (`pi/install-heating-report.sh`).
