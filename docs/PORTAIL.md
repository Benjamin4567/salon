# Portail web

Adresse : `http://<ip-du-pi>:8080`

## Connexion

- **Active Directory** (recommandé) : compte du domaine `sora.local` (ex. `benjamin`).
  - membre de **Domain Admins** → admin portail (peut modifier)
  - sinon → **lecture seule**
- **Compte local** unique (`security.enc`) : mot de passe + MFA (secours / setup)

Le Pi est joint au domaine (SSSD). La vérif passe par LDAPS (`/opt/salon/ldap_auth.py`, config `/etc/salon/ldap.env`).

## Apparence

Header rouge, navigation horizontale, cartes claires — aligné sur le portail Scan to mail.

## Sections

| Onglet | Utilité |
|--------|---------|
| **Live** | État du tableau en temps réel |
| **Wi‑Fi** | Connexion réseau |
| **Calendriers** | URLs iCal |
| **Spotify / Nest** | OAuth + enceinte |
| **Lumières Tuya** | Cloud + clés LAN |
| **Appareils** | Mapping écran / capteurs |
| **Annonces** | Presets Nest |
| **Services** | Moniteur LAN (Scan to mail, etc.) |
| **Fond d’écran** | Galerie photos |
| **Écran & lieu** | GPS météo, luminosité, blackout |
| **Affichage** | Blocs visibles + veille |
| **Sécurité** | Mot de passe / MFA |
| **Mise à jour** | Upload `salon-update.zip` |
| **Explorateur** | Disque Pi |

Les réglages s’**enregistrent automatiquement**.

Sur le **mur** : long-clic sur une lumière → popup **Maison**. Roomba / notifs : [HOME-ASSISTANT.md](HOME-ASSISTANT.md).
