# GMAO Plaisance

Suivi d'entretien pour bateaux de plaisance : opérations à faire, historique, alertes de retard et stock de pièces.

## Stack

Ruby 4.0, Rails 8.1, PostgreSQL, Hotwire (importmap), Propshaft, Solid Queue / Cache / Cable, Minitest.

## Démarrer

```sh
bin/setup          # gems, base de données, puis lance le serveur
bin/rails test
bin/rubocop
bin/brakeman
```

Puis ouvrir http://localhost:3000 et créer un compte.
