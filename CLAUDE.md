# GMAO Plaisance

GMAO (suivi d'entretien) web pour plaisanciers propriétaires de voiliers ou de bateaux à moteur. Propriétaire seul, plusieurs bateaux, mobile d'abord, mode sombre dès la V1. Nom de travail, susceptible de changer.

Sources de vérité : `docs/spec.md` (fonctionnel, modèle de données, hébergement) et `design/` (design system « Instrument de bord »). En cas de conflit entre ce fichier et la spec, la spec gagne ; signale l'écart.

## Stack

- Ruby récent, Rails 8, PostgreSQL.
- Hotwire (Turbo + Stimulus), importmap, pas de bundler JS. Propshaft.
- Authentification : générateur natif Rails 8 (`bin/rails generate authentication`).
- Active Storage (photos, factures), Action Mailer, Solid Queue (`config/recurring.yml`), Solid Cache.
- ViewComponent pour les composants (`app/components/gb/`).
- Tests : Minitest + fixtures. Pas de RSpec, pas de FactoryBot.
- Déploiement : natif sur Raspberry Pi 5 à côté de CoachOpti (systemd, mise à jour automatique depuis GitHub par `bin/auto-deploy`, `bin/deploy` à la main, accès distant par Tailscale, voir `docs/deploiement-pi.md`), secours à froid sur Clever Cloud (voir `docs/spec.md`, section Hébergement).

## Conventions Rails

- Idiomatique d'abord : concerns, scopes, `enum :kind, {...}`, `has_many ... -> { order(...) }`, callbacks avec parcimonie.
- Logique métier dans les modèles ou dans des objets métier nommés sous le modèle (`MaintenanceTask::Completion`). Pas de dossier `services/` fourre-tout.
- Contrôleurs fins, REST, ressources imbriquées sous `boats` (`boat_equipment`, `boat_maintenance_tasks`…). Chaque ressource passe par `Current.user.boats` : jamais d'accès à un bateau d'un autre compte.
- Montants en centimes (`*_cents`, integer, EUR). Quantités de liquides en `decimal(10,2)`.
- Statuts de tâche (`overdue`, `due_soon`, `upcoming`) calculés à l'affichage, jamais stockés.
- Pas de colonne `model_name` (conflit ActiveModel) : utiliser `model_label`.
- `equipment` est indénombrable : table `equipment`, `has_many :equipment`.
- Heures moteur : un `HourMeterReading` par relevé, une valeur ne peut pas être inférieure au relevé précédent.
- Dates en `Date`, fuseau de l'utilisateur (`User#time_zone`) pour tout calcul de rappel.
- Textes de l'interface en français, via `config/locales/fr.yml`. Code, noms de classes et commits en anglais.

## Front

- Le design system est dans `design/` : `tokens.json`, `components/bundle.css`, README (principes, ton, couleurs). Respecte-le, ne réinvente pas de couleurs.
- Thème : `data-theme="light|dark"` sur `<html>`, par défaut `prefers-color-scheme`.
- Cibles tactiles de 44 px minimum. Le statut d'une tâche n'est jamais porté par la couleur seule.
- Un `ViewComponent` par composant (`Gb::StatusPillComponent`, `Gb::TaskRowComponent`, …) avec les classes `gb-…`.

## Qualité

- Chaque modèle et chaque règle de calcul d'échéance a des tests. Les cas limites d'échéances (calendrier + heures, saisonnier) sont testés avec `travel_to`.
- Avant de proposer un changement : `bin/rails test`, `bin/rubocop`, `bin/brakeman`.
- Les migrations sont réversibles. Contraintes en base (index uniques, clés étrangères), pas seulement en validation.
- `ReminderDelivery` garantit l'idempotence des rappels (index unique `task, kind, days_before`).

## Hors périmètre V1

Export PDF du carnet, saisie vocale par IA, application native, partage multi-utilisateurs. Voir la spec avant d'ajouter quoi que ce soit qui y ressemble.

## Façon de travailler

- Avance par étapes de `docs/plan.md`, une à la fois ; à la fin de chacune, tests verts et petit commit.
- Si la spec est ambiguë ou contredit le code existant, pose la question avant de coder.
- Ne modifie pas `docs/spec.md` sans qu'on te le demande ; signale ce qui devrait y changer.
