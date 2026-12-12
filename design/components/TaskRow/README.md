Ligne d'une tâche d'entretien : titre, ligne de contexte (équipement, fréquence) et badge de statut à droite.

Le titre est en `body` ; la ligne de contexte en `body-sm` couleur `ink-muted`, sous la forme « Équipement · tous les N h / N mois ». La ligne entière est un lien vers la fiche de la tâche (cible ≥ 44 px). Pas d'ombre : une bordure `line` suffit.

Rails : `Gb::TaskRowComponent.new(task: task)`. Le composant lit `task.title`, `task.equipment`, le plan et `task.due_status`.