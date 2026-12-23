# Sécurité

Le dépôt GitHub est **public** : n’importe qui avec le lien peut le lire.
Il ne doit contenir **aucun** mot de passe réel, token, ni secret de compte.

## Configuration (à faire chez soi, pas dans git)

| Variable / fichier | Rôle |
|--------------------|------|
| `scripts/ssh-askpass.cmd` (local, gitignored) | Mot de passe SSH |
| `/etc/salon/ldap.env` | Auth portail Active Directory |
| `/etc/salon/ha.env` | Token Home Assistant (Nest) |
| `SALON_SUDO_PASS` | Scripts d’install (`sudo`) |
| Config chiffrée `/var/lib/salon/config.enc` | Spotify, Tuya, iCal, Wi‑Fi |

Le portail exige un compte AD du groupe **`salon`**. Les Domain Admins peuvent modifier ; les autres membres sont en lecture seule.

Les valeurs par défaut dans le code sont des **placeholders** à remplacer sur le Pi.
