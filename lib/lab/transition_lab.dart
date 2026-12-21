import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../app/text.dart';
import '../app/theme.dart';
import '../core/draft/auction_state.dart';
import '../core/models/club.dart';
import '../core/models/player_card.dart';
import '../core/models/side.dart';
import '../features/match/match_flow.dart';
import '../features/match/match_screen.dart';
import '../services/bot_match_room.dart';
import '../services/game_store.dart';

class TransitionLabApp extends StatelessWidget {
  const TransitionLabApp({
    super.key,
    required this.players,
    required this.store,
  });

  final List<PlayerCard> players;
  final GameStore store;

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: buildTheme(),
    locale: const Locale('tr'),
    localizationsDelegates: AppText.localizationsDelegates,
    supportedLocales: AppText.supportedLocales,
    home: TransitionLab(players: players, store: store),
  );
}

/// A clock that runs as fast as the lab says: the draft, the bot and every
/// animation keep together.
class _LabClock {
  final _watch = Stopwatch()..start();
  int _real = 0;
  double _time = DateTime.now().millisecondsSinceEpoch.toDouble();
  double rate = 1;

  int now() {
    final real = _watch.elapsedMicroseconds;
    _time += (real - _real) / 1000 * rate;
    _real = real;
    return _time.round();
  }
}

/// Where a jump stops the fast forward.
enum _Jump { draftEnd, kickOff, halfTime }

class TransitionLab extends StatefulWidget {
  const TransitionLab({super.key, required this.players, required this.store});

  final List<PlayerCard> players;
  final GameStore store;

  @override
  State<TransitionLab> createState() => _TransitionLabState();
}

class _TransitionLabState extends State<TransitionLab> {
  static const _speeds = [1.0, .5, .25];
  static const _fast = 12.0;

  final _clock = _LabClock();
  late final Timer _watch;
  BotMatchRoom? _room;
  final _run = ValueNotifier(0);
  final _navigator = GlobalKey<NavigatorState>();
  int _speed = 0;
  _Jump? _jump = _Jump.draftEnd;
  String _stage = '';
  int _stageSince = 0;
  bool _isFast = false;

  static final _club = Club(
    name: 'Kuzey Boğaz SK',
    code: 'KBS',
    crest: starterCrests.first,
  );

  @override
  void initState() {
    super.initState();
    widget.store.saveClub(_club);
    _watch = Timer.periodic(const Duration(milliseconds: 40), (_) => _check());
    _start(_Jump.draftEnd);
  }

  /// The flow lies on a blank page: leaving it (the close button) starts it
  /// again instead of leaving a black screen.
  bool _isOpen = false;

  Future<void> _open() async {
    if (_isOpen) return;
    _isOpen = true;
    await _navigator.currentState!.push(
      PageRouteBuilder<void>(
        transitionDuration: Duration.zero,
        reverseTransitionDuration: Duration.zero,
        pageBuilder: (context, _, _) => ValueListenableBuilder(
          valueListenable: _run,
          builder: (context, run, _) => _flow(run),
        ),
      ),
    );
    _isOpen = false;
    if (!mounted) return;
    _start(_Jump.draftEnd);
    unawaited(_open());
  }

  @override
  void dispose() {
    _watch.cancel();
    _run.dispose();
    timeDilation = 1;
    super.dispose();
  }

  void _setRate(double rate) {
    _clock.rate = rate;
    timeDilation = 1 / rate;
  }

  void _start(_Jump jump) {
    _jump = jump;
    _isFast = true;
    _setRate(_fast);
    _run.value++;
    setState(() {});
  }

  void _arrive() {
    _jump = null;
    _isFast = false;
    _setRate(_speeds[_speed]);
    setState(() {});
  }

  /// Stops the fast forward just before the transition that was asked for.
  void _check() {
    final jump = _jump;
    final room = _room;
    if (jump == null || room == null) return;
    final state = room.state.value;
    final since = _clock.now() - _stageSince;
    switch (jump) {
      case _Jump.draftEnd:
        // A few cards before the end; the last ones may be dealt.
        if (_stage == 'draft' &&
            (state.picks.length >= state.pool.length - 3 ||
                state.phase == AuctionPhase.finished)) {
          _arrive();
        }
      case _Jump.kickOff:
        if (_stage == 'plan' && since > 1500) _arrive();
      case _Jump.halfTime:
        // Ready is pressed by hand; then on to the end of the first half.
        if (_stage == 'plan' && since > 1500 && _isFast) {
          _isFast = false;
          _setRate(1);
          setState(() {});
        } else if (_stage == 'firstHalf') {
          if (!_isFast && MatchScreen.debugLeftMs > 6000) {
            _isFast = true;
            _setRate(_fast);
            setState(() {});
          } else if (MatchScreen.debugLeftMs < 6000) {
            _arrive();
          }
        }
    }
  }

  void _onStage(String stage) {
    if (stage == _stage) return;
    _stage = stage;
    _stageSince = _clock.now();
    if (stage == 'firstHalf') MatchScreen.debugLeftMs = double.infinity;
  }

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Positioned.fill(
        child: Navigator(
          key: _navigator,
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (context, _, _) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                _open();
              });
              return const ColoredBox(color: FbdColors.paper);
            },
          ),
        ),
      ),
      Positioned(right: 0, top: 0, bottom: 0, child: Center(child: _panel())),
    ],
  );

  Widget _flow(int run) => MatchFlow(
    key: ValueKey(run),
    store: widget.store,
    rival: botClubs.first,
    onAgain: () => _start(_Jump.draftEnd),
    onStage: _onStage,
    createRoom: () {
      return _room = BotMatchRoom(
        players: widget.players,
        clubs: {Side.home: _club, Side.away: botClubs.first},
        random: Random(run),
        clock: _clock.now,
      );
    },
  );

  Widget _panel() {
    Widget button(String label, VoidCallback onTap, {bool on = false}) =>
        GestureDetector(
          onTap: onTap,
          child: Container(
            width: 40,
            height: 40,
            margin: const EdgeInsets.symmetric(vertical: 3),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: on ? FbdColors.accent : FbdColors.ink,
              border: Border.all(color: FbdColors.paper, width: 2),
            ),
            child: Text(
              label,
              style: FbdText.labelS.copyWith(
                color: FbdColors.paper,
                fontSize: 13,
              ),
            ),
          ),
        );
    return Opacity(
      opacity: .85,
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            button(
              '1',
              () => _start(_Jump.draftEnd),
              on: _jump == _Jump.draftEnd,
            ),
            button(
              '2',
              () => _start(_Jump.kickOff),
              on: _jump == _Jump.kickOff,
            ),
            button(
              '3',
              () => _start(_Jump.halfTime),
              on: _jump == _Jump.halfTime,
            ),
            const SizedBox(height: 10),
            button(['1×', '½×', '¼×'][_speed], () {
              _speed = (_speed + 1) % _speeds.length;
              if (!_isFast) _setRate(_speeds[_speed]);
              setState(() {});
            }, on: _speed > 0),
            button(_isFast ? '»' : '•', () {
              if (_isFast) {
                _arrive();
              } else {
                _isFast = true;
                _setRate(_fast);
                setState(() {});
              }
            }, on: _isFast),
          ],
        ),
      ),
    );
  }
}
