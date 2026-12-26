import 'dart:async';
import 'package:flutter/material.dart';
import '../../core/di/app_scope.dart';
import '../../helpers/app_colors.dart';
import '../../helpers/app_typography.dart';
import '../../repositories/address_repository.dart';
import '../../repositories/cart_repository.dart';
import '../../repositories/wishlist_repository.dart';
import '../main_nav_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _fadeAnimation;
  late final Animation<double> _scaleAnimation;
  late final Animation<double> _progressAnimation;

  bool _hasNavigated = false;
  bool _didInitServices = false;
  bool _reduceMotion = false;

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
      // Also the longest wait for the data, so reduced motion must not cut it.
      animationBehavior: AnimationBehavior.preserve,
    );

    _fadeAnimation = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.0, 0.35, curve: Curves.easeOut),
    );

    _scaleAnimation = Tween<double>(begin: 0.94, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.0, 0.40, curve: Curves.easeOutCubic),
      ),
    );

    _progressAnimation = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.15, 1.0, curve: Curves.easeInOutCubic),
    );

    _controller.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        _proceed();
      }
    });

    _controller.forward();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (!_didInitServices) {
      _didInitServices = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _initServices();
      });
    }
  }

  Future<void> _initServices() async {
    final deps = AppScope.of(context);
    try {
      await Future.wait([
        () async {
          await deps.authController.restoreSession();
          if (deps.authController.isLoggedIn &&
              (deps.wishlistRepository is! RemoteWishlistRepository ||
                  deps.config.hasSupabaseConfig)) {
            try {
              await deps.wishlistController.loadWishlist(refresh: true);
            } catch (_) {}
          }
          if (deps.authController.isLoggedIn &&
              (deps.cartRepository is! RemoteCartRepository ||
                  deps.config.hasSupabaseConfig)) {
            try {
              await deps.cartController.loadCart(refresh: true);
            } catch (_) {}
          }
          if (deps.authController.isLoggedIn &&
              (deps.addressRepository is! RemoteAddressRepository ||
                  deps.config.hasSupabaseConfig)) {
            try {
              await deps.addressController.loadAddresses(refresh: true);
            } catch (_) {}
          }
        }(),
        deps.storefrontController.bootstrap(),
      ]);
    } catch (_) {}

    _proceed();
  }

  void _proceed() {
    if (_hasNavigated || !mounted) return;
    _hasNavigated = true;

    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        transitionDuration: _reduceMotion
            ? Duration.zero
            : const Duration(milliseconds: 450),
        pageBuilder: (context, animation, secondaryAnimation) =>
            const MainNavScreen(),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          return FadeTransition(opacity: animation, child: child);
        },
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            return FadeTransition(
              opacity: _reduceMotion
                  ? kAlwaysCompleteAnimation
                  : _fadeAnimation,
              child: LayoutBuilder(
                builder: (context, constraints) => SingleChildScrollView(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: constraints.maxHeight,
                    ),
                    child: IntrinsicHeight(
                      child: Column(
                        children: [
                          const Spacer(flex: 3),
                          Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Transform.scale(
                                  scale: _reduceMotion
                                      ? 1
                                      : _scaleAnimation.value,
                                  child: Image.asset(
                                    'assets/images/logoDevs.png',
                                    height: 58,
                                    fit: BoxFit.contain,
                                    errorBuilder:
                                        (context, error, stackTrace) => Text(
                                          'MA',
                                          style: AppTypography.displayLarge
                                              .copyWith(
                                                fontSize: 44,
                                                fontWeight: FontWeight.w700,
                                                letterSpacing: 4.0,
                                                color: AppColors.textPrimary,
                                              ),
                                        ),
                                  ),
                                ),
                                const SizedBox(height: 18),
                                Text(
                                  AppScope.of(context)
                                      .storefrontController
                                      .settings
                                      .storeName
                                      .toUpperCase(),
                                  style: AppTypography.headingSmall.copyWith(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 5.0,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'CURATED FASHION & LIFESTYLE',
                                  textAlign: TextAlign.center,
                                  style: AppTypography.badge.copyWith(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w500,
                                    letterSpacing: 2.4,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                                const SizedBox(height: 40),
                                SizedBox(
                                  width: 160,
                                  child: Column(
                                    children: [
                                      ClipRRect(
                                        borderRadius: BorderRadius.circular(2),
                                        child: Container(
                                          height: 3,
                                          width: 160,
                                          color: AppColors.surfaceSubtle,
                                          alignment: Alignment.centerLeft,
                                          child: FractionallySizedBox(
                                            widthFactor: _reduceMotion
                                                ? 1
                                                : _progressAnimation.value
                                                      .clamp(0.0, 1.0),
                                            child: Container(
                                              height: 3,
                                              color: AppColors.terracotta,
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 14),
                                      Text(
                                        'LOADING COLLECTION',
                                        style: AppTypography.badge.copyWith(
                                          fontSize: 9,
                                          letterSpacing: 1.6,
                                          fontWeight: FontWeight.w600,
                                          color: AppColors.textMuted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Spacer(flex: 3),
                          Padding(
                            padding: const EdgeInsets.only(bottom: 24),
                            child: Text(
                              'EST. 2026',
                              textAlign: TextAlign.center,
                              style: AppTypography.badge.copyWith(
                                fontSize: 9,
                                fontWeight: FontWeight.w500,
                                letterSpacing: 2.0,
                                color: AppColors.textMuted,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
