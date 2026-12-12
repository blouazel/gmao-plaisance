# Plan de développement V1

Chaque étape se termine par des tests verts, un commit et, si possible, un déploiement sur le Pi. Les écrans sont d'abord faits pour mobile (390 × 844 px).

## 0. Socle

- `rails new gmao-plaisance --database=postgresql --css=none` (Rails 8, Propshaft, importmap, Solid Queue/Cache).
- `bin/rails generate authentication`, puis `User` avec `time_zone`, `reminder_days`, `hours_threshold_pct`.
- Locale `fr`, fuseau `Europe/Paris` par défaut, `Current.user`.
- Intégrer le design system : `design/components/bundle.css`, tokens (`tokens.css` généré depuis `tokens.json`), polices Inter et JetBrains Mono, layout avec `data-theme`.
- CI minimale (tests, rubocop, brakeman).

Critère : on s'inscrit, on se connecte, le thème clair/sombre fonctionne.

## 1. Flotte et équipements

- `Boat` (enum `kind`), `Equipment` (arbre `parent_id`, `side`), `HourMeterReading`.
- CRUD des bateaux, arbre d'équipements, relevé d'heures par moteur (bâbord/tribord).
- Validation : heures croissantes. `Equipment#current_hours`.

Critère : un utilisateur crée un voilier avec deux moteurs et relève leurs heures.

## 2. Plans, tâches et échéancier

- `MaintenancePlan`, `PlanPart` (sans stock pour l'instant), `MaintenanceTask`.
- Génération de la première échéance, calcul du statut (`overdue`, `due_soon`, `upcoming`) selon calendrier, heures et saison.
- `MaintenanceTask::Completion` : clôture et création de la tâche suivante dans une transaction.
- Écran d'accueil : en retard, à venir, heures moteur (`Gb::StatTile`, `Gb::TaskRow`, `Gb::StatusPill`).

Critère : les cas d'échéances de la spec sont couverts par des tests avec `travel_to`.

## 3. Journal d'interventions

- `Intervention` (photos et factures via Active Storage), formulaire « + Intervention » à portée de pouce.
- Tâches correctives ponctuelles (panne signalée, puis réparée).
- Historique par bateau et par équipement.

Critère : on enregistre une intervention qui clôt une tâche et en génère la suivante.

## 4. Stock de pièces

- `Part` (par compte, `boat_id` optionnel), `StockMovement`, `quantity_on_hand` mis à jour dans la même transaction.
- Pièces liées aux plans (`PlanPart`), consommation à la clôture d'une intervention, seuil de réapprovisionnement.

## 5. Rappels par email

- `ReminderDelivery` (idempotence), job quotidien dans `config/recurring.yml`, mailer, résumé hebdomadaire optionnel.
- Seuils réglables par compte (J-30, J-7, 10 % des heures par défaut), désactivables par bateau.

Critère : un rappel n'est jamais envoyé deux fois, même si le job est relancé.

## 6. Catalogue de modèles

- Tables `Catalog::*` alimentées par `db/seeds/catalog/*.yml` : 2 gabarits (voilier, moteur) et 15 à 20 moteurs courants avec plans issus des manuels.
- À la création d'un bateau ou d'un équipement : copie (pas de référence) du gabarit choisi, avec `catalog_*_id` pour la traçabilité.

## 7. Finitions V1

- Préférences (thème, rappels, fuseau), suppression de compte, export CSV simple.
- Accessibilité : contrastes, focus, navigation clavier.
- Écrans vides, erreurs, mode hors ligne dégradé (message clair).

## 8. Déploiement

- Dockerfile arm64, Kamal 2 vers le Pi 5, sauvegardes `pg_dump` + `rclone` vers Cellar.
- `bin/deploy`, `bin/failover`, service Active Storage `Mirror`. Exercice de bascule trimestriel.
- Détails et scripts : `docs/spec.md`, section Hébergement.
