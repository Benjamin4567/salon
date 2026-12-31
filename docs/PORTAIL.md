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

Le MFA du portail est celui du **compte AD** (Authenticator). L’onglet **Sécurité** affiche le compte connecté.

## Apparence

Header rouge, navigation horizontale, cartes claires — aligné sur Scan to mail.

## Sections

| Onglet | Utilité |
|--------|---------|
| **Live** | État du tableau + boutons de test (GOAL, ticker, Nati, ski, Nala, sonnette) |
| **Wi‑Fi** | Connexion réseau |
| **Calendriers** | URLs iCal |
| **Spotify / Nest** | OAuth + enceinte |
| **Lumières Tuya** | Cloud + clés LAN |
| **Appareils** | Mapping écran / capteurs |
| **Annonces** | Presets Nest |
| **Services** | Moniteur LAN (URLs sondées par le mural) |
| **Imprimante 3D** | Page mural Prusa MK4 (visibilité dans Affichage) |
| **Fond d’écran** | Galerie photos / uploads |
| **Écran & lieu** | GPS météo, luminosité, blackout |
| **Affichage** | Pages visibles + veille |
| **Ce que fait le Pi** | Résumé mural + détail sports |
| **Sécurité** | Compte AD connecté + MFA du compte |
| **Mise à jour** | Upload `salon-update.zip` |
| **Explorateur** | Disque Pi (admin) |

Les réglages s’**enregistrent automatiquement** (admins uniquement).

## Tests Live utiles

- GOAL LS / GOAL Fribourg
- Carton jaune / rouge / changement / phases de match
- Ticker LS / Ticker Fribourg
- Nati live (foot) / Suisse hockey live
- Ski alpin live
- Notif Nala 8h / 18h
- Simuler sonnette
