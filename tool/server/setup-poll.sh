#!/usr/bin/env bash
# One-off (safe to run again), no sudo: the file that keeps the votes of the poll on /vote/
# (site/api/poll.php), next to the high scores' config, outside the web root.
#
#   ssh beheer@134.209.201.232 'bash -s' < tool/server/setup-poll.sh
#
# Undo: rm /var/www/space-cadet.nl/scores/poll.json
set -euo pipefail
FILE=/var/www/space-cadet.nl/scores/poll.json
[ -e "$FILE" ] || echo '{}' > "$FILE"
# beheer is not in the www-data group, so Apache can only write it as "other".
# Safe: the scores/ folder (beheer:www-data, 750) lets only beheer and Apache in.
chmod 666 "$FILE"
ls -l "$FILE"
