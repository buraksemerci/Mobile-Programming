import 'dart:math';

import 'package:flutter/material.dart';

import 'table_surface.dart';

/// The pitch with everything that lies on it. Screens smaller than the table
/// scale it down, so all of it is always visible.
class TableView extends StatelessWidget {
  const TableView({super.key, required this.builder, this.background});

  static const minHeight = 744.0;
  static const minWidth = 393.0;

  /// Builds the table at the given size, inside the safe area.
  final Widget Function(BuildContext context, Size size) builder;

  /// Drawn on the pitch, over the whole screen.
  final Widget? background;

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      const Positioned.fill(child: TableSurface()),
      if (background case final background?) Positioned.fill(child: background),
      SafeArea(
        minimum: const EdgeInsets.only(bottom: 16),
        // The type is already large, and the whole table must be visible.
        child: MediaQuery.withNoTextScaling(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final scale = [
                1.0,
                constraints.maxHeight / minHeight,
                constraints.maxWidth / minWidth,
              ].reduce(min);
              final size = constraints.biggest / scale;
              return FittedBox(
                child: SizedBox.fromSize(
                  size: size,
                  child: builder(context, size),
                ),
              );
            },
          ),
        ),
      ),
    ],
  );
}
