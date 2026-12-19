import 'package:flutter/material.dart';

import '../../app/theme.dart';

/// The raised paper block that the tabs are built from.
class PaperCard extends StatelessWidget {
  const PaperCard({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: FbdColors.raised,
      border: Border.all(color: FbdColors.ink, width: 2),
    ),
    child: child,
  );
}
