# Portail web

Adresse : `http://<ip-du-pi>:8080`

## Connexion

**Active Directory uniquement** (domaine `sora.local`) :

- Il faut être membre du groupe AD **`salon`**
- Membre de **Domain Admins** → admin portail (peut modifier)
- Autre membre de `salon` → **lecture seule**

Groupe créé sur le DS216 (Directory Server) :
`CN=salon,CN=Users,DC=sora,DC=local`

Config Pi : `/etc/salon/ldap.env` + script `/opt/salon/ldap_auth.py`

## Apparence

Header rouge, navigation horizontale, cartes claires — aligné sur Scan to mail.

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
| **Services** | Moniteur LAN |
| **Fond d’écran** | Galerie photos |
| **Écran & lieu** | GPS météo, luminosité, blackout |
| **Affichage** | Blocs visibles + veille |
| **Mise à jour** | Upload `salon-update.zip` |
| **Explorateur** | Disque Pi |

Les réglages s’**enregistrent automatiquement** (admins uniquement).
