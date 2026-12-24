import 'package:flutter/material.dart';
import '../core/di/app_scope.dart';
import '../widgets/glass_nav_bar.dart';
import 'bag/shopping_bag_screen.dart';
import 'category/category_screen.dart';
import 'home/home_screen.dart';
import 'profile/user_profile_screen.dart';
import 'wishlist/wishlist_screen.dart';

class MainNavScreen extends StatefulWidget {
  const MainNavScreen({super.key});

  @override
  State<MainNavScreen> createState() => _MainNavScreenState();
}

class _MainNavScreenState extends State<MainNavScreen> {
  int _currentIndex = 0;
  late final List<Widget> _screens;

  @override
  void initState() {
    super.initState();
    _screens = [
      HomeScreen(onNavigateTab: _onTabTapped),
      CategoryScreen(
        showBackButton: false,
        onNavigateToBag: () => _onTabTapped(3),
      ),
      WishlistScreen(
        showBackButton: false,
        onNavigateToBag: () => _onTabTapped(3),
        onBack: () => _onTabTapped(0),
      ),
      ShoppingBagScreen(
        showBackButton: false,
        onNavigateToWishlist: () => _onTabTapped(2),
        onBack: () => _onTabTapped(0),
      ),
      UserProfileScreen(
        showBackButton: false,
        onNavigateToWishlist: () => _onTabTapped(2),
      ),
    ];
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
        body: IndexedStack(index: _currentIndex, children: _screens),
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
