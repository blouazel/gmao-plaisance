# Déploiement sur le Raspberry Pi

GMAO Plaisance tourne sur le Raspberry Pi 5 (8 Go, SSD NVMe 1 To) qui héberge déjà CoachOpti, de la même façon qu'elle : en natif, sans Docker.

| Brique | CoachOpti | GMAO Plaisance |
| --- | --- | --- |
| Utilisateur Linux | `coach` | `coach` (même Ruby via mise, même alerte Telegram) |
| Dossier | `~/CoachOpti` | `~/gmao-plaisance` |
| Environnement | `~/.config/coachopti/env` | `~/.config/gmao-plaisance/env` |
| Web | Puma, port 3000 | Puma, port 3001 |
| Base | SQLite dans `storage/` | PostgreSQL (paquet Debian), données sur le SSD |
| Fichiers | | Active Storage `local`, dans `~/gmao-plaisance/storage` |
| Services | `coachopti-web`, `coachopti-telegram` | `gmao-plaisance-web` (Solid Queue dans Puma) |
| Sauvegarde | 3 h, Proton Drive | 3 h 30, Proton Drive (compte dédié) |
| Accès | `http://coachopti.local:3000`, maison | `http://gmao.local:3001` à la maison, `https://gmao.<tailnet>.ts.net` partout via Tailscale |

## Premier déploiement

Sur le Mac, depuis `~/code/blouazel/gmao-plaisance` :

1. Vérifier que le Pi démarre bien sur le SSD (`ssh coach@coachopti.local findmnt /` doit montrer `/dev/nvme0n1…`) : PostgreSQL range ses données dans `/var/lib/postgresql`.
2. Donner au Pi l'accès en lecture au dépôt : sur le Pi, `ssh-keygen -t ed25519 -f ~/.ssh/gmao_plaisance -N ""`, puis ajouter `~/.ssh/gmao_plaisance.pub` comme *Deploy key* (lecture seule) dans GitHub, Settings du dépôt `gmao-plaisance`. Ajouter dans `~/.ssh/config` du Pi :

   ```
   Host github-gmao
     HostName github.com
     IdentityFile ~/.ssh/gmao_plaisance
   ```

   puis `git clone git@github-gmao:blouazel/gmao-plaisance.git ~/gmao-plaisance`.
3. Sur le Pi : `cd ~/gmao-plaisance && bin/setup-pi`. Il installe PostgreSQL, libvips et jq, crée le rôle `gmao_plaisance`, le fichier d'environnement et ouvre le port 3001 au réseau de la maison.
4. Copier la clé Rails dans l'environnement du Pi, depuis le Mac :

   ```sh
   ssh coach@coachopti.local "sed -i 's/^RAILS_MASTER_KEY=.*/RAILS_MASTER_KEY=$(cat config/master.key)/' ~/.config/gmao-plaisance/env"
   ```

5. Depuis le Mac : `bin/deploy` (tests, puis `git pull`, gems, `db:prepare`, assets sur le Pi). La première fois, le redémarrage du service échoue car il n'est pas encore installé : c'est normal.
6. Sur le Pi : `bin/install-services`. L'app répond sur `http://gmao.local:3001`.
7. Créer le compte : ouvrir l'app et s'inscrire.

Ensuite, les mises en production se font toutes seules (section suivante).

## Mises en production

Le Pi se met à jour seul depuis GitHub, sans passer par le Mac et sans ouvrir de port :

1. Une pull request est fusionnée dans `main`.
2. La CI GitHub Actions passe sur `main` (style, sécurité, tests, tests système). Si tout est vert, son dernier job, `release`, avance la branche `production` sur ce commit. Si un contrôle échoue, `production` ne bouge pas et rien n'est déployé.
3. Sur le Pi, `gmao-plaisance-deploy.timer` lance `bin/auto-deploy` toutes les 5 minutes : il récupère `production` avec la *deploy key* et, s'il y a du nouveau, avance `main` du Pi dessus puis lance `bin/update-pi` (Ruby, gems, migrations, catalogue, assets, redémarrage de `gmao-plaisance-web`).

Une fusion est donc en ligne environ 10 à 15 minutes après, le temps de la CI puis du prochain passage du timer.

- Suivre : `journalctl -u gmao-plaisance-deploy` sur le Pi ; le commit en ligne est dans `~/gmao-plaisance/tmp/deployed-revision`.
- En cas d'échec, `coachopti-alert@` prévient sur Telegram. Le commit en échec n'est pas retenté à chaque passage (pas d'alerte toutes les 5 minutes) ; le commit suivant sur `production` l'est. Pour retenter le même : `FORCE=1 bin/auto-deploy` sur le Pi.
- GitHub injoignable : rien ne se passe, nouvel essai au passage suivant, sans alerte.
- Forcer tout de suite, depuis le Mac à la maison : `bin/deploy` (vérifications locales, puis `git pull` et `bin/update-pi` sur le Pi). Le timer voit ensuite que ce commit est déjà en ligne.

### Mise en place (une fois)

Sur le Pi, depuis `~/gmao-plaisance`, après la fusion qui apporte ce mécanisme et une fois la CI passée sur `main` (la branche `production` existe alors) :

```sh
git pull --ff-only
bin/install-services
sudo systemctl start gmao-plaisance-deploy
journalctl -u gmao-plaisance-deploy
```

Le premier passage redéploie le commit courant (aucun `tmp/deployed-revision` encore), puis les suivants ne font rien tant que `production` ne bouge pas.

## Adresses de l'app

GMAO Plaisance a ses propres noms, distincts de ceux de CoachOpti :

- à la maison : `http://gmao.local:3001`, nom publié en mDNS par `gmao-plaisance-mdns` (avahi) ;
- partout, y compris à la maison : `https://gmao.<tailnet>.ts.net`, via un nœud Tailscale dédié, `gmao`.

### Nœud Tailscale `gmao`

Le nœud Tailscale du Pi porte CoachOpti et son Funnel public (port 443) : GMAO n'y touche pas. `gmao-plaisance-tailscale` lance un second `tailscaled` en mode *userspace* (sans interface réseau, état dans `/var/lib/gmao-plaisance-tailscale`), qui apparaît dans le tailnet comme une machine à part nommée `gmao`. L'app n'est jamais exposée sur Internet.

1. Prérequis : Tailscale installé sur le Pi, MagicDNS et *HTTPS Certificates* activés dans la console Tailscale (DNS).
2. Sur le Pi : `bin/setup-pi`. Il installe le service et indique la commande de connexion, à lancer une fois :
   `sudo tailscale --socket=/run/gmao-plaisance-tailscale/tailscaled.sock up --hostname=gmao`, puis ouvrir le lien affiché.
3. Relancer `bin/setup-pi` : il publie l'app avec `tailscale serve` sur ce nœud et affiche son adresse.
4. Mettre cette adresse (sans `https://`) dans `APP_HOST` de `~/.config/gmao-plaisance/env`, et `APP_PROTOCOL=https` (liens des e-mails), puis `sudo systemctl restart gmao-plaisance-web`.
5. Sur le téléphone : Tailscale avec le même compte, ouvrir l'adresse et l'ajouter à l'écran d'accueil.

Pour agir sur ce nœud, toujours passer `--socket=/run/gmao-plaisance-tailscale/tailscaled.sock` à `tailscale` ; sans cette option, la commande vise le nœud de CoachOpti.

## E-mails (Brevo)

Les rappels d'entretien, le résumé du lundi et le lien « mot de passe oublié » partent par le SMTP de Brevo (offre gratuite, 300 e-mails par jour) : une IP résidentielle est mal acceptée par les messageries.

1. Créer un compte sur brevo.com.
2. Vérifier l'expéditeur : *Expéditeurs, domaines et IP dédiées* > *Expéditeurs* > *Ajouter un expéditeur*, avec l'adresse qui enverra les e-mails, puis saisir le code reçu.
3. Créer une clé SMTP : *SMTP & API* > onglet *SMTP* > *Générer une nouvelle clé SMTP*. Noter l'identifiant (`…@smtp-brevo.com`) et la clé (affichée une seule fois).
4. Sur le Pi, dans `~/.config/gmao-plaisance/env` (jamais dans git) :

   ```
   SMTP_ADDRESS=smtp-relay.brevo.com
   SMTP_PORT=587
   SMTP_USERNAME=…@smtp-brevo.com
   SMTP_PASSWORD=<clé SMTP>
   MAILER_FROM=<adresse vérifiée à l'étape 2, sans nom>
   APP_PROTOCOL=https
   ```

   puis `sudo systemctl restart gmao-plaisance-web`.
5. Dans l'app : cloche en haut > *Envoyer un e-mail d'essai*. S'il n'arrive pas, regarder les indésirables puis `journalctl -u gmao-plaisance-web | grep -i smtp` (erreur 535 : identifiant ou clé ; 450 « not yet activated » : demander l'activation de l'envoi transactionnel au support Brevo).

Les rappels sont vérifiés toutes les heures et partent à partir de 7 h, heure du compte ; un rappel qui n'a pas pu partir (SMTP indisponible) n'est pas noté comme envoyé et repart l'heure suivante.

## Sauvegardes

`bin/backup`, lancé chaque nuit à 3 h 30 par `gmao-plaisance-backup.timer` (rattrapé au démarrage si le Pi était éteint) :

- base de production : `pg_dump` compressé, vérifié, gardé 14 jours dans `~/backups/gmao-plaisance` ;
- copie sur Proton Drive, sur un compte dédié à GMAO Plaisance : dumps dans `GMAO-Plaisance/base` (60 jours), photos et factures dans `GMAO-Plaisance/fichiers` (ajoutées, jamais effacées) ;
- les bases cache, queue et cable ne sont pas sauvegardées : données passagères.

Mise en place du compte Proton, sur le Pi : `rclone config`, nouveau remote nommé `protondrive-gmao`, type `protondrive`, avec les identifiants du nouveau compte. Le remote `protondrive` de CoachOpti n'est pas touché. Puis tester avec `bin/backup` et vérifier sur Proton Drive.

En cas d'échec, `coachopti-alert@` prévient sur Telegram, comme pour CoachOpti. Journaux : `journalctl -u gmao-plaisance-backup`.

### Restaurer

```sh
sudo systemctl stop gmao-plaisance-web
set -a; . ~/.config/gmao-plaisance/env; set +a
rclone copy protondrive-gmao:GMAO-Plaisance/base/gmao-plaisance-AAAA-MM-JJ-HHMM.dump ~/restore/
PGPASSWORD=$GMAO_PLAISANCE_DATABASE_PASSWORD pg_restore --clean --if-exists --no-owner \
  -h localhost -U gmao_plaisance -d gmao_plaisance_production ~/restore/gmao-plaisance-*.dump
rclone copy protondrive-gmao:GMAO-Plaisance/fichiers ~/gmao-plaisance/storage
sudo systemctl start gmao-plaisance-web
```

## Points d'attention

- `bin/secure-pi` de CoachOpti remet le pare-feu à zéro : s'il est relancé, relancer ensuite `bin/setup-pi` pour rouvrir le port 3001 (ou ajouter ce port à `bin/secure-pi`).
- Les deux apps partagent la version de Ruby de mise : une montée de version de l'une installe la nouvelle sans retirer l'ancienne, rien ne casse.
- Mémoire : Puma + Solid Queue pour GMAO Plaisance prennent environ 300 à 400 Mo, PostgreSQL une centaine ; le Pi de 8 Go a de la marge.
