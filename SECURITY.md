# Sécurité

Ce dépôt ne doit contenir **aucun** mot de passe réel, token, ni IP privée.

## Configuration (à faire chez soi, pas dans git)

| Variable / fichier | Rôle |
|--------------------|------|
| `scripts/ssh-askpass.cmd` (local, gitignored) | Mot de passe SSH |
| `SALON_ADMIN_USER` / `SALON_ADMIN_PASS` | Portail web + app |
| `SALON_SUDO_PASS` | Scripts d’install (`sudo`) |
| `SALON_HOTSPOT_PASS` | Hotspot setup Wi‑Fi |

Les valeurs par défaut dans le code (`admin` / `changeme`) sont des **placeholders** à remplacer.
