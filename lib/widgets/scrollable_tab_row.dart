import 'dart:ui';

import 'package:flutter/material.dart';

/// Spreads tabs over the full width, and scrolls once larger text needs more.
class ScrollableTabRow extends StatelessWidget {
  final List<Widget> children;

  const ScrollableTabRow({super.key, required this.children});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      // Lets a mouse drag on web, where only touch drags by default.
      builder: (context, constraints) => ScrollConfiguration(
        behavior: ScrollConfiguration.of(
          context,
        ).copyWith(dragDevices: PointerDeviceKind.values.toSet()),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: ConstrainedBox(
            constraints: BoxConstraints(minWidth: constraints.maxWidth),
            // Not Table or IntrinsicWidth: those keep the size measured before
            // the web font loads, and cut the labels off.
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: children,
            ),
          ),
        ),
      ),
    );
  }
}
