import 'package:flutter/material.dart';

/// The app is one table: the paper pitch never moves and screens never slide
/// in as pages. A screen's parts come in from their edges; before another
/// screen opens they go back to them, and come again on the way back.
class Stage extends StatefulWidget {
  const Stage({super.key, required this.child});

  final Widget child;

  static const duration = Duration(milliseconds: 460);

  static StageState? maybeOf(BuildContext context) =>
      context.findAncestorStateOfType<StageState>();

  @override
  State<Stage> createState() => StageState();
}

class StageState extends State<Stage> with SingleTickerProviderStateMixin {
  late final _shown = AnimationController(
    vsync: this,
    duration: Stage.duration,
  );

  Animation<double> get shown => _shown;

  @override
  void initState() {
    super.initState();
    // After the first frame, which takes longest, so the parts do not jump.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) come();
    });
  }

  @override
  void dispose() {
    _shown.dispose();
    super.dispose();
  }

  /// The parts come in from their edges.
  Future<void> come() => MediaQuery.disableAnimationsOf(context)
      ? Future.sync(() => _shown.value = 1)
      : _shown.forward().orCancel.catchError((_) {});

  /// The parts go back to their edges.
  Future<void> leave() => MediaQuery.disableAnimationsOf(context)
      ? Future.sync(() => _shown.value = 0)
      : _shown.reverse().orCancel.catchError((_) {});

  /// Clears this screen, opens [route] over the table and brings this one
  /// back once it is closed.
  Future<T?> open<T>(Route<T> route) async {
    await leave();
    if (!mounted) return null;
    final result = await Navigator.push(context, route);
    if (mounted) await come();
    return result;
  }

  /// Clears this screen and closes it.
  Future<void> close<T>([T? result]) async {
    await leave();
    if (mounted) Navigator.pop(context, result);
  }

  @override
  Widget build(BuildContext context) =>
      _StageScope(shown: _shown, child: widget.child);
}

class _StageScope extends InheritedNotifier<Animation<double>> {
  const _StageScope({required Animation<double> shown, required super.child})
    : super(notifier: shown);
}

/// A screen over the table: no page that slides, no background of its own.
class StageRoute<T> extends PageRouteBuilder<T> {
  StageRoute(WidgetBuilder builder)
    : super(
        opaque: false,
        transitionDuration: Duration.zero,
        reverseTransitionDuration: Duration.zero,
        pageBuilder: (context, _, _) => builder(context),
      );
}

/// A part of a screen that comes from the edge at [from] and goes back to it.
/// [delay], 0 to .5, lets the parts come one after another.
class StageSlide extends StatelessWidget {
  const StageSlide({
    super.key,
    required this.from,
    required this.child,
    this.delay = 0,
  });

  final AxisDirection from;
  final double delay;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final shown = context
        .dependOnInheritedWidgetOfExactType<_StageScope>()
        ?.notifier;
    if (shown == null) return child;
    final screen = MediaQuery.sizeOf(context);
    final u = ((shown.value - delay) / (1 - delay)).clamp(0.0, 1.0);
    final away = 1 - Curves.easeOutCubic.transform(u);
    if (away == 0) return child;
    final offset = switch (from) {
      AxisDirection.up => Offset(0, -screen.height * away),
      AxisDirection.down => Offset(0, screen.height * away),
      AxisDirection.left => Offset(-screen.width * away, 0),
      AxisDirection.right => Offset(screen.width * away, 0),
    };
    return IgnorePointer(
      child: Transform.translate(offset: offset, child: child),
    );
  }
}
