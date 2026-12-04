# Archives animations (GOAL + match events)

## Restaurer avant le pack TV visuel (1 déc 2026)

Overlays avant staging 3 temps / caméra / phases logos face-à-face :

```powershell
Copy-Item `
  "C:\src\salon-app\lib\widgets\_archives\goal_overlay_v2_2026-12-01.dart" `
  "C:\src\salon-app\lib\widgets\goal_overlay.dart" `
  -Force

Copy-Item `
  "C:\src\salon-app\lib\widgets\_archives\match_event_overlay_v1_2026-12-01.dart" `
  "C:\src\salon-app\lib\widgets\match_event_overlay.dart" `
  -Force
```

## Restaurer la v1 GOAL (27 nov 2026)

Animation « parfaite » avant logos / dragon / buteur :

```powershell
Copy-Item `
  "C:\src\salon-app\lib\widgets\_archives\goal_overlay_v1_2026-11-27.dart" `
  "C:\src\salon-app\lib\widgets\goal_overlay.dart" `
  -Force
```

Puis éventuellement retirer les paramètres `logoUrl` / `scorerName` / `teamName` côté `dashboard_screen.dart` si le compilateur râle, **ou** les laisser (ils seront juste ignorés si tu gardes la signature actuelle enrichie).

| Fichier | Contenu |
| --- | --- |
| `goal_overlay_v1_2026-11-27.dart` | GOAL minimal (flash + texte) |
| `goal_overlay_v2_2026-12-01.dart` | GOAL + logo / dragon / buteur / shake |
| `match_event_overlay_v1_2026-12-01.dart` | Cartons / subs / phases icône |
