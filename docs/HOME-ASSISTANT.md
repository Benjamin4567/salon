# Home Assistant sur le Pi Salon

Tourne **en Docker** à côté de Salon (pas un flash HA OS).

- URL : [http://192.168.0.17:8123](http://192.168.0.17:8123)
- Config persistante : `/var/lib/homeassistant`
- Conteneur : `homeassistant` (`--network=host`, port **8123**)
- Salon reste sur **8080** / **18080**

## Install / maj

Sur le PC (depuis le repo) :

```powershell
$env:SSH_ASKPASS = ".\scripts\ssh-askpass.cmd"
$env:SSH_ASKPASS_REQUIRE = "force"
$env:DISPLAY = "1"
scp -o PreferredAuthentications=password -o PubkeyAuthentication=no .\scripts\install-homeassistant-pi.sh salon@192.168.0.17:/tmp/
ssh -o PreferredAuthentications=password -o PubkeyAuthentication=no salon@192.168.0.17 "echo salon | sudo -S bash /tmp/install-homeassistant-pi.sh"
```

## Aspirateur → bandeau mural

1. Dans HA : créer le compte, ajouter l’intégration du robot (Roborock / Google / etc.).
2. Automation quand le ménage se termine.
3. Action HTTP vers Salon :

```yaml
rest_command:
  salon_notify:
    url: "http://127.0.0.1:18080/api/notify"
    method: POST
    content_type: "application/json"
    payload: '{"title":"{{ title }}","body":"{{ body }}","icon":"{{ icon }}","seconds":{{ seconds }}}'
  salon_roomba_status:
    url: "http://127.0.0.1:18080/api/roomba/status"
    method: POST
    content_type: "application/json"
    payload: >-
      {"battery":{{ battery }},"binFull":{{ bin_full }},"state":"{{ state }}","name":"{{ name }}"}
```

Utiliser le port **18080** (app Salon en local). Le **8080** passe par nginx/AD et renvoie 401.

Notifications murales (`seconds: 10`) pour :

| Événement | Déclencheur |
|-----------|-------------|
| Démarré | `vacuum.salon_roomba` → `cleaning` |
| Terminé | `cleaning` → `docked` / `returning` |
| Pause | → `paused` |
| Arrêté | → `idle` (depuis cleaning/paused/returning) |
| Bloqué / erreur | → `error` / `unavailable` |
| Bac plein | `binary_sensor.salon_roomba_bac_plein` → `on` |
| Batterie faible | `sensor.salon_roomba_batterie` < 20 % |
| En charge | `binary_sensor.salon_roomba_en_charge` → `on` |

Statut permanent sur l’accueil : `shell_command.salon_roomba_sync` (`pi/ha_roomba_sync.py`) lit la DB HA (batterie, bac, charge, missions, activité…) et POST `/api/roomba/status`. Timer systemd `salon-roomba-sync.timer` (1 min) en secours. Clic sur le bandeau → fiche détail + activité.

L’annonce Nest Mini Google Home peut rester telle quelle ; le bandeau Pi est un second déclencheur.