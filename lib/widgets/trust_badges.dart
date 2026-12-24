import 'package:flutter/material.dart';
import '../helpers/app_colors.dart';
import '../helpers/app_typography.dart';
import '../helpers/store_policy_copy.dart';
import '../models/storefront_models.dart';
import '../models/trust_badge_item.dart';

export '../models/trust_badge_item.dart';

class TrustBadges extends StatelessWidget {
  final PublicStoreSettings settings;
  final EdgeInsetsGeometry padding;
  final bool showTopBorder;

  const TrustBadges({
    super.key,
    required this.settings,
    this.padding = const EdgeInsets.symmetric(vertical: 24, horizontal: 20),
    this.showTopBorder = true,
  });

  @override
  Widget build(BuildContext context) {
    final items = [
      TrustBadgeItem(
        icon: Icons.local_shipping_outlined,
        title: 'DELIVERY',
        subtitle: settings.shippingSummary,
      ),
      TrustBadgeItem(
        icon: Icons.assignment_return_outlined,
        title: settings.refundWindowTitle,
        subtitle: 'From payment confirmation',
      ),
      const TrustBadgeItem(
        icon: Icons.shield_outlined,
        title: 'AUTHENTIC & SECURE',
        subtitle: 'Direct from verified ateliers',
      ),
    ];

    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: AppColors.surfaceLight,
        border: showTopBorder
            ? const Border(top: BorderSide(color: AppColors.border, width: 0.8))
            : null,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (int i = 0; i < items.length; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            _TrustBadgeTile(item: items[i]),
          ],
        ],
      ),
    );
  }
}

class _TrustBadgeTile extends StatelessWidget {
  final TrustBadgeItem item;

  const _TrustBadgeTile({required this.item});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(item.icon, size: 22, color: AppColors.textPrimary),
          const SizedBox(height: 8),
          Text(
            item.title,
            textAlign: TextAlign.center,
            style: AppTypography.badge.copyWith(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.6,
              color: AppColors.textPrimary,
              height: 1.2,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            item.subtitle,
            textAlign: TextAlign.center,
            style: AppTypography.bodySmall.copyWith(
              fontSize: 10,
              color: AppColors.textSecondary,
              height: 1.2,
            ),
          ),
        ],
      ),
    );
  }
}
