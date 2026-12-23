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
  - `models2.py` / `render2.py` : héroïne, pirates, pièges, forge de sorts, vaisseau-mère, chantier naval, bouclier
    planétaire, badges de ligue, coffre, fioles de sorts, sol de l'avant-poste et animations des bâtiments
  - `env.py` / `render_env.py` : décors autour de la base (plaine, cratères, montagnes, spatioport, mines,
    panneaux solaires, dômes, épave ; variantes volcanique et glaciaire) et sols du plateau découpés par le relief
  - `crop.py` : recadre les images et met à jour `manifest.json`
- `audio/compose.py` : musique composée (thème de la colonie, thème de combat) et voix des unités, rendues en OGG
- `game/` : projet Godot
  - `scripts/data.gd` : données et formules · `game.gd` : économie, sauvegarde, armée, sorts, héroïne, technologies,
    ligues et saisons, missions quotidiennes/hebdomadaires, coffre, raids pirates, avant-poste, codes de partage
  - `battle.gd` : simulation déterministe (graine + événements → rediffusions), A*, IA des troupes, défenses,
    pièges cachés, sorts, pouvoir de l'héroïne, vaisseau-mère, bouclier planétaire
  - `main.gd` : monde isométrique, caméra, cycle jour/nuit et lumières, cinématique, portrait/paysage, combats
  - `ui.gd` : interface complète et tutoriel guidé
  - `fx.gd` : lasers, projectiles, explosions, zones de sorts · `sfx.gd` : sons, musiques et voix

## Gemmes illimitées
Activé par défaut (Réglages → « Gemmes (éther) illimitées ») : terminer un chantier, un entraînement ou une recherche
est gratuit, et toucher une barre de ressource permet de remplir la réserve.

## Nouveautés de la version 3.0
Héroïne Commandante Vega et son « Onde nova » · sorts Soin, Stase et Surcharge (forge de sorts) · pièges cachés ·
raids pirates sur votre colonie avec rediffusions et journal · vaisseau-mère tous les 6 secteurs · amélioration des
murs par rangée · ligues Bronze → Nova et saisons de 7 jours · missions quotidiennes et hebdomadaires, coffre de
connexion sur 7 jours · avant-poste Céruléen (chantier naval, bouclier planétaire) · arbre de technologies ·
bâtiments animés · cycle jour/nuit et éclairage dynamique · musique et voix · cinématique et tutoriel ·
mode portrait · sauvegarde par code et sauvegarde automatique Android · alliance, défis amicaux et renforts par codes.

**Limites (pas de serveur) :** le multijoueur est asynchrone et passe par des codes à copier-coller (base, renforts,
sauvegarde) ; les rivaux du mode Pillage et le classement sont simulés.

## APK
Le workflow `.github/workflows/build-nova-bastion-3d-apk.yml` télécharge Godot et ses modèles d'export,
lance les tests (combats, défense, déterminisme des rediffusions, codes), compile l'APK Android (arm64, textures WebP)
et le publie dans la release `nova-bastion-3d-latest`.

Pour un APK **release signé**, ajoutez dans les secrets du dépôt `NB_KEYSTORE_BASE64` (keystore encodé en base64),
`NB_KEYSTORE_ALIAS` et `NB_KEYSTORE_PASSWORD` ; sans eux, l'APK est signé avec une clé de debug.

## Tests locaux
`godot --path game -- scen=battle lv=14 rich=1 shot=/tmp/capture` lance un combat automatique et enregistre des captures
(scénarios : shop, army, lab, sectors, missions, settings, chest, league, journal, ally, select, wallrow, place, intro,
tut, outpost, codes, defense, battle, raid, pvp, replay ; options `replay_check`, `night`, `speed=`, `tab=`).

Polices : Exo 2 (SIL OFL 1.1) et DejaVu Sans (licence libre), voir `game/fonts/`.
