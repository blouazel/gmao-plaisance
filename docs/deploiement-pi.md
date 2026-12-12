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
| Accès | `http://coachopti.local:3000`, maison | `http://coachopti.local:3001` à la maison, `https://<pi>.<tailnet>.ts.net:8443` partout via Tailscale |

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
6. Sur le Pi : `bin/install-services`. L'app répond sur `http://coachopti.local:3001`.
7. Créer le compte : ouvrir l'app et s'inscrire.

Ensuite, chaque mise en production se fait par `bin/deploy` depuis le Mac.

## Accès hors de la maison : Tailscale

Tailscale relie le Pi et le téléphone dans un réseau privé chiffré : l'app n'est jamais exposée sur Internet et aucun port de la box n'est ouvert.

1. Sur le Pi : `curl -fsSL https://tailscale.com/install.sh | sh`, puis `sudo tailscale up` et ouvrir le lien affiché pour se connecter.
2. Dans la console Tailscale (DNS) : activer MagicDNS et *HTTPS Certificates*.
3. Sur le Pi : relancer `bin/setup-pi`. Il publie l'app avec `tailscale serve` sur le port 8443 et affiche son adresse `https://….ts.net:8443`. Le port 443 reste à CoachOpti (son Funnel public) : ne jamais lancer `tailscale serve` sans `--https=8443` pour GMAO, cela remplacerait le Funnel de CoachOpti.
4. Mettre cette adresse (sans `https://`, avec `:8443`) dans `APP_HOST` de `~/.config/gmao-plaisance/env`, puis `sudo systemctl restart gmao-plaisance-web`.
5. Installer Tailscale sur le téléphone avec le même compte, ouvrir l'adresse et l'ajouter à l'écran d'accueil.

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
