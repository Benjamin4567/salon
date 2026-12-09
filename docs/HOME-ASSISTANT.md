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
    url: "http://127.0.0.1:8080/api/notify"
    method: POST
    username: "…"
    password: "…"
    headers:
      Content-Type: "application/json"
    payload: >
      {"title":"Aspirateur terminé","body":"Le ménage est fini.","icon":"vacuum","seconds":14}
```

(`127.0.0.1` car HA et Salon sont sur la même machine.)

L’annonce Nest Mini Google Home peut rester telle quelle ; le bandeau Pi est un second déclencheur.