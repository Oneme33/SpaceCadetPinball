<?php
// The online high scores: this week, this year and all time, Normal and Easy apart, the same
// lists for the web game and the Android app.
//
//   GET  /api/scores.php?mode=normal|easy
//        → {"week": [{"i": "ABC", "s": 1234500, "d": "2026-12-10"}, …], "year": […], "all": […]}
//          (top 10 each, best first; d is the day it was played)
//   POST /api/scores.php  {"mode": "normal", "initials": "ABC", "score": 1234500, "platform": "web"}
//        → {"week": 3, "year": 12, "all": null} (the place in each top 10, null when outside it)
//          400 for a bad entry, 429 after too many in an hour.
//
// No names, accounts or cookies: three letters and a score. Against flooding, a keyed hash
// of the IP address is kept for a day (score_guard); the address itself is never stored.
// Settings outside the web root: /var/www/space-cadet.nl/scores/config.php (setup-scores.sh).
declare(strict_types=1);

const TOP = 10;
const PER_HOUR = 30;
const MAX_SCORE = 999999999;
// Three letters that should not be on the board (English and Dutch).
const BLOCKED = ['ASS', 'CUM', 'FAG', 'FUC', 'FUK', 'FCK', 'KKK', 'NIG', 'NGR', 'SEX', 'TIT', 'DIK', 'PIK', 'KUT', 'LUL', 'HOE', 'WTF', 'NSB', 'NZI'];

header('Cache-Control: no-store');
header('X-Robots-Tag: noindex');
header('Content-Type: application/json; charset=utf-8');

function reply(int $status, mixed $body = null): never
{
    http_response_code($status);
    if ($body !== null) {
        echo json_encode($body);
    }
    exit;
}

$configFile = dirname((string) ($_SERVER['DOCUMENT_ROOT'] ?? '')) . '/scores/config.php';
if (!is_readable($configFile)) {
    reply(503, ['error' => 'not set up']);
}
$config = require $configFile;
$zone = new DateTimeZone('Europe/Amsterdam');
$now = new DateTimeImmutable('now', $zone);
$weekStart = $now->modify('monday this week')->setTime(0, 0)->format('Y-m-d H:i:s');
$yearStart = $now->format('Y') . '-01-01 00:00:00';

mysqli_report(MYSQLI_REPORT_ERROR | MYSQLI_REPORT_STRICT);
try {
    $db = @new mysqli($config['host'], $config['user'], $config['password'], $config['database']);
    $db->set_charset('utf8mb4');
} catch (mysqli_sql_exception $error) {
    error_log('scores.php: ' . $error->getMessage());
    reply(503, ['error' => 'database']);
}

/** The top 10 of [mode] since [since] (null: all time). Arcade style: every entry counts, also a second one by the same letters. */
function top(mysqli $db, string $mode, ?string $since): array
{
    $rows = $db->execute_query(
        'SELECT initials, score, DATE(at) AS day FROM scores
         WHERE mode = ? AND (? IS NULL OR at >= ?) ORDER BY score DESC, at ASC LIMIT ' . TOP,
        [$mode, $since, $since]
    )->fetch_all(MYSQLI_ASSOC);
    return array_map(fn ($r) => ['i' => $r['initials'], 's' => (int) $r['score'], 'd' => $r['day']], $rows);
}

/**
 * The place [score] played now would take in the top 10 since [since], or null. An equal
 * score played earlier stays ahead (the lists order by score, then time), hence >=.
 */
function place(mysqli $db, string $mode, ?string $since, int $score): ?int
{
    $better = (int) $db->execute_query(
        'SELECT COUNT(*) FROM scores WHERE mode = ? AND (? IS NULL OR at >= ?) AND score >= ?',
        [$mode, $since, $since, $score]
    )->fetch_row()[0];
    return $better < TOP ? $better + 1 : null;
}

$method = $_SERVER['REQUEST_METHOD'] ?? '';
try {
    if ($method === 'GET') {
        $mode = ($_GET['mode'] ?? '') === 'easy' ? 'easy' : 'normal';
        reply(200, [
            'week' => top($db, $mode, $weekStart),
            'year' => top($db, $mode, $yearStart),
            'all' => top($db, $mode, null),
        ]);
    }
    if ($method !== 'POST') {
        reply(405);
    }
    $input = json_decode((string) file_get_contents('php://input', false, null, 0, 1024), true);
    $mode = $input['mode'] ?? null;
    $initials = is_string($input['initials'] ?? null) ? strtoupper($input['initials']) : '';
    $score = $input['score'] ?? null;
    $platform = $input['platform'] ?? null;
    if (!in_array($mode, ['normal', 'easy'], true) || !preg_match('/^[A-Z]{3}$/', $initials)
        || !is_int($score) || $score < 1 || $score > MAX_SCORE
        || !in_array($platform, ['web', 'android'], true)) {
        reply(400, ['error' => 'bad entry']);
    }
    if (in_array($initials, BLOCKED, true)) {
        reply(400, ['error' => 'initials']);
    }

    // Flooding: at most PER_HOUR entries an hour from one address.
    $guard = hash_hmac('sha256', (string) ($_SERVER['REMOTE_ADDR'] ?? ''), $config['guard_secret'], true);
    $guard = substr($guard, 0, 16);
    $db->execute_query('DELETE FROM score_guard WHERE at < ?', [$now->modify('-1 day')->format('Y-m-d H:i:s')]);
    $recent = (int) $db->execute_query(
        'SELECT COUNT(*) FROM score_guard WHERE hash = ? AND at >= ?',
        [$guard, $now->modify('-1 hour')->format('Y-m-d H:i:s')]
    )->fetch_row()[0];
    if ($recent >= PER_HOUR) {
        reply(429, ['error' => 'too many']);
    }

    $places = [
        'week' => place($db, $mode, $weekStart, $score),
        'year' => place($db, $mode, $yearStart, $score),
        'all' => place($db, $mode, null, $score),
    ];
    $db->execute_query('INSERT INTO score_guard (hash, at) VALUES (?, ?)', [$guard, $now->format('Y-m-d H:i:s')]);
    $db->execute_query(
        'INSERT INTO scores (at, mode, initials, score, platform) VALUES (?, ?, ?, ?, ?)',
        [$now->format('Y-m-d H:i:s'), $mode, $initials, $score, $platform]
    );
    reply(200, $places);
} catch (mysqli_sql_exception $error) {
    error_log('scores.php: ' . $error->getMessage());
    reply(503, ['error' => 'database']);
}
