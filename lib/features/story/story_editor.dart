import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/haptics.dart';
import '../../app/stage.dart';
import '../../app/theme.dart';
import '../../app/widgets/club_crest.dart';
import '../../app/widgets/fbd_button.dart';
import '../../app/widgets/fbd_icon.dart';
import '../../app/widgets/halo.dart';
import '../../app/widgets/player_portrait.dart';
import '../../core/models/keeper.dart';
import '../../core/models/club.dart';
import '../team/club_screen.dart' show suggestCode;
import '../team/crest_screen.dart';
import 'story_art.dart';
import 'story_props.dart';
import 'story_words.dart';

/// How far the comic has gone to the left, in screens, while a page of it is
/// held up; [zoom] is 1 once it is.
double stripAway(double zoom) => -1.15 * Curves.easeInOutCubic.transform(zoom);

/// Holds a page of the comic up to the reader: it grows from its place there
/// to the middle of the screen, its [tools] come from below. When [zoom] runs
/// back it shrinks to its place again. With a [front] it is turned over on the
/// way, and [page] is its other side.
class HeldPage extends StatefulWidget {
  const HeldPage({
    super.key,
    required this.source,
    required this.zoom,
    required this.page,
    required this.tools,
    this.front,
  });

  /// The page as it lies in the comic.
  final GlobalKey source;
  final AnimationController zoom;
  final Widget page;
  final Widget? front;
  final List<Widget> tools;

  @override
  State<HeldPage> createState() => _HeldPageState();
}

class _HeldPageState extends State<HeldPage> {
  final _slot = GlobalKey();
  Matrix4? _small;

  @override
  void initState() {
    super.initState();
    widget.zoom.addStatusListener(_onTurn);
    // It must lie in its place once before the way there is known.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setState(() => _small = _measure());
      widget.zoom.forward(from: 0);
    });
  }

  @override
  void dispose() {
    widget.zoom.removeStatusListener(_onTurn);
    super.dispose();
  }

  /// The keyboard has moved the page since.
  void _onTurn(AnimationStatus status) {
    if (status == AnimationStatus.reverse) {
      setState(() => _small = _measure());
    }
  }

  Matrix4 _measure() {
    final slot = _slot.currentContext!.findRenderObject()! as RenderBox;
    final from = widget.source.currentContext!.findRenderObject()! as RenderBox;
    final away =
        stripAway(widget.zoom.value) * MediaQuery.sizeOf(context).width;
    return Matrix4.inverted(slot.getTransformTo(null))
      ..multiply(Matrix4.translationValues(-away, 0, 0))
      ..multiply(from.getTransformTo(null))
      ..multiply(
        Matrix4.diagonal3Values(
          from.size.width / slot.size.width,
          from.size.height / slot.size.height,
          1,
        ),
      );
  }

  /// [front] and the page back to back, turned by [t] of a half turn.
  Widget _turned(Widget front, double t) {
    final isFront = t < .5;
    return Transform(
      alignment: Alignment.center,
      transform: Matrix4.identity()
        ..setEntry(3, 2, .0011)
        ..rotateY(-pi * (isFront ? t : t - 1)),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Opacity(opacity: isFront ? 0 : 1, child: widget.page),
          if (isFront)
            Positioned.fill(
              child: IgnorePointer(
                child: FittedBox(fit: BoxFit.fill, child: front),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    minimum: const EdgeInsets.only(bottom: 12),
    child: LayoutBuilder(
      builder: (context, room) => SingleChildScrollView(
        clipBehavior: Clip.none,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: room.maxHeight),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            child: AnimatedBuilder(
              animation: widget.zoom,
              builder: (context, _) {
                final t = Curves.easeInOutCubic.transform(widget.zoom.value);
                final small = _small;
                return Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        clipBehavior: Clip.none,
                        child: KeyedSubtree(
                          key: _slot,
                          child: Opacity(
                            opacity: small == null ? 0 : 1,
                            child: Transform(
                              transform: small == null
                                  ? Matrix4.identity()
                                  : Matrix4Tween(
                                      begin: small,
                                      end: Matrix4.identity(),
                                    ).transform(t),
                              child: switch (widget.front) {
                                null => widget.page,
                                final front => _turned(front, t),
                              },
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 26),
                    Transform.translate(
                      offset: Offset(0, (1 - t) * room.maxHeight * .7),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: widget.tools,
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    ),
  );
}

/// Lets the keyboard go before a page is laid back.
Future<void> _closeKeyboard(BuildContext context) async {
  FocusScope.of(context).unfocus();
  for (var i = 0; i < 40; i++) {
    if (!context.mounted || View.of(context).viewInsets.bottom == 0) return;
    await Future<void>.delayed(const Duration(milliseconds: 16));
  }
}

/// Words set in type straight on the page; the cursor waits in the line.
class _TypeField extends StatefulWidget {
  const _TypeField({
    required this.controller,
    required this.hint,
    required this.maxLength,
    required this.style,
    required this.onChanged,
    this.focus,
  });

  final TextEditingController controller;

  /// Lets the picture around the line put the cursor in it.
  final FocusNode? focus;
  final String hint;
  final int maxLength;
  final TextStyle style;
  final ValueChanged<String> onChanged;

  @override
  State<_TypeField> createState() => _TypeFieldState();
}

class _TypeFieldState extends State<_TypeField> {
  late final _focus = widget.focus ?? FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(_update);
  }

  @override
  void dispose() {
    _focus.removeListener(_update);
    if (widget.focus == null) _focus.dispose();
    super.dispose();
  }

  void _update() => setState(() {});

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      // Long names are set smaller, as a newspaper would.
      final text = widget.controller.text.isEmpty
          ? widget.hint
          : widget.controller.text;
      final painter = TextPainter(
        text: TextSpan(text: text, style: widget.style),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout();
      final scale = min(1.0, (constraints.maxWidth - 12) / painter.width);
      final fitted = widget.style.copyWith(
        fontSize: widget.style.fontSize! * scale,
      );
      return SizedBox(
        height: widget.style.fontSize! * 1.35,
        child: Center(
          child: TextField(
            controller: widget.controller,
            focusNode: _focus,
            onChanged: widget.onChanged,
            autocorrect: false,
            enableSuggestions: false,
            textAlign: TextAlign.center,
            textCapitalization: TextCapitalization.characters,
            textInputAction: TextInputAction.done,
            inputFormatters: [
              LengthLimitingTextInputFormatter(widget.maxLength),
              const _Capitals(),
            ],
            style: fitted,
            cursorColor: FbdColors.accent,
            cursorWidth: 4,
            decoration: InputDecoration.collapsed(
              hintText: _focus.hasFocus ? '' : widget.hint,
              hintStyle: fitted.copyWith(
                color: widget.style.color!.withValues(alpha: .28),
                shadows: const [],
              ),
            ),
          ),
        ),
      );
    },
  );
}

class _Capitals extends TextInputFormatter {
  const _Capitals();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) => newValue.copyWith(text: nameUpperCase(newValue.text));
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({
    required this.label,
    required this.child,
    required this.onTap,
  });

  final String label;
  final Widget child;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    excludeSemantics: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        Haptics.select();
        onTap();
      },
      child: Container(
        width: 48,
        height: 48,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: FbdColors.ink,
          shape: BoxShape.circle,
          border: Border.all(color: FbdColors.raised, width: 3),
        ),
        child: child,
      ),
    ),
  );
}

class _Arrow extends StatelessWidget {
  const _Arrow(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: FbdText.titleL.copyWith(color: FbdColors.paper, height: .9),
  );
}

/// The front page in the hand, or the back of the contract: the name goes into
/// the line, the arrows turn the photo.
class KeeperEditor extends StatefulWidget {
  const KeeperEditor({
    super.key,
    required this.keeper,
    required this.source,
    required this.zoom,
    required this.onDone,
    this.contractWith,
  });

  final KeeperLook keeper;

  /// The club on the contract that is turned over for this; null when it is
  /// the front page that is held.
  final Club? contractWith;
  final GlobalKey source;
  final AnimationController zoom;
  final ValueChanged<KeeperLook> onDone;

  @override
  State<KeeperEditor> createState() => _KeeperEditorState();
}

class _KeeperEditorState extends State<KeeperEditor> {
  late final _name = TextEditingController(text: widget.keeper.name);
  late var _face = StoryFace.all.indexOf(widget.keeper.face);
  late var _isUnknown = !widget.keeper.isValid;
  var _isDone = false;

  KeeperLook get _keeper =>
      KeeperLook(name: _name.text.trim(), face: StoryFace.all[_face]);

  @override
  void initState() {
    super.initState();
    if (_isUnknown) widget.zoom.addListener(_reveal);
  }

  @override
  void dispose() {
    widget.zoom.removeListener(_reveal);
    _name.dispose();
    super.dispose();
  }

  void _reveal() {
    if (_isUnknown && widget.zoom.value > .55) {
      setState(() => _isUnknown = false);
    }
  }

  void _turnFace(int by) =>
      setState(() => _face = (_face + by) % StoryFace.all.length);

  Future<void> _print() async {
    setState(() => _isDone = true);
    Haptics.heavy();
    await _closeKeyboard(context);
    if (mounted) widget.onDone(_keeper);
  }

  Widget _arrow(String sign, int by) => Positioned(
    left: by < 0 ? -4 : null,
    right: by > 0 ? -4 : null,
    top: 91,
    child: AnimatedScale(
      scale: _isUnknown || _isDone ? 0 : 1,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutBack,
      child: _RoundButton(
        label: sign,
        onTap: () => _turnFace(by),
        child: _Arrow(sign),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final words = StoryWords.of(context);
    Widget name(TextStyle style) => _TypeField(
      controller: _name,
      hint: words.keeperName,
      maxLength: KeeperLook.maxNameLength,
      style: style,
      onChanged: (_) => setState(() {}),
    );
    final club = widget.contractWith;
    return HeldPage(
      source: widget.source,
      zoom: widget.zoom,
      front: club == null ? null : ContractPage(keeper: _keeper, club: club),
      page: IgnorePointer(
        ignoring: _isDone,
        child: club != null
            ? ContractBack(
                title: words.keeperPage,
                kit: Kit.of(club),
                picture: Align(
                  alignment: Alignment.bottomCenter,
                  child: StoryFace(_keeper.face, width: 226, kit: Kit.of(club)),
                ),
                controls: [_arrow('‹', -1), _arrow('›', 1)],
                name: name(ContractBack.nameStyle),
              )
            : KeeperPage(
                keeper: _keeper,
                isUnknown: _isUnknown,
                headline: _isUnknown ? null : name(KeeperPage.headlineStyle),
                controls: [_arrow('‹', -1), _arrow('›', 1)],
              ),
      ),
      tools: [
        FbdButton(
          club == null ? words.print : words.done,
          onPressed: _keeper.isValid && !_isDone ? _print : null,
        ),
      ],
    );
  }
}

/// The flag in the hand, or the back of the contract: the name is written on it
/// and the crest chosen.
class ClubEditor extends StatefulWidget {
  const ClubEditor({
    super.key,
    required this.club,
    required this.source,
    required this.zoom,
    required this.onDone,
    this.contractWith,
  });

  final Club? club;

  /// The keeper on the contract that is turned over for this; null when it is
  /// the flag that is held.
  final KeeperLook? contractWith;
  final GlobalKey source;
  final AnimationController zoom;
  final ValueChanged<Club> onDone;

  @override
  State<ClubEditor> createState() => _ClubEditorState();
}

class _ClubEditorState extends State<ClubEditor> {
  late final _name = TextEditingController(text: widget.club?.name);
  late var _crest = widget.club?.crest ?? starterCrests.first;
  late var _isUnknown = widget.club == null;
  final _nameFocus = FocusNode();
  var _isDone = false;

  Club get _club => Club(
    name: _name.text.trim(),
    code: suggestCode(_name.text.trim()),
    crest: _crest,
  );

  bool get _isValid =>
      _club.name.length >= Club.minNameLength &&
      _club.code.length >= Club.minCodeLength;

  @override
  void initState() {
    super.initState();
    if (_isUnknown) widget.zoom.addListener(_reveal);
  }

  @override
  void dispose() {
    widget.zoom.removeListener(_reveal);
    _name.dispose();
    _nameFocus.dispose();
    super.dispose();
  }

  void _reveal() {
    if (_isUnknown && widget.zoom.value > .55) {
      setState(() => _isUnknown = false);
    }
  }

  Future<void> _design() async {
    FocusScope.of(context).unfocus();
    final crest = await Stage.maybeOf(context)
        ?.open(StageRoute<CrestDesign>((context) => CrestScreen(club: _club)));
    if (crest != null && mounted) setState(() => _crest = crest);
  }

  Future<void> _finish() async {
    setState(() => _isDone = true);
    Haptics.heavy();
    await _closeKeyboard(context);
    if (mounted) widget.onDone(_club);
  }

  @override
  Widget build(BuildContext context) {
    final words = StoryWords.of(context);
    Widget name(TextStyle style) => _TypeField(
      controller: _name,
      focus: _nameFocus,
      hint: words.clubName,
      maxLength: Club.maxNameLength,
      style: style,
      onChanged: (_) => setState(() {}),
    );
    final keeper = widget.contractWith;
    return HeldPage(
      source: widget.source,
      zoom: widget.zoom,
      front: keeper == null ? null : ContractPage(keeper: keeper, club: _club),
      page: IgnorePointer(
        ignoring: _isDone,
        child: keeper != null
            ? ContractBack(
                title: words.clubPage,
                kit: Kit.of(_club),
                onTap: _nameFocus.requestFocus,
                picture: Center(
                  child: Halo(
                    color: FbdColors.ink,
                    width: 7,
                    edge: 3,
                    child: SizedBox(
                      height: 196,
                      width: 196 * ClubCrest.aspectRatio,
                      child: ClubCrest(_club, hasEdge: true),
                    ),
                  ),
                ),
                name: name(ContractBack.nameStyle),
              )
            : ClubFlag(
                club: _club,
                isUnknown: _isUnknown,
                onTap: _nameFocus.requestFocus,
                name: _isUnknown ? null : name(ClubFlag.nameStyle),
              ),
      ),
      tools: [
        Row(
          spacing: 7,
          children: [
            for (final crest in starterCrests) Expanded(child: _option(crest)),
          ],
        ),
        const SizedBox(height: 26),
        FbdButton(
          words.design,
          style: FbdButtonStyle.secondary,
          icon: const FbdIcon('club', size: 40, color: FbdColors.paper),
          onPressed: _isDone ? null : _design,
        ),
        const SizedBox(height: 10),
        FbdButton(
          keeper == null ? words.agree : words.done,
          onPressed: _isValid && !_isDone ? _finish : null,
        ),
      ],
    );
  }

  Widget _option(CrestDesign crest) {
    final isSelected = crest == _crest;
    return Semantics(
      button: true,
      selected: isSelected,
      label: 'Crest, ${crest.shape.name}, ${crest.icon.name}',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: () {
          Haptics.select();
          setState(() => _crest = crest);
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.all(6),
          height: 66,
          color: isSelected ? FbdColors.ink : FbdColors.sunken,
          child: ClubCrest(
            Club(name: '', code: _club.code, crest: crest),
            hasEdge: isSelected,
          ),
        ),
      ),
    );
  }
}
