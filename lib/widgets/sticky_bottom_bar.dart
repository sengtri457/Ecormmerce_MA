import 'package:flutter/material.dart';
import '../helpers/app_colors.dart';
import '../helpers/app_dimensions.dart';
import 'atelier_glass_surface.dart';

/// Keeps the main action of a screen in view, clear of the system inset.
class StickyBottomBar extends StatelessWidget {
  final List<Widget> children;

  /// Floats as glass above the main nav bar. Use it as the bottomNavigationBar
  /// of a Scaffold with extendBody, so the page scrolls behind it.
  final bool floating;

  const StickyBottomBar({
    super.key,
    required this.children,
    this.floating = false,
  });

  @override
  Widget build(BuildContext context) {
    final content = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    );

    if (floating) {
      // The inset stays outside the glass, so nothing is painted behind the
      // nav bar.
      return SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            0,
            AppSpacing.lg,
            AppSpacing.sm,
          ),
          child: AtelierGlassSurface(
            borderRadius: AppRadius.sheet,
            blurSigma: 20,
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            child: content,
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: const BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppRadius.sheet),
        ),
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: SafeArea(top: false, child: content),
    );
  }
}
