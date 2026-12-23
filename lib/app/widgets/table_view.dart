import 'dart:math';

import 'package:flutter/material.dart';

import 'table_surface.dart';

/// The pitch with everything that lies on it. Screens smaller than the table
/// scale it down, so all of it is always visible.
class TableView extends StatelessWidget {
  const TableView({
    super.key,
    required this.builder,
    this.background,
    this.field,
    this.shrink = 1,
    this.isBare = false,
  });

  static const minHeight = 744.0;
  static const minWidth = 393.0;

  /// Builds the table at the given size, inside the safe area.
  final Widget Function(BuildContext context, Size size) builder;

  /// Drawn on the pitch, over the whole screen.
  final Widget? background;

  /// Where the printed pitch lies, in table coordinates, for a table size;
  /// null when it covers the whole screen. Outside it there is plain paper.
  final Rect? Function(Size size)? field;

  /// 0 while the printed pitch still covers the screen, 1 once it lies on
  /// [field].
  final double shrink;

  /// Only what lies on the table, without the table.
  final bool isBare;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, screen) {
      final padding = MediaQuery.paddingOf(context);
      final inset = EdgeInsets.fromLTRB(
        padding.left,
        padding.top,
        padding.right,
        max(padding.bottom, 16),
      );
      final room = inset.deflateSize(screen.biggest);
      final scale = [
        1.0,
        room.height / minHeight,
        room.width / minWidth,
      ].reduce(min);
      final size = room / scale;
      final origin = Offset(inset.left, inset.top);
      final place = field?.call(size);
      return Stack(
        children: [
          if (!isBare)
            Positioned.fill(
              child: TableSurface(
                inset: place == null ? 8 : 8 * (1 - shrink),
                area: place == null
                    ? null
                    : Rect.lerp(
                        Offset.zero & screen.biggest,
                        Rect.fromLTWH(
                          origin.dx + place.left * scale,
                          origin.dy + place.top * scale,
                          place.width * scale,
                          place.height * scale,
                        ),
                        shrink,
                      ),
              ),
            ),
          if (background case final background?)
            Positioned.fill(child: background),
          Positioned.fromRect(
            rect: origin & room,
            child: MediaQuery.removePadding(
              context: context,
              removeLeft: true,
              removeTop: true,
              removeRight: true,
              removeBottom: true,
              // The type is already large, and the whole table must be visible.
              child: MediaQuery.withNoTextScaling(
                child: FittedBox(
                  child: SizedBox.fromSize(
                    size: size,
                    child: TableScreen(
                      // The whole screen in table coordinates: what slides
                      // away goes past it, notch and home bar included.
                      rect: Rect.fromLTWH(
                        -origin.dx / scale,
                        -origin.dy / scale,
                        screen.maxWidth / scale,
                        screen.maxHeight / scale,
                      ),
                      child: Builder(
                        builder: (context) => builder(context, size),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      );
    },
  );
}

/// Where the edges of the phone's screen lie in table coordinates. The table
/// sits inside the safe area, so the screen reaches past it: something that
/// leaves the screen has to go past these edges, not those of the table.
class TableScreen extends InheritedWidget {
  const TableScreen({super.key, required this.rect, required super.child});

  final Rect rect;

  static Rect of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<TableScreen>()?.rect ??
      Rect.largest;

  @override
  bool updateShouldNotify(TableScreen oldWidget) => oldWidget.rect != rect;
}
