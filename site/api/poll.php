<?php
// The poll on /vote/: which classic pinball game, no longer sold anywhere, to rebuild next.
//
//   GET  /api/poll.php                        → {"votes": {"fulltilt": 12, …}, "total": 40, "mine": [], "max": 3}
//   POST /api/poll.php  {"choice": "fulltilt"} → the same, with the choice added to "mine", or
//                                               taken off when it was already there
//                                               400 for an unknown choice, 409 when "mine" is full
//
// Up to MAX games per address, each a vote that can be taken back; "total" counts every vote
// cast. As scores.php does, only a keyed hash of the address is kept, never the address itself. The votes live outside the web root, in
// /var/www/space-cadet.nl/scores/poll.json (made once by tool/server/setup-poll.sh, no sudo),
// so the site's rsync --delete never reaches them.
declare(strict_types=1);

const MAX = 3;
const CHOICES = ['fulltilt', 'fulltilt2', 'ultra3d', 'extreme', 'psycho', 'hyper3d', 'mspa', 'absolute'];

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

function result(array $votes, array $mine): array
{
    $out = [];
    foreach (CHOICES as $c) {
        $out[$c] = max(0, (int) ($votes[$c] ?? 0));
    }
    return ['votes' => $out, 'total' => array_sum($out), 'mine' => array_values($mine), 'max' => MAX];
}

$dir = dirname((string) ($_SERVER['DOCUMENT_ROOT'] ?? '')) . '/scores';
$configFile = "$dir/config.php";
if (!is_readable($configFile)) {
    reply(503, ['error' => 'not set up']);
}
$config = require $configFile;

$post = ($_SERVER['REQUEST_METHOD'] ?? 'GET') === 'POST';
if (!$post && ($_SERVER['REQUEST_METHOD'] ?? 'GET') !== 'GET') {
    reply(405);
}

$handle = @fopen("$dir/poll.json", 'c+');
if ($handle === false) {
    error_log('poll.php: poll.json cannot be opened');
    reply(503, ['error' => 'not set up']);
}
flock($handle, $post ? LOCK_EX : LOCK_SH);
$data = json_decode((string) stream_get_contents($handle), true);
$votes = is_array($data['votes'] ?? null) ? $data['votes'] : [];
$voters = is_array($data['voters'] ?? null) ? $data['voters'] : [];

$who = substr(hash_hmac('sha256', 'poll:' . ($_SERVER['REMOTE_ADDR'] ?? ''), $config['guard_secret']), 0, 32);
$mine = array_values(array_intersect(CHOICES, (array) ($voters[$who] ?? [])));

if (!$post) {
    reply(200, result($votes, $mine));
}

$input = json_decode((string) file_get_contents('php://input', false, null, 0, 256), true);
$choice = $input['choice'] ?? null;
if (!in_array($choice, CHOICES, true)) {
    reply(400, ['error' => 'choice']);
}
if (in_array($choice, $mine, true)) {
    $votes[$choice] = max(0, (int) ($votes[$choice] ?? 0) - 1);
    $mine = array_values(array_diff($mine, [$choice]));
} elseif (count($mine) >= MAX) {
    reply(409, result($votes, $mine));
} else {
    $votes[$choice] = (int) ($votes[$choice] ?? 0) + 1;
    $mine[] = $choice;
}
if ($mine) {
    $voters[$who] = $mine;
} else {
    unset($voters[$who]);
}
rewind($handle);
ftruncate($handle, 0);
fwrite($handle, json_encode(['votes' => $votes, 'voters' => $voters]));
fflush($handle);
reply(200, result($votes, $mine));
