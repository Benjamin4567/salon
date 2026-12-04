# Brief du matin — n8n **sur le Pi**

## Réglages (manuel)

Sur **http://salon.local:8080** → section **Brief matin / trajets** :

- Adresses maison / école / travail
- Heures de début école & travail
- Planning **lun → dim** : École / Travail / Off
- Marge trajet (ex. 10 min)

Le contexte du jour ne vient **plus** des titres du calendrier.

## Trajet (open source, sans clé)

1. **Nominatim** (OpenStreetMap) → géocode les adresses  
2. **OSRM** (`router.project-osrm.org`) → durée voiture  

Pas de trafic live (temps « fluide » OSM). Une requête le matin suffit.

## n8n

1. Import `n8n/workflows/salon-brief-matin.json`
2. Cron 6h lun–ven + Test manuel
3. Lit `/api/config` sur le Pi, calcule OSRM, POST `/api/brief`

`salonUrl` = `http://salon.local:8080` (pas localhost : Docker).
