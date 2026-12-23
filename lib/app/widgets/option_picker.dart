import 'package:flutter/material.dart';

import '../haptics.dart';
import '../theme.dart';
import 'card_finish.dart';

/// One option at a time, with an arrow to the one before and after it. A swipe
/// does the same; after the last option comes the first again.
class OptionPicker<T> extends StatefulWidget {
  const OptionPicker({
    super.key,
    required this.options,
    required this.value,
    required this.label,
    required this.onChanged,
    this.dots,
    this.maxDots = 0,
  });

  final List<T> options;
  final T value;
  final String Function(T option) label;

  /// Null while nothing may be changed.
  final ValueChanged<T>? onChanged;

  /// How good the option is, as filled dots out of [maxDots].
  final int Function(T option)? dots;
  final int maxDots;

  @override
  State<OptionPicker<T>> createState() => _OptionPickerState<T>();
}

class _OptionPickerState<T> extends State<OptionPicker<T>> {
  /// 1 when the last step went forward, -1 when it went back.
  int _direction = 1;

  T _next(int direction) =>
      widget.options[(widget.options.indexOf(widget.value) + direction) %
          widget.options.length];

  void _step(int direction) {
    final onChanged = widget.onChanged;
    if (onChanged == null) return;
    Haptics.select();
    setState(() => _direction = direction);
    onChanged(_next(direction));
  }

  @override
  Widget build(BuildContext context) => Semantics(
    value: widget.label(widget.value),
    increasedValue: widget.label(_next(1)),
    decreasedValue: widget.label(_next(-1)),
    onIncrease: widget.onChanged == null ? null : () => _step(1),
    onDecrease: widget.onChanged == null ? null : () => _step(-1),
    excludeSemantics: true,
    child: GestureDetector(
      onHorizontalDragEnd: (details) {
        final speed = details.primaryVelocity ?? 0;
        if (speed.abs() > 100) _step(speed < 0 ? 1 : -1);
      },
      child: Container(
        foregroundDecoration: BoxDecoration(
          border: Border.all(color: FbdColors.ink, width: 2),
        ),
        child: CustomPaint(
          painter: const CardPaper(FbdColors.raised),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _arrow('‹', -1),
              Expanded(child: ClipRect(child: _option())),
              _arrow('›', 1),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _arrow(String sign, int direction) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: widget.onChanged == null ? null : () => _step(direction),
    child: SizedBox(
      width: 44,
      child: Center(
        child: Text(
          sign,
          style: FbdText.titleL.copyWith(
            color: widget.onChanged == null
                ? FbdColors.disabledText
                : FbdColors.accent,
          ),
        ),
      ),
    ),
  );

  Widget _option() => AnimatedSwitcher(
    duration: MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 180),
    transitionBuilder: (child, animation) {
      final isNew = child.key == ValueKey(widget.value);
      final from = Offset((isNew ? _direction : -_direction).toDouble(), 0);
      return SlideTransition(
        position: Tween(begin: from, end: Offset.zero).animate(animation),
        child: child,
      );
    },
    child: Column(
      key: ValueKey(widget.value),
      mainAxisAlignment: MainAxisAlignment.center,
      spacing: 3,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            widget.label(widget.value),
            style: FbdText.button.copyWith(color: FbdColors.ink),
          ),
        ),
        if (widget.dots case final dots?)
          _Dots(count: dots(widget.value), max: widget.maxDots),
      ],
    ),
  );
}

class _Dots extends StatelessWidget {
  const _Dots({required this.count, required this.max});

  final int count;
  final int max;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    spacing: 4,
    children: [
      for (var i = 0; i < max; i++)
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: i < count ? FbdColors.tierGold : null,
            border: Border.all(color: FbdColors.ink, width: 1.5),
          ),
        ),
    ],
  );
}
