import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../../../helpers/app_colors.dart';
import '../../../helpers/app_dimensions.dart';
import '../../../helpers/app_typography.dart';
import '../../../widgets/app_button.dart';

class GoogleSignInSection extends StatelessWidget {
  final VoidCallback? onPressed;
  final bool isLoading;

  const GoogleSignInSection({
    super.key,
    required this.onPressed,
    this.isLoading = false,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            const Expanded(
              child: Divider(color: AppColors.border, height: 1, thickness: 1),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
              child: Text(
                'OR',
                style: AppTypography.badge.copyWith(
                  color: AppColors.textMuted,
                  letterSpacing: 1.4,
                ),
              ),
            ),
            const Expanded(
              child: Divider(color: AppColors.border, height: 1, thickness: 1),
            ),
          ],
        ),
        const SizedBox(height: 16),
        AppButton.outlined(
          text: 'Continue with Google',
          height: 52.0,
          borderRadius: AppRadius.capsule,
          uppercase: false,
          isLoading: isLoading,
          onPressed: onPressed,
          icon: const _GoogleLogoMark(size: 18),
        ),
      ],
    );
  }
}

class _GoogleLogoMark extends StatelessWidget {
  final double size;

  const _GoogleLogoMark({required this.size});

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: SizedBox(
        width: size,
        height: size,
        child: CustomPaint(painter: _GoogleLogoPainter()),
      ),
    );
  }
}

class _GoogleLogoPainter extends CustomPainter {
  static const Color _blue = Color(0xFF4285F4);
  static const Color _green = Color(0xFF34A853);
  static const Color _yellow = Color(0xFFFBBC05);
  static const Color _red = Color(0xFFEA4335);

  @override
  void paint(Canvas canvas, Size size) {
    final strokeWidth = size.width * 0.21;
    final rect = Rect.fromLTWH(
      strokeWidth / 2,
      strokeWidth / 2,
      size.width - strokeWidth,
      size.height - strokeWidth,
    );

    final arcPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.butt
      ..isAntiAlias = true;

    double rad(double deg) => deg * math.pi / 180;

    // Red top arc
    arcPaint.color = _red;
    canvas.drawArc(rect, rad(-145), rad(100), false, arcPaint);

    // Yellow left arc
    arcPaint.color = _yellow;
    canvas.drawArc(rect, rad(145), rad(70), false, arcPaint);

    // Green bottom arc
    arcPaint.color = _green;
    canvas.drawArc(rect, rad(42), rad(103), false, arcPaint);

    // Blue right arc
    arcPaint.color = _blue;
    canvas.drawArc(rect, rad(-12), rad(54), false, arcPaint);

    // Blue horizontal bar forming the "G"
    final barPaint = Paint()
      ..color = _blue
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;
    final barTop = size.height / 2 - strokeWidth / 2;
    canvas.drawRect(
      Rect.fromLTWH(size.width * 0.50, barTop, size.width * 0.49, strokeWidth),
      barPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
