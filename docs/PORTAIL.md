# Portail web

Adresse : `http://<ip-du-pi>:8080`

## Connexion

Identifiants définis par `SALON_ADMIN_USER` / `SALON_ADMIN_PASS` sur le Pi
(systemd drop-in recommandé).

## Sections

| Onglet | Utilité |
|--------|---------|
| **Live** | État du tableau en temps réel |
| **Wi‑Fi** | Connexion réseau |
| **Brief matin** | Adresses, horaires, plan semaine |
| **Calendriers** | URLs iCal |
| **Spotify / Nest** | OAuth + nom de l’enceinte |
| **Lumières Tuya** | Cloud + clés LAN (Smart Life → « Ajouter à l’écran ») |
| **Appareils** | Mapping écran / capteurs |
| **Écran & lieu** | GPS météo, luminosité, blackout |
| **Affichage** | Blocs visibles + mode veille + neige |

Sur le **mur** (pas le portail) : long-clic sur une lumière → popup **Maison** pour commander tous les appareils Smart Life avec clé locale. Roomba / notifs : [HOME-ASSISTANT.md](HOME-ASSISTANT.md).
| **Photos** | Fonds / bibliothèque |
| **Chauffage** | Courbe 24 h + PDF 7 j |
| **Mise à jour** | Upload `salon-update.zip` (**salon uniquement**, pas chambre) |
| **Explorateur** | Parcourir le disque, upload, stockage |

Les réglages s’**enregistrent automatiquement**.
