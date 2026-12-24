import 'package:flutter/material.dart';
import '../helpers/app_colors.dart';

/// Keeps the main action of a screen in view, clear of the system inset and
/// the floating nav bar.
class StickyBottomBar extends StatelessWidget {
  final List<Widget> children;

  const StickyBottomBar({super.key, required this.children});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: const BoxDecoration(
        color: AppColors.white,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      ),
    );
  }
}
