# Flasher Salon (image complète)

Tu flashe **une seule image** `salon-….img` (ou `.img.xz`).

Tu ne choisis **pas** Raspberry Pi OS Lite / Desktop dans la liste Imager.

## Dans Raspberry Pi Imager

1. **Appareil** → Raspberry Pi 5  
2. **OS** → tout en bas → **Utiliser une image personnalisée**  
3. Sélectionne le fichier produit par le build, ex. `image/deploy/salon-….img`  
4. **Stockage** → ta carte microSD  
5. **Personnalisation** (recommandé) : hostname, Wi‑Fi, SSH  
6. **Écriture** → oui, effacer la carte  
7. Éjecte, carte dans le Pi, nappe DSI + alimentation, allume  

Boot attendu : écran sombre → **SALON** → tableau Flutter.

## Fabriquer l’image

Une image complète fait **plusieurs Go** — elle n’est **pas** dans Git. On la construit sur le PC :

```powershell
cd <chemin-du-repo>
# Docker Desktop doit tourner
# Flutter installé (cible arm64)

.\scripts\build-image.ps1
```

Durée typique : **30 à 90 minutes**, ~15 Go libres.

Voir aussi `scripts/run-pigen-docker.ps1` et `image/`.
