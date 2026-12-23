# Nova Bastion 3D — version Godot

Réécriture native de **Nova Bastion** (jeu de stratégie spatiale original) dans le moteur **Godot 4.8**, avec des
graphismes **3D pré-calculés** : chaque bâtiment, tourelle, mur, unité et le sol de l'astéroïde sont modélisés en
Python dans **Blender**, puis rendus avec **Cycles** en vue isométrique (dimétrie 2:1, une case = 128 × 64 px).

## Contenu
- `art/` : chaîne de production des images
  - `lib.py` : scène, matériaux, primitives, caméra orthographique et calcul des points d'ancrage
  - `models.py` : modèles procéduraux (14 bâtiments × 4 paliers × camp joueur/ennemi, têtes de tourelles,
    murs, 6 unités, drone, rochers, décombres, échafaudages, sol, icônes)
  - `render_all.py` : rend toutes les images (`python render_all.py ../game/art [groupe…]`)
  - `crop.py` : recadre les images et met à jour `manifest.json`
- `game/` : projet Godot
  - `scripts/data.gd` : données et formules · `game.gd` : économie, sauvegarde, armée, missions
  - `battle.gd` : génération des bases ennemies, A*, IA des troupes et des défenses
  - `main.gd` : monde isométrique, caméra (glisser, pincer), placement, combats
  - `ui.gd` : interface (boutique, armée, laboratoire, carte galactique, missions, réglages)
  - `fx.gd` : lasers, projectiles, explosions · `sfx.gd` : sons et musique synthétisés

## Gemmes illimitées
Activé par défaut (Réglages → « Gemmes (éther) illimitées ») : terminer un chantier, un entraînement ou une recherche
est gratuit, et toucher une barre de ressource permet de remplir la réserve.

## APK
Le workflow `.github/workflows/build-nova-bastion-3d-apk.yml` télécharge Godot et ses modèles d'export, teste un
combat en mode sans affichage, compile l'APK Android et le publie dans la release `nova-bastion-3d-latest`.

## Tests locaux
`godot --path game -- scen=battle lv=14 rich=1 shot=/tmp/capture` lance un combat automatique et enregistre des captures
(scénarios : home, shop, army, lab, sectors, missions, settings, select, place, battle, raid).

Polices : Exo 2 (SIL OFL 1.1) et DejaVu Sans (licence libre), voir `game/fonts/`.
