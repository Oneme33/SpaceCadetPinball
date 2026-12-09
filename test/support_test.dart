import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:space_cadet/game/support.dart';

void main() {
  test('asks on game 4, 9, 14…, never in the first three', () {
    final asked = [
      for (var n = 1; n <= 20; n++)
        if (Support.asks(finished: n, followed: false)) n,
    ];
    expect(asked, [4, 9, 14, 19]);
  });

  test('never again once the link was followed', () {
    expect(Support.asks(finished: 9, followed: true), isFalse);
  });

  test('Ko-fi while there is no bunq.me page', () {
    expect(Support.urlFor(const Locale('nl', 'NL')), Support.koFi);
    expect(Support.urlFor(const Locale('en', 'US')), Support.koFi);
  });
}
