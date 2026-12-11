import 'package:flutter_test/flutter_test.dart';
import 'package:space_cadet/game/online/online.dart';

void main() {
  test('the app asks the live site, query intact', () {
    expect(
      Online.site('/api/scores.php?mode=easy').toString(),
      'https://space-cadet.nl/api/scores.php?mode=easy',
    );
    expect(
      Online.site('/stats/message.php').toString(),
      'https://space-cadet.nl/stats/message.php',
    );
  });
}
