import 'dart:ui';

/// The support link: where it leads, and when the game-over screen shows it.
///
/// It never interrupts play. The game-over screen offers it after the first
/// few games and then only now and then; once a player has followed it, the
/// game-over screen no longer asks. The pause menu always has it.
abstract final class Support {
  /// Games played to the end before the game-over screen first asks.
  static const firstAfter = 3;

  /// After that, at most once in this many games.
  static const every = 5;

  static const koFi = 'https://ko-fi.com/oneme';

  /// iDEAL, Bancontact and cards for Dutch and Belgian players; empty until
  /// the bunq.me page exists.
  static const bunqMe = '';

  /// Whether the game-over screen of game number [finished] (counting from
  /// one) asks: the 4th, 9th, 14th…, unless the link was followed before.
  static bool asks({required int finished, required bool followed}) =>
      !followed &&
      finished > firstAfter &&
      (finished - firstAfter - 1) % every == 0;

  /// bunq.me for the Netherlands and Belgium (and Dutch speakers), Ko-fi
  /// for everyone else.
  static String urlFor(Locale locale) {
    final local =
        locale.languageCode == 'nl' ||
        locale.countryCode == 'NL' ||
        locale.countryCode == 'BE';
    return local && bunqMe.isNotEmpty ? bunqMe : koFi;
  }
}
