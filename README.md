
# display_radar (Luanti/Minetest 5.13.0+)

Radar HUD avec image de fond (PNG transparent) et **points rouges** pour représenter des NPC sélectionnés dans un rayon (défaut 64). Le centre = position du joueur.

## Installation
1. Dézippez `display_radar` dans votre dossier `mods/` et activez-le.
2. Placez votre image de fond (ex. `npc_radar_bg.png`) dans `display_radar/textures/`.

## Commande
```
/display_radar [off | <texture.png> [size_px] [posx posy] [src_px] [anchor] [margin_px]]
```
- `off` : masque le radar.
- Sans paramètres : utilise les réglages par défaut.

## Ciblage des entités
Par défaut, le mod suit **exactement** l'entité : `npc_wander:npc`.
- Vous pouvez définir plusieurs noms, séparés par des virgules :
  ```ini
  display_radar.entity_names = npc_wander:npc,my_mobs:soldier
  display_radar.match_mode = exact
  ```
- Pour utiliser une recherche par sous-chaîne (rétro-compat ou plus large) :
  ```ini
  display_radar.entity_names = npc
  display_radar.match_mode = substring
  ```

> L'ancien réglage `display_radar.entity_name_filter` reste supporté (mode substring).

## Réglages recommandés (exemple)
```ini
display_radar.default_texture = npc_radar_bg.png
display_radar.default_anchor = left
display_radar.default_posy = 0.5
display_radar.default_size_px = 128
display_radar.default_src_px = 128
display_radar.default_margin_px = 0

display_radar.entity_names = npc_wander:npc
display_radar.match_mode = exact

display_radar.scan_radius = 64
display_radar.update_interval = 0.25
display_radar.dot_size_px = 6
display_radar.dot_src_px = 8
display_radar.rotate_with_yaw = false
```

## Notes
- Le haut du radar est le **Nord** (Z négatif) par défaut ; activez `rotate_with_yaw = true` pour suivre l'orientation du joueur.
- Le rendu des points utilise une petite texture `display_radar_dot_red.png` (modifiable).

## Licence
Code et textures d'exemple : MIT / domaine public.
