import 'dart:math';

import 'package:flutter/material.dart';

import '../../app/haptics.dart';
import '../../app/stage.dart';
import '../../app/text.dart';
import '../../app/theme.dart';
import '../../app/widgets/slab.dart';
import '../../app/widgets/choice.dart';
import '../../app/widgets/club_crest.dart';
import '../../app/widgets/fbd_button.dart';
import '../../app/widgets/fbd_icon.dart';
import '../../app/widgets/halo.dart';
import '../../app/widgets/paper_scaffold.dart';
import '../../core/models/club.dart';

/// The parts of a crest, one tab each.
enum _Part { shape, pattern, kit, icon }

/// The crest editor: shape, pattern, colours and icon, or a roll of the dice.
/// Closes with the new crest; on the way back the crest stays as it was.
class CrestScreen extends StatefulWidget {
  const CrestScreen({super.key, required this.club, this.random});

  /// Its code is written on every crest here.
  final Club club;

  /// For tests.
  final Random? random;

  @override
  State<CrestScreen> createState() => _CrestScreenState();
}

class _CrestScreenState extends State<CrestScreen> {
  late CrestDesign _crest = widget.club.crest;
  late final _random = widget.random ?? Random();
  var _part = _Part.shape;

  /// Counts the changes, so the dice turns with each one.
  var _changes = 0;

  final _stage = GlobalKey<StageState>();

  Club _clubWith(CrestDesign crest) =>
      Club(name: widget.club.name, code: widget.club.code, crest: crest);

  void _set(CrestDesign crest) {
    if (crest == _crest) return;
    setState(() {
      _crest = crest;
      _changes++;
    });
  }

  /// Always a crest other than the one shown.
  void _roll() {
    Haptics.medium();
    var crest = CrestDesign.random(_random);
    while (crest == _crest) {
      crest = CrestDesign.random(_random);
    }
    _set(crest);
  }

  /// The crest with each option of the open tab, named after it.
  List<(String, CrestDesign)> get _options => switch (_part) {
    _Part.shape => [
      for (final shape in CrestShape.values)
        (shape.name, _crest.copyWith(shape: shape)),
    ],
    _Part.pattern => [
      for (final pattern in CrestPattern.values)
        (pattern.name, _crest.copyWith(pattern: pattern)),
    ],
    _Part.kit => [
      for (final kit in ClubKit.values) (kit.name, _crest.copyWith(kit: kit)),
    ],
    _Part.icon => [
      for (final icon in CrestIcon.values)
        (icon.name, _crest.copyWith(icon: icon)),
    ],
  };

  String _tabLabel(BuildContext context, _Part part) => switch (part) {
    _Part.shape => context.text.crestShape,
    _Part.pattern => context.text.crestPattern,
    _Part.kit => context.text.crestColours,
    _Part.icon => context.text.crestIcon,
  };

  @override
  Widget build(BuildContext context) => PaperScaffold(
    stageKey: _stage,
    body: SafeArea(
      minimum: const EdgeInsets.only(bottom: 16),
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.2,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 20),
              StageSlide(from: AxisDirection.up, child: _preview(context)),
              const SizedBox(height: 20),
              StageSlide(
                from: AxisDirection.left,
                delay: .1,
                child: SizedBox(
                  height: 48,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 6,
                    children: [
                      for (final part in _Part.values)
                        Expanded(
                          child: Choice(
                            _tabLabel(context, part),
                            isSelected: part == _part,
                            onTap: () => setState(() => _part = part),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Expanded(
                child: StageSlide(
                  from: AxisDirection.right,
                  delay: .15,
                  child: GridView.count(
                    crossAxisCount: 4,
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                    children: [
                      for (final (name, crest) in _options)
                        _option(name, crest),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              StageSlide(
                from: AxisDirection.down,
                delay: .2,
                child: FbdButton(
                  context.text.crestDone,
                  onPressed: () => _stage.currentState?.close(_crest),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  /// The big crest over an ink bar, the dice at the right of the bar.
  Widget _preview(BuildContext context) {
    final isStill = MediaQuery.disableAnimationsOf(context);
    return SizedBox(
      height: 200,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          const Positioned(
            left: 0,
            right: 0,
            top: 64,
            height: 72,
            child: InkBar(),
          ),
          Center(
            child: Halo(
              color: FbdColors.ink,
              width: 7,
              edge: 3,
              child: SizedBox(
                height: 184,
                width: 184 * ClubCrest.aspectRatio,
                child: ClubCrest(_clubWith(_crest), hasEdge: true),
              ),
            ),
          ),
          Positioned(
            right: 8,
            top: 64,
            width: 64,
            height: 72,
            child: Semantics(
              button: true,
              label: context.text.randomCrest,
              excludeSemantics: true,
              child: GestureDetector(
                key: const ValueKey('dice'),
                behavior: HitTestBehavior.opaque,
                onTap: _roll,
                child: Center(
                  // Turns a little each time the crest changes.
                  child: TweenAnimationBuilder<double>(
                    key: ValueKey(_changes),
                    tween: Tween(
                      begin: _changes == 0 || isStill ? 0 : -.35,
                      end: 0,
                    ),
                    duration: const Duration(milliseconds: 260),
                    curve: Curves.easeOutBack,
                    builder: (context, angle, child) =>
                        Transform.rotate(angle: angle, child: child),
                    child: const FbdIcon(
                      'dice',
                      size: 44,
                      color: FbdColors.paper,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _option(String name, CrestDesign crest) {
    final isSelected = crest == _crest;
    return Semantics(
      button: true,
      selected: isSelected,
      label: name,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: () {
          Haptics.select();
          _set(crest);
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.all(8),
          // The chosen one is an ink tile; the others plain paper.
          color: isSelected ? FbdColors.ink : FbdColors.sunken,
          child: ClubCrest(_clubWith(crest), hasEdge: isSelected),
        ),
      ),
    );
  }
}
