Tuile de synthèse : un nombre en police mono et un libellé, pour une des trois catégories de l'échéancier.

Trois tuiles côte à côte en haut de l'accueil (grille de 3 colonnes, gap `space-2`) : en retard (`danger`), sous 30 jours (`warning`), à venir (`neutral`, fond `surface-raised`). Le nombre est en `data-xl` ; le libellé tient sur une ligne en `body-sm` 600.

Rails : `Gb::StatTileComponent.new(count: boat.maintenance_tasks.overdue.count, label: "En retard", tone: :danger)`.