# Portail web

Adresse : `http://<ip-du-pi>:8080`

## Connexion

Identifiants définis par `SALON_ADMIN_USER` / `SALON_ADMIN_PASS` sur le Pi
(systemd drop-in recommandé). Sans variables d’environnement, le code utilise des
placeholders (`admin` / `changeme`) — à ne pas laisser en prod.

## Sections

| Onglet | Utilité |
|--------|---------|
| **Live** | État du tableau en temps réel |
| **Wi‑Fi** | Connexion réseau / hotspot setup |
| **Brief matin** | Adresses, horaires, plan semaine |
| **Calendriers** | URLs iCal |
| **Spotify / Nest** | OAuth + nom de l’enceinte |
| **Lumières Tuya** | Cloud + clés LAN |
| **Appareils** | Mapping écran / capteurs |
| **Écran & lieu** | GPS météo, luminosité, blackout |
| **Affichage** | Blocs visibles + mode veille |
| **Photos Frameo** | Upload, mode Frameo/classique |
| **Chauffage** | Courbe 24 h (heures + °C) + PDF 7 j |
| **Mise à jour** | Upload `salon-update.zip` |
| **Explorateur** | Parcourir le disque, upload, copier, supprimer, barre de stockage |

Les réglages s’**enregistrent automatiquement**.
