import 'dart:math';

import 'package:flutter/material.dart';

import '../haptics.dart';
import '../theme.dart';

/// Items of one height on pages that turn sideways: as many rows as fit, so
/// the screen itself never scrolls.
class FbdPages extends StatefulWidget {
  const FbdPages({
    super.key,
    required this.itemCount,
    required this.itemHeight,
    required this.itemBuilder,
    this.columns = 1,
    this.spacing = 8,
    this.maxRows = 8,
    this.initialItem = 0,
  });

  /// The height the dots under the pages take.
  static const dots = 28.0;

  final int itemCount, columns, maxRows;
  final double itemHeight, spacing;
  final IndexedWidgetBuilder itemBuilder;

  /// The pages open at the one with this item.
  final int initialItem;

  @override
  State<FbdPages> createState() => _FbdPagesState();
}

class _FbdPagesState extends State<FbdPages> {
  PageController? _controller;
  var _page = 0;

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final step = widget.itemHeight + widget.spacing;
      final rows =
          ((constraints.maxHeight - FbdPages.dots + widget.spacing) / step)
              .floor()
              .clamp(1, widget.maxRows);
      final perPage = rows * widget.columns;
      final pages = max(1, (widget.itemCount / perPage).ceil());
      final controller = _controller ??= PageController(
        initialPage: _page = widget.initialItem ~/ perPage,
      );
      return Column(
        children: [
          SizedBox(
            height: rows * step - widget.spacing,
            child: PageView.builder(
              controller: controller,
              clipBehavior: Clip.none,
              physics: pages == 1 ? const NeverScrollableScrollPhysics() : null,
              itemCount: pages,
              onPageChanged: (page) {
                Haptics.select();
                setState(() => _page = page);
              },
              itemBuilder: (context, page) => _items(page * perPage, rows),
            ),
          ),
          if (pages > 1)
            SizedBox(
              height: FbdPages.dots,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                spacing: 8,
                children: [
                  for (var i = 0; i < pages; i++)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      width: i == _page ? 22 : 9,
                      height: 9,
                      color: i == _page ? FbdColors.accent : FbdColors.ink,
                    ),
                ],
              ),
            ),
        ],
      );
    },
  );

  Widget _items(int first, int rows) => Column(
    spacing: widget.spacing,
    children: [
      for (var row = 0; row < rows; row++)
        if (first + row * widget.columns < widget.itemCount)
          SizedBox(
            height: widget.itemHeight,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: widget.spacing,
              children: [
                for (var column = 0; column < widget.columns; column++)
                  Expanded(
                    child: switch (first + row * widget.columns + column) {
                      final item when item < widget.itemCount =>
                        widget.itemBuilder(context, item),
                      _ => const SizedBox(),
                    },
                  ),
              ],
            ),
          ),
    ],
  );
}
