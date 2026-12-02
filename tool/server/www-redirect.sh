#!/bin/bash
# Sends https://www.space-cadet.nl/... to https://space-cadet.nl/... (301), so Google sees
# one host instead of two copies of the site. Same rule phin101.nl and fact-market.nl have.
# Run on the server with sudo:
#
#   sudo bash ~/space-cadet/www-redirect.sh
#
# Adds a few lines to the HTTPS vhost (written by certbot). Safe to run again; makes a
# backup first, tests the config, and puts the backup back if the live check fails.
# (http://www.space-cadet.nl already ends up here: certbot's rule sends it to https://www.)
#
# Test without touching Apache: CONF_DIR=<dir with the vhost> ARCHIVE_DIR=<dir> SKIP_APACHE=1
set -euo pipefail
export SITE=space-cadet.nl
DIR="${CONF_DIR:-/etc/apache2/sites-available}"
SSL="$DIR/$SITE-le-ssl.conf"
export MARK="One host: www goes to the bare domain"
ARCHIVE="${ARCHIVE_DIR:-/root/archive-$(date +%Y%m%d-%H%M%S)-space-cadet-www}"

[ -f "$SSL" ] || { echo "$SSL does not exist yet: switch HTTPS on first with setup_space_cadet.sh."; exit 1; }
if grep -q "$MARK" "$SSL"; then echo "Already in place: nothing to do."; exit 0; fi

mkdir -p "$ARCHIVE"
cp -p "$SSL" "$ARCHIVE/$SITE-le-ssl.conf"

# Insert the rule just before certbot's Include line (needs an existing Include).
grep -q '^Include /etc/letsencrypt/options-ssl-apache.conf' "$SSL" || { echo "Unexpected vhost layout, not touching it."; exit 1; }
perl -0pi -e 's{\nInclude /etc/letsencrypt/options-ssl-apache\.conf}{\n    # $ENV{MARK}.\n    RewriteEngine on\n    RewriteCond %{HTTP_HOST} ^www[.] [NC]\n    RewriteRule ^ https://$ENV{SITE}%{REQUEST_URI} [R=301,L]\n\nInclude /etc/letsencrypt/options-ssl-apache.conf}' "$SSL"
grep -q "$MARK" "$SSL" || { echo "Edit did not apply."; cp -p "$ARCHIVE/$SITE-le-ssl.conf" "$SSL"; exit 1; }

if [ -n "${SKIP_APACHE:-}" ]; then echo "SKIP_APACHE set: edited $SSL only."; exit 0; fi

restore() { cp -p "$ARCHIVE/$SITE-le-ssl.conf" "$SSL"; apache2ctl configtest >/dev/null 2>&1 && systemctl reload apache2; echo "Backup put back ($ARCHIVE)."; }
apache2ctl configtest || { restore; exit 1; }
systemctl reload apache2

# Live check: www must now answer 301 to the bare domain, the bare domain must stay 200.
www=$(curl -s -o /dev/null -w '%{http_code} %{redirect_url}' --max-time 15 --resolve "www.$SITE:443:127.0.0.1" "https://www.$SITE/play/?x=1" || true)
bare=$(curl -s -o /dev/null -w '%{http_code}' --max-time 15 --resolve "$SITE:443:127.0.0.1" "https://$SITE/" || true)
echo "www -> $www"; echo "bare -> $bare"
if [ "$www" != "301 https://$SITE/play/?x=1" ] || [ "$bare" != "200" ]; then restore; exit 1; fi
echo "Done. Backup: $ARCHIVE. Undo: sudo cp -p $ARCHIVE/$SITE-le-ssl.conf $SSL && sudo systemctl reload apache2"
