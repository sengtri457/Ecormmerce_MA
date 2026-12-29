import 'package:flutter/material.dart';
import '../controllers/auth_controller.dart';
import '../core/di/app_scope.dart';
import '../helpers/app_colors.dart';
import '../widgets/glass_nav_bar.dart';
import 'auth/new_password_screen.dart';
import 'bag/shopping_bag_screen.dart';
import 'category/category_screen.dart';
import 'home/home_screen.dart';
import 'profile/user_profile_screen.dart';
import 'wishlist/wishlist_screen.dart';

class MainNavScreen extends StatefulWidget {
  const MainNavScreen({super.key});

  /// Closes every pushed screen and shows the Home tab.
  static void goHome(BuildContext context) {
    Navigator.popUntil(context, (route) => route.isFirst);
    _MainNavScreenState._current?._onTabTapped(0);
  }

  @override
  State<MainNavScreen> createState() => _MainNavScreenState();
}

class _MainNavScreenState extends State<MainNavScreen> {
  /// The one under the pushed screens, which cannot reach it by context.
  static _MainNavScreenState? _current;

  int _currentIndex = 0;
  AuthController? _auth;
  late final List<Widget> _screens;

  // One per tab that scrolls back to the top when it is tapped again.
  final _scrollControllers = List.generate(4, (_) => ScrollController());

  @override
  void initState() {
    super.initState();
    _current = this;
    _screens = [
      HomeScreen(scrollController: _scrollControllers[0]),
      CategoryScreen(
        showBackButton: false,
        scrollController: _scrollControllers[1],
        onNavigateToBag: () => _onTabTapped(3),
      ),
      WishlistScreen(
        showBackButton: false,
        scrollController: _scrollControllers[2],
        onNavigateToBag: () => _onTabTapped(3),
        onBack: () => _onTabTapped(0),
      ),
      ShoppingBagScreen(
        showBackButton: false,
        scrollController: _scrollControllers[3],
        onNavigateToWishlist: () => _onTabTapped(2),
        onBack: () => _onTabTapped(0),
      ),
      UserProfileScreen(
        showBackButton: false,
        onNavigateToWishlist: () => _onTabTapped(2),
      ),
    ];
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_auth != null) return;
    _auth = AppScope.of(context).authController..addListener(_onEmailLink);
    // The link may have opened the app, before this screen existed.
    WidgetsBinding.instance.addPostFrameCallback((_) => _onEmailLink());
  }

  /// This screen stays under every other one, so it can react anywhere.
  void _onEmailLink() {
    if (!mounted) return;
    if (_auth!.takePasswordRecovery()) {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const NewPasswordScreen()),
      );
    }
    if (_auth!.takeLinkError()) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text(
              'This link has expired or was opened on another device. '
              'Ask for a new one from the sign-in page.',
            ),
            backgroundColor: AppColors.alertRed,
          ),
        );
    }
  }

  @override
  void dispose() {
    if (_current == this) _current = null;
    _auth?.removeListener(_onEmailLink);
    for (final controller in _scrollControllers) {
      controller.dispose();
    }
    super.dispose();
  }

  void _scrollToTop(int index) {
    final controller = _scrollControllers.elementAtOrNull(index);
    if (controller == null || !controller.hasClients) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      controller.jumpTo(0);
    } else {
      controller.animateTo(
        0,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
      );
    }
  }

  void _onTabTapped(int index) {
    setState(() {
      _currentIndex = index;
    });
  }

  @override
  Widget build(BuildContext context) {
    final deps = AppScope.of(context);

    return PopScope(
      canPop: _currentIndex == 0,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && _currentIndex != 0) {
          _onTabTapped(0);
        }
      },
      child: Scaffold(
        extendBody: true,
        body: IndexedStack(
          index: _currentIndex,
          children: [
            for (final (index, screen) in _screens.indexed)
              AnimatedOpacity(
                opacity: index == _currentIndex ? 1 : 0,
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 150),
                curve: Curves.easeOut,
                child: screen,
              ),
          ],
        ),
        bottomNavigationBar: ListenableBuilder(
          listenable: Listenable.merge([
            deps.authController,
            deps.wishlistController,
            deps.cartController,
          ]),
          builder: (context, _) {
            return GlassFloatingNavBar(
              currentIndex: _currentIndex,
              onTap: _onTabTapped,
              onReselect: _scrollToTop,
              bagBadgeCount: deps.authController.isLoggedIn
                  ? deps.cartController.totalQuantity
                  : 0,
              wishlistBadgeCount: deps.authController.isLoggedIn
                  ? deps.wishlistController.count
                  : 0,
            );
          },
        ),
      ),
    );
  }
}
