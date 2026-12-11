import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// What the game sends to space-cadet.nl, and only when the player asks:
/// a score with three letters for the online high scores (site/api/
/// scores.php), and a message (SiteStats, /stats/message.php). Nothing else
/// leaves the device. Every call gives up after a few seconds and never
/// throws: without a connection the game just goes on.
class Online {
  Online._();

  static const _timeout = Duration(seconds: 8);

  /// The web game is served by the site itself (space-cadet.nl/play/), the
  /// app talks to the live site.
  /// [path] may carry a query (`/api/scores.php?mode=easy`): resolved, not
  /// passed to Uri.https, which would escape the `?`.
  @visibleForTesting
  static Uri site(String path) =>
      (kIsWeb ? Uri.base : Uri.https('space-cadet.nl')).resolve(path);

  static String get platform => kIsWeb ? 'web' : 'android';

  /// The three lists of one mode, or null when they cannot be had.
  static Future<ScoreBoards?> boards({required bool easy}) async {
    try {
      final response = await http
          .get(site('/api/scores.php?mode=${easy ? 'easy' : 'normal'}'))
          .timeout(_timeout);
      if (response.statusCode != 200) return null;
      return ScoreBoards.fromJson(
        jsonDecode(response.body) as Map<String, dynamic>,
      );
    } on Object {
      return null;
    }
  }

  /// Puts a score on the lists. The places it took (1 to 10, per list), or
  /// null when it could not be sent.
  static Future<ScorePlaces?> submit({
    required bool easy,
    required String initials,
    required int score,
  }) async {
    try {
      final response = await http
          .post(
            site('/api/scores.php'),
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode({
              'mode': easy ? 'easy' : 'normal',
              'initials': initials,
              'score': score,
              'platform': platform,
            }),
          )
          .timeout(_timeout);
      if (response.statusCode != 200) return null;
      final json = jsonDecode(response.body) as Map<String, dynamic>;
      return ScorePlaces(
        week: json['week'] as int?,
        year: json['year'] as int?,
        all: json['all'] as int?,
      );
    } on Object {
      return null;
    }
  }

  /// Sends a message to the maker of the game.
  static Future<MessageResult> message(
    String text, {
    String contact = '',
  }) async {
    try {
      final response = await http
          .post(
            site('/stats/message.php'),
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode({
              'm': text,
              'c': contact,
              'p': kIsWeb ? '/play/' : '/app',
              'o': kIsWeb ? 'game' : 'app',
              'w': '',
            }),
          )
          .timeout(_timeout);
      return switch (response.statusCode) {
        >= 200 && < 300 => MessageResult.sent,
        429 => MessageResult.limit,
        _ => MessageResult.failed,
      };
    } on Object {
      return MessageResult.failed;
    }
  }
}

enum MessageResult { sent, limit, failed }

/// The lists a score can go on.
enum ScoreList {
  week('This week'),
  year('This year'),
  all('All time');

  const ScoreList(this.title);
  final String title;
}

class OnlineScore {
  const OnlineScore(this.initials, this.score, this.day);
  final String initials;
  final int score;

  /// When it was played, `yyyy-mm-dd`.
  final String day;
}

/// The top ten of this week, this year and all time, best first.
class ScoreBoards {
  const ScoreBoards(this.lists);

  factory ScoreBoards.fromJson(Map<String, dynamic> json) => ScoreBoards({
    for (final list in ScoreList.values)
      list: [
        for (final e
            in (json[list.name] as List? ?? const [])
                .cast<Map<String, dynamic>>())
          OnlineScore(e['i'] as String, e['s'] as int, e['d'] as String),
      ],
  });

  static const size = 10;

  final Map<ScoreList, List<OnlineScore>> lists;

  List<OnlineScore> operator [](ScoreList list) => lists[list] ?? const [];

  /// Whether [score] would make one of the lists.
  bool takes(int score) =>
      score > 0 &&
      ScoreList.values.any(
        (l) => this[l].length < size || score > this[l].last.score,
      );
}

/// Where a score landed, per list; null where it did not make the top ten.
class ScorePlaces {
  const ScorePlaces({this.week, this.year, this.all});
  final int? week;
  final int? year;
  final int? all;

  int? operator [](ScoreList list) => switch (list) {
    ScoreList.week => week,
    ScoreList.year => year,
    ScoreList.all => all,
  };
}
