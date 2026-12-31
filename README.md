# Salon

### Tableau mural intelligent pour Raspberry Pi 5

![Flutter](https://img.shields.io/badge/Flutter-3.47-02569B?logo=flutter&logoColor=white)
![Raspberry Pi](https://img.shields.io/badge/Raspberry%20Pi-5-C51A4A?logo=raspberrypi&logoColor=white)
![Version](https://img.shields.io/badge/Version-0.4.62-0A7A3E)
![Licence](https://img.shields.io/badge/Licence-MIT-green)

**Salon**, c’est un tableau tactile mural : heure, météo, agenda, lumières, musique Nest, sports, Nala, services maison, et veille photo.  
Pilotage depuis le **mur**, le **téléphone**, ou le **navigateur**.

Dépôt public : [github.com/Benjamin4567/salon](https://github.com/Benjamin4567/salon)

Version actuelle du dépôt : **0.4.62** (mural Pi aligné).

---

## Fonctionnalités

| Zone | Ce que ça fait |
|------|----------------|
| **Accueil** | Horloge, météo (4 j), agenda, lumières, musique, prochains matchs LS / Fribourg, carte Roomba |
| **Pages** | Accueil, Agenda, Météo, Musique, Sports, Nala, Annonces, Services, Imprimante 3D, Veille |
| **Maison** | Long-clic lumière → commander les appareils Smart Life |
| **Sports** | LS (Super League), Fribourg (NL / CHL), ski alpin, Nati en direct, ticker live, overlays GOAL |
| **Nala** | Planning repas (eau / croquettes / pâtée) + rappels 8h / 18h |
| **Services** | Moniteur LAN, Canon, Synology SRM, Roomba |
| **Imprimante 3D** | Prusa MK4 via Home Assistant : état, températures, progression, commandes avec confirmation |
| **Veille** | Horloge / météo / agenda / matchs ; menus fermés ; réveil → accueil |
| **Sonnette** | Overlay aperçu live (test portail, Reolink ensuite) |
| **Agenda** | Fiche événement avec itinéraire routier, carte déplaçable et zoomable |
| **Portail web** | Réglages AD, photos, chauffage, explorateur, tests live |
| **Intégrations** | Tuya, Spotify → Nest (HA + Cast), iCal, Home Assistant, ntfy, Zigbee |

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
│  (portail AD)   │                └──────────────────────────┘
└─────────────────┘
```

| Dossier | Rôle |
|---------|------|
| `lib/` | Application Flutter (mur) |
| `assets/` | Fonts, wallpaper, portail HTML |
| `pi/` | Scripts système (Wi‑Fi, Tuya, HA, Zigbee, PDF…) |
| `scripts/` | Build & déploiement depuis Windows |
| `docs/` | Documentation détaillée |
| `image/` | Build image SD complète (pi-gen) |

---

## Prérequis

- **Raspberry Pi 5** + écran DSI (ex. Waveshare 10.1")
- **PC Windows** avec Flutter **3.47.x** (voir `.flutter-version`), OpenSSH, PowerShell
- Même réseau Wi‑Fi pour le Pi, le PC et le téléphone
- Compte **Active Directory** du groupe `salon` pour le portail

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

Sur le Pi :

```bash
# LDAP / portail : /etc/salon/ldap.env
# Token HA Nest : /etc/salon/ha.env
```

### 3. Déployer l’app murale

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\push-pi.ps1 <ip-ou-hostname-du-pi> -Force
```

Portail : `http://<ton-pi>:8080` (login Active Directory)

---

## Documentation

| Doc | Contenu |
|-----|---------|
| [docs/SETUP.md](docs/SETUP.md) | Installation complète (Pi, Flutter) |
| [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) | Architecture technique |
| [docs/PORTAIL.md](docs/PORTAIL.md) | Guide du portail web |
| [docs/HOME-ASSISTANT.md](docs/HOME-ASSISTANT.md) | HA Docker, Roomba, Nest, Canon / SRM, Prusa MK4 |
| [SECURITY.md](SECURITY.md) | Secrets & bonnes pratiques |
| [FLASH.md](FLASH.md) | Image SD complète (pi-gen) |

---

## Identifiants

Le portail se connecte via **Active Directory** (`sora.local`, groupe `salon`).  
Les secrets (SSH, tokens, Wi‑Fi, Spotify) restent **hors git**.

---

## Licence

Projet personnel / éducatif. Voir le dépôt pour l’usage. Contributions bienvenues (issues / PR).

---

## Auteur

[Benjamin4567](https://github.com/Benjamin4567) — Suisse

Projet réalisé **avec l’aide de l’IA** (Cursor).
