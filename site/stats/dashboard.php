<?php
// The visit counts at a glance, behind a password: https://<site>/stats/dashboard.php
// The password is set by setup-stats.sh; any user name works. The same file runs on
// film-atlas.nl and space-cadet.nl: the site's name comes from stats/config.php.
declare(strict_types=1);

header('Cache-Control: no-store');
header('X-Robots-Tag: noindex, nofollow');
header('Content-Type: text/html; charset=utf-8');

$configFile = dirname($_SERVER['DOCUMENT_ROOT'] ?? '') . '/stats/config.php';
if (!is_readable($configFile)) {
    http_response_code(503);
    exit('Statistiek is nog niet ingericht: draai setup-stats.sh op de server.');
}
$config = require $configFile;
$site = (string) ($config['site'] ?? 'Site');

if (!password_verify($_SERVER['PHP_AUTH_PW'] ?? '', $config['dashboard_hash'])) {
    usleep(700000); // slows down guessing
    header('WWW-Authenticate: Basic realm="' . $site . ' statistiek", charset="UTF-8"');
    http_response_code(401);
    exit('Wachtwoord nodig.');
}

$days = in_array((int) ($_GET['dagen'] ?? 30), [1, 7, 30, 90, 365], true) ? (int) ($_GET['dagen'] ?? 30) : 30;
$since = (new DateTimeImmutable('now', new DateTimeZone('Europe/Amsterdam')))
    ->modify('-' . ($days - 1) . ' days')->format('Y-m-d');

mysqli_report(MYSQLI_REPORT_STRICT); // exceptions only: no warning text in the response
$db = new mysqli($config['host'], $config['user'], $config['password'], $config['database']);
$db->set_charset('utf8mb4');

/** All rows of a query that takes the first day as its only value. */
function rows(mysqli $db, string $sql, string $since): array
{
    $statement = $db->prepare($sql);
    $statement->bind_param('s', $since);
    $statement->execute();
    $result = $statement->get_result()->fetch_all(MYSQLI_ASSOC);
    $statement->close();
    return $result;
}

$totals = rows($db, 'SELECT SUM(n) AS views, SUM(entry * n) AS visits FROM page_days WHERE day >= ?', $since)[0];
$clicks = (int) (rows($db, 'SELECT SUM(n) AS n FROM outbound_days WHERE day >= ?', $since)[0]['n'] ?? 0);
$actions = (int) (rows($db, 'SELECT SUM(n) AS n FROM event_days WHERE day >= ?', $since)[0]['n'] ?? 0);
$perDay = rows($db, 'SELECT day, SUM(n) AS views, SUM(entry * n) AS visits FROM page_days WHERE day >= ? GROUP BY day ORDER BY day DESC', $since);
$pages = rows($db, 'SELECT path, SUM(n) AS views, SUM(entry * n) AS entries FROM page_days WHERE day >= ? GROUP BY path ORDER BY views DESC LIMIT 40', $since);
$sources = rows($db, "SELECT IF(referrer = '', '(direct of onbekend)', referrer) AS source, SUM(n) AS visits FROM page_days WHERE day >= ? AND entry = 1 GROUP BY source ORDER BY visits DESC LIMIT 25", $since);
$devices = rows($db, 'SELECT device, SUM(entry * n) AS visits FROM page_days WHERE day >= ? GROUP BY device ORDER BY visits DESC', $since);
$events = rows($db, 'SELECT name, SUM(n) AS times FROM event_days WHERE day >= ? GROUP BY name ORDER BY times DESC LIMIT 40', $since);
$outbound = rows($db, 'SELECT host, SUM(n) AS clicks FROM outbound_days WHERE day >= ? GROUP BY host ORDER BY clicks DESC LIMIT 25', $since);

/** Readable names for the actions the sites count; anything else is shown as it was sent. */
const ACTION_LABELS = [
    'play-button' => 'Geklikt op "Play in your browser"',
    'play-start' => 'Spel gestart op de pagina',
    'play-fullscreen' => 'Spel op volledig scherm geopend',
    'apk-download' => 'Android-app gedownload',
    'apk-download-android' => 'Android-app gedownload (Android-pagina)',
    'game-start' => 'Potje begonnen (webversie)',
    'game-over' => 'Potje uitgespeeld (webversie)',
    'support-top' => 'Doneerknop bovenaan homepage',
    'support-bottom' => 'Doneerknop onderaan homepage',
    'support-how-to-play' => 'Doneerknop op How to play',
    'support-missions' => 'Doneerknop op Missions',
    'support-android' => 'Doneerknop op Android-pagina',
    'support-game-over' => 'Doneerknop in game over (spel)',
    'support-menu' => 'Doneerknop in pauzemenu (spel)',
    'play-from-how-to-play' => 'Spelen vanaf How to play',
    'play-from-missions' => 'Spelen vanaf Missions',
    'play-from-android' => 'Spelen vanaf Android-pagina',
    'play-from-faq' => 'Spelen vanaf Q&A',
    'support-faq' => 'Doneerknop op Q&A',
    'film-open' => 'Film geopend',
    'country-open' => 'Land geopend',
    'dialog-import' => 'Venster: gegevens importeren',
    'dialog-collection' => 'Venster: collectie',
    'dialog-stats' => 'Venster: reisstatistiek',
    'dialog-about' => 'Venster: over Film Atlas',
    'dialog-tips' => 'Venster: tips',
    'dialog-locations' => 'Venster: locaties',
    'dialog-local-import' => 'Venster: lokaal importeren',
    'dialog-letterboxd' => 'Venster: Letterboxd',
    'dialog-icheckmovies' => 'Venster: iCheckMovies',
    'dialog-add' => 'Venster: film toevoegen',
    'dialog-admin' => 'Venster: inloggen',
];

function e(mixed $value): string
{
    return htmlspecialchars((string) $value, ENT_QUOTES, 'UTF-8');
}

/** A table with a bar behind the last column, scaled to its largest value. */
function table(array $rows, array $columns, array $labels = []): string
{
    if (!$rows) {
        return '<p class="leeg">Nog niets geteld.</p>';
    }
    $keys = array_keys($columns);
    $measure = end($keys);
    $max = max(array_map(fn ($row) => (int) $row[$measure], $rows)) ?: 1;
    $html = '<table><tr>';
    foreach ($columns as $label) {
        $html .= '<th>' . e($label) . '</th>';
    }
    $html .= '</tr>';
    foreach ($rows as $row) {
        $html .= '<tr>';
        foreach ($keys as $key) {
            $cell = e($key === $keys[0] ? ($labels[$row[$key]] ?? $row[$key]) : $row[$key]);
            if ($key === $measure) {
                $width = round(100 * (int) $row[$key] / $max);
                $html .= "<td class=\"getal\"><span class=\"balk\" style=\"width:{$width}%\"></span><span>{$cell}</span></td>";
            } else {
                $html .= "<td>{$cell}</td>";
            }
        }
        $html .= '</tr>';
    }
    return $html . '</table>';
}
?>
<!doctype html>
<html lang="nl">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="robots" content="noindex, nofollow">
<title><?= e($site) ?> · statistiek</title>
<style>
  :root { color-scheme: light dark; --bg: #f6f5f2; --ink: #16171a; --muted: #5d6068; --line: #dddbd5; --bar: #dfe6ff; --accent: #2f5bea; }
  @media (prefers-color-scheme: dark) { :root { --bg: #111214; --ink: #ececec; --muted: #9a9ca3; --line: #2a2c31; --bar: #263256; --accent: #7c9bff; } }
  body { margin: 0; background: var(--bg); color: var(--ink); font: 15px/1.5 -apple-system, system-ui, sans-serif; }
  main { max-width: 960px; margin: 0 auto; padding: 24px 16px 64px; }
  h1 { font-weight: 600; font-size: 26px; margin: 0 0 4px; }
  h2 { font-size: 13px; letter-spacing: .08em; text-transform: uppercase; color: var(--muted); margin: 32px 0 8px; }
  nav a { color: var(--accent); margin-right: 12px; }
  nav a.actief { font-weight: 600; text-decoration: none; color: var(--ink); }
  .cijfers { display: grid; grid-template-columns: repeat(4, 1fr); gap: 12px; margin-top: 20px; }
  .cijfers div { border: 1px solid var(--line); border-radius: 12px; padding: 12px 16px; }
  .cijfers b { display: block; font-size: 28px; font-weight: 500; }
  .cijfers span { color: var(--muted); font-size: 13px; }
  .twee { display: grid; grid-template-columns: 1fr 1fr; gap: 24px; }
  table { width: 100%; border-collapse: collapse; }
  th { text-align: left; font-weight: 500; color: var(--muted); font-size: 13px; border-bottom: 1px solid var(--line); padding: 4px 0; }
  td { border-bottom: 1px solid var(--line); padding: 5px 8px 5px 0; word-break: break-all; }
  td.getal { position: relative; width: 30%; text-align: right; }
  td.getal span:last-child { position: relative; }
  .balk { position: absolute; right: 0; top: 4px; bottom: 4px; background: var(--bar); border-radius: 3px; }
  .leeg, footer { color: var(--muted); }
  @media (max-width: 640px) { .twee { grid-template-columns: 1fr; } .cijfers { grid-template-columns: 1fr 1fr; } }
</style>
</head>
<body>
<main>
  <h1><?= e($site) ?> · statistiek</h1>
  <nav>
    <?php foreach ([1 => 'Vandaag', 7 => '7 dagen', 30 => '30 dagen', 90 => '90 dagen', 365 => 'Jaar'] as $value => $label): ?>
      <a href="?dagen=<?= $value ?>" class="<?= $value === $days ? 'actief' : '' ?>"><?= e($label) ?></a>
    <?php endforeach; ?>
  </nav>

  <div class="cijfers">
    <div><b><?= e((int) $totals['visits']) ?></b><span>bezoeken</span></div>
    <div><b><?= e((int) $totals['views']) ?></b><span>paginaweergaven</span></div>
    <div><b><?= e($actions) ?></b><span>acties</span></div>
    <div><b><?= e($clicks) ?></b><span>kliks naar buiten</span></div>
  </div>

  <h2>Acties</h2>
  <?= table($events, ['name' => 'Actie', 'times' => 'Keer'], ACTION_LABELS) ?>

  <div class="twee">
    <section>
      <h2>Pagina's</h2>
      <?= table($pages, ['path' => 'Pagina', 'entries' => 'Binnenkomst', 'views' => 'Weergaven']) ?>
      <h2>Toestel</h2>
      <?= table($devices, ['device' => 'Toestel', 'visits' => 'Bezoeken']) ?>
    </section>
    <section>
      <h2>Waar bezoekers vandaan komen</h2>
      <?= table($sources, ['source' => 'Bron', 'visits' => 'Bezoeken']) ?>
      <h2>Kliks naar buiten</h2>
      <?= table($outbound, ['host' => 'Site', 'clicks' => 'Kliks']) ?>
    </section>
  </div>

  <h2>Per dag</h2>
  <?= table($perDay, ['day' => 'Dag', 'views' => 'Weergaven', 'visits' => 'Bezoeken']) ?>

  <footer><p>Tellingen per dag, zonder cookies en zonder IP-adressen. Een bezoek is de eerste pagina na het openen van de site.</p></footer>
</main>
</body>
</html>
