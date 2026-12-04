# Installation complète

## 1. Raspberry Pi

1. Installe Raspberry Pi OS (ou utilise l’[image Salon](../FLASH.md)).
2. Active SSH, connecte le Pi au Wi‑Fi.
3. Note l’IP ou configure `salon.local` (mDNS).
4. Crée l’utilisateur système prévu par les scripts (souvent `salon`) ou adapte `SALON_SSH_USER`.

Dossiers utiles sur le Pi (créés au déploiement) :

- `/opt/salon` — bundle Flutter
- `/var/lib/salon` — data (config **chiffrée**, photos, rapports, APK OTA)
- `/etc/salon/master.key` — clé AES-256 (hors backups data)
- `/var/lib/salon/config.enc` — config AES-GCM
- `/var/lib/salon/security.enc` — hash mdp admin + secret TOTP
- `/opt/AdGuardHome` — AdGuard Home (DNS de secours), UI `:3000`, DNS `:53`

### AdGuard Home (DNS de secours)

Primaire maison : **192.168.0.40** (DS415play). Secours : IP du Pi.

```bash
# depuis le PC, après push-pi (script copié dans /opt/salon) :
ssh salon@192.168.0.17 'echo salon | sudo -S bash /opt/salon/install-adguard.sh'
```

1. Ouvre `http://192.168.0.17:3000` → wizard (admin + upstreams Cloudflare/Quad9).
2. Sur le routeur / DHCP : **DNS1** = `192.168.0.40`, **DNS2** = IP du Pi.
3. Le mural continue de surveiller `.40` ; le Pi utilise `127.0.0.1` pour ne pas dépendre du primaire.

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

Ouvre `http://192.168.x.x:8080` → **setup sécurité** (mdp ≥12 + QR MFA Authenticator) → portail.

Optionnel (migration initiale seulement) : `SALON_ADMIN_USER` / `SALON_ADMIN_PASS` dans `/etc/salon/admin.env` si tu veux pré-hasher un mdp avant le setup MFA.

### Reset MFA / mot de passe

1. Portail → **Sécurité** → réinitialiser MFA (mdp + code actuel), puis `/setup`.
2. Ou SSH : supprimer `/var/lib/salon/security.enc` puis redémarrer `salon` (re-setup).
3. Rotation clé : supprimer `/etc/salon/master.key` **et** `config.enc` / `security.enc` (perte des secrets stockés — à reconfigurer).

## 4. App Android

1. Android Studio → ouvrir le dossier `android-remote/`
2. Ou OTA :

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\push-remote-apk.ps1 192.168.x.x
```

Dans l’app : URL du Pi (`http://…:8080`) + identifiants admin.

## 5. Photos Frameo

- Portail → **Photos Frameo** (glisser-déposer)
- Ou app → onglet **Photos** (multi-sélection)
- Ou **Partager** depuis la galerie Android vers Salon

## 6. Chauffage / PDF

Le déploiement peut installer `python3-matplotlib` pour des PDF soignés (`pi/install-heating-report.sh`).  
Courbe 24 h : portail **Chauffage** ou onglet téléphone.
