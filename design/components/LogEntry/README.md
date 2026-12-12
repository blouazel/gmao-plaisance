Ligne du journal d'interventions : date en colonne à gauche, titre, ligne de contexte et coût à droite.

La date est en deux lignes : le jour en `data` mono gras 18 px, le mois abrégé en `caption` couleur `ink-muted`. Le titre est en `body` ; la ligne de contexte en `body-sm` `ink-muted`, sous la forme « Équipement · Moi » ou « Équipement · Chantier du port ». Le coût de main d'œuvre, s'il y en a un, est à droite en mono gras. Pas de couleur d'état : une intervention est un fait passé. La ligne entière est un lien vers la fiche de l'intervention (cible ≥ 44 px).

Rails : `Gb::LogEntryComponent.new(intervention: intervention)`. Avec `show_equipment: false`, la ligne de contexte omet l'équipement (historique d'un équipement).
