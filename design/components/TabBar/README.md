Barre d'onglets du bas, fixe sur mobile : Accueil, Bateau, Journal, Stock.

Quatre onglets au maximum, de 48 px de haut, icône 22 px au trait de 2 px et libellé 12 px. L'onglet actif porte `aria-current="page"` : il passe en `primary` et en graisse 600. Marge basse de 22 px pour la zone de geste des téléphones.

Rails : `Gb::TabBarComponent` dans le layout, l'onglet actif déduit de `controller_name`.