/// The support link, and when the game-over screen shows it.
///
/// It never interrupts play. The game-over screen offers it after the first
/// few games and then only now and then; once a player has followed it, the
/// game-over screen no longer asks. The pause menu always has it.
abstract final class Support {
  /// Games played to the end before the game-over screen first asks.
  static const firstAfter = 3;

  /// After that, at most once in this many games.
  static const every = 5;

  /// The WhyDonate page: iDEAL, Bancontact, cards and PayPal, paid out to
  /// a personal bank account.
  static const url = 'https://whydonate.com/fundraising/space-cadet-pinball';

  /// Whether the game-over screen of game number [finished] (counting from
  /// one) asks: the 4th, 9th, 14th…, unless the link was followed before.
  static bool asks({required int finished, required bool followed}) =>
      !followed &&
      finished > firstAfter &&
      (finished - firstAfter - 1) % every == 0;
}

/// The poll on the site: which classic table to rebuild next.
///
/// Voting is free, so the game-over screen offers it from the first game on,
/// until the player has followed it once.
abstract final class Vote {
  static const url = 'https://space-cadet.nl/vote/';
}
