import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../online/online.dart';
import '../rules/original_rules.dart';
import '../rules/score_manager.dart';
import '../space_cadet_game.dart';
import 'bitmap_font.dart';
import 'cadet_flights.dart';
import 'screen_layout.dart';

part 'online_pages.dart';

/// Flutter overlays: the start and game-over banners and the pause menu.
/// Only for menus: nothing here rebuilds during play.
///
/// Styled after the scoreboard: a bevelled grey metal frame, black recessed
/// panels, white text, values in the blue of the score digits and accents
/// in the red of "BALL".
Map<String, Widget Function(BuildContext, SpaceCadetGame)> overlayBuilders() =>
    {
      SpaceCadetGame.pauseOverlay: (context, game) => _PauseMenu(game: game),
      SpaceCadetGame.hudOverlay: (context, game) => _PhoneHud(game: game),
      SpaceCadetGame.gameOverOverlay: (context, game) => _GameOver(game: game),
      SpaceCadetGame.attractOverlay: (context, game) => _Banner(
        title: '3D Pinball — Space Cadet',
        hint: _touch(game)
            ? 'Tap to start'
            : 'Press F2 or Enter, or click, to start',
        onTap: game.startGame,
      ),
    };

// Colours taken from the scoreboard art.
const _metal = Color(0xFF9C9C9C);
const _metalLight = Color(0xFFDCDCDC);
const _metalDark = Color(0xFF4C4C4C);
const _panel = Color(0xFF000000);
const _white = Color(0xFFF2F2F2);
const _grey = Color(0xFF8A8A8A);
const _blue = Color(0xFF4E6CFF);
const _red = Color(0xFFD42A2A);

const _label = TextStyle(color: _white, fontSize: 14, height: 1.3);
const _small = TextStyle(color: _grey, fontSize: 12, height: 1.3);

/// Every title (GAME PAUSED, GAME OVER, HOW TO PLAY…): the same red capitals.
final _heading = _label.copyWith(color: _red, letterSpacing: 2);

/// Phones and tablets: no keys to mention, buttons to tap.
bool _touch(SpaceCadetGame game) =>
    defaultTargetPlatform == TargetPlatform.android ||
    defaultTargetPlatform == TargetPlatform.iOS ||
    game.layoutOnScreen.mode == LayoutMode.phone;

const _pink = Color(0xFFFF8FB0);
const _lavender = Color(0xFFB8A4F0);

/// The game-over screen: High Scores and New Game (on a phone there is no
/// F2), a button to the poll for the next table until it was followed once,
/// and now and then a line about the project with a support button.
class _GameOver extends StatefulWidget {
  const _GameOver({required this.game});
  final SpaceCadetGame game;

  @override
  State<_GameOver> createState() => _GameOverState();
}

class _GameOverState extends State<_GameOver> {
  bool _scores = false;

  /// Choosing three letters for the online high scores.
  bool _entry = false;

  /// After the letters: where the score landed (null: not sent).
  ScorePlaces? _places;
  bool _sendFailed = false;

  SpaceCadetGame get game => widget.game;

  @override
  void initState() {
    super.initState();
    // Does the score make an online list? Then ask for three letters.
    final score = game.finalScore;
    if (score > 0) {
      Online.boards(easy: game.finalEasy).then((boards) {
        if (mounted && boards != null && boards.takes(score)) {
          setState(() => _entry = true);
        }
      });
    }
  }

  void _entered(ScorePlaces? places, {required bool tried}) => setState(() {
    _entry = false;
    _places = places;
    _sendFailed = tried && places == null;
  });

  /// "week #3 · year #12", for the lists the score made.
  String? get _placesText {
    final places = _places;
    if (places == null) return null;
    final parts = [
      for (final l in ScoreList.values)
        if (places[l] case final p?)
          '${l == ScoreList.all ? 'all time' : l.name} #$p',
    ];
    return parts.isEmpty ? null : parts.join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final asks = game.asksSupport;
    return ColoredBox(
      color: const Color(0x99000000),
      child: Center(
        child: _Frame(
          width: 340,
          child: _scores
              ? _HighScores(
                  game: game,
                  easy: game.finalEasy,
                  list: _places == null
                      ? null
                      : ScoreList.values.firstWhere(
                          (l) => _places![l] != null,
                          orElse: () => ScoreList.week,
                        ),
                  places: _places,
                  onBack: () => setState(() => _scores = false),
                )
              : _entry
              ? _InitialsEntry(game: game, onDone: _entered)
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'GAME OVER',
                      textAlign: TextAlign.center,
                      style: _heading,
                    ),
                    if (_placesText case final text?) ...[
                      const SizedBox(height: 6),
                      Text(
                        'Online: $text',
                        textAlign: TextAlign.center,
                        style: _label.copyWith(color: _blue),
                      ),
                    ],
                    if (_sendFailed) ...[
                      const SizedBox(height: 6),
                      const Text(
                        'The online high scores could not be reached.',
                        textAlign: TextAlign.center,
                        style: _small,
                      ),
                    ],
                    if (!_touch(game)) ...[
                      const SizedBox(height: 6),
                      const Text(
                        'Press F2 or Enter for a new game',
                        textAlign: TextAlign.center,
                        style: _small,
                      ),
                    ],
                    if (asks) ...[
                      const SizedBox(height: 12),
                      Container(height: 2, color: _metalDark),
                      const SizedBox(height: 12),
                      const Text(
                        'Free play, no ads. But the server does like '
                        'a coin now and then.',
                        textAlign: TextAlign.center,
                        style: _label,
                      ),
                    ],
                    const SizedBox(height: 12),
                    if (asks)
                      _Row(
                        label: '♥ Support',
                        color: _pink,
                        center: true,
                        onTap: () => game.openSupport('game-over'),
                      ),
                    if (game.asksVote)
                      _Row(
                        label: '★ Vote for the next table',
                        color: _lavender,
                        center: true,
                        onTap: () => setState(() {
                          game.openVote('game-over');
                        }),
                      ),
                    Row(
                      children: [
                        Expanded(
                          child: _Row(
                            label: 'High Scores',
                            center: true,
                            onTap: () => setState(() => _scores = true),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: _Row(
                            label: 'New Game',
                            center: true,
                            onTap: game.startGame,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({required this.title, required this.hint, required this.onTap});

  final String title;
  final String hint;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: ColoredBox(
        color: const Color(0x99000000),
        child: Center(
          child: _Frame(
            width: 340,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title.toUpperCase(),
                  textAlign: TextAlign.center,
                  style: _heading,
                ),
                const SizedBox(height: 6),
                Text(hint, textAlign: TextAlign.center, style: _small),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The phone bar, in place of the scoreboard: ball and score, the two
/// message boxes and the menu button, in the scoreboard's colours.
///
/// It reads the game a few times a second and rebuilds only on a change.
class _PhoneHud extends StatefulWidget {
  const _PhoneHud({required this.game});
  final SpaceCadetGame game;

  @override
  State<_PhoneHud> createState() => _PhoneHudState();
}

class _PhoneHudState extends State<_PhoneHud>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_poll);
  Duration _last = Duration.zero;
  (int?, int?, String?, String?) _shown = (null, null, null, null);

  SpaceCadetGame get game => widget.game;

  (int?, int?, String?, String?) _read() => (
    game.ballNumber,
    game.shownScore,
    game.infoText.text,
    game.missionText.text,
  );

  @override
  void initState() {
    super.initState();
    _shown = _read();
    _ticker.start();
  }

  void _poll(Duration now) {
    if (now - _last < const Duration(milliseconds: 80)) return;
    _last = now;
    final v = _read();
    if (v != _shown) setState(() => _shown = v);
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final (ball, score, info, mission) = _shown;
    return Align(
      alignment: Alignment.topCenter,
      child: Container(
        height: ScreenLayout.hudHeight,
        padding: const EdgeInsets.fromLTRB(6, 5, 6, 6),
        decoration: const BoxDecoration(
          color: _metal,
          border: Border(
            top: BorderSide(color: _metalLight, width: 2),
            bottom: BorderSide(color: _metalDark, width: 2),
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              width: 112,
              child: _Panel(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        ball == null ? 'BALL' : 'BALL $ball',
                        style: _label.copyWith(
                          color: _red,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          height: 1.1,
                        ),
                      ),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          score == null ? '' : ScoreManager.format(score),
                          style: const TextStyle(
                            color: _blue,
                            fontSize: 21,
                            fontWeight: FontWeight.w800,
                            height: 1.15,
                            fontFeatures: [ui.FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 5),
            Expanded(
              child: _Panel(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 3,
                  ),
                  child: switch (game.originals?.messageFont) {
                    // The original's dotted message font, as on the
                    // scoreboard.
                    final font? => CustomPaint(
                      painter: _HudTextPainter(font, info, mission),
                      size: Size.infinite,
                    ),
                    null => Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          info ?? '',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: _label.copyWith(fontSize: 13, height: 1.2),
                        ),
                        Text(
                          mission ?? '',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: _label.copyWith(
                            fontSize: 11,
                            height: 1.15,
                            color: _metalLight,
                          ),
                        ),
                      ],
                    ),
                  },
                ),
              ),
            ),
            const SizedBox(width: 5),
            AspectRatio(
              aspectRatio: 1,
              child: _Panel(
                child: Material(
                  type: MaterialType.transparency,
                  child: InkWell(
                    onTap: game.togglePause,
                    splashColor: const Color(0x333C5CFF),
                    child: const Center(
                      child: Icon(Icons.menu, color: _white, size: 26),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The bar's message panel in the bitmap font: the info message on one
/// line, the mission below it on two, scaled to fit the panel.
class _HudTextPainter extends CustomPainter {
  _HudTextPainter(this.font, this.info, this.mission);
  final BitmapFont font;
  final String? info, mission;

  static final _smooth = Paint()..filterQuality = FilterQuality.medium;

  @override
  void paint(Canvas canvas, Size size) {
    const lines = 3;
    final scale = math.min(1.0, size.height / (font.height * lines));
    final width = size.width / scale;
    canvas
      ..save()
      ..clipRect(Offset.zero & size)
      ..scale(scale);
    final h = font.height.toDouble();
    if (info case final t?) {
      font.render(canvas, t, Rect.fromLTWH(0, 0, width, h), _smooth);
    }
    if (mission case final t?) {
      font.render(canvas, t, Rect.fromLTWH(0, h, width, h * 2), _smooth);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_HudTextPainter old) =>
      old.info != info || old.mission != mission || old.font != font;
}

/// The pause menu and its "How to Play" page.
class _PauseMenu extends StatefulWidget {
  const _PauseMenu({required this.game});
  final SpaceCadetGame game;

  @override
  State<_PauseMenu> createState() => _PauseMenuState();
}

enum _Page { menu, guide, scores, message }

class _PauseMenuState extends State<_PauseMenu> {
  bool _loadingHd = false;
  _Page _page = _Page.menu;

  SpaceCadetGame get game => widget.game;

  /// Vibration exists on phones only.
  bool get _hasHaptics =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: const Color(0x99000000),
      child: SafeArea(
        child: Center(
          child: _Frame(
            width: _page == _Page.guide ? 460 : 320,
            child: switch (_page) {
              _Page.menu => _menu(),
              _Page.guide => _guidePage(),
              _Page.scores => _HighScores(
                game: game,
                onBack: () => setState(() => _page = _Page.menu),
              ),
              _Page.message => _MessagePage(
                game: game,
                onBack: () => setState(() => _page = _Page.menu),
              ),
            },
          ),
        ),
      ),
    );
  }

  Widget _menu() {
    final s = game.settings;
    final hdInstalled = game.hdInstalled;
    final graphics = _loadingHd
        ? 'Loading…'
        : (s.hd && hdInstalled ? 'HD' : 'Classic');
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _FlyingCadet(car: game.cadetCarImage),
        const SizedBox(height: 10),
        Text('GAME PAUSED', textAlign: TextAlign.center, style: _heading),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _Row(label: 'Resume', onTap: game.togglePause),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: _Row(label: 'New Game', onTap: game.newGameFromMenu),
            ),
          ],
        ),
        Row(
          children: [
            Expanded(
              child: _Row(
                label: 'How to Play',
                onTap: () => setState(() => _page = _Page.guide),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: _Row(
                label: 'High Scores',
                onTap: () => setState(() => _page = _Page.scores),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        _Row(
          label: 'Mode',
          value: s.easy ? 'Easy' : 'Normal',
          onTap: () => setState(() => game.setEasy(!s.easy)),
        ),
        if (s.easy)
          const Padding(
            padding: EdgeInsets.fromLTRB(4, 0, 4, 4),
            child: Text(
              'Longer flippers, centre post up, kickbacks open. '
              'Own high scores.',
              style: _small,
            ),
          ),
        _Row(
          label: 'Graphics',
          value: graphics,
          enabled: hdInstalled && !_loadingHd,
          onTap: () async {
            setState(() => _loadingHd = true);
            await game.setHd(!s.hd);
            if (mounted) setState(() => _loadingHd = false);
          },
        ),
        if (!hdInstalled)
          const Padding(
            padding: EdgeInsets.fromLTRB(4, 0, 4, 4),
            child: Text('HD graphics not installed', style: _small),
          ),
        // How much of the table the phone view shows.
        if (game.layoutOnScreen.mode == LayoutMode.phone)
          _Row(
            label: 'Zoom',
            value: game.zoom.label,
            onTap: () => setState(() => game.setZoom(game.zoom.next)),
          ),
        Row(
          children: [
            Expanded(
              child: _Row(
                label: 'Sound',
                value: s.sound ? 'On' : 'Off',
                onTap: () => setState(() => game.setSound(!s.sound)),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: _Row(
                label: 'Music',
                value: !game.audio.hasMusic && game.audio.isReady
                    ? '—'
                    : s.music
                    ? 'On'
                    : 'Off',
                enabled: game.audio.hasMusic || !game.audio.isReady,
                onTap: () => setState(() => game.setMusic(!s.music)),
              ),
            ),
          ],
        ),
        if (_hasHaptics)
          _Row(
            label: 'Haptics',
            value: s.haptics ? 'On' : 'Off',
            onTap: () => setState(() => s.haptics = !s.haptics),
          ),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: _Row(
                label: '♥ Support',
                value: '↗',
                color: _pink,
                onTap: () => game.openSupport('menu'),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: _Row(
                label: 'Message',
                value: '✉',
                onTap: () => setState(() => _page = _Page.message),
              ),
            ),
          ],
        ),
        if (!_touch(game)) ...[
          const SizedBox(height: 8),
          const Text(
            'Esc or P to resume',
            textAlign: TextAlign.center,
            style: _small,
          ),
        ],
      ],
    );
  }

  Widget _guidePage() {
    final maxHeight = MediaQuery.sizeOf(context).height * 0.75;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('HOW TO PLAY', textAlign: TextAlign.center, style: _heading),
        const SizedBox(height: 10),
        ConstrainedBox(
          constraints: BoxConstraints(maxHeight: maxHeight - 120),
          child: _Panel(
            child: Scrollbar(
              thumbVisibility: true,
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(14, 12, 18, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final (title, text) in _guideSections)
                      ..._section(title, text),
                    ..._pointsSection(),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        _Row(label: 'Back', onTap: () => setState(() => _page = _Page.menu)),
      ],
    );
  }

  List<Widget> _section(String title, String text) => [
    Text(
      title,
      style: _label.copyWith(color: _blue, fontWeight: FontWeight.w600),
    ),
    const SizedBox(height: 3),
    Text(text, style: _label.copyWith(fontSize: 13)),
    const SizedBox(height: 12),
  ];

  /// The point values as a two-column list: what you hit, what it pays.
  List<Widget> _pointsSection() => [
    ..._section(
      'Points at a glance',
      'From the original\'s scoring tables; everything counts times the '
          'field multiplier. The smallest award is 500.',
    ).take(3),
    const SizedBox(height: 6),
    for (final (what, points) in _pointValues)
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 5,
              child: Text(what, style: _label.copyWith(fontSize: 13)),
            ),
            const SizedBox(width: 10),
            Expanded(
              flex: 4,
              child: Text(
                points,
                textAlign: TextAlign.right,
                style: _label.copyWith(fontSize: 13, color: _blue),
              ),
            ),
          ],
        ),
      ),
    const SizedBox(height: 12),
  ];
}

/// What each part of the table pays, from the original's scoring tables.
const _pointValues = [
  ('Bumpers', '500 – 2,000'),
  ('Upper bumpers', '1,500 – 4,500'),
  ('Slingshots, launch lanes', '500'),
  ('Re-entry lanes', '2,000'),
  ('Return lanes', '5,000 / 25,000'),
  ('Bonus lane, space warp', '10,000'),
  ('Outlanes', '20,000'),
  ('Fuel, hazard, wormhole spots', '750'),
  ('Mission targets', '1,000'),
  ('Booster targets', '500 / 5,000'),
  ('Multiplier targets', '500 / 1,500'),
  ('Medal targets', '1,500 – 50,000'),
  ('Flags', '500 / 2,500'),
  ('Launch ramp', '5,000'),
  ('Wormholes', '2,500 – 7,500'),
  ('Deployment chute', '7,500 – 75,000'),
  ('Black hole', '20,000'),
  ('Gravity well', '50,000'),
  ('Hyperspace', '10,000 – 150,000'),
  ('Skill shot', 'up to 75,000'),
  ('Missions', 'tens of thousands to millions'),
];

/// The guide, written from the rules as ported from the original.
const _guideSections = [
  (
    'Controls',
    'Flippers: Z and / (or Shift, or the arrow keys). Plunger: hold Space or ↓, '
        'release to launch; the longer you pull, the harder the shot. Bump '
        'the table with X, . and ↑ — too much and the table tilts. Esc or P '
        'pauses.\n'
        'Touch: left or right half of the screen for the flippers, hold the '
        'plunger lane to pull, tap the scoreboard for this menu.',
  ),
  (
    'Launching',
    'Shoot through the lit launch lane for a Skill Shot, worth up to '
        '75,000. Right after a launch the Re-Deploy light is on: lose the '
        'ball then and you get it back.',
  ),
  (
    'Missions and rank',
    'Hit the mission targets to pick a mission, then shoot the launch ramp '
        'to accept it. The mission box below tells you what to do — hit '
        'bumpers, pass lanes, sink wormholes and more. Completing missions '
        'promotes you, from Cadet all the way to Fleet Admiral.',
  ),
  (
    'Fuel',
    'Missions burn fuel. Roll over the fuel lanes and hit the fuel targets '
        'to refuel ("Ship Re-Fueled"). If the fuel gauge runs out during a '
        'mission, the mission is aborted.',
  ),
  (
    'Weapons and engines',
    'Light all three re-entry lanes at the top to upgrade the attack '
        'bumpers ("Weapons Upgraded") for higher bumper scores. The launch '
        'lanes upgrade the launch bumpers ("Engine Upgraded").',
  ),
  (
    'Hyperspace',
    'Every shot into the hyperspace chute advances the hyperspace lights '
        'for a bigger award each time: 10,000, the jackpot, 20,000, 50,000 '
        'and finally 150,000 with the gravity well.',
  ),
  (
    'Field multiplier',
    'Knock down the drop targets at the top to raise the field multiplier: '
        '2×, 3×, 5× and 10× on everything you score.',
  ),
  (
    'And more',
    'Wormholes send the ball to another wormhole. The black hole is worth '
        '20,000 and the medal targets give commendations of 1,500, 10,000 '
        'and 50,000. Roll through a lit outlane for an extra ball, through '
        'the lit bonus lane to collect your bonus, and every drained ball '
        'pays a crash bonus.',
  ),
  (
    'Easy mode',
    'Switch Mode to Easy in this menu for longer flippers, a centre post '
        'that stays up between them and kickbacks that never close: the '
        'ball can only drain through an outlane, and rarely does. Easy '
        'games keep their own high scores.',
  ),
];

/// The scoreboard's grey metal frame: raised bevel around a dark body.
class _Frame extends StatelessWidget {
  const _Frame({required this.child, required this.width});
  final Widget child;
  final double width;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: BoxConstraints(maxWidth: width),
      margin: const EdgeInsets.all(16),
      decoration: const BoxDecoration(
        color: _metal,
        border: Border(
          top: BorderSide(color: _metalLight, width: 3),
          left: BorderSide(color: _metalLight, width: 3),
          bottom: BorderSide(color: _metalDark, width: 3),
          right: BorderSide(color: _metalDark, width: 3),
        ),
      ),
      padding: const EdgeInsets.all(8),
      child: Container(
        color: const Color(0xFF15151A),
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
        child: child,
      ),
    );
  }
}

/// A recessed black panel like the score boxes.
class _Panel extends StatelessWidget {
  const _Panel({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    decoration: const BoxDecoration(
      color: _panel,
      border: Border(
        top: BorderSide(color: _metalDark, width: 2),
        left: BorderSide(color: _metalDark, width: 2),
        bottom: BorderSide(color: _metalLight, width: 2),
        right: BorderSide(color: _metalLight, width: 2),
      ),
    ),
    child: child,
  );
}

/// A menu row: a recessed panel with a label and optionally a value.
class _Row extends StatelessWidget {
  const _Row({
    required this.label,
    required this.onTap,
    this.value,
    this.enabled = true,
    this.color = _white,
    this.center = false,
  });

  final String label;
  final String? value;
  final VoidCallback onTap;
  final bool enabled;
  final Color color;
  final bool center;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: _Panel(
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: enabled ? onTap : null,
          hoverColor: const Color(0x223C5CFF),
          splashColor: const Color(0x333C5CFF),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    label,
                    textAlign: center ? TextAlign.center : TextAlign.start,
                    style: _label.copyWith(color: enabled ? color : _grey),
                  ),
                ),
                if (value case final v?)
                  Text(
                    v,
                    style: _label.copyWith(
                      color: enabled ? _blue : _grey,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

/// The cadet in his space car flying through a starfield, in from a
/// random side and out at the other: the menu's header. Still when the
/// system asks for reduced motion.
class _FlyingCadet extends StatefulWidget {
  const _FlyingCadet({required this.car});
  final ui.Image? car;

  @override
  State<_FlyingCadet> createState() => _FlyingCadetState();
}

class _FlyingCadetState extends State<_FlyingCadet>
    with SingleTickerProviderStateMixin {
  final _time = ValueNotifier<double>(0);
  final _flights = CadetFlights();
  late final Ticker _ticker = createTicker(
    (elapsed) => _time.value = elapsed.inMicroseconds / 1e6,
  );
  bool _still = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still = MediaQuery.disableAnimationsOf(context);
    if (_still) {
      _ticker.stop();
    } else if (!_ticker.isActive) {
      _ticker.start();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final car = widget.car;
    return _Panel(
      child: AspectRatio(
        aspectRatio: 187 / 120,
        child: car == null
            ? Center(
                child: Text(
                  '3D Pinball — Space Cadet',
                  style: _label.copyWith(fontSize: 18),
                ),
              )
            : RepaintBoundary(
                child: CustomPaint(
                  painter: _FlightPainter(car, _time, _still ? null : _flights),
                ),
              ),
      ),
    );
  }
}

class _FlightPainter extends CustomPainter {
  _FlightPainter(this.car, this.time, this.flights) : super(repaint: time);
  final ui.Image car;
  final ValueListenable<double> time;

  /// Null when still: the car then hovers in the middle.
  final CadetFlights? flights;

  // Fixed stars, in the scoreboard's own star colours.
  static final _stars = () {
    final r = math.Random(5);
    return [
      for (var i = 0; i < 46; i++)
        (r.nextDouble(), r.nextDouble(), r.nextInt(3), r.nextDouble()),
    ];
  }();
  static const _starColors = [
    Color(0xFFFFFFFF),
    Color(0xFF9FB4FF),
    Color(0xFF6E86E8),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xFF000000),
    );
    final t = time.value;
    final star = Paint();
    for (final (x, y, c, phase) in _stars) {
      final twinkle = 0.55 + 0.45 * math.sin(t * 2.1 + phase * 6.3);
      star.color = _starColors[c].withValues(alpha: twinkle);
      canvas.drawRect(
        Rect.fromLTWH(x * size.width, y * size.height, 1.4, 1.4),
        star,
      );
    }

    final aspect = car.height / car.width;
    final pose = flights == null
        ? CadetPose(
            size.center(Offset.zero),
            size.width * CadetFlight.fullWidth * 0.8,
            1,
            0,
          )
        : flights!.poseAt(t, size, aspect);
    if (pose == null) return;
    canvas
      ..save()
      ..clipRect(Offset.zero & size)
      ..translate(pose.center.dx, pose.center.dy)
      ..rotate(pose.angle)
      ..scale(pose.facing, 1);
    canvas.drawImageRect(
      car,
      Rect.fromLTWH(0, 0, car.width.toDouble(), car.height.toDouble()),
      Rect.fromCenter(
        center: Offset.zero,
        width: pose.width,
        height: pose.width * aspect,
      ),
      Paint()..filterQuality = FilterQuality.medium,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_FlightPainter old) =>
      old.car != car || old.flights != flights;
}
