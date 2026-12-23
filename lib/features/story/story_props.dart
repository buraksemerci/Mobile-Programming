import 'dart:math';

import 'package:flutter/material.dart';

import '../../app/haptics.dart';
import '../../app/theme.dart';
import '../../app/widgets/club_crest.dart';
import '../../app/widgets/halo.dart';
import '../../app/widgets/player_portrait.dart';
import '../../core/models/keeper.dart';
import '../../core/models/club.dart';
import 'story_art.dart';
import 'story_words.dart';

/// The things of the story that the player takes in his hands. They look the
/// same in the comic and, larger, while he writes on them.

/// Every page is laid out at this width and then scaled as a picture.
const storyPageWidth = 346.0;

/// A sheet that rolls up to its place like a thrown newspaper.
class RollIn extends StatelessWidget {
  const RollIn({super.key, required this.child, this.angle = -.026});

  final double angle;
  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder(
    tween: Tween(begin: 0.0, end: 1.0),
    duration: const Duration(milliseconds: 950),
    curve: Curves.easeOutCubic,
    builder: (context, t, page) => Transform.rotate(
      angle: angle + (1 - t) * 2 * pi,
      child: Transform.scale(scale: .25 + .75 * t, child: page),
    ),
    child: child,
  );
}

/// A front page with its title, a red line and columns nobody reads.
class StoryPaper extends StatelessWidget {
  const StoryPaper({super.key, required this.kicker, required this.children});

  final String kicker;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
    decoration: BoxDecoration(
      color: FbdColors.raised,
      border: Border.all(color: FbdColors.ink, width: 4),
      boxShadow: const [BoxShadow(color: FbdColors.ink, offset: Offset(7, 8))],
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FittedBox(
          child: Text(
            StoryWords.of(context).paper,
            style: FbdText.titleL.copyWith(color: FbdColors.ink),
          ),
        ),
        const SizedBox(height: 8),
        Container(height: 4, color: FbdColors.ink),
        const SizedBox(height: 3),
        Container(height: 1.5, color: FbdColors.ink),
        const SizedBox(height: 10),
        Container(
          color: FbdColors.accent,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          alignment: Alignment.center,
          child: Text(
            kicker,
            style: FbdText.titleM.copyWith(
              fontSize: 18,
              color: FbdColors.paper,
            ),
          ),
        ),
        ...children,
        const SizedBox(height: 12),
        // Columns nobody reads.
        Row(
          spacing: 14,
          children: [
            for (var column = 0; column < 3; column++)
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 5,
                  children: [
                    for (var row = 0; row < 5; row++)
                      FractionallySizedBox(
                        widthFactor: row == 4 ? .4 + column * .2 : 1,
                        child: Container(
                          height: 4,
                          color: FbdColors.disabledFill,
                        ),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ],
    ),
  );
}

/// A thing nobody knows yet: only its outline.
class _Unknown extends StatelessWidget {
  const _Unknown({
    super.key,
    required this.isUnknown,
    required this.color,
    required this.child,
  });

  final bool isUnknown;
  final Color color;
  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder(
    tween: Tween(end: isUnknown ? 1.0 : 0.0),
    duration: const Duration(milliseconds: 350),
    builder: (context, t, child) => t == 0
        ? child!
        : ColorFiltered(
            colorFilter: ColorFilter.mode(
              color.withValues(alpha: t),
              BlendMode.srcATop,
            ),
            child: child,
          ),
    child: child,
  );
}

/// The front page about the keeper of the lower leagues.
class KeeperPage extends StatelessWidget {
  const KeeperPage({
    super.key,
    required this.keeper,
    this.isUnknown = false,
    this.headline,
    this.controls = const [],
  });

  final KeeperLook keeper;

  /// A question over an outline instead of a name over a face.
  final bool isUnknown;

  /// Takes the place of the name while it is written.
  final Widget? headline;

  /// Over the photo.
  final List<Widget> controls;

  static final headlineStyle = FbdText.titleL.copyWith(
    fontSize: 54,
    color: FbdColors.ink,
  );

  @override
  Widget build(BuildContext context) {
    final words = StoryWords.of(context);
    return SizedBox(
      width: storyPageWidth,
      child: StoryPaper(
        kicker: words.newKeeper,
        children: [
          headline ??
              SizedBox(
                height: headlineStyle.fontSize! * 1.35,
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      isUnknown ? words.whoIsHe : nameUpperCase(keeper.name),
                      style: headlineStyle,
                    ),
                  ),
                ),
              ),
          SizedBox(
            height: 230,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  child: Container(
                    foregroundDecoration: BoxDecoration(
                      border: Border.all(color: FbdColors.ink, width: 4),
                    ),
                    child: ClipRect(
                      child: CustomPaint(
                        painter: const PanelBack(
                          FbdColors.tierGold,
                          FbdColors.coinLight,
                          hasRays: true,
                        ),
                        child: Align(
                          alignment: Alignment.bottomCenter,
                          child: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 160),
                            child: _Unknown(
                              key: ValueKey(keeper.face),
                              isUnknown: isUnknown,
                              color: FbdColors.ink,
                              child: StoryFace(keeper.face, width: 205),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                if (isUnknown)
                  const Align(
                    alignment: Alignment(0, .1),
                    child: _Question(size: 92),
                  ),
                ...controls,
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Question extends StatelessWidget {
  const _Question({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) => Text(
    '?',
    style: FbdText.titleL.copyWith(
      fontSize: size,
      height: 1.2,
      color: FbdColors.paper,
    ),
  );
}

/// The flag of a club: its crest hangs on it and its name goes across.
class ClubFlag extends StatelessWidget {
  const ClubFlag({
    super.key,
    required this.club,
    this.isUnknown = false,
    this.name,
    this.onTap,
  });

  static const height = 372.0;

  final Club club;
  final bool isUnknown;

  /// Takes the place of the name while it is written.
  final Widget? name;
  final VoidCallback? onTap;

  static final nameStyle = outlined(
    FbdText.titleL.copyWith(fontSize: 38, color: FbdColors.paper),
    width: 6,
  );

  @override
  Widget build(BuildContext context) => SizedBox(
    width: storyPageWidth,
    height: height,
    child: Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            onTap: onTap,
            child: _Unknown(
              isUnknown: isUnknown,
              color: FbdColors.textSecondary,
              child: CustomPaint(
                painter: _FlagPainter(Kit.of(club)),
                child: const SizedBox.expand(),
              ),
            ),
          ),
        ),
        Positioned(
          top: 38,
          left: 0,
          right: 0,
          child: IgnorePointer(
            child: Center(
              child: Stack(
                alignment: Alignment.center,
                children: [
                  _Unknown(
                    isUnknown: isUnknown,
                    color: FbdColors.ink,
                    child: Halo(
                      color: FbdColors.ink,
                      width: 7,
                      edge: 3,
                      child: SizedBox(
                        height: 176,
                        width: 176 * ClubCrest.aspectRatio,
                        child: ClubCrest(club, hasEdge: true),
                      ),
                    ),
                  ),
                  if (isUnknown) const _Question(size: 110),
                ],
              ),
            ),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          top: 234,
          child: Container(
            color: FbdColors.ink,
            height: nameStyle.fontSize! * 1.35 + 8,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child:
                name ??
                Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      isUnknown ? '? ? ?' : nameUpperCase(club.name),
                      style: nameStyle,
                    ),
                  ),
                ),
          ),
        ),
      ],
    ),
  );
}

/// The front page about the club that wants the keeper.
class TransferPage extends StatelessWidget {
  const TransferPage({
    super.key,
    required this.keeper,
    required this.club,
    required this.flag,
  });

  final KeeperLook keeper;

  /// Null while nobody knows which one it is.
  final Club? club;

  /// The flag in the photo, as large as [ClubFlag] is laid out.
  final Widget flag;

  @override
  Widget build(BuildContext context) {
    final words = StoryWords.of(context);
    Widget line(String text, TextStyle style, double height) => SizedBox(
      height: height,
      child: Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(text, style: style),
        ),
      ),
    );
    return SizedBox(
      width: storyPageWidth,
      child: StoryPaper(
        kicker: words.transfer,
        children: [
          line(
            club == null ? words.whichClub : nameUpperCase(club!.name),
            KeeperPage.headlineStyle,
            66,
          ),
          line(
            words.wants(nameUpperCase(keeper.name)),
            FbdText.titleM.copyWith(fontSize: 24, color: FbdColors.accent),
            34,
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 224,
            child: DecoratedBox(
              position: DecorationPosition.foreground,
              decoration: BoxDecoration(
                border: Border.all(color: FbdColors.ink, width: 4),
              ),
              child: ClipRect(
                child: CustomPaint(
                  painter: const PanelBack(
                    FbdColors.tierGold,
                    FbdColors.coinLight,
                    hasRays: true,
                  ),
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Positioned(
                        right: -22,
                        bottom: 0,
                        child: StoryFace(keeper.face, width: 176),
                      ),
                      Positioned(
                        left: 14,
                        top: 14,
                        width: 178,
                        child: FittedBox(child: flag),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The paper that makes it final. Nothing on it looks like a button: the
/// line is signed by touching it, the top is changed by touching it.
class ContractPage extends StatefulWidget {
  const ContractPage({
    super.key,
    required this.keeper,
    required this.club,
    this.lineKey,
    this.onKeeper,
    this.onClub,
    this.onSigned,
  });

  final KeeperLook keeper;
  final Club club;

  /// Where he signs.
  final GlobalKey? lineKey;
  final VoidCallback? onKeeper, onClub;

  /// The first call as the pen touches the paper, the second once it is
  /// stamped.
  final ValueChanged<bool>? onSigned;

  @override
  State<ContractPage> createState() => _ContractPageState();
}

class _ContractPageState extends State<ContractPage>
    with SingleTickerProviderStateMixin {
  late final _signing = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );
  var _isSigned = false, _isStamped = false;

  @override
  void dispose() {
    _signing.dispose();
    super.dispose();
  }

  Future<void> _sign() async {
    if (_isSigned) return;
    setState(() => _isSigned = true);
    widget.onSigned?.call(false);
    Haptics.medium();
    await _signing.forward().orCancel.catchError((_) {});
    if (!mounted) return;
    setState(() => _isStamped = true);
    await Future<void>.delayed(const Duration(milliseconds: 1000));
    if (mounted) widget.onSigned?.call(true);
  }

  Widget _touch(VoidCallback? onTap, String label, Widget child) => Semantics(
    button: true,
    label: label,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _isSigned ? null : onTap,
      child: child,
    ),
  );

  Widget _name(String name) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Text(
      nameUpperCase(name),
      style: FbdText.titleL.copyWith(fontSize: 40, color: FbdColors.ink),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final words = StoryWords.of(context);
    final badge = AnimatedOpacity(
      opacity: _isSigned ? 0 : 1,
      duration: const Duration(milliseconds: 200),
      child: const _Pencil(),
    );
    return SizedBox(
      width: storyPageWidth,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          _Deed(
            title: words.contract,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  _touch(
                    widget.onKeeper,
                    words.keeperName,
                    Stack(
                      clipBehavior: Clip.none,
                      children: [
                        StoryFace(
                          widget.keeper.face,
                          width: 146,
                          kit: Kit.of(widget.club),
                        ),
                        Positioned(right: -6, top: 4, child: badge),
                      ],
                    ),
                  ),
                  _touch(
                    widget.onClub,
                    words.clubName,
                    Stack(
                      clipBehavior: Clip.none,
                      children: [
                        SizedBox(
                          height: 128,
                          width: 128 * ClubCrest.aspectRatio,
                          child: ClubCrest(widget.club),
                        ),
                        Positioned(right: -12, top: -14, child: badge),
                      ],
                    ),
                  ),
                ],
              ),
              Container(height: 4, color: FbdColors.ink),
              const SizedBox(height: 10),
              _touch(
                widget.onKeeper,
                words.keeperName,
                _name(widget.keeper.name),
              ),
              const SizedBox(height: 8),
              const Center(
                child: SizedBox(
                  width: 34,
                  height: 3,
                  child: ColoredBox(color: FbdColors.accent),
                ),
              ),
              const SizedBox(height: 8),
              _touch(widget.onClub, words.clubName, _name(widget.club.name)),
              const SizedBox(height: 26),
              _touch(
                _sign,
                words.sign,
                Container(
                  key: widget.lineKey,
                  height: 78,
                  decoration: const BoxDecoration(
                    border: Border(
                      bottom: BorderSide(color: FbdColors.ink, width: 3),
                    ),
                  ),
                  child: Stack(
                    children: [
                      Positioned(
                        left: 4,
                        bottom: 2,
                        child: Text(
                          '×',
                          style: FbdText.titleL.copyWith(
                            fontSize: 64,
                            height: 1.1,
                            color: FbdColors.accent,
                          ),
                        ),
                      ),
                      AnimatedOpacity(
                        opacity: _isSigned ? 0 : 1,
                        duration: const Duration(milliseconds: 200),
                        child: Center(
                          child: Text(
                            words.signHere,
                            style: FbdText.titleM.copyWith(
                              fontSize: 24,
                              color: FbdColors.accent,
                            ),
                          ),
                        ),
                      ),
                      Positioned.fill(
                        left: 30,
                        child: AnimatedBuilder(
                          animation: _signing,
                          builder: (context, _) => CustomPaint(
                            painter: Signature(
                              _signing.value,
                              widget.keeper.name,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 22),
              Text(
                words.forever,
                textAlign: TextAlign.center,
                style: FbdText.labelM.copyWith(color: FbdColors.accent),
              ),
            ],
          ),
          Positioned(right: 6, bottom: -6, child: _stamp(words)),
        ],
      ),
    );
  }

  /// The seal that is slammed on the paper after the last stroke.
  Widget _stamp(StoryWords words) => IgnorePointer(
    child: AnimatedScale(
      scale: _isStamped ? 1 : 3,
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeInCubic,
      onEnd: Haptics.heavy,
      child: AnimatedOpacity(
        opacity: _isStamped ? 1 : 0,
        duration: const Duration(milliseconds: 100),
        child: Transform.rotate(
          angle: -.22,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            decoration: BoxDecoration(
              color: FbdColors.raised,
              border: Border.all(color: FbdColors.accent, width: 5),
            ),
            child: Text(
              words.signed,
              style: FbdText.titleL.copyWith(
                fontSize: 34,
                height: 1.25,
                color: FbdColors.accent,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// The paper of the contract, both its sides.
class _Deed extends StatelessWidget {
  const _Deed({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(20, 16, 20, 18),
    decoration: BoxDecoration(
      color: FbdColors.raised,
      border: Border.all(color: FbdColors.ink, width: 4),
      boxShadow: const [BoxShadow(color: FbdColors.ink, offset: Offset(7, 8))],
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          title,
          textAlign: TextAlign.center,
          style: FbdText.titleM.copyWith(
            letterSpacing: 6,
            color: FbdColors.accent,
          ),
        ),
        const SizedBox(height: 10),
        ...children,
      ],
    ),
  );
}

/// The other side of the contract, where one of its two parties is changed.
class ContractBack extends StatelessWidget {
  const ContractBack({
    super.key,
    required this.title,
    required this.kit,
    required this.picture,
    required this.name,
    this.controls = const [],
    this.onTap,
  });

  final String title;

  /// Colours the picture.
  final Kit kit;
  final Widget picture, name;

  /// Over the picture.
  final List<Widget> controls;
  final VoidCallback? onTap;

  static final nameStyle = FbdText.titleL.copyWith(
    fontSize: 46,
    color: FbdColors.ink,
  );

  @override
  Widget build(BuildContext context) => SizedBox(
    width: storyPageWidth,
    child: _Deed(
      title: title,
      children: [
        SizedBox(
          height: 262,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: GestureDetector(
                  onTap: onTap,
                  child: Container(
                    foregroundDecoration: BoxDecoration(
                      border: Border.all(color: FbdColors.ink, width: 4),
                    ),
                    child: ClipRect(
                      child: CustomPaint(
                        painter: PanelBack(
                          kit.secondary,
                          Color.lerp(kit.secondary, FbdColors.ink, .16)!,
                          hasRays: true,
                        ),
                        child: picture,
                      ),
                    ),
                  ),
                ),
              ),
              ...controls,
            ],
          ),
        ),
        const SizedBox(height: 12),
        name,
        Container(height: 3, color: FbdColors.ink),
        const SizedBox(height: 14),
        Text(
          StoryWords.of(context).forever,
          textAlign: TextAlign.center,
          style: FbdText.labelM.copyWith(color: FbdColors.accent),
        ),
      ],
    ),
  );
}

/// A small pencil: this can still be changed.
class _Pencil extends StatelessWidget {
  const _Pencil();

  @override
  Widget build(BuildContext context) => const CustomPaint(
    painter: _PencilPainter(),
    child: SizedBox.square(dimension: 36),
  );
}

class _PencilPainter extends CustomPainter {
  const _PencilPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero), r = size.width / 2;
    canvas
      ..drawCircle(c, r, Paint()..color = FbdColors.raised)
      ..drawCircle(c, r - 2.5, Paint()..color = FbdColors.ink)
      ..save()
      ..translate(c.dx, c.dy)
      ..rotate(pi / 4)
      ..drawRect(
        Rect.fromLTRB(-r * .17, -r * .6, r * .17, -r * .42),
        Paint()..color = FbdColors.accent,
      )
      ..drawRect(
        Rect.fromLTRB(-r * .17, -r * .36, r * .17, r * .25),
        Paint()..color = FbdColors.coinLight,
      )
      ..drawPath(
        Path()..addPolygon([
          Offset(-r * .17, r * .3),
          Offset(r * .17, r * .3),
          Offset(0, r * .64),
        ], true),
        Paint()..color = FbdColors.paper,
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_PencilPainter oldDelegate) => false;
}

/// A flag on a pole at the top, with a cut tail.
class _FlagPainter extends CustomPainter {
  const _FlagPainter(this.kit);

  final Kit kit;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final cloth = Path()
      ..addPolygon([
        Offset(22, 10),
        Offset(w - 22, 10),
        Offset(w - 22, h),
        Offset(w / 2, h - 44),
        Offset(22, h),
      ], true);
    canvas
      ..save()
      ..clipPath(cloth)
      ..drawPaint(Paint()..color = kit.primary);
    final band = Paint()..color = kit.secondary;
    for (var i = 1; i < 7; i += 2) {
      final width = (w - 44) / 7;
      canvas.drawRect(Rect.fromLTWH(22 + i * width, 0, width, h), band);
    }
    paintHalftone(
      canvas,
      Rect.fromLTWH(0, h * .45, w, h * .55),
      FbdColors.ink.withValues(alpha: .28),
    );
    canvas
      ..restore()
      ..drawPath(
        cloth,
        Paint()
          ..color = FbdColors.ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5,
      )
      ..drawRRect(
        RRect.fromLTRBR(4, 2, w - 4, 18, const Radius.circular(8)),
        Paint()..color = FbdColors.ink,
      );
    for (final x in [6.0, w - 6]) {
      canvas.drawCircle(Offset(x, 10), 10, Paint()..color = FbdColors.tierGold);
    }
  }

  @override
  bool shouldRepaint(_FlagPainter oldDelegate) =>
      oldDelegate.kit.primary != kit.primary ||
      oldDelegate.kit.secondary != kit.secondary;
}
