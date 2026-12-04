# Application Android (Salon Remote)

Dossier : `android-remote/`

## Installer

**Option A — Android Studio**  
File → Open → `android-remote` → Run sur le téléphone.

**Option B — OTA**  
Depuis le PC :

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\push-remote-apk.ps1 <ip-du-pi>
```

Ouvre l’app : elle propose la mise à jour si `versionCode` est plus récent.

## Connexion

1. URL du Pi : `http://<ip>:8080`
2. Utilisateur / mot de passe = ceux du portail

## Onglets

| Onglet | Actions |
|--------|---------|
| Écran | Luminosité, veille, DND, présence, power |
| Lumières | Scènes et interrupteurs |
| Musique | Nest / Spotify |
| Photos | Grille, **multi-ajout**, suppression |
| Chauffage | Courbe 24 h + téléchargement PDF |
| Réglages | Config miroir + OTA |

## Partager des photos

Dans la **Galerie** Android : sélectionne une ou plusieurs images → **Partager** → **Salon**.  
Elles sont envoyées vers `/var/lib/salon/photos` (Frameo).

## Versions

Incrémente `versionCode` / `versionName` dans `app/build.gradle.kts` à chaque release OTA.
