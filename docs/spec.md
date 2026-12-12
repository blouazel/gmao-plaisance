# GMAO Plaisance — Spec fonctionnelle V1

Nov 29, 2026 · @Briac

## Contexte et objectifs

La V1 permet à un plaisancier de savoir, pour chacun de ses bateaux, quel entretien est à faire, quand, et ce qui a déjà été fait. Elle cible un propriétaire seul, sans partage ni rôles.

Objectifs mesurables de la V1 :

- Décrire un bateau et ses équipements en moins de 10 minutes grâce au catalogue de modèles.
- Voir d'un coup d'œil les tâches en retard, dues sous 30 jours et à venir.
- Retrouver l'historique complet d'un équipement (date, heures moteur, coût, pièces, factures).
- Être prévenu par email avant chaque échéance.

Stack : Ruby on Rails 8, PostgreSQL, Hotwire (Turbo + Stimulus), Active Storage pour les photos et factures, Solid Queue pour les jobs, Action Mailer pour les rappels.

## Décisions de cadrage

| Sujet | Décision V1 | Conséquence technique |
| --- | --- | --- |
| Utilisateurs | Propriétaire seul, un compte possède N bateaux | `User has_many :boats`, autorisation par simple scope `current_user.boats` |
| Types de bateaux | Voiliers et bateaux à moteur | `Boat#kind` en enum (`sailboat`, `motorboat`) |
| Équipements | Arborescence bateau > système > équipement, profondeur libre | `Equipment` auto-référencé via `parent_id` |
| Catalogue | 2 gabarits (voilier, bateau à moteur) + 15 à 20 moteurs courants avec plans constructeur, saisis par nos soins | Tables `catalog_*` copiées dans les données du propriétaire à la création |
| Déclencheurs | Calendrier, heures moteur, saisonnier, correctif | Plan préventif = intervalle mois et/ou heures ; correctif = tâche sans plan |
| Fonctions | Échéancier, journal, rappels email, stock de pièces | 4 modules décrits ci-dessous |

Le catalogue est copié et non référencé : le propriétaire peut adapter ses plans sans toucher aux données partagées. On garde `catalog_*_id` pour tracer l'origine.

**Contenu du catalogue au lancement.** Aucune base publique ne fournit les plans d'entretien : ils viennent des manuels constructeurs (ex. Yanmar 50 / 250 / 500 / 750 h ; Volvo Penta 100 ou 200 h ou 12 mois, le premier atteint). On les saisit nous-mêmes :

- **Moteurs** : 15 à 20 modèles courants (Volvo Penta D1 / D2, Yanmar GM / YM / JH, Nanni, hors-bord Yamaha, Suzuki, Mercury), chacun avec son plan d'entretien et ses pièces.
- **Gabarits** : un gabarit voilier et un gabarit bateau à moteur, stockés comme `Catalog::BoatModel`, avec l'arborescence type (gréement, voiles, winchs, coque, sécurité, électricité) et leurs plans calendaires (carénage, anodes, révision du gréement, pyrotechnie).
- **Chargement** : seeds versionnées dans `db/seeds/catalog/*.yml`, rejouables (`find_or_initialize_by` sur un slug).
- **Plus tard** : TheBoatDB (API REST, voiliers et moteur, moteur d'origine par modèle, attribution « Data by TheBoatDB » obligatoire, tarif à vérifier) pour l'autocomplétion du modèle de bateau. SailboatData (9 000+ voiliers) n'a pas d'API et exige une licence pour toute extraction.

## Fonctionnalités V1

### 1. Compte et flotte

- Inscription / connexion (générateur d'authentification Rails 8), fuseau horaire et langue du compte.
- CRUD bateaux : nom, type (voilier / moteur), modèle, constructeur, année, longueur, immatriculation, port d'attache, photo.
- Création « depuis le catalogue » : choix d'un gabarit (voilier ou moteur) puis du ou des moteurs du catalogue, l'appli pré-remplit l'arborescence d'équipements et leurs plans d'entretien.

### 2. Équipements

- Arborescence libre : systèmes (Propulsion, Gréement, Électricité, Sécurité, Coque…) contenant des équipements (Moteur Volvo D2-40, Turbine, Voile d'avant…).
- Fiche équipement : marque, modèle, n° de série, date d'installation, garantie, documents (manuel PDF).
- Compteur d'heures sur les équipements concernés (moteurs, générateur, dessalinisateur) : relevés datés, la valeur courante = dernier relevé. Un bateau peut avoir plusieurs moteurs (bâbord / tribord) : chacun est un équipement distinct, avec son compteur, ses plans et ses échéances en heures.

### 3. Plans d'entretien et échéancier

- Un plan = une opération récurrente sur un équipement (« Vidange huile moteur ») avec intervalle en mois, en heures, ou les deux (le premier atteint gagne), ou une saison (hivernage / remise en service).
- Pièces attendues par plan (ex. vidange = 1 filtre à huile + 5 L d'huile).
- Tableau de bord : tâches **en retard**, **dues sous 30 jours**, **à venir**, filtrables par bateau et par système.
- Signalement correctif : le propriétaire déclare une anomalie sur un équipement (titre, description, priorité, photo) ; elle apparaît dans l'échéancier sans récurrence.

### 4. Journal d'interventions

- Clôturer une tâche crée une intervention : date, heures moteur relevées, réalisée par (moi / professionnel + nom), coût main d'œuvre, notes, photos, factures.
- Pièces consommées (pré-remplies depuis le plan, modifiables) : décrémentent le stock.
- Une intervention peut aussi être saisie librement, sans tâche.
- Historique par bateau et par équipement ; coût total par bateau et par année.

### 5. Rappels par email

- Email avant une échéance calendaire, aux délais choisis dans les préférences du compte (J-30 et J-7 par défaut), et le jour où elle passe en retard.
- Pour les échéances en heures : email quand il reste moins qu'un pourcentage réglable de l'intervalle (10 % par défaut, ex. 20 h sur 200 h).
- Digest hebdomadaire optionnel ; désactivation par bateau ou globale.

### 6. Stock de pièces

- Catalogue personnel de pièces : nom, référence fabricant, unité (pièce, litre), prix unitaire, emplacement (à bord / garage). Le stock est commun à tout le compte par défaut ; une pièce peut être rattachée à un bateau si elle lui est propre (ex. hélice spécifique).
- Quantité en stock et seuil d'alerte ; liste « à acheter » = pièces sous le seuil + pièces requises par les tâches dues sous 30 jours.
- Mouvements de stock tracés (achat, consommation, ajustement).

## Règles de calcul des échéances

Chaque plan actif a toujours exactement une tâche ouverte ; la clôturer recalcule la suivante à partir de l'intervention réelle, pas de l'échéance théorique.

| Déclencheur | Paramètres du plan | Échéance de la tâche suivante |
| --- | --- | --- |
| Calendrier | `interval_months` | date de l'intervention + N mois |
| Heures moteur | `interval_hours` | heures relevées à l'intervention + N h |
| Calendrier + heures | les deux | le premier atteint (« tous les 12 mois ou 200 h ») |
| Saisonnier | `season` (`wintering`, `recommissioning`) | prochaine date de saison du bateau (ex. hivernage au 15 octobre, remise en service au 1er avril, réglables par bateau) |
| Correctif | aucun plan | `due_on` saisi librement, sinon aucune échéance |

Statut d'une tâche ouverte, calculé à l'affichage : `overdue` si la date ou les heures sont dépassées, `due_soon` si l'échéance tombe dans le premier délai de rappel du compte (30 jours par défaut) ou s'il reste moins que son seuil d'heures (10 % par défaut), sinon `upcoming`.

Première échéance d'un plan neuf : calculée depuis la date d'installation de l'équipement et 0 h, ou depuis une « dernière intervention connue » saisie à la création.

```ruby
# app/models/maintenance_plan.rb
def next_due_after(performed_on:, hours: nil)
  {
    due_on:    next_due_date(performed_on),
    due_hours: interval_hours && hours && hours + interval_hours
  }
end

private

def next_due_date(from)
  return boat.next_season_date(season, after: from) if seasonal?
  interval_months && from.advance(months: interval_months)
end
```

## Modèle de données Rails

Quinze tables : onze pour les données du propriétaire, quatre pour le catalogue partagé. Montants en centimes (`integer`, EUR), quantités en `decimal(10,2)` pour les litres.

&#91;embedded content: modèle de données · 11 tables propriétaire\]

La tâche relie le plan préventif (ou le signalement correctif) à l'intervention réalisée ; les pièces circulent du stock vers l'intervention via les mouvements.

| Modèle | Colonnes clés | Associations |
| --- | --- | --- |
| `User` | email\_address, password\_digest, time\_zone, weekly\_digest, reminder\_days (integer\[\], défaut \[30, 7\]), hours\_threshold\_pct (défaut 10) | has\_many boats, parts |
| `Boat` | kind (enum), name, builder, model\_label, year, length\_m, registration, home\_port, wintering\_on, recommissioning\_on, reminders\_enabled, catalog\_boat\_model\_id | belongs\_to user ; has\_many equipment, maintenance\_tasks, interventions |
| `Equipment` | boat\_id, parent\_id, name, category, brand, model\_ref, serial\_number, installed\_on, warranty\_until, tracks\_hours, side (enum center / port / starboard, nullable), position | arbre via parent / children ; has\_many maintenance\_plans, hour\_meter\_readings |
| `HourMeterReading` | equipment\_id, read\_on, hours | belongs\_to equipment |
| `MaintenancePlan` | equipment\_id, title, instructions, interval\_months, interval\_hours, season (enum), active | has\_many plan\_parts, maintenance\_tasks |
| `PlanPart` | maintenance\_plan\_id, part\_id, quantity | jointure plan ↔ pièce |
| `MaintenanceTask` | boat\_id, equipment\_id, maintenance\_plan\_id (nullable), kind (preventive / corrective), title, priority, due\_on, due\_hours, state (open / done / cancelled) | has\_one intervention |
| `Intervention` | boat\_id, equipment\_id, maintenance\_task\_id (nullable), performed\_on, hours, performed\_by (owner / professional), provider\_name, labor\_cost\_cents, notes | has\_many stock\_movements ; photos et invoices via Active Storage |
| `Part` | user\_id, boat\_id (nullable, vide = stock commun), name, reference, unit, unit\_price\_cents, location, quantity\_on\_hand, reorder\_threshold | has\_many stock\_movements |
| `StockMovement` | part\_id, intervention\_id (nullable), kind (purchase / consumption / adjustment), quantity (signée), occurred\_on | belongs\_to part |
| `ReminderDelivery` | maintenance\_task\_id, kind (days\_before / hours / overdue), days\_before, sent\_at | index unique (task, kind, days\_before) pour l'idempotence |
| `Catalog::BoatModel`, `Catalog::EquipmentModel`, `Catalog::MaintenancePlan`, `Catalog::PlanPart` | mêmes champs que leurs équivalents, sans user ni boat | arbre d'équipements par modèle de bateau |

Points d'attention :

- `equipment` est indénombrable dans les inflexions Rails : table `equipment`, `has_many :equipment`. Si ça gêne, renommer en `Component`.
- Ne pas nommer une colonne `model_name` (conflit avec ActiveModel) : d'où `model_label`.
- `quantity_on_hand` est un cache : mis à jour dans la même transaction que le `StockMovement`.

```ruby
class Boat < ApplicationRecord
  belongs_to :user
  belongs_to :catalog_boat_model, class_name: "Catalog::BoatModel", optional: true
  has_many :equipment, dependent: :destroy
  has_many :maintenance_tasks, dependent: :destroy
  has_many :interventions, dependent: :destroy
  has_one_attached :photo

  enum :kind, { sailboat: 0, motorboat: 1 }, validate: true
  validates :name, presence: true
end

class Equipment < ApplicationRecord
  belongs_to :boat
  belongs_to :parent, class_name: "Equipment", optional: true
  has_many :children, class_name: "Equipment", foreign_key: :parent_id, dependent: :destroy
  has_many :maintenance_plans, dependent: :destroy
  has_many :hour_meter_readings, -> { order(read_on: :desc) }, dependent: :destroy

  def current_hours = hour_meter_readings.pick(:hours)
end

class MaintenanceTask < ApplicationRecord
  belongs_to :boat
  belongs_to :equipment
  belongs_to :maintenance_plan, optional: true
  has_one :intervention

  enum :kind,  { preventive: 0, corrective: 1 }
  enum :state, { open: 0, done: 1, cancelled: 2 }, default: :open

  scope :overdue, -> { open.where(due_on: ...Date.current) }
  scope :due_within, ->(days) { open.where(due_on: Date.current..days.days.from_now) }
end

class Intervention < ApplicationRecord
  belongs_to :boat
  belongs_to :equipment
  belongs_to :maintenance_task, optional: true
  has_many :stock_movements, dependent: :destroy
  has_many_attached :photos
  has_many_attached :invoices

  enum :performed_by, { owner: 0, professional: 1 }
end
```

La clôture d'une tâche passe par un objet métier unique, pour garder la règle « une tâche ouverte par plan » dans une seule transaction :

```ruby
# app/models/maintenance_task/completion.rb
class MaintenanceTask::Completion
  def initialize(task, intervention_params)
    @task, @params = task, intervention_params
  end

  def call
    ApplicationRecord.transaction do
      intervention = @task.create_intervention!(@params.merge(boat: @task.boat, equipment: @task.equipment))
      intervention.consume_parts!
      @task.done!
      schedule_next(intervention) if @task.maintenance_plan&.active?
      intervention
    end
  end

  private

  def schedule_next(intervention)
    plan = @task.maintenance_plan
    due  = plan.next_due_after(performed_on: intervention.performed_on, hours: intervention.hours)
    plan.maintenance_tasks.create!(due.merge(boat: @task.boat, equipment: @task.equipment, kind: :preventive, title: plan.title))
  end
end
```

## Hébergement

Deux cibles possibles, Clever Cloud ou un Raspberry Pi 5 local : le code reste identique, seule la configuration (variables d'environnement) change.

| Brique | Clever Cloud | Raspberry Pi 5 |
| --- | --- | --- |
| Exécution | runtime Ruby natif : Bundler + Puma derrière NGINX, `git push` / `clever deploy` | image Docker arm64 déployée avec Kamal 2, kamal-proxy + Let's Encrypt pour le TLS |
| Version Ruby | `.ruby-version` ignoré : ajouter `ruby file: ".ruby-version"` au Gemfile | lue depuis le Dockerfile |
| Base de données | add-on PostgreSQL | PostgreSQL en accessoire Kamal, sur SSD NVMe (pas la carte SD) |
| Fichiers (photos, factures) | add-on Cellar (compatible S3), service Active Storage `clevercloud` avec `aws-sdk-s3` | service Active Storage `local`, volume Docker sur le SSD |
| Jobs Solid Queue | process séparé : `CC_WORKER_COMMAND=bin/jobs` | `SOLID_QUEUE_IN_PUMA=true`, un seul conteneur |
| Emails | SMTP externe (Brevo, Mailjet…) | SMTP externe obligatoire : une IP résidentielle est mal acceptée par les messageries |
| Exposition | domaine fourni + domaine perso | redirection de port 443 ou Cloudflare Tunnel |
| Sauvegardes | sauvegardes de l'add-on PostgreSQL | `pg_dump` nocturne vers Cellar + fichiers mirrorés en continu vers Cellar (voir Déploiement et bascule) |

Règles pour rester portable :

- Une seule base PostgreSQL : Solid Queue, Solid Cache et Solid Cable dans la base principale, plutôt que les bases séparées générées par Rails 8 (un add-on = une base).
- Tout ce qui diffère passe par `ENV` : `DATABASE_URL`, `ACTIVE_STORAGE_SERVICE`, `SMTP_*`, `APP_HOST`.
- Pas d'écriture sur le disque de l'application : sur Clever Cloud il est éphémère.

```ruby
# config/environments/production.rb
config.active_storage.service = ENV.fetch("ACTIVE_STORAGE_SERVICE", "local").to_sym
config.action_mailer.default_url_options = { host: ENV.fetch("APP_HOST") }
config.action_mailer.smtp_settings = {
  address:   ENV.fetch("SMTP_ADDRESS"),
  port:      ENV.fetch("SMTP_PORT", 587).to_i,
  user_name: ENV.fetch("SMTP_USERNAME"),
  password:  ENV.fetch("SMTP_PASSWORD")
}
```

```yaml
# config/storage.yml
clevercloud:
  service: S3
  access_key_id: <%= ENV["CELLAR_ADDON_KEY_ID"] %>
  secret_access_key: <%= ENV["CELLAR_ADDON_KEY_SECRET"] %>
  region: us-east-1 # ignorée par Cellar mais exigée par aws-sdk-s3
  bucket: <%= ENV["CELLAR_ADDON_BUCKET_NAME"] %>
  endpoint: <%= ENV["CELLAR_ADDON_ENDPOINT"] %>
```

### Déploiement et bascule (option A : secours à froid)

Le Pi est la production ; Clever Cloud est un secours à froid, déployé à chaque release puis arrêté. Objectifs : perte de données de 24 h maximum pour la base, quasi nulle pour les fichiers ; remise en service en 30 minutes environ, à la main.

| Élément | Fonctionnement normal | En bascule |
| --- | --- | --- |
| Code | `bin/deploy` : Kamal sur le Pi puis `clever deploy`, puis `clever stop` | déjà à jour sur Clever |
| Base | PostgreSQL sur le Pi, `pg_dump` chaque nuit vers le bucket `gmao-backups` | dernier dump restauré dans l'add-on PostgreSQL Clever |
| Fichiers | service Active Storage `Mirror` : écrit sur le disque du Pi et recopie vers Cellar | blobs basculés sur le service `clevercloud` |
| Jobs | Solid Queue dans Puma sur le Pi | `CC_WORKER_COMMAND=bin/jobs` posé seulement par `bin/failover` |
| DNS | Cloudflare, TTL 60 s, vers le Pi | enregistrement basculé vers le domaine Clever |

Pourquoi un service `Mirror` plutôt qu'une copie nocturne des fichiers : le service Disk et le service S3 ne rangent pas les fichiers de la même façon, une copie brute du dossier `storage/` serait inutilisable sur Cellar. Le miroir écrit les fichiers au bon format, au fil de l'eau.

```yaml
# config/storage.yml (ajout)
mirror:
  service: Mirror
  primary: local
  mirrors: [ clevercloud ]
```

Sur le Pi, `ACTIVE_STORAGE_SERVICE=mirror`. Sur Clever, l'application n'est jamais démarrée avec le worker hors bascule : aucun rappel envoyé depuis une base périmée.

```ruby
#!/usr/bin/env ruby
# bin/deploy — même commit sur le Pi (production) et sur Clever (secours arrêté)
def run!(cmd) = system(cmd, exception: true)

abort "Arbre git non propre" unless `git status --porcelain`.empty?

run! "bin/kamal deploy"
run! "clever deploy --alias gmao-standby"
run! "clever stop --alias gmao-standby"
puts "Déployé : #{`git rev-parse --short HEAD`.strip}"
```

```ruby
#!/usr/bin/env ruby
# bin/failover — à lancer depuis un poste de travail quand le Pi est hors service
def run!(cmd) = system(cmd, exception: true)

alias_opt = "--alias gmao-standby"
dump = `rclone lsf cellar:gmao-backups --files-only | sort | tail -1`.strip
abort "Aucune sauvegarde trouvée" if dump.empty?

run! "rclone copy cellar:gmao-backups/#{dump} tmp/"
run! %(gunzip -c tmp/#{dump} | psql "$CLEVER_DATABASE_URL" --single-transaction)
run! %(psql "$CLEVER_DATABASE_URL" -c "UPDATE active_storage_blobs SET service_name = 'clevercloud'")
run! "clever env set CC_WORKER_COMMAND bin/jobs #{alias_opt}"
run! "clever env set ACTIVE_STORAGE_SERVICE clevercloud #{alias_opt}"
run! "clever restart #{alias_opt}"
puts "Restauré depuis #{dump}. Reste à basculer le DNS dans Cloudflare."
```

Sauvegarde nocturne : une tâche cron sur le Pi (hôte, hors conteneur) lance `pg_dump | gzip` puis `rclone copy` vers `cellar:gmao-backups`, et garde 30 dumps.

Retour sur le Pi (failback), dans l'ordre :

1. Arrêter l'application Clever et retirer `CC_WORKER_COMMAND`.
2. Dumper la base Clever et la restaurer sur le Pi.
3. Lancer une tâche `storage:failback` qui télécharge sur le disque du Pi les fichiers créés pendant la bascule, puis repasse les blobs sur le service `mirror`.
4. Rebasculer le DNS vers le Pi.

- [ ] Exercice de bascule complet une fois par trimestre, sur une copie de production.
- [ ] Le restore de `bin/failover` vise une base vide : prévoir `pg_restore --clean` si l'add-on contient déjà des données.

## Jobs, hors périmètre et questions ouvertes

### Jobs (Solid Queue, `config/recurring.yml`)

| Job | Fréquence | Rôle |
| --- | --- | --- |
| `ReminderScanJob` | tous les jours, 7 h heure du compte | sélectionne les tâches qui atteignent un seuil de rappel du compte (jours ou % d'heures) ou passent en retard, crée les `ReminderDelivery` manquantes et envoie `MaintenanceMailer` |
| `WeeklyDigestJob` | lundi, 7 h | récapitulatif par bateau pour les comptes qui l'ont activé |
| `SeasonalTasksJob` | le 1er de chaque mois | crée les tâches saisonnières de la prochaine saison si elles n'existent pas |

L'index unique sur `reminder_deliveries (maintenance_task_id, kind, days_before)` rend le scan rejouable sans double envoi.

### Hors périmètre V1

- Partage, copropriété, accès professionnel.
- Application mobile native et mode hors ligne (la V1 est responsive).
- Import automatique des heures moteur (NMEA 2000, boîtiers connectés).
- Commande de pièces chez un shipchandler, multi-devises.
- Contribution des utilisateurs au catalogue.
- Export PDF du carnet d'entretien (revente du bateau) : prévu en V2.

### Évolution future : saisie vocale par IA (post-V1)

À terme, le propriétaire enverra un message vocal (« j'ai changé l'impeller du moteur bâbord à 412 h, 38 € ») et l'app en tirera une intervention ou la clôture d'une panne, sans formulaire à remplir. Rien n'est développé en V1, mais le modèle de données ne doit pas fermer la porte.

- **Flux** : enregistrement audio depuis le mobile (Active Storage), transcription, extraction structurée par un LLM, puis écran de **confirmation** pré-rempli. Rien n'est enregistré sans validation de l'utilisateur.
- **Extraction attendue** : bateau, équipement (rattaché à l'arborescence, y compris le côté bâbord/tribord), date, compteur d'heures, pièces utilisées, coût, notes.
- **Rapprochement** : la phrase est reliée à une `MaintenanceTask` ouverte (pour la clore via `MaintenanceTask::Completion`) ou crée une intervention hors plan. Une panne signalée par vocal crée une tâche corrective.
- **Traitement asynchrone** : job Solid Queue, avec un statut visible (`pending`, `ready_to_review`, `failed`).
- **Points ouverts** : fournisseur de transcription et de LLM, hébergement des données (RGPD, audio conservé ou supprimé après transcription), coût par message, comportement hors ligne en mer (envoi différé).

Préparation légère en V1 : `Intervention` et `MaintenanceTask` acceptent déjà une création depuis un service object unique, qui sera réutilisé par l'import vocal.

```ruby
# Prévu, non implémenté en V1
class VoiceNote < ApplicationRecord
  belongs_to :boat
  has_one_attached :audio
  enum :status, { pending: 0, ready_to_review: 1, confirmed: 2, failed: 3 }
  # transcript:text, extraction:jsonb (intervention ou panne proposée)
end
```

### Questions ouvertes

- [ ] Qui alimente le catalogue au lancement, et pour combien de modèles (bateaux, moteurs) ? Nous, via des seeds : 2 gabarits + 15 à 20 moteurs (voir Décisions de cadrage).
- [ ] Les seuils de rappel (J-30, J-7, 10 % des heures) sont-ils réglables par l'utilisateur dès la V1 ? Oui : réglés au niveau du compte (délais en jours + seuil en % d'heures), valeurs par défaut 30 / 7 jours et 10 %.
- [ ] Un stock de pièces par compte ou par bateau par défaut ? Par compte : stock commun, rattachement à un bateau optionnel.
- [ ] Faut-il gérer les multi-moteurs (bâbord / tribord) avec un compteur chacun ? Le modèle le permet déjà. Oui : un équipement par moteur, colonne side pour l'affichage.
- [ ] Export PDF du carnet d'entretien pour la revente du bateau : V1 ou V2 ? V2, déplacé dans Hors périmètre.

## Sources

- [TheBoatDB — API Boats](https://theboatdb.com/docs/api/boats)
- [SailboatData — conditions d'utilisation](https://sailboatdata.com/legal/)
- [SailboatData — couverture de la base](https://sailboatdata.com/advertise/)
- [Yanmar — intervalles d'entretien](https://yanmar.com/marine/fr/?p=20336)
- [SAL Marine — entretien in-bord Volvo Penta](https://www.salmarine.com/Inboard-Servicing)
- [Clever Cloud — applications Ruby](https://www.clever.cloud/developers/doc/deploy/applications/ruby/)
- [Clever Cloud — workers](https://www.clever.cloud/developers/doc/develop/workers/)
- [Clever Cloud — Active Storage sur Cellar](https://www.clever-cloud.com/blog/engineering/2020/05/28/cellar-s3-active-storage-ruby-on-rails)
- [Solid Queue — README](https://github.com/rails/solid_queue)
