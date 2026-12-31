# Home Assistant sur le Pi Salon

Tourne **en Docker** à côté de Salon (pas un flash HA OS).

| Élément | Valeur |
|---------|--------|
| URL | [http://192.168.0.17:8123](http://192.168.0.17:8123) |
| Config | `/var/lib/homeassistant` |
| Conteneur | `homeassistant` (`--network=host`, port **8123**) |
| Fichiers repo | `pi/homeassistant/configuration.yaml`, `automations.yaml` |
| Salon HTTP local | **18080** (app) — **8080** = nginx → page login MFA |

## Install / maj

```powershell
$env:SSH_ASKPASS = ".\scripts\ssh-askpass.cmd"
$env:SSH_ASKPASS_REQUIRE = "force"
$env:DISPLAY = "1"
scp -o PreferredAuthentications=password -o PubkeyAuthentication=no .\scripts\install-homeassistant-pi.sh salon@192.168.0.17:/tmp/
ssh -o PreferredAuthentications=password -o PubkeyAuthentication=no salon@192.168.0.17 "echo `"$env:SALON_SUDO_PASS`" | sudo -S bash /tmp/install-homeassistant-pi.sh"
```

Après une maj des YAML du repo :

```powershell
scp .\pi\homeassistant\*.yaml .\pi\ha_roomba_sync.py salon@192.168.0.17:/tmp/
ssh salon@192.168.0.17 "echo `"$env:SALON_SUDO_PASS`" | sudo -S cp /tmp/configuration.yaml /tmp/automations.yaml /var/lib/homeassistant/; echo `"$env:SALON_SUDO_PASS`" | sudo -S cp /tmp/ha_roomba_sync.py /var/lib/homeassistant/; echo `"$env:SALON_SUDO_PASS`" | sudo -S docker restart homeassistant"
```

## Roomba (intégration iRobot)

Entités utilisées :

| Entité | Usage |
|--------|--------|
| `vacuum.salon_roomba` | État (cleaning, paused, docked…) |
| `sensor.salon_roomba_batterie` | % batterie |
| `binary_sensor.salon_roomba_bac_plein` | Bac plein (`on`/`off`) |
| `binary_sensor.salon_roomba_en_charge` | En charge |
| Diagnostics missions / cycles / réservoirs | Fiche détail mural |

> Dans l’UI HA française, `off` sur « Bac plein » s’affiche **Désactivé** (= bac pas plein). Sur le mural : **Oui / Non**.

Secrets BLID / password : `/var/lib/homeassistant/secrets.yaml` (+ `roomba-credentials.txt` local Pi).

## Notifications murales

`rest_command.salon_notify` → `POST http://127.0.0.1:18080/api/notify`  
Bandeau **10 s** ; la dernière notif reste consultable dans le **menu système** (swipe haut).

| Événement | Déclencheur HA |
|-----------|----------------|
| Démarré | `vacuum` → `cleaning` |
| Terminé | `cleaning` → `docked` / `returning` |
| Pause | → `paused` |
| Arrêté | → `idle` |
| Bloqué / erreur | → `error` / `unavailable` |
| Bac plein | `bac_plein` → `on` |
| Batterie faible | batterie &lt; 20 % |
| En charge | `en_charge` → `on` |

L’annonce Nest Mini Google Home peut rester ; le bandeau Pi est un second canal.

## Statut accueil + fiche détail

1. **Sync** : `shell_command.salon_roomba_sync` = `python3 /config/ha_roomba_sync.py`  
   - Lit la DB SQLite HA (`home-assistant_v2.db`)  
   - POST `/api/roomba/status` (batterie, bac, charge, missions, activité…)  
   - Cache : `/var/lib/salon/roomba_status.json` (démarrage mural sans trou)
2. **Timer** : `salon-roomba-sync.timer` (chaque minute) + automation HA (changement d’état / 1 min).
3. **UI mural** :
   - Carte **ROOMBA** entre Lausanne-Sport et Fribourg-Gottéron  
   - Même carte aussi en haut de la page **Services**  
   - Clic → fiche **paysage** (contrôles / capteurs / diagnostic à gauche, activité à droite)

Script source : `pi/ha_roomba_sync.py` (copié dans `/config` du conteneur et `/opt/salon`).

## Nest Salon (contrôle mural hors Spotify Connect)

Quand on diffuse vers le Nest **depuis un autre appareil**, Spotify Connect ne voit souvent rien — mais HA expose `media_player.salon`.

| Élément | Valeur |
|---------|--------|
| Entité | `media_player.salon` |
| Script | `/opt/salon/ha_nest_ctl.py` |
| Token | `/etc/salon/ha.env` (+ copie `/var/lib/salon/ha.env`), owner `salon`, mode `600` |

Créer le token : profil HA → Sécurité → jeton longue durée « Salon mural », puis :

```bash
sudo tee /etc/salon/ha.env >/dev/null <<'EOF'
HA_URL=http://127.0.0.1:8123
HA_TOKEN=…
HA_ENTITY=media_player.salon
EOF
sudo cp /etc/salon/ha.env /var/lib/salon/ha.env
sudo chown salon:salon /etc/salon/ha.env /var/lib/salon/ha.env
sudo chmod 600 /etc/salon/ha.env /var/lib/salon/ha.env
```

Le mural **poll** le statut via HA uniquement (pas de Cast périodique : une connexion Cast bippe le Nest). Les commandes utilisent HA d’abord, puis Cast en secours si HA échoue.

## Page Services — Canon + Synology SRM

Script `/opt/salon/ha_lan_devices.py` lit :

| Appareil | Entités |
|----------|---------|
| Canon MF650C | `sensor.canon_mf650c_series` + toners black/cyan/magenta/yellow |
| Synology SRM | WAN, IP externe, débit ↓/↑, uptime |

Affiché en cartes en haut de la page **Services** du mural.

## Page Imprimante 3D — Prusa MK4

Intégration HA **PrusaLink** (`prusa-mk4`). Toutes les entités de l’imprimante sont activées (y compris températures, axes, ventilateurs, MMU).

Script `/opt/salon/ha_3d_printer.py` :
- lit les 25 entités PrusaLink
- réactive une entité si elle redevient désactivée
- enregistre l’aperçu caméra dans `/var/lib/salon/prusa_preview.jpg` quand il est dispo
- envoie pause / reprise / annuler via les boutons HA, toujours après une popup de confirmation

Page mural dédiée, icône d’imprimante 3D (cadre + tête + plateau) dans le rail.

## API Salon utiles

| Méthode | URL | Corps |
|---------|-----|--------|
| `POST` | `/api/notify` | `{ "title", "body?", "icon?", "seconds?": 10 }` |
| `POST` | `/api/roomba/status` | JSON sync (voir script) |

Toujours **:18080** depuis HA (localhost).
