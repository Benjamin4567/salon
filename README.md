# Salon

### Tableau mural intelligent pour Raspberry Pi 5

![Flutter](https://img.shields.io/badge/Flutter-3.47-02569B?logo=flutter&logoColor=white)
![Raspberry Pi](https://img.shields.io/badge/Raspberry%20Pi-5-C51A4A?logo=raspberrypi&logoColor=white)
![Licence](https://img.shields.io/badge/Licence-MIT-green)

**Salon**, c’est un tableau tactile mural : heure, météo, agenda, température, lumières, musique Nest, et veille photo façon Frameo.  
Pilotage depuis le **mur**, le **téléphone**, ou le **navigateur**.

---

## Fonctionnalités

| Zone | Ce que ça fait |
|------|----------------|
| **Dashboard** | Horloge, météo (4 j), agenda, lumières, musique, sports, Roomba |
| **Maison** | Long-clic lumière → commander les appareils Smart Life |
| **Roomba** | Statut HA sur l’accueil + fiche détail + notifs (fin, pause, bac, charge…) |
| **Veille** | Horloge / météo / agenda ; menus fermés ; réveil → accueil |
| **Portail web** | Réglages, photos, chauffage, explorateur |
| **Intégrations** | Tuya, Spotify → Nest, iCal, Home Assistant, ntfy |

---

## Aperçu de l’architecture

```text
┌─────────────────┐     Wi‑Fi      ┌──────────────────────────┐
│  Téléphone      │ ◄────────────► │  Raspberry Pi 5          │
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
| `assets/` | Fonts, wallpaper, portail HTML |
| `pi/` | Scripts système (Wi‑Fi, Tuya, PDF…) |
| `scripts/` | Build & déploiement depuis Windows |
| `docs/` | Documentation détaillée |
| `image/` | Build image SD complète (pi-gen) |

---

## Prérequis

- **Raspberry Pi 5** + écran DSI (ex. Waveshare 10.1")
- **PC Windows** avec Flutter **3.47.x** (voir `.flutter-version`), OpenSSH, PowerShell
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

---

## Documentation

| Doc | Contenu |
|-----|---------|
| [docs/SETUP.md](docs/SETUP.md) | Installation complète (Pi, Flutter) |
| [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) | Architecture technique |
| [docs/PORTAIL.md](docs/PORTAIL.md) | Guide du portail web |
| [docs/HOME-ASSISTANT.md](docs/HOME-ASSISTANT.md) | HA Docker, Roomba, notifs mural |
| [SECURITY.md](SECURITY.md) | Secrets & bonnes pratiques |
| [FLASH.md](FLASH.md) | Image SD complète (pi-gen) |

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
