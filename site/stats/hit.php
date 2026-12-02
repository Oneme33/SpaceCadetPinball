<?php
// Receives one page view, one click that leaves the site or one named action from the website
// and adds one to that day's counter. Stores no IP address, browser string or identifier.
//
// The same file runs on film-atlas.nl and space-cadet.nl. The database settings live outside
// the web root (<site>/stats/config.php, next to www/), written by setup-stats.sh, where a
// deploy's rsync --delete never reaches.
declare(strict_types=1);

header('Cache-Control: no-store');
header('X-Robots-Tag: noindex');

function done(int $status): never
{
    http_response_code($status);
    exit;
}

if (($_SERVER['REQUEST_METHOD'] ?? '') !== 'POST') {
    done(405);
}

// Crawlers and previews are not readers.
$agent = $_SERVER['HTTP_USER_AGENT'] ?? '';
if ($agent === '' || preg_match('/bot|crawl|spider|slurp|headless|lighthouse|preview|monitor/i', $agent)) {
    done(204);
}

$input = json_decode((string) file_get_contents('php://input', false, null, 0, 2048), true);
if (!is_array($input)) {
    done(400);
}

$path = is_string($input['p'] ?? null) ? $input['p'] : '';
if (strlen($path) > 160 || !preg_match('#^/[a-z0-9/_+\-]*$#', $path)) {
    done(400);
}

function host(mixed $value): string
{
    $host = is_string($value) ? strtolower($value) : '';
    return preg_match('/^[a-z0-9.\-]{1,100}$/', $host) ? preg_replace('/^www\./', '', $host) : '';
}

$configFile = dirname($_SERVER['DOCUMENT_ROOT'] ?? '') . '/stats/config.php';
if (!is_readable($configFile)) {
    done(204);
}
$config = require $configFile;
$day = (new DateTimeImmutable('now', new DateTimeZone('Europe/Amsterdam')))->format('Y-m-d');

mysqli_report(MYSQLI_REPORT_STRICT); // exceptions only: no warning text in the response

/** Adds one to the row for these values, creating it on the first count of the day. */
function addOne(mysqli $db, string $sql, string $types, array $values): void
{
    $statement = $db->prepare($sql);
    $statement->bind_param($types, ...$values);
    $statement->execute();
    $statement->close();
}

try {
    // @: a refused connection also raises a warning; the exception below is all that is wanted.
    $db = @new mysqli($config['host'], $config['user'], $config['password'], $config['database']);
    $db->set_charset('utf8mb4');
    $type = $input['t'] ?? '';

    if ($type === 'view') {
        $device = in_array($input['d'] ?? '', ['phone', 'tablet', 'desktop'], true) ? $input['d'] : 'desktop';
        $entry = ($input['e'] ?? false) === true;
        addOne(
            $db,
            'INSERT INTO page_days (day, path, device, entry, referrer, n)
             VALUES (?, ?, ?, ?, ?, 1) ON DUPLICATE KEY UPDATE n = n + 1',
            'sssis',
            [$day, $path, $device, $entry ? 1 : 0, $entry ? host($input['r'] ?? '') : '']
        );
    } elseif ($type === 'out') {
        $target = host($input['h'] ?? '');
        if ($target === '') {
            done(400);
        }
        addOne(
            $db,
            'INSERT INTO outbound_days (day, host, path, n)
             VALUES (?, ?, ?, 1) ON DUPLICATE KEY UPDATE n = n + 1',
            'sss',
            [$day, $target, $path]
        );
    } elseif ($type === 'evt') {
        $name = is_string($input['n'] ?? null) ? $input['n'] : '';
        if (!preg_match('/^[a-z0-9\-]{1,40}$/', $name)) {
            done(400);
        }
        addOne(
            $db,
            'INSERT INTO event_days (day, name, path, n)
             VALUES (?, ?, ?, 1) ON DUPLICATE KEY UPDATE n = n + 1',
            'sss',
            [$day, $name, $path]
        );
    } else {
        done(400);
    }
} catch (mysqli_sql_exception $error) {
    // A count that does not land is not worth an error in the reader's console, but the
    // server's log should know why (a wrong password, a missing table).
    error_log('stats/hit.php: ' . $error->getMessage());
}

done(204);
