import 'package:flutter/material.dart';

/// Gives a small control a 44×44 touch area while [child] keeps its size.
class MinTapArea extends StatelessWidget {
  final AlignmentGeometry alignment;
  final Widget child;

  const MinTapArea({
    super.key,
    this.alignment = Alignment.center,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
      child: Align(
        alignment: alignment,
        widthFactor: 1,
        heightFactor: 1,
        child: child,
      ),
    );
  }
}
