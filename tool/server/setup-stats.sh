#!/usr/bin/env bash
# One-off: the visit counter and its overview for film-atlas.nl and space-cadet.nl
# (stats/hit.php and stats/dashboard.php in each site, same files as phin101.nl's counter in
# idea). The same file lives in the Film Atlas repo (deploy/server/) and the Space Cadet repo
# (tool/server/), next to stats-schema.sql.
#
# Run on the server with sudo, after the sites are deployed with their stats/ folder:
#
#   sudo bash ~/stats-setup/setup-stats.sh                       # both sites
#   sudo bash ~/stats-setup/setup-stats.sh film-atlas.nl         # one of them
#
# Per site: a database (film_atlas_stats, space_cadet_stats) with a user that can only
# read, insert and update its own tables, and the settings in /var/www/<site>/stats/config.php,
# outside the web root where a deploy's rsync --delete never reaches. Asks once for the
# overview's password (any user name works; the same password for the sites you list).
# Then it tests the whole chain itself and removes its test count. Safe to run again: the
# tables and users stay, and a new run sets new database passwords and a new overview password.
#
# Undo, per site: sudo mysql -e "DROP DATABASE film_atlas_stats; DROP USER film_atlas_stats@localhost"
#                 sudo rm -r /var/www/film-atlas.nl/stats
set -euo pipefail

[ "$(id -u)" -eq 0 ] || { echo "Draai dit met sudo." >&2; exit 1; }

HERE=$(cd "$(dirname "$0")" && pwd)
SCHEMA="$HERE/stats-schema.sql"
[ -f "$SCHEMA" ] || { echo "stats-schema.sql hoort naast dit script te staan." >&2; exit 1; }

# Database/user name and the name shown in the overview, per site.
declare -A DB=( [film-atlas.nl]=film_atlas_stats [space-cadet.nl]=space_cadet_stats )
declare -A NAME=( [film-atlas.nl]="Film Atlas" [space-cadet.nl]="Space Cadet" )

SITES=("$@")
[ ${#SITES[@]} -gt 0 ] || SITES=(film-atlas.nl space-cadet.nl)
for site in "${SITES[@]}"; do
  [ -n "${DB[$site]:-}" ] || { echo "Onbekende site: $site (kies film-atlas.nl of space-cadet.nl)." >&2; exit 1; }
  [ -d "/var/www/$site/www" ] || { echo "/var/www/$site/www bestaat niet." >&2; exit 1; }
done

read -rsp "Kies een wachtwoord voor het statistiekoverzicht (${SITES[*]}): " DASHBOARD
echo
[ ${#DASHBOARD} -ge 10 ] || { echo "Minstens tien tekens." >&2; exit 1; }

for site in "${SITES[@]}"; do
  db=${DB[$site]}
  dir=/var/www/$site/stats
  db_password=$(openssl rand -base64 30 | tr -dc 'A-Za-z0-9' | head -c 32)

  mysql <<SQL
CREATE DATABASE IF NOT EXISTS $db CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
CREATE USER IF NOT EXISTS '$db'@'localhost' IDENTIFIED BY '$db_password';
ALTER USER '$db'@'localhost' IDENTIFIED BY '$db_password';
GRANT SELECT, INSERT, UPDATE ON $db.* TO '$db'@'localhost';
SQL
  mysql "$db" < "$SCHEMA"

  install -d -o beheer -g www-data -m 750 "$dir"
  # Written by PHP so the passwords need no shell quoting.
  php -r '
    $config = [
      "host" => "localhost",
      "user" => $argv[1],
      "password" => $argv[2],
      "database" => $argv[1],
      "site" => $argv[3],
      "dashboard_hash" => password_hash($argv[4], PASSWORD_DEFAULT),
    ];
    file_put_contents($argv[5], "<?php\nreturn " . var_export($config, true) . ";\n");
  ' "$db" "$db_password" "${NAME[$site]}" "$DASHBOARD" "$dir/config.php"
  chown beheer:www-data "$dir/config.php"
  chmod 640 "$dir/config.php"
  echo "$site: database $db en $dir/config.php klaar."

  # Test the chain as the web server sees it: count, table, overview with and without password.
  url=https://$site/stats
  call() { curl -s --max-time 15 --resolve "$site:443:127.0.0.1" "$@"; }
  hit=$(call -o /dev/null -w '%{http_code}' -X POST -H 'Content-Type: application/json' \
    -A 'Mozilla/5.0 (setup selftest)' --data '{"t":"evt","n":"selftest","p":"/"}' "$url/hit.php" || true)
  if [ "$hit" = 204 ]; then
    n=$(mysql -N "$db" -e "SELECT COALESCE(SUM(n), 0) FROM event_days WHERE name = 'selftest'")
    mysql "$db" -e "DELETE FROM event_days WHERE name = 'selftest'"
    closed=$(call -o /dev/null -w '%{http_code}' "$url/dashboard.php" || true)
    open=$(call -o /dev/null -w '%{http_code}' -u "x:$DASHBOARD" "$url/dashboard.php" || true)
    if [ "${n:-0}" -ge 1 ] && [ "$closed" = 401 ] && [ "$open" = 200 ]; then
      echo "$site: zelftest OK (telling aangekomen, overzicht dicht zonder wachtwoord en open met)."
    else
      echo "$site: ZELFTEST MISLUKT: telling=${n:-0} zonder wachtwoord=$closed met wachtwoord=$open" >&2
    fi
  else
    echo "$site: hit.php antwoordde $hit: is de site met zijn stats/-map al gedeployd? Deploy en draai dit script opnieuw." >&2
  fi
done

# The server's own change log, as for every change here.
README=/home/beheer/scripts/README.md
if [ -f "$README" ] && ! grep -q "film_atlas_stats" "$README"; then
  ROW='| @DATE@ | **Bezoekstatistiek film-atlas.nl en space-cadet.nl**: databases `film_atlas_stats` en `space_cadet_stats`, elk met een gebruiker met alleen SELECT/INSERT/UPDATE; instellingen in `/var/www/<site>/stats/config.php` (beheer:www-data, 640, buiten de webroot). Teller en overzicht zijn `stats/hit.php` en `stats/dashboard.php` in de sites zelf en gaan mee met hun deploy. Geen cookies, geen IP-adressen. Setup: `~/stats-setup/setup-stats.sh` | `sudo mysql -e "DROP DATABASE film_atlas_stats; DROP USER film_atlas_stats@localhost; DROP DATABASE space_cadet_stats; DROP USER space_cadet_stats@localhost"`, `sudo rm -r /var/www/film-atlas.nl/stats /var/www/space-cadet.nl/stats` |'
  ROW=${ROW//@DATE@/$(date +%F)}
  # As the last row of the change table, which ends at the blank line before
  # "## Goed om te weten". Rewritten in place, so the file keeps its owner.
  awk -v row="$ROW" '
    { line[NR] = $0 }
    /^## Goed om te weten/ && !at { at = NR }
    END {
      last = at - 1
      while (last > 0 && line[last] == "") last--
      for (i = 1; i <= NR; i++) { print line[i]; if (i == last) print row }
    }' "$README" > "$README.new"
  cat "$README.new" > "$README"
  rm "$README.new"
fi

echo "STATS-SETUP-OK"
for site in "${SITES[@]}"; do echo "  overzicht: https://$site/stats/dashboard.php"; done
