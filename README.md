# Salon

### Tableau mural intelligent pour Raspberry Pi 5

![Flutter](https://img.shields.io/badge/Flutter-3.47-02569B?logo=flutter&logoColor=white)
![Raspberry Pi](https://img.shields.io/badge/Raspberry%20Pi-5-C51A4A?logo=raspberrypi&logoColor=white)
![Android](https://img.shields.io/badge/Android-Remote-3DDC84?logo=android&logoColor=white)
![Licence](https://img.shields.io/badge/Licence-MIT-green)

**Salon**, c’est un tableau tactile mural : heure, météo, agenda, température, lumières, musique Nest, et veille photo façon Frameo.  
Pilotage depuis le **mur**, le **téléphone**, ou le **navigateur**.

---

## Fonctionnalités

| Zone | Ce que ça fait |
|------|----------------|
| **Dashboard** | Horloge, météo, agenda, climat salon, scènes (soir / dodo / fête), musique |
| **Veille Frameo** | Diaporama photos, swipe manuel, zoom, tap → retour au tableau, auto-reprise |
| **Portail web** | Réglages complets, photos, chauffage (courbe 24 h), explorateur de fichiers |
| **App Android** | Contrôle distant, multi-upload photos, partage depuis la galerie, courbe chauffage |
| **Chauffage** | Historique température, graphique live, PDF hebdomadaire |
| **Intégrations** | Wi‑Fi, Tuya / Smart Life, Spotify → Nest, iCal, brief matin, n8n optionnel |

---

## Aperçu de l’architecture

```text
┌─────────────────┐     Wi‑Fi      ┌──────────────────────────┐
│  Android Remote │ ◄────────────► │  Raspberry Pi 5          │
│  (téléphone)    │   HTTP :8080   │  Flutter-pi + admin      │
└─────────────────┘                │  ┌────────────────────┐  │
                                   │  │ Écran tactile 10"  │  │
┌─────────────────┐                │  └────────────────────┘  │
│  Navigateur     │ ◄────────────► │  Photos, config, histo   │
│  (portail)      │                └──────────────────────────┘
└─────────────────┘
```

| Dossier | Rôle |
|---------|------|
| `lib/` | Application Flutter (mur) |
| `android-remote/` | Application Android |
| `assets/` | Fonts, wallpaper, portail HTML |
| `pi/` | Scripts système (Wi‑Fi, Tuya, PDF, n8n…) |
| `scripts/` | Build & déploiement depuis Windows |
| `docs/` | Documentation détaillée |
| `n8n/` | Automation brief matin (optionnel) |
| `image/` | Build image SD complète (pi-gen) |

---

## Prérequis

- **Raspberry Pi 5** + écran DSI (ex. Waveshare 10.1")
- **PC Windows** avec Flutter **3.47.x** (voir `.flutter-version`), OpenSSH, PowerShell
- **Android Studio** (pour l’app téléphone)
- Même réseau Wi‑Fi pour le Pi, le PC et le téléphone

---

## Démarrage rapide

### 1. Cloner

```bash
git clone https://github.com/Benjamin4567/salon.git
cd salon
```

### 2. Secrets locaux (ne jamais committer)

```powershell
copy scripts\ssh-askpass.cmd.example scripts\ssh-askpass.cmd
# Édite le fichier avec le mot de passe SSH du Pi
```

Sur le Pi (recommandé) :

```bash
export SALON_ADMIN_USER=admin
export SALON_ADMIN_PASS=ton_mot_de_passe
export SALON_SUDO_PASS=ton_mot_de_passe_sudo
```

### 3. Déployer l’app murale

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\push-pi.ps1 <ip-ou-hostname-du-pi> -Force
```

Portail : `http://<ton-pi>:8080`

### 4. App Android

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\push-remote-apk.ps1 <ip-ou-hostname-du-pi>
```

Puis ouvre **Salon Remote** sur le téléphone (MAJ OTA) ou compile avec Android Studio (`android-remote/`).

---

## Documentation

| Doc | Contenu |
|-----|---------|
| [docs/SETUP.md](docs/SETUP.md) | Installation complète (Pi, Flutter, Android) |
| [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) | Architecture technique |
| [docs/PORTAIL.md](docs/PORTAIL.md) | Guide du portail web |
| [docs/ANDROID.md](docs/ANDROID.md) | App téléphone |
| [SECURITY.md](SECURITY.md) | Secrets & bonnes pratiques |
| [FLASH.md](FLASH.md) | Image SD complète (pi-gen) |
| [docs/n8n-morning-brief.md](docs/n8n-morning-brief.md) | Brief matin via n8n |

---

## Identifiants

Par défaut dans le code : placeholders `admin` / `changeme`.  
**Remplace-les** via les variables d’environnement ci-dessus avant utilisation réelle.

---

## Licence

Projet personnel / éducatif. Voir le dépôt pour l’usage. Contributions bienvenues (issues / PR).

---

## Auteur

[Benjamin4567](https://github.com/Benjamin4567) — Suisse

Projet réalisé **avec l’aide de l’IA** (Cursor).
