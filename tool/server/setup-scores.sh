#!/usr/bin/env bash
# One-off (safe to run again): the database of the online high scores (site/api/scores.php).
#
#   sudo bash ~/space-cadet/setup-scores.sh
#
# Database space_cadet_scores + user space_cadet_scores (SELECT, INSERT, DELETE only), the
# tables, and /var/www/space-cadet.nl/scores/config.php (beheer:www-data, 640, outside the web
# root, so the site's rsync --delete never reaches it). Then asks the live API for the lists.
# Undo: sudo mysql -e "DROP DATABASE space_cadet_scores; DROP USER space_cadet_scores@localhost"
#       sudo rm -r /var/www/space-cadet.nl/scores
set -euo pipefail
[ "$(id -u)" -eq 0 ] || { echo "Draai dit met sudo." >&2; exit 1; }

DIR=/var/www/space-cadet.nl/scores
CONFIG=$DIR/config.php
password=$(openssl rand -base64 30 | tr -dc 'A-Za-z0-9' | head -c 32)
guard=$(openssl rand -hex 32)

mysql <<SQL
CREATE DATABASE IF NOT EXISTS space_cadet_scores CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
CREATE USER IF NOT EXISTS 'space_cadet_scores'@'localhost' IDENTIFIED BY '$password';
ALTER USER 'space_cadet_scores'@'localhost' IDENTIFIED BY '$password';
GRANT SELECT, INSERT, DELETE ON space_cadet_scores.* TO 'space_cadet_scores'@'localhost';
USE space_cadet_scores;
-- Every entry: three letters, a score, when (Europe/Amsterdam), Normal or Easy, web or app.
CREATE TABLE IF NOT EXISTS scores (
  id       int unsigned NOT NULL AUTO_INCREMENT,
  at       datetime     NOT NULL,
  mode     enum('normal','easy') NOT NULL,
  initials char(3)      NOT NULL,
  score    int unsigned NOT NULL,
  platform enum('web','android') NOT NULL,
  PRIMARY KEY (id),
  KEY board (mode, score),
  KEY recent (mode, at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
-- A keyed hash of the address per entry, against flooding; rows go after a day.
CREATE TABLE IF NOT EXISTS score_guard (
  hash binary(16) NOT NULL,
  at   datetime   NOT NULL,
  KEY hash (hash, at),
  KEY at (at)
) ENGINE=InnoDB;
SQL

# Keep the guard secret of an earlier run, so its hashes still match.
if [ -r "$CONFIG" ]; then
  old=$(php -r '$c = require $argv[1]; echo $c["guard_secret"] ?? "";' "$CONFIG")
  [ -n "$old" ] && guard=$old
fi
install -d -o beheer -g www-data -m 750 "$DIR"
php -r '
  $config = ["host" => "localhost", "user" => "space_cadet_scores", "password" => $argv[1],
    "database" => "space_cadet_scores", "guard_secret" => $argv[2]];
  file_put_contents($argv[3], "<?php\nreturn " . var_export($config, true) . ";\n");
' "$password" "$guard" "$CONFIG"
chown beheer:www-data "$CONFIG"
chmod 640 "$CONFIG"
echo "Database en $CONFIG klaar."

answer=$(curl -s --max-time 15 --resolve space-cadet.nl:443:127.0.0.1 -w ' %{http_code}' 'https://space-cadet.nl/api/scores.php?mode=normal' || true)
case "$answer" in
  *' 200') echo "API werkt: ${answer% *}" ;;
  *' 404') echo "API nog niet online: zet de site eerst online (tool/deploy_site.sh) en draai dit opnieuw." ;;
  *) echo "API antwoordt niet goed: $answer" >&2; exit 1 ;;
esac
