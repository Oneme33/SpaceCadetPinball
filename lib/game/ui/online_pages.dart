part of 'overlays.dart';

// The online parts of the menus: three letters for a high score, the high
// score lists (this device, this week, this year, all time) and a message to
// the maker. What goes over the wire is in ../online/online.dart.

/// A small tab: the chosen one lit in the blue of the score digits.
class _Tab extends StatelessWidget {
  const _Tab({required this.label, required this.on, required this.onTap});
  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
      child: _Panel(
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: onTap,
            hoverColor: const Color(0x223C5CFF),
            child: Container(
              color: on ? const Color(0xFF1B2470) : null,
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: _small.copyWith(
                  color: on ? _white : _grey,
                  fontWeight: on ? FontWeight.w600 : FontWeight.normal,
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// Arcade style: three letters, each turned with ▲▼ or typed; Enter saves.
/// Shown on the game-over screen when the score makes an online list.
class _InitialsEntry extends StatefulWidget {
  const _InitialsEntry({required this.game, required this.onDone});
  final SpaceCadetGame game;

  /// With the places the score took; null when skipped ([tried] false) or
  /// when it could not be sent.
  final void Function(ScorePlaces? places, {required bool tried}) onDone;

  @override
  State<_InitialsEntry> createState() => _InitialsEntryState();
}

class _InitialsEntryState extends State<_InitialsEntry> {
  static const _letters = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';
  late final List<int> _chosen = [
    for (final c
        in widget.game.settings.initials
            .padRight(3, 'A')
            .substring(0, 3)
            .split(''))
      math.max(0, _letters.indexOf(c)),
  ];
  int _at = 0;
  bool _saving = false;
  final _focus = FocusNode(debugLabel: 'initials');

  SpaceCadetGame get game => widget.game;
  String get _initials => _chosen.map((i) => _letters[i]).join();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus.requestFocus();
    });
  }

  @override
  void dispose() {
    _focus.dispose();
    game.takeKeyboard();
    super.dispose();
  }

  void _turn(int slot, int by) => setState(() {
    _at = slot;
    _chosen[slot] = (_chosen[slot] + by) % _letters.length;
  });

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    game.settings.initials = _initials;
    final places = await Online.submit(
      easy: game.finalEasy,
      initials: _initials,
      score: game.finalScore,
    );
    if (mounted) widget.onDone(places, tried: true);
  }

  KeyEventResult _key(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.handled;
    }
    final key = event.logicalKey;
    final char = event.character?.toUpperCase();
    if (key == LogicalKeyboardKey.arrowUp) {
      _turn(_at, 1);
    } else if (key == LogicalKeyboardKey.arrowDown) {
      _turn(_at, -1);
    } else if (key == LogicalKeyboardKey.arrowLeft ||
        key == LogicalKeyboardKey.backspace) {
      setState(() => _at = math.max(0, _at - 1));
    } else if (key == LogicalKeyboardKey.arrowRight) {
      setState(() => _at = math.min(2, _at + 1));
    } else if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter) {
      _save();
    } else if (key == LogicalKeyboardKey.escape) {
      widget.onDone(null, tried: false);
    } else if (char != null && char.length == 1 && _letters.contains(char)) {
      setState(() {
        _chosen[_at] = _letters.indexOf(char);
        _at = math.min(2, _at + 1);
      });
    }
    // Every key stays here: no flippers, no pause, no new game meanwhile.
    return KeyEventResult.handled;
  }

  Widget _slot(int i) {
    final active = i == _at;
    Widget arrow(String glyph, int by) => Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: _saving ? null : () => _turn(i, by),
        child: SizedBox(
          width: 52,
          height: 30,
          child: Center(
            child: Text(glyph, style: _label.copyWith(color: _grey)),
          ),
        ),
      ),
    );
    return Column(
      children: [
        arrow('▲', 1),
        GestureDetector(
          onTap: () => setState(() => _at = i),
          child: _Panel(
            child: Container(
              width: 48,
              height: 54,
              alignment: Alignment.center,
              decoration: active
                  ? const BoxDecoration(
                      border: Border(bottom: BorderSide(color: _red, width: 3)),
                    )
                  : null,
              child: Text(
                _letters[_chosen[i]],
                style: _label.copyWith(
                  fontSize: 32,
                  fontWeight: FontWeight.w700,
                  color: active ? _white : _blue,
                  height: 1,
                ),
              ),
            ),
          ),
        ),
        arrow('▼', -1),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => Focus(
    focusNode: _focus,
    onKeyEvent: _key,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('NEW HIGH SCORE', textAlign: TextAlign.center, style: _heading),
        const SizedBox(height: 6),
        Text(
          ScoreManager.format(game.finalScore),
          textAlign: TextAlign.center,
          style: _label.copyWith(
            color: _blue,
            fontSize: 22,
            fontWeight: FontWeight.w700,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(height: 4),
        Text(
          game.finalEasy
              ? 'It makes the online high scores (Easy). Your initials:'
              : 'It makes the online high scores. Your initials:',
          textAlign: TextAlign.center,
          style: _small,
        ),
        const SizedBox(height: 6),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [for (var i = 0; i < 3; i++) _slot(i)],
        ),
        if (!_touch(game)) ...[
          const SizedBox(height: 4),
          const Text(
            'Type the letters or use the arrow keys; Enter saves',
            textAlign: TextAlign.center,
            style: _small,
          ),
        ],
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _Row(
                label: 'Skip',
                center: true,
                enabled: !_saving,
                onTap: () => widget.onDone(null, tried: false),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: _Row(
                label: _saving ? 'Saving…' : 'Save',
                center: true,
                color: _blue,
                enabled: !_saving,
                onTap: _save,
              ),
            ),
          ],
        ),
      ],
    ),
  );
}

/// The high scores: this device's top five (as the original keeps them)
/// and the online top tens of this week, this year and all time; Normal and
/// Easy apart. Shown from the pause menu and the game-over screen.
class _HighScores extends StatefulWidget {
  const _HighScores({
    required this.game,
    required this.onBack,
    this.easy,
    this.list,
    this.places,
  });
  final SpaceCadetGame game;
  final VoidCallback onBack;

  /// The mode and list to open on (default: the current mode, this device).
  final bool? easy;
  final ScoreList? list;

  /// The places a score just took, to light up.
  final ScorePlaces? places;

  @override
  State<_HighScores> createState() => _HighScoresState();
}

class _HighScoresState extends State<_HighScores> {
  late bool _easy = widget.easy ?? widget.game.settings.easy;

  /// null: this device.
  late ScoreList? _list = widget.list;
  final _boards = <bool, ScoreBoards?>{};
  final _loading = <bool>{};

  SpaceCadetGame get game => widget.game;

  @override
  void initState() {
    super.initState();
    _load(_easy);
  }

  Future<void> _load(bool easy) async {
    if (_loading.contains(easy) || _boards[easy] != null) return;
    setState(() => _loading.add(easy));
    final boards = await Online.boards(easy: easy);
    if (!mounted) return;
    setState(() {
      _loading.remove(easy);
      _boards[easy] = boards;
    });
  }

  Widget _line(
    int place,
    String initials,
    String score, {
    bool lit = false,
    bool empty = false,
  }) => Container(
    color: lit ? const Color(0xFF1B2470) : null,
    padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 4),
    child: Row(
      children: [
        SizedBox(width: 26, child: Text('$place.', style: _label)),
        SizedBox(
          width: 44,
          child: Text(
            initials,
            style: _label.copyWith(fontWeight: FontWeight.w600),
          ),
        ),
        Expanded(
          child: Text(
            score,
            textAlign: TextAlign.right,
            style: _label.copyWith(
              color: empty ? _grey : _white,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    ),
  );

  Widget _entries() {
    final list = _list;
    if (list == null) {
      final scores = game.settings.highScoresFor(easy: _easy);
      return Column(
        children: [
          for (var i = 0; i < OriginalRules.highScoreCount; i++)
            i < scores.length
                ? _line(i + 1, '', ScoreManager.format(scores[i]))
                : _line(i + 1, '', '—', empty: true),
        ],
      );
    }
    final boards = _boards[_easy];
    if (boards == null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Text(
          _loading.contains(_easy)
              ? 'Loading…'
              : 'No connection to the online high scores.',
          textAlign: TextAlign.center,
          style: _small,
        ),
      );
    }
    final scores = boards[list];
    final places = widget.places;
    final lit = _easy == widget.easy && places != null ? places[list] : null;
    return Column(
      children: [
        for (var i = 0; i < ScoreBoards.size; i++)
          i < scores.length
              ? _line(
                  i + 1,
                  scores[i].initials,
                  ScoreManager.format(scores[i].score),
                  lit: lit == i + 1,
                )
              : _line(i + 1, '', '—', empty: true),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text('HIGH SCORES', textAlign: TextAlign.center, style: _heading),
      const SizedBox(height: 10),
      Row(
        children: [
          _Tab(label: 'Normal', on: !_easy, onTap: () => _show(easy: false)),
          _Tab(label: 'Easy', on: _easy, onTap: () => _show(easy: true)),
        ],
      ),
      Row(
        children: [
          _Tab(
            label: 'Device',
            on: _list == null,
            onTap: () => setState(() => _list = null),
          ),
          for (final l in ScoreList.values)
            _Tab(
              label: switch (l) {
                ScoreList.week => 'Week',
                ScoreList.year => 'Year',
                ScoreList.all => 'All time',
              },
              on: _list == l,
              onTap: () => setState(() => _list = l),
            ),
        ],
      ),
      const SizedBox(height: 4),
      _Panel(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(switch (_list) {
                null => 'On this device',
                final l => '${l.title}, online',
              }, style: _label.copyWith(color: _blue)),
              const SizedBox(height: 6),
              _entries(),
            ],
          ),
        ),
      ),
      const SizedBox(height: 10),
      _Row(label: 'Back', onTap: widget.onBack),
    ],
  );

  void _show({required bool easy}) {
    setState(() => _easy = easy);
    _load(easy);
  }
}

/// A message to the maker: what could be better, what is missing. Goes to
/// the site's message box (SiteStats), with a way to answer if given.
class _MessagePage extends StatefulWidget {
  const _MessagePage({required this.game, required this.onBack});
  final SpaceCadetGame game;
  final VoidCallback onBack;

  @override
  State<_MessagePage> createState() => _MessagePageState();
}

class _MessagePageState extends State<_MessagePage> {
  final _text = TextEditingController();
  final _contact = TextEditingController();
  bool _sending = false;
  MessageResult? _result;

  @override
  void dispose() {
    _text.dispose();
    _contact.dispose();
    widget.game.takeKeyboard();
    super.dispose();
  }

  Future<void> _send() async {
    if (_sending || _text.text.trim().length < 2) return;
    setState(() => _sending = true);
    final result = await Online.message(
      _text.text.trim(),
      contact: _contact.text.trim(),
    );
    if (!mounted) return;
    setState(() {
      _sending = false;
      _result = result;
      if (result == MessageResult.sent) {
        _text.clear();
        _contact.clear();
      }
    });
  }

  Widget _field(
    TextEditingController c,
    String hint, {
    int lines = 1,
    int max = 200,
  }) => _Panel(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      child: TextField(
        controller: c,
        minLines: lines,
        maxLines: lines,
        maxLength: max,
        enabled: !_sending,
        style: _label,
        cursorColor: _blue,
        keyboardType: lines > 1
            ? TextInputType.multiline
            : TextInputType.emailAddress,
        textCapitalization: lines > 1
            ? TextCapitalization.sentences
            : TextCapitalization.none,
        onChanged: (_) {
          if (_result != null) setState(() => _result = null);
        },
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: _small,
          border: InputBorder.none,
          counterText: '',
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(vertical: 8),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => Material(
    type: MaterialType.transparency,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('SEND A MESSAGE', textAlign: TextAlign.center, style: _heading),
        const SizedBox(height: 8),
        const Text(
          'Something to improve, a bug, an idea? It goes straight to the maker.',
          textAlign: TextAlign.center,
          style: _small,
        ),
        const SizedBox(height: 8),
        _field(_text, 'Your message', lines: 5, max: 2000),
        const SizedBox(height: 6),
        _field(_contact, 'E-mail for an answer (optional)'),
        if (_result case final r?) ...[
          const SizedBox(height: 8),
          Text(
            switch (r) {
              MessageResult.sent => 'Thank you! Your message has been sent.',
              MessageResult.limit =>
                'That is enough messages for today. Thank you!',
              MessageResult.failed => 'It could not be sent. Are you online?',
            },
            textAlign: TextAlign.center,
            style: _label.copyWith(
              color: r == MessageResult.sent ? _blue : _pink,
            ),
          ),
        ],
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _Row(label: 'Back', center: true, onTap: widget.onBack),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: _Row(
                label: _sending ? 'Sending…' : 'Send',
                center: true,
                color: _blue,
                enabled: !_sending,
                onTap: _send,
              ),
            ),
          ],
        ),
      ],
    ),
  );
}
