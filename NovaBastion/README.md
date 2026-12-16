# Nova Bastion

Jeu mobile de stratégie spatiale original : bâtissez une colonie sur un astéroïde,
entraînez une armée et conquérez les avant-postes des pirates à travers 24 secteurs.

Tout le jeu tient dans `www/index.html` (HTML5 Canvas, aucun moteur externe), rendu
isométrique HD et effets sonores synthétisés.

## Contenu
- **14 bâtiments** : Noyau de commande (8 niveaux), extracteurs de cristal, réacteurs à
  plasma, silos, réservoirs, nids de drones, chantier orbital, base de déploiement,
  laboratoire xéno, tourelle laser, canon ionique, batterie de missiles, pylône à arc,
  murs d'énergie.
- **6 unités** : Fantassin, Pilleur, Saboteur, Titan, Chasseur, Croiseur, plus la frappe orbitale.
- **Améliorations** avec chantiers en temps réel, drones bâtisseurs et accélération à l'éther.
- **Recherche** au laboratoire (niveaux d'unités jusqu'à 6).
- **Campagne de 24 secteurs** notés de 1 à 3 étoiles, plus l'exploration libre (raids et trophées).
- **17 missions** récompensées, niveaux de commandant, production hors ligne, sauvegarde automatique.

## Jouer
- **Navigateur** : ouvrez `www/index.html` sur le téléphone (ou servez le dossier `www`) puis
  « Ajouter à l'écran d'accueil » pour le plein écran.
- **APK Android** : le workflow GitHub « Build Nova Bastion APK » compile l'APK à chaque
  modification de `NovaBastion/` (ou manuellement via *Run workflow*). Téléchargez
  l'artefact `NovaBastion-debug-apk` depuis l'onglet Actions.

## Commandes
Glisser pour se déplacer · pincer pour zoomer · toucher un bâtiment pour l'améliorer ·
faire glisser un bâtiment sélectionné pour le déplacer · en combat, toucher hors de la
zone rouge pour déployer (maintenir pour un flot continu).
