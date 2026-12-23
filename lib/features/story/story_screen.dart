import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../../app/haptics.dart';
import '../../app/stage.dart';
import '../../app/theme.dart';
import '../../app/widgets/club_crest.dart';
import '../../app/widgets/halo.dart';
import '../../app/widgets/player_portrait.dart';
import '../../app/widgets/table_view.dart';
import '../../core/models/keeper.dart';
import '../../core/models/club.dart';
import '../../core/models/side.dart';
import '../draft/table_layout.dart';
import '../draft/widgets.dart';
import 'story_art.dart';
import 'story_editor.dart';
import 'story_props.dart';
import 'story_strip.dart';
import 'story_talk.dart';
import 'story_words.dart';

/// The blocks of the story, in order.
enum StoryStep {
  shot,
  dive,
  save(isLoud: true),
  scout,
  nextDay(isLine: true),
  newspaper(isAsking: true),
  newsOut(isLine: true),
  phone(isLoud: true),
  call,
  president,
  nextMorning(isLine: true),
  reader,
  headline(isAsking: true),
  onTheNews(isLine: true),
  news(isLoud: true),
  answer,
  contract(isAsking: true),
  photo(isLoud: true),
  theDay(isLine: true),
  tunnel,
  teamsOut(isLine: true),
  versus(isLoud: true),
  squads;

  const StoryStep({
    this.isLine = false,
    this.isAsking = false,
    this.isLoud = false,
  });

  /// The narrator between two pictures.
  final bool isLine;

  /// Waits until the lit thing in it is touched; a tap does not pass it.
  final bool isAsking;
  final bool isLoud;
}

/// What the player holds up to write on it.
enum _Page { keeper, club }

/// Where the last block had its pieces on the screen when they took off.
typedef _Pieces = ({
  Map<Side, Rect> crests,
  List<({Rect rect, double angle})> cards,
  Offset words,
});

/// How a new player gets a keeper and a club: one long comic strip that asks
/// for the names where it needs them. Each block comes from below and pushes
/// the strip up; a tap brings the next one at once. It has no buttons: what
/// can be touched is lit, comes up to the reader and goes back to its place.
class StoryScreen extends StatefulWidget {
  const StoryScreen({
    super.key,
    required this.onDone,
    this.first = StoryStep.shot,
    this.keeper = const KeeperLook(),
    this.club,
  });

  /// The crests and the deck lie on the draft table by then.
  final void Function(KeeperLook keeper, Club club) onDone;

  /// Where it starts and what is known by then; for tests.
  final StoryStep first;
  final KeeperLook keeper;
  final Club? club;

  @override
  State<StoryScreen> createState() => _StoryScreenState();
}

class _StoryScreenState extends State<StoryScreen>
    with TickerProviderStateMixin {
  static const _arrivalTime = Duration(milliseconds: 620);

  /// Blocks above the current one that may still be on the screen.
  static const _kept = 5;

  /// After quick taps a lit thing does not take the next one for its own; the
  /// first wait lets a paper finish its roll.
  static const _guardTime = Duration(milliseconds: 450);
  static const _firstGuard = Duration(milliseconds: 1050);

  /// Moves the rain, the phone and the crowd.
  late final _time = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 4),
  )..repeat();

  late final _arrival = AnimationController(vsync: this, duration: _arrivalTime)
    ..addListener(_feelHit);

  /// Lays the table at the end.
  late final _landing = AnimationController(vsync: this, duration: _landTime)
    ..addListener(_feelStart);

  /// The strip goes first; then crests and cards take their places; once the
  /// deck is whole, at [_dealtMs], the words call the start.
  static const _landTime = Duration(milliseconds: 2150);
  static const _clearMs = 340.0, _cardMs = 520.0, _cardStepMs = 42.0;
  static const _dealtMs = 200.0 + 9 * _cardStepMs + _cardMs;

  /// 0 to 1 between two moments of the landing.
  double _part(double from, double length, Curve curve) => curve.transform(
    ((_landing.value * _landTime.inMilliseconds - from) / length).clamp(
      0.0,
      1.0,
    ),
  );

  /// Holds a page up to the reader.
  late final _zoom = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 620),
  );

  /// Lights the thing to touch.
  late final _light = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 260),
  );
  late final _beat = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 620),
  )..repeat(reverse: true);

  late final _blocks = [widget.first];
  late var _keeper = widget.keeper;
  late Club? _club = widget.club;

  /// They keep what they hold while the stage moves them away and back.
  final _stripKey = GlobalKey(), _heldKey = GlobalKey();

  final _paperKey = GlobalKey(), _flagKey = GlobalKey();
  final _contractKey = GlobalKey(), _lineKey = GlobalKey();
  _Page? _page;

  /// What the current block asked for is there.
  var _isAnswered = false;

  final _place = StripPlace();
  final _crestKeys = {for (final side in Side.values) side: GlobalKey()};
  final _cardKeys = [for (var i = 0; i < 10; i++) GlobalKey()];
  final _wordsKey = GlobalKey();
  _Pieces? _pieces;
  Timer? _next, _guard;
  var _hasHit = false, _hasStarted = false;

  @override
  void initState() {
    super.initState();
    _arrive();
  }

  @override
  void dispose() {
    _next?.cancel();
    _guard?.cancel();
    _time.dispose();
    _arrival.dispose();
    _landing.dispose();
    _zoom.dispose();
    _light.dispose();
    _beat.dispose();
    super.dispose();
  }

  void _arrive() {
    final step = _blocks.last;
    _hasHit = _isAnswered = false;
    _arrival.forward(from: 0);
    _next?.cancel();
    if (step.isAsking) {
      _startGuard(_firstGuard);
    } else {
      _goOnAfter(
        _arrivalTime + Duration(milliseconds: step.isLine ? 1500 : 2200),
      );
    }
  }

  void _goOnAfter(Duration time) {
    _next?.cancel();
    _next = Timer(time, _show);
  }

  void _feelHit() {
    if (_hasHit || _arrival.value < StripDelegate.hit) return;
    _hasHit = true;
    _blocks.last.isLoud ? Haptics.heavy() : Haptics.light();
  }

  void _feelStart() {
    if (_hasStarted || _landing.value * _landTime.inMilliseconds < _dealtMs) {
      return;
    }
    _hasStarted = true;
    Haptics.heavy();
  }

  void _startGuard([Duration time = _guardTime]) {
    _guard?.cancel();
    _guard = Timer(time, () {
      setState(() => _guard = null);
      _light.forward();
    });
  }

  /// The next block, or the table after the last one.
  void _show() {
    if (_pieces != null) return;
    if (_blocks.last == StoryStep.values.last) {
      _land();
      return;
    }
    _place.carried = _place.push;
    setState(() {
      _blocks.add(StoryStep.values[_blocks.last.index + 1]);
    });
    _arrive();
  }

  void _tap() {
    if (_page != null) return;
    if (!_blocks.last.isAsking || _isAnswered) return _show();
    // The lit thing beats once more for whoever taps beside it.
    if (_guard != null) return;
    Haptics.light();
    _beat.forward(from: 0).whenCompleteOrCancel(() {
      if (mounted) _beat.repeat(reverse: true);
    });
  }

  bool get _isAsking => _guard == null && !_isAnswered && _page == null;

  void _hold(_Page page) {
    if (!_isAsking) return;
    Haptics.medium();
    _light.reverse();
    setState(() => _page = page);
  }

  /// The page goes back to its place, with what is written on it now.
  Future<void> _layBack({KeeperLook? keeper, Club? club}) async {
    setState(() {
      _keeper = keeper ?? _keeper;
      _club = club ?? _club;
    });
    // The comic shows it before the page is on its way.
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    await _zoom.reverse().orCancel.catchError((_) {});
    if (!mounted) return;
    Haptics.light();
    setState(() {
      _page = null;
      _isAnswered = _blocks.last != StoryStep.contract;
    });
    _isAnswered
        ? _goOnAfter(const Duration(milliseconds: 1500))
        : _light.forward();
  }

  void _signed(bool isStamped) {
    if (isStamped) {
      // A tap may have gone on already.
      if (_blocks.last == StoryStep.contract) _show();
      return;
    }
    _light.reverse();
    setState(() => _isAnswered = true);
    _next?.cancel();
  }

  Future<void> _land() async {
    _next?.cancel();
    RenderBox box(GlobalKey key) =>
        key.currentContext!.findRenderObject()! as RenderBox;
    Offset center(GlobalKey key) =>
        box(key).localToGlobal(box(key).size.center(Offset.zero));
    Rect place(GlobalKey key) => Rect.fromCenter(
      center: center(key),
      width: box(key).size.width,
      height: box(key).size.height,
    );
    setState(
      () => _pieces = (
        crests: {
          for (final side in Side.values) side: place(_crestKeys[side]!),
        },
        cards: [
          for (final (i, key) in _cardKeys.indexed)
            (rect: place(key), angle: _fanned(i).angle),
        ],
        words: center(_wordsKey),
      ),
    );
    Haptics.medium();
    await _landing.forward().orCancel.catchError((_) {});
    if (mounted) widget.onDone(_keeper, _club!);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.transparent,
    body: MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1,
      child: Listener(
        onPointerDown: (_) {
          if (_guard != null) _startGuard();
        },
        child: Stage(
          child: Stack(
            fit: StackFit.expand,
            children: [
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _tap,
                child: StageSlide(
                  from: AxisDirection.down,
                  child: AnimatedBuilder(
                    key: _stripKey,
                    animation: Listenable.merge([_landing, _zoom]),
                    builder: (context, strip) => FractionalTranslation(
                      translation: Offset(
                        stripAway(_zoom.value) -
                            1.15 * _part(0, _clearMs, Curves.easeInCubic),
                        0,
                      ),
                      child: strip,
                    ),
                    child: SafeArea(
                      minimum: const EdgeInsets.only(bottom: 12),
                      child: _strip(context),
                    ),
                  ),
                ),
              ),
              IgnorePointer(
                child: CustomPaint(
                  painter: Spotlight(
                    hole: _litThing,
                    ring: _isOnContract ? _lineKey : _litThing,
                    shown: _light,
                    beat: _beat,
                  ),
                ),
              ),
              if (_page case final page?)
                StageSlide(from: AxisDirection.left, child: _held(page)),
              if (_pieces case final from?)
                IgnorePointer(child: _toTable(from)),
            ],
          ),
        ),
      ),
    ),
  );

  GlobalKey get _litThing => switch (_blocks.last) {
    StoryStep.contract => _contractKey,
    StoryStep.headline => _flagKey,
    _ => _paperKey,
  };

  bool get _isOnContract => _blocks.last == StoryStep.contract;

  Widget _held(_Page page) => switch (page) {
    _Page.keeper => KeeperEditor(
      key: _heldKey,
      keeper: _keeper,
      contractWith: _isOnContract ? _club : null,
      source: _isOnContract ? _contractKey : _paperKey,
      zoom: _zoom,
      onDone: (keeper) => _layBack(keeper: keeper),
    ),
    _Page.club => ClubEditor(
      key: _heldKey,
      club: _club,
      contractWith: _isOnContract ? _keeper : null,
      source: _isOnContract ? _contractKey : _flagKey,
      zoom: _zoom,
      onDone: (club) => _layBack(club: club),
    ),
  };

  /// The place of the lit thing [key] in the comic stays empty while it is
  /// held up.
  Widget _unlessHeld(GlobalKey key, Widget child) => AnimatedBuilder(
    animation: _zoom,
    builder: (context, child) => Opacity(
      opacity: _page != null && _litThing == key && !_zoom.isDismissed ? 0 : 1,
      child: child,
    ),
    child: child,
  );

  Widget _strip(BuildContext context) {
    final last = _blocks.length - 1, first = max(0, last - _kept);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: CustomMultiChildLayout(
        delegate: StripDelegate(
          first: first,
          last: last,
          gaps: [
            for (var i = first; i <= last; i++)
              StripDelegate.gap - (i == 0 ? 0 : storySlant),
          ],
          arrival: _arrival,
          strip: _place,
        ),
        children: [
          for (var i = first; i <= last; i++)
            LayoutId(
              key: ValueKey(i),
              id: i,
              child: IgnorePointer(
                ignoring: i < last || !_isAsking,
                child: RepaintBoundary(child: _block(context, i)),
              ),
            ),
        ],
      ),
    );
  }

  /// The edge between block [i] and the one above it.
  Slant _slantAbove(int i) => i == 0
      ? Slant.none
      : i.isOdd
      ? Slant.left
      : Slant.right;

  Widget _block(BuildContext context, int i) {
    final step = _blocks[i];
    final padding = MediaQuery.paddingOf(context);
    final room = MediaQuery.sizeOf(context).height - padding.vertical;
    return StoryPicture(
      top: _slantAbove(i),
      bottom: step == StoryStep.squads ? Slant.none : _slantAbove(i + 1),
      height: switch (step) {
        _ when step.isLine => 92,
        StoryStep.save => room * .36,
        StoryStep.call || StoryStep.reader || StoryStep.news => room * .5,
        StoryStep.newspaper || StoryStep.headline => room * .66,
        StoryStep.contract => room * .7,
        StoryStep.tunnel => room * .62,
        StoryStep.versus => room * .46,
        StoryStep.squads => room * .66,
        _ => room * .43,
      },
      child: _picture(context, step),
    );
  }

  /// Nobody in the story has the face the player picked for his keeper.
  String _other(String face, String instead) =>
      _keeper.face == face ? instead : face;

  Widget _picture(BuildContext context, StoryStep step) {
    final words = StoryWords.of(context);
    const blue = PanelBack(FbdColors.glowMine, Color(0xFF256795));
    return switch (step) {
      StoryStep.shot => Stack(
        fit: StackFit.expand,
        children: [
          CustomPaint(painter: Shot(_time)),
          Positioned(left: 14, top: 14, child: Caption(words.night)),
          Positioned(right: 16, bottom: 22, child: Noise(words.kick)),
        ],
      ),
      StoryStep.dive => CustomPaint(painter: NightPitch(_time)),
      StoryStep.save => Stack(
        fit: StackFit.expand,
        children: [
          const CustomPaint(painter: GlovesOnBall()),
          Positioned(right: 18, top: 18, child: Noise(words.save)),
        ],
      ),
      StoryStep.scout => _Talk(
        painter: blue,
        words: words.how,
        person: const _Person(StoryFace.scout, .8, hasHat: true),
      ),
      StoryStep.phone => Stack(
        fit: StackFit.expand,
        children: [
          CustomPaint(painter: RingingPhone(_time)),
          Positioned(
            right: 16,
            top: 70,
            child: Noise(words.ring, size: 58, angle: .1),
          ),
        ],
      ),
      StoryStep.call => _Talk(
        painter: blue,
        words: words.call(nameUpperCase(_keeper.name)),
        person: const _Person(StoryFace.scout, .6, hasHat: true),
      ),
      StoryStep.president => _Talk(
        painter: const PanelBack(FbdColors.tierGold, FbdColors.coinLight),
        words: words.getHim,
        person: _Person(_other('p003', 'p002'), .85, isMirrored: true),
      ),
      StoryStep.newspaper => _keeperNews(),
      StoryStep.reader => _reader(words),
      StoryStep.headline => _transferNews(),
      StoryStep.news => _television(words),
      StoryStep.contract => _contract(),
      StoryStep.answer => _Talk(
        painter: const PanelBack(FbdColors.accent, Color(0xFF93231C)),
        words: words.whereToSign,
        person: _Person(_keeper.face, .78),
      ),
      StoryStep.photo => _photo(words),
      StoryStep.tunnel => Stack(
        fit: StackFit.expand,
        children: [
          FittedBox(
            fit: BoxFit.cover,
            clipBehavior: Clip.hardEdge,
            alignment: const Alignment(0, .1),
            child: SizedBox(
              width: 390,
              height: 740,
              child: CustomPaint(painter: Tunnel(_time, kit: Kit.of(_club!))),
            ),
          ),
          Positioned(
            left: 14,
            right: 14,
            bottom: 26,
            child: _NamePlate(_keeper.name, words.firstTime),
          ),
        ],
      ),
      StoryStep.versus => _versus(),
      StoryStep.squads => _squads(words),
      StoryStep.nextDay => _Line(words.nextDay),
      StoryStep.newsOut => _Line(words.newsOut),
      StoryStep.nextMorning => _Line(words.nextMorning),
      StoryStep.onTheNews => _Line(words.onTheNews),
      StoryStep.theDay => _Line(words.theDay),
      _ => _Line(words.teamsOut),
    };
  }

  /// The morning paper, thrown on the mat.
  Widget _keeperNews() => GestureDetector(
    onTap: () => _hold(_Page.keeper),
    child: CustomPaint(
      painter: const PanelBack(FbdColors.accent, Color(0xFF93231C)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 40, 26, 44),
        child: FittedBox(
          child: RollIn(
            child: _unlessHeld(
              _paperKey,
              KeeperPage(
                key: _paperKey,
                keeper: _keeper,
                isUnknown: !_keeper.isValid,
              ),
            ),
          ),
        ),
      ),
    ),
  );

  /// Somebody finds it in his paper.
  Widget _reader(StoryWords words) => CustomPaint(
    painter: const PanelBack(Color(0xFF2A5F48), Color(0xFF1F4D3A)),
    child: LayoutBuilder(
      builder: (context, box) {
        final h = box.maxHeight;
        return Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              left: 14,
              bottom: h * .06,
              child: StoryPerson(_other('p006', 'p001'), width: h * .6),
            ),
            Positioned(
              left: 6,
              bottom: -h * .1,
              width: h * .74,
              height: h * .48,
              child: const CustomPaint(painter: HeldPaper()),
            ),
            Positioned(
              right: 12,
              top: 26,
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: box.maxWidth * .56),
                child: Bubble(words.ofTheYear, tail: const Offset(-.08, 1.25)),
              ),
            ),
          ],
        );
      },
    ),
  );

  /// What he reads, through his eyes.
  Widget _transferNews() => GestureDetector(
    onTap: () => _hold(_Page.club),
    child: CustomPaint(
      painter: const PanelBack(Color(0xFF2A5F48), Color(0xFF1F4D3A)),
      foregroundPainter: const ReadingHands(),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 34, 26, 40),
        child: FittedBox(
          child: TransferPage(
            keeper: _keeper,
            club: _club,
            flag: _unlessHeld(
              _flagKey,
              ClubFlag(
                key: _flagKey,
                club:
                    _club ??
                    Club(name: '', code: '', crest: starterCrests.first),
                isUnknown: _club == null,
              ),
            ),
          ),
        ),
      ),
    ),
  );

  Widget _television(StoryWords words) => CustomPaint(
    painter: const PanelBack(FbdColors.tierGold, FbdColors.coinLight),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(18, 36, 18, 38),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: FbdColors.ink,
          borderRadius: BorderRadius.circular(26),
          border: Border.all(color: FbdColors.paper, width: 3),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(15),
          child: CustomPaint(
            painter: const PanelBack(
              FbdColors.glowMine,
              Color(0xFF256795),
              hasRays: true,
            ),
            child: LayoutBuilder(
              builder: (context, box) => Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned(
                    left: -6,
                    bottom: box.maxHeight * .2,
                    child: StoryPerson(
                      _other('p004', 'p001'),
                      width: box.maxHeight * .66,
                      kit: const Kit(FbdColors.ink, FbdColors.accent),
                    ),
                  ),
                  Positioned(
                    right: 12,
                    top: 14,
                    width: box.maxWidth * .43,
                    height: box.maxHeight * .5,
                    child: Container(
                      foregroundDecoration: BoxDecoration(
                        border: Border.all(color: FbdColors.paper, width: 4),
                      ),
                      child: ClipRect(
                        child: CustomPaint(
                          painter: PanelBack(
                            Kit.of(_club!).secondary,
                            Color.lerp(
                              Kit.of(_club!).secondary,
                              FbdColors.ink,
                              .2,
                            )!,
                          ),
                          child: FittedBox(
                            fit: BoxFit.cover,
                            alignment: Alignment.topCenter,
                            child: Padding(
                              padding: const EdgeInsets.only(top: 12),
                              child: StoryFace(
                                _keeper.face,
                                width: 160,
                                kit: Kit.of(_club!),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    right: 4,
                    top: box.maxHeight * .4,
                    child: Halo(
                      color: FbdColors.ink,
                      width: 4,
                      edge: 0,
                      child: SizedBox(
                        height: box.maxHeight * .24,
                        width: box.maxHeight * .24 * ClubCrest.aspectRatio,
                        child: ClubCrest(_club!, hasEdge: true),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: _Ticker(
                      label: words.breaking,
                      headline: words.deal,
                      names:
                          '${nameUpperCase(_club!.name)}  ×  '
                          '${nameUpperCase(_keeper.name)}',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );

  Widget _contract() => CustomPaint(
    painter: const PanelBack(FbdColors.glowMine, Color(0xFF256795)),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(18, 32, 24, 40),
      child: FittedBox(
        child: Transform.rotate(
          angle: .02,
          child: _unlessHeld(
            _contractKey,
            ContractPage(
              key: _contractKey,
              keeper: _keeper,
              club: _club!,
              lineKey: _lineKey,
              onKeeper: () => _hold(_Page.keeper),
              onClub: () => _hold(_Page.club),
              onSigned: _signed,
            ),
          ),
        ),
      ),
    ),
  );

  Widget _photo(StoryWords words) {
    final kit = Kit.of(_club!);
    return CustomPaint(
      painter: PanelBack(
        kit.secondary,
        Color.lerp(kit.secondary, FbdColors.ink, .16)!,
        hasRays: true,
      ),
      child: LayoutBuilder(
        builder: (context, size) {
          final h = size.maxHeight;
          return Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              for (final side in const [-1, 1])
                Align(
                  alignment: Alignment(side * .84, -.62),
                  child: SizedBox(
                    height: h * .24,
                    width: h * .24 * ClubCrest.aspectRatio,
                    child: ClubCrest(_club!, hasEdge: true),
                  ),
                ),
              Positioned(
                top: h * .1,
                child: Halo(
                  color: FbdColors.ink,
                  width: 0,
                  edge: 4,
                  child: StoryFace(_keeper.face, width: h * .74, kit: kit),
                ),
              ),
              Positioned.fill(
                child: CustomPaint(painter: Photographers(_time)),
              ),
              Positioned(
                left: 14,
                bottom: 50,
                child: Noise(words.click, size: 44),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _versus() {
    final rival = botClubs.first;
    // The cut leaves room for my name at the top and for his at the bottom.
    Widget name(Club club, Alignment corner) => Align(
      alignment: corner,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 30),
        child: FractionallySizedBox(
          widthFactor: .56,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: corner,
            child: Text(
              nameUpperCase(club.name),
              style: outlined(
                FbdText.titleL.copyWith(
                  fontSize: 30,
                  height: 1.2,
                  color: FbdColors.paper,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    return CustomPaint(
      painter: Rivals(Kit.of(_club!), Kit.of(rival)),
      child: LayoutBuilder(
        builder: (context, box) {
          final height = min(box.maxHeight * .4, 146.0);
          return Stack(
            alignment: Alignment.center,
            children: [
              name(_club!, Alignment.topLeft),
              name(rival, Alignment.bottomRight),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                spacing: 34,
                children: [
                  for (final club in [_club!, rival])
                    Halo(
                      color: FbdColors.ink,
                      width: 6,
                      edge: 0,
                      child: SizedBox(
                        height: height,
                        width: height * ClubCrest.aspectRatio,
                        child: ClubCrest(club, hasEdge: true),
                      ),
                    ),
                ],
              ),
              const Noise('VS', size: 62, angle: 0),
            ],
          );
        },
      ),
    );
  }

  /// How card [i] of the last block lies: every other one is mine, from the
  /// left to the right. The cards are wide, so they stand on their short side.
  static ({Side side, int place, double angle}) _fanned(int i) {
    final side = i.isEven ? Side.home : Side.away;
    final place = i ~/ 2 - 2, up = side == Side.home ? 1 : -1;
    return (side: side, place: place, angle: up * (pi / 2 + place * .2));
  }

  /// Both clubs as they sit at the draft table, their cards still face down.
  Widget _squads(StoryWords words) => CustomPaint(
    painter: const PanelBack(FbdColors.ink, Color(0xFF1F3B50), hasRays: true),
    child: LayoutBuilder(
      builder: (context, box) {
        final size = box.biggest, h = size.height;
        final isThere = _pieces == null;
        return Stack(
          children: [
            for (final (i, key) in _cardKeys.indexed)
              if (_fanned(i) case final card)
                Positioned.fromRect(
                  rect: Rect.fromCenter(
                    center: Offset(
                      size.width * .5 + card.place * size.width * .14,
                      h * .5 +
                          (card.side == Side.home ? 1 : -1) *
                              h *
                              (.178 - card.place.abs() * .02),
                    ),
                    width: h * .19,
                    height: h * .152,
                  ),
                  child: Transform.rotate(
                    angle: card.angle,
                    child: SizedBox.expand(
                      key: key,
                      child: isThere ? const CardBack() : null,
                    ),
                  ),
                ),
            for (final side in Side.values)
              Align(
                alignment: Alignment(0, side == Side.home ? .86 : -.86),
                child: SizedBox(
                  key: _crestKeys[side],
                  width: h * .24 * ClubCrest.aspectRatio,
                  height: h * .24,
                  child: isThere
                      ? ClubCrest(_clubOf(side), hasEdge: true)
                      : null,
                ),
              ),
            Center(
              child: Opacity(
                key: _wordsKey,
                opacity: isThere ? 1 : 0,
                child: _call(words),
              ),
            ),
          ],
        );
      },
    ),
  );

  Widget _call(StoryWords words) => Noise(words.pick, size: 44, angle: -.05);

  Club _clubOf(Side side) => side == Side.home ? _club! : botClubs.first;

  /// The pieces of the last block stay when the strip leaves and lay the
  /// table: the crests go to their sides, the cards gather to the deck, and
  /// the words call the start. The draft goes on with all of it.
  Widget _toTable(_Pieces from) => AnimatedBuilder(
    animation: _landing,
    builder: (context, _) => TableView(
      isBare: true,
      builder: (context, size) {
        final layout = TableLayout(size, Side.home);
        final screen = TableScreen.of(context);
        final scale = MediaQuery.sizeOf(context).width / screen.width;
        Offset onTable(Offset at) => screen.topLeft + at / scale;
        Rect start(Rect rect) => Rect.fromCenter(
          center: onTable(rect.center),
          width: rect.width / scale,
          height: rect.height / scale,
        );
        final toSides = _part(120, 760, Curves.easeInOutCubic);
        // Swells as the last card lands, holds its breath and bursts.
        final swell = _part(_dealtMs - 40, 300, Curves.easeOutBack);
        final burst = _part(_dealtMs + 560, 420, Curves.easeInCubic);
        return Stack(
          clipBehavior: Clip.none,
          children: [
            for (final (i, card) in from.cards.indexed)
              _gathered(layout, i, start(card.rect), card.angle),
            for (final side in Side.values)
              Positioned.fromRect(
                rect: Rect.lerp(
                  start(from.crests[side]!),
                  layout.crest(side),
                  toSides,
                )!,
                child: ClubCrest(_clubOf(side), hasEdge: true),
              ),
            Positioned.fromRect(
              rect: Rect.fromCenter(
                center: Offset.lerp(
                  onTable(from.words),
                  layout.card.center,
                  toSides,
                )!,
                width: size.width * 2,
                height: 120,
              ),
              child: Opacity(
                opacity: 1 - burst,
                child: Transform.scale(
                  scale: (1 + .28 * swell + 2.6 * burst) / scale,
                  child: Center(child: _call(StoryWords.of(context))),
                ),
              ),
            ),
          ],
        );
      },
    ),
  );

  /// Card [i] on its way to the deck. The last five end as the draft shows its
  /// deck, the open card on top; the first five lie hidden under them.
  Widget _gathered(TableLayout layout, int i, Rect from, double angle) {
    final t = _part(200 + i * _cardStepMs, _cardMs, Curves.easeInOutCubic);
    final depth = 4 - i % 5;
    final to = depth == 0
        ? (rect: layout.card, angle: 0.0)
        : layout.deck(depth, depth);
    return Positioned.fromRect(
      rect: Rect.lerp(from, to.rect, t)!,
      child: Transform.rotate(
        angle: angle + (to.angle - angle) * t,
        child: const CardBack(),
      ),
    );
  }
}

/// The narrator between two pictures.
class _Line extends StatelessWidget {
  const _Line(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: FbdColors.ink,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            text,
            style: FbdText.titleL.copyWith(
              fontSize: 31,
              height: 1.2,
              color: FbdColors.paper,
            ),
          ),
        ),
      ),
    ),
  );
}

/// The lower part of the picture on the news.
class _Ticker extends StatelessWidget {
  const _Ticker({
    required this.label,
    required this.headline,
    required this.names,
  });

  final String label, headline, names;

  Widget _text(String text, double size, Color color) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Text(
      text,
      style: FbdText.titleL.copyWith(fontSize: size, height: 1.2, color: color),
    ),
  );

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Align(
        alignment: Alignment.centerLeft,
        child: Container(
          color: FbdColors.accent,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
          child: _text(label, 18, FbdColors.paper),
        ),
      ),
      Container(
        color: FbdColors.raised,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
        child: _text(headline, 36, FbdColors.ink),
      ),
      Container(
        color: FbdColors.ink,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
        child: _text(names, 17, FbdColors.coinLight),
      ),
    ],
  );
}

class _NamePlate extends StatelessWidget {
  const _NamePlate(this.name, this.words);

  final String name, words;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      decoration: BoxDecoration(
        color: FbdColors.raised,
        border: Border.all(color: FbdColors.ink, width: 4),
      ),
      child: Column(
        children: [
          Text(
            nameUpperCase(name),
            style: FbdText.titleL.copyWith(
              fontSize: 36,
              height: 1.2,
              color: FbdColors.ink,
            ),
          ),
          Text(
            words,
            style: FbdText.titleM.copyWith(
              fontSize: 20,
              color: FbdColors.accent,
            ),
          ),
        ],
      ),
    ),
  );
}

/// Who speaks: [size] is the width in parts of the height of the picture.
/// Mirrored ones stand at the right.
class _Person {
  const _Person(
    this.face,
    this.size, {
    this.hasHat = false,
    this.isMirrored = false,
  });

  final String face;
  final double size;
  final bool hasHat, isMirrored;
}

/// Somebody at the edge of a picture and what he says.
class _Talk extends StatelessWidget {
  const _Talk({
    required this.painter,
    required this.words,
    required this.person,
  });

  final CustomPainter painter;
  final String words;
  final _Person person;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: painter,
    child: LayoutBuilder(
      builder: (context, box) {
        final width = box.maxHeight * person.size;
        final isRight = person.isMirrored;
        return Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              left: isRight ? null : 0,
              right: isRight ? 0 : null,
              bottom: -width * .1,
              child: StoryPerson(
                person.face,
                width: width,
                hasHat: person.hasHat,
                isMirrored: isRight,
              ),
            ),
            Positioned(
              left: isRight ? 14 : null,
              right: isRight ? null : 14,
              top: 26,
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: box.maxWidth * .56),
                child: Bubble(
                  words,
                  tail: isRight
                      ? const Offset(1.13, .9)
                      : const Offset(-.13, .9),
                ),
              ),
            ),
          ],
        );
      },
    ),
  );
}
