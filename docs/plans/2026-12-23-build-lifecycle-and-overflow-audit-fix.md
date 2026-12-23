# Build-Lifecycle `setState()` & Full-App Layout Overflow Audit and Fix Plan

> **For Claude:** REQUIRED SUB-SKILL: Use `superpowers:executing-plans` to implement this plan task-by-task.

**Goal:** Eliminate all `setState() or markNeedsBuild() called during build` exceptions caused by synchronous controller notifications inside `didChangeDependencies()`, fix the exact `1.00px` bottom `RenderFlex` overflow (×6) and every audited layout overflow across all 23 screens, bottom sheets, and shared widgets, and lock them down with a multi-viewport / text-scale automated regression test suite.

**Architecture:** Defer all controller loading calls triggered from `didChangeDependencies()` until after the current frame via `WidgetsBinding.instance.addPostFrameCallback` (matching the existing pattern in `OrderHistoryScreen`, `OrderDetailScreen`, `KhqrPaymentScreen`, and `RefundRequestScreen`) and add `_isDisposed` + `_safeNotify()` guards to the four remaining `ChangeNotifier` controllers (`WishlistController`, `CartController`, `AddressController`, `StorefrontController`). For layout resilience, replace rigid fixed-height containers and unconstrained horizontal `Row`s with responsive `LayoutBuilder` / `Expanded` / `IntrinsicHeight` / `Wrap` / `FittedBox` / `SingleChildScrollView` patterns so every screen passes at `320×568`, `360×640`, and `390×844` under both `1.0x` and `1.3x` text scaling.

**Tech Stack:** Flutter `3.41.6` / Dart `3.11.4`, `ChangeNotifier` + `ListenableBuilder`, `AppScope`, `google_fonts: ^8.2.1`, `khqr_sdk: ^3.0.0`, `flutter_test`.

---

## 1. `/debugger` Root-Cause Diagnosis

### Bug A — `setState() or markNeedsBuild() called during build` (`WishlistController`)

- **Root Cause:** `MainNavScreen` (`lib/screens/main_nav_screen.dart:24-40, 60-79`) renders all 5 root tabs simultaneously inside an `IndexedStack` (`HomeScreen`, `CategoryScreen`, `WishlistScreen`, `UserProfileScreen`, `ShoppingBagScreen`) while listening to `[deps.authController, deps.wishlistController, deps.cartController]` in its `bottomNavigationBar` `ListenableBuilder`. When `MainNavScreen` builds for a signed-in user whose `wishlistController.hasLoaded` is `false` (e.g., splash transitioned before network finished, initial load failed, or immediately after sign-in), `HomeScreen` mounts `ProductCard`s (each listening to `wishlistController` at `lib/widgets/product_card.dart:38-41`), and then `WishlistScreen.didChangeDependencies()` (`lib/screens/wishlist/wishlist_screen.dart:50-63`) runs during the **same build pass** and synchronously calls `deps.wishlistController.ensureLoaded()`. That synchronously enters `WishlistController.loadWishlist()` (`lib/controllers/wishlist_controller.dart:107-119`), sets `_isLoading = true`, and invokes `notifyListeners()` at line 119 **before the first `await`**, calling `markNeedsBuild()` on every already-mounted listener (`MainNavScreen` + `ProductCard`s / `UserProfileScreen`) mid-build.
- **Why existing tests missed it:** `test/screens/wishlist_screen_test.dart:335` and `test/screens/shopping_bag_screen_test.dart:495` both call `await deps.wishlistController.loadWishlist(refresh: true)` *before* pumping `MainNavScreen()`, so `hasLoaded` is already `true` and the `didChangeDependencies()` branch is bypassed.
- **All sibling lifecycle & disposal issues found in the audit:**
  1. `lib/screens/wishlist/wishlist_screen.dart:50-63` — `deps.wishlistController.ensureLoaded()` -> synchronous `notifyListeners()` (`lib/controllers/wishlist_controller.dart:119`). **Active crash.**
  2. `lib/screens/bag/shopping_bag_screen.dart:39-52` — `deps.cartController.ensureLoaded()` -> synchronous `notifyListeners()` (`lib/controllers/cart_controller.dart:152`) while `MainNavScreen`, `CategoryScreen`, and `WishlistScreen` listen to `cartController`. **Active crash.**
  3. `lib/screens/category/category_screen.dart:34-43` — `storefront.ensureDepartmentLoaded(_selectedDepartment)` -> calls `bootstrap()` -> synchronous `notifyListeners()` (`lib/controllers/storefront_controller.dart:66`) while `HomeScreen` listens to `storefrontController`. **Active crash when storefront is not yet loaded.**
  4. `lib/screens/home/home_screen.dart:46-60` — `storefront.ensureDepartmentLoaded(_selectedGender)` at line 53 (line 55 already defers `_triggerForYouLoad` via `addPostFrameCallback`). **Latent.**
  5. `lib/screens/checkout/checkout_screen.dart:47-69` — `deps.addressController.ensureLoaded()` at line 60 -> synchronous `notifyListeners()` (`lib/controllers/address_controller.dart:114`) while `UserProfileScreen` underneath in `MainNavScreen` listens to `addressController`. **Active crash.**
  6. `lib/screens/profile/saved_addresses_screen.dart:31-44` — `deps.addressController.ensureLoaded()` at line 42 -> same synchronous `notifyListeners()` while `UserProfileScreen` listens to `addressController`. **Active crash.**
  7. `lib/screens/splash/splash_screen.dart:65-106` — `_initServices()` calls `deps.storefrontController.bootstrap()` synchronously before its first `await` -> `notifyListeners()` during `didChangeDependencies()`. **Latent.**
  8. `lib/screens/product/product_detail_screen.dart:77-106` — `_loadProductDetailAndReviews()` calls `setState(() => _isLoadingReviews = true)` synchronously inside `didChangeDependencies()`. **Lifecycle violation.**
  9. **Disposal guard gap:** `WishlistController`, `CartController`, `AddressController`, and `StorefrontController` lack `_isDisposed` + `_safeNotify()` guards (unlike the other 7 controllers: `AuthController`, `CatalogController`, `CheckoutController`, `KhqrPaymentController`, `OrderController`, `RecommendationController`, `RefundController`).
- **Prevention rule:** Never call `setState()`, `controller.ensureLoaded()`, `controller.load*()`, or `controller.bootstrap()` synchronously inside `didChangeDependencies()` or `build()`. Always defer with `WidgetsBinding.instance.addPostFrameCallback((_) { if (!mounted) return; ... })`. Always guard `notifyListeners()` with `_safeNotify()` checking `!_isDisposed`.

### Bug B — `A RenderFlex overflowed by 1.00 pixels on the bottom.` (×6)

- **Root Cause & Exact Pixel Math:**
  - `HomeScreen._buildProductSection` (`lib/screens/home/home_screen.dart:531-539`) is rendered **twice** (`EXCLUSIVE OFFERS` at line 369 and `BEST SELLING` at line 389). While `storefront.isBootstrapping == true`, each section renders a horizontal `ListView.separated` with `itemCount: 3` inside `SizedBox(height: 240)` (**2 × 3 = 6 cards**), each building `AppWireframe.productCard(width: 150)`.
  - Inside `AppWireframe.productCard()` (`lib/widgets/app_wireframe.dart:98-137`, with `AppSpacing.sm = 8.0` and `AppSpacing.md = 12.0` from `lib/helpers/app_dimensions.dart`):
    - Container border (`Border.all(width: 1.0)` top + bottom): `2.0px`
    - Container padding (`EdgeInsets.all(8.0)` top + bottom): `16.0px`
    - Image skeleton box (`height: 140`): `140.0px`
    - Gap (`AppSpacing.sm`): `8.0px`
    - Title text skeleton (`height: 14`): `14.0px`
    - Gap: `6.0px`
    - Subtitle text skeleton (`height: 11`): `11.0px`
    - Gap (`AppSpacing.md`): `12.0px`
    - Bottom `Row` (`AppWireframe.box(width: 32, height: 32)`): `32.0px`
    - **Total = `2 + 16 + 140 + 8 + 14 + 6 + 11 + 12 + 32 = 241.00px`**
  - Inside `SizedBox(height: 240)`: `241.00px - 240.00px =` **EXACTLY `1.00 pixels on the bottom` × 6**.
  - The same `AppWireframe.productCard` also overflows by up to `18.4px` inside `AppWireframe.productGrid` (`childAspectRatio: 0.62`, line 146) and `ProductListScreen` loading state (`lib/screens/catalog/product_list_screen.dart:384-396`) on `320px`-wide phones.

---

## 2. Full Screen-by-Screen & Widget-by-Widget Overflow Audit

| Priority | File & Lines | Issue | Fix Pattern |
| :--- | :--- | :--- | :--- |
| **P0** | `lib/screens/home/home_screen.dart:531-539`, `lib/widgets/app_wireframe.dart:98-155` | `1.00px` bottom overflow × 6 during Home bootstrap; up to `18.4px` in 2-col loading grids on `320px` phones. | `LayoutBuilder` in `productCard` (`Expanded` image when `constraints.hasBoundedHeight`, fixed height when unbounded); `SizedBox(height: 252)` on Home skeleton strip. |
| **P0** | `lib/screens/home/widgets/department_promo_banner.dart:21-55` | Fixed `height: 170` with `Padding(all: 20)` leaves `130px` height & `138.9px` width on `360px` phone; `24px` title + subtitle overflows bottom by ~`25px`. | `ConstrainedBox(minHeight: 170)` + `IntrinsicHeight`, `padding: 16`, `maxLines` + `ellipsis`. |
| **P0** | `lib/screens/home/widgets/home_hero_carousel.dart:29, 76-254` | Fixed `height: 250`; `_buildSplitSlide` gives left column `139.8px` (`360px`) / `120px` (`320px`); badge + `24px` title + subtitle + CTA exceed `250px`. `_buildFullBleedSlide` overflows with long CMS text / `1.3x`. | Height `264`, tighter vertical padding (`14`), `maxLines` + `ellipsis`, `FittedBox(scaleDown)` on titles/CTAs. |
| **P0** | `lib/screens/wishlist/widgets/wishlist_item_card.dart:179-222, 255-343` | Inside `Expanded` column (`185px` on `360px`, `145px` on `320px`), actions `Row` (`[Size/Color]` + `Spacer` + `[MOVE TO BAG]`) totals `191–263px` -> guaranteed right overflow. Price `Row` overflows on large prices + discount badge. | `Wrap` on price row and actions row; `ConstrainedBox(maxWidth: 165)` + `Flexible` + `ellipsis` on picker label. |
| **P0** | `lib/screens/product/widgets/product_header_info.dart:44-72, 86-123, 173-201` | Brand + 5-star `AppRatingStars` (~`195px`) in unconstrained `Row` overflows right on narrow phones / long brands. Price + original + `-XX% OFF` `Row` and stock badge + `SKU` `Row` lack `Wrap`/`Flexible`. | `SizedBox(width: double.infinity, child: Wrap(...))` on brand+stars; `Wrap` on price row; `Flexible` + `ellipsis` on SKU. |
| **P0** | `lib/screens/home/widgets/department_tab_bar.dart:23-62` | 5 equal `Expanded` tabs give `72px` (`360px`) / `64px` (`320px`) to `"ACCESSORY"` (~`90px`) -> broken 2-line wrap (`ACCESSOR`/`Y`). | `Padding(horizontal: 2)` + `FittedBox(fit: BoxFit.scaleDown)` + `maxLines: 1, softWrap: false`. |
| **P0** | `lib/screens/category/widgets/category_department_switcher.dart:23-56` | 4 equal `Expanded` tabs give `82px` (`360px`) to `"ACCESSORIES"` (~`120px`) -> awkward 2-line wrap. | `Padding(horizontal: 4)` + `FittedBox(fit: BoxFit.scaleDown)` + `maxLines: 1, softWrap: false`. |
| **P1** | `lib/screens/product/widgets/product_recommendations.dart:88-221` | Fixed `SizedBox(height: 274)` with `180px` image + 4 text lines (`~276px` at `1.3x`) -> bottom overflow. | `SizedBox(height: 284)` + `Expanded` wrapping image `Stack`. |
| **P1** | `lib/screens/bag/shopping_bag_screen.dart:631-710` | `COMPLETE YOUR LOOK` fixed `SizedBox(height: 256)` with `168px` image + 4 text lines (`~260px` at `1.3x`) -> bottom overflow. | `SizedBox(height: 268)` + `Expanded` wrapping image container. |
| **P1** | `lib/widgets/product_card.dart:183-205`, `lib/widgets/horizontal_product_card.dart:125-147` | Unprotected price + strikethrough `Row` overflows in narrow grid/list cells for `$1,000+` or `1.3x`. | `FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft)` on `ProductCard`; `Wrap` on `HorizontalProductCard`. |
| **P1** | `lib/screens/bag/widgets/bag_item_card.dart:163-185` | Unprotected price + strikethrough `Row` overflows on large totals / `1.3x`. | Replace `Row` with `Wrap`. |
| **P1** | `lib/screens/bag/widgets/bag_order_summary.dart:134-174`, `bag_promo_code_input.dart:101-143` | `_priceRow` lacks `Expanded` on label; applied promo chip lacks `Flexible` on code text. | Wrap label in `Expanded` + gap; wrap code in `Flexible` + `ellipsis`. |
| **P1** | `lib/screens/checkout/checkout_screen.dart:422-444, 549-560, 812-842` | `_summaryRow` lacks `Expanded`/`Flexible`; summary header `Row` lacks `Expanded`; promo input `height: 44` clips at `1.3x`. | `Expanded` on label/header + `SizedBox`; `minHeight: 44` on promo input. |
| **P1** | `lib/screens/orders/order_history_screen.dart:331-376` | Date/items + total `Row` lacks `Expanded`; ship date badge `Row` lacks `Flexible`. | `Expanded` + `ellipsis` on date/items; `Flexible` on ship date text. |
| **P1** | `lib/screens/orders/order_detail_screen.dart:675, 801-820, 945-990` | Timeline header `Row` (status + timestamp) lacks `Expanded`; item row lacks gap before price; `_CancelOrderDialog` content non-scrollable with keyboard. | `Expanded` + gap on timeline row; `SizedBox(width: 8)` before price; `SingleChildScrollView` in dialog content. |
| **P1** | `lib/screens/category/category_screen.dart:259-330`, `category_pillar_card.dart:57-121`, `category_pillars_grid.dart:110-139` | Header and banner overlay `Row`s lack `Expanded` on title column; grid tile texts lack `maxLines`/`ellipsis`. | Wrap title columns in `Expanded` + gap; add `maxLines`/`ellipsis`. |
| **P1** | `lib/screens/catalog/product_list_screen.dart:216, 246-254, 292-300, 402`, `catalog_toolbar.dart:23-70` | Subcategory chip strip `height: 44` clips chips at `1.3x`; search bar fixed `height: 46`; toolbar item count lacks `Expanded`; AppBar title lacks `ellipsis`. | `height: 50` chips; `minHeight: 46` search bar; `Expanded` on item count; `maxLines: 1, ellipsis` on title; `SingleChildScrollView` on error state. |
| **P1** | `lib/screens/product/widgets/product_size_selector.dart:36-92`, `product_bottom_bar.dart:55-171`, `product_reviews_section.dart:44-63` | Unconstrained size pill / review header `Row`s. | `Flexible` + `ellipsis` on size pill (`maxWidth: 80` in bottom bar); `Expanded` on `'CLIENT REVIEWS'`. |
| **P1** | `lib/screens/auth/sign_in_screen.dart:183-211`, `sign_up_screen.dart:213-235`, `profile_login_prompt.dart:77-99` | Bottom auth switch `Row` overflows at `320px` + `1.3x`. | Replace `Row` with `Wrap(alignment: WrapAlignment.center, crossAxisAlignment: WrapCrossAlignment.center)`. |
| **P1** | `lib/widgets/app_text_field.dart:39-48` | Label `Row` lacks `Expanded` (tight in 2-col City/Country row of `AddressFormBottomSheet`). | Wrap label `Text` in `Expanded` + `maxLines: 1, ellipsis`. |
| **P1** | `lib/widgets/glass_nav_bar.dart:69-89, 146-148` | 5 fixed-padding items overflow on `320px` phone when `99+` badges render. | Wrap each `_navItem` in `Flexible` + `FittedBox(fit: BoxFit.scaleDown)`. |
| **P1** | `lib/screens/home/widgets/category_horizontal_list.dart:157`, `editorial_lookbook_card.dart:21-72` | Tight fixed heights (`98`, `270`) at `1.3x` / multi-line lookbook titles. | Heights `106` / `276`, add `maxLines` + `ellipsis` on lookbook tag/title. |
| **P1** | `lib/screens/payment/khqr_payment_screen.dart:680-702` | `_infoRow` lacks `Flexible` on value text. | `Flexible` + `textAlign: TextAlign.right` + `SizedBox(width: 12)`. |
| **P1** | `lib/screens/profile/widgets/profile_header.dart:111-170` | Stat labels (`ADDRESSES`) and long names on narrow screens. | `textAlign: TextAlign.center` on name/email; `FittedBox(fit: BoxFit.scaleDown)` on stat label. |
| **P2** | Bottom sheets: `size_picker_bottom_sheet.dart:287-445`, `quantity_picker_bottom_sheet.dart:68-156`, `filter_bottom_sheet.dart:74-125`, `size_guide_sheet.dart:12-75`, `rate_product_bottom_sheet.dart:155-245` | Missing `ConstrainedBox(maxHeight)` + `SingleChildScrollView` / `SafeArea(top: false)` or unguarded header title / interactive stars. | Cap height at `0.85–0.9 * height`, add `SingleChildScrollView` + `SafeArea(top: false)`, `Expanded` titles, `FittedBox` stars, `minHeight: 120` silhouette box. |
| **P2** | Centered Guest/Empty/Error states (`wishlist_screen.dart`, `shopping_bag_screen.dart`, `bag_empty_state.dart`, `profile_login_prompt.dart`, `saved_addresses_screen.dart`, `order_history_screen.dart`, `order_detail_screen.dart`, `khqr_payment_screen.dart`), Select-All headers (`wishlist_screen.dart:395-456`, `shopping_bag_screen.dart:445-505`), `splash_screen.dart:147-247` | Risk vertical overflow on short viewports and overlap with `GlassFloatingNavBar` on root tabs; unguarded Select-All right text. | `Center(child: SingleChildScrollView(...))` with bottom padding `110` on root tabs; `Flexible` on Select-All count text; `LayoutBuilder` + `SingleChildScrollView` + `ConstrainedBox(minHeight)` + `IntrinsicHeight` on `SplashScreen`. |

**Audited Clean (No Layout Overflow Found):**
- `lib/screens/payment/payment_success_screen.dart`
- `lib/screens/refunds/refund_request_screen.dart`
- `lib/screens/profile/edit_profile_screen.dart`
- `lib/screens/profile/user_profile_screen.dart` (sheets already use `SafeArea` + `SingleChildScrollView`)
- `lib/screens/profile/widgets/address_form_bottom_sheet.dart` (already uses `maxHeight: 0.9`, `SafeArea`, `SingleChildScrollView`, `viewInsets.bottom`)
- `lib/screens/home/widgets/home_section_header.dart`, `department_category_grid.dart`
- `lib/screens/product/widgets/product_accordion_section.dart`, `product_color_selector.dart`, `product_gallery_carousel.dart`
- `lib/widgets/app_button.dart` (already wraps content in `FittedBox(fit: BoxFit.scaleDown)`), `trust_badges.dart`, `compact_product_card.dart`

---

## 3. Bite-Sized TDD Implementation Tasks

### Task 1: Create Lifecycle & Multi-Viewport Overflow Audit Harness

**Files:**
- Create: `test/audit/lifecycle_and_overflow_audit_test.dart`

**Step 1: Write the failing reproduction tests**

Create `test/audit/lifecycle_and_overflow_audit_test.dart` with a reusable helper that intercepts `FlutterError.onError` and fails on *any* `setState() or markNeedsBuild() called during build` or `RenderFlex overflowed` error:

```dart
import 'dart:async';
import 'package:ecormmerce_ma/core/di/app_scope.dart';
import 'package:ecormmerce_ma/models/category_item.dart';
import 'package:ecormmerce_ma/models/department_taxonomy.dart';
import 'package:ecormmerce_ma/models/storefront_models.dart';
import 'package:ecormmerce_ma/repositories/storefront_repository.dart';
import 'package:ecormmerce_ma/screens/home/home_screen.dart';
import 'package:ecormmerce_ma/screens/main_nav_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fake_app_dependencies.dart';

class _HangingStorefrontRepo implements StorefrontRepository {
  final Completer<List<StoreBanner>> bannersCompleter = Completer();

  @override
  Future<List<StoreBanner>> getBanners() => bannersCompleter.future;

  @override
  Future<PublicStoreSettings> getSettings() async =>
      const PublicStoreSettings();

  @override
  Future<List<DepartmentTaxonomy>> getDepartments() async => const [];

  @override
  Future<List<CategoryItem>> getCategoriesByDepartment(
    String departmentId, {
    String departmentSlug = '',
  }) async => const [];

  @override
  Future<HomePageProducts> getHomePageProducts({int size = 4}) async =>
      const HomePageProducts();

  @override
  Future<DepartmentProducts> getDepartmentProducts(
    String departmentId, {
    int size = 4,
  }) async => const DepartmentProducts();
}

Future<List<String>> pumpAndCollectFlutterErrors(
  WidgetTester tester,
  Widget child, {
  required AppDependencies deps,
  Size size = const Size(360, 640),
  double textScale = 1.0,
  bool settle = false,
}) async {
  final captured = <String>[];
  final originalOnError = FlutterError.onError;

  FlutterError.onError = (FlutterErrorDetails details) {
    captured.add(details.exceptionAsString());
  };

  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;

  try {
    await tester.pumpWidget(
      AppScope(
        dependencies: deps,
        child: MaterialApp(
          builder: (context, widget) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(textScale),
            ),
            child: widget!,
          ),
          home: child,
        ),
      ),
    );
    if (settle) {
      await tester.pumpAndSettle();
    } else {
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
    }
  } finally {
    FlutterError.onError = originalOnError;
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  }

  return captured;
}

void main() {
  testWidgets(
    'Signed-in MainNavScreen with unloaded controllers throws no build-phase exception',
    (tester) async {
      final harness = buildFakeAppHarness(signedIn: true);
      final deps = harness.dependencies;

      final errors = await pumpAndCollectFlutterErrors(
        tester,
        const MainNavScreen(),
        deps: deps,
        size: const Size(390, 844),
      );

      expect(
        errors.where((e) => e.contains('called during build')),
        isEmpty,
        reason: 'Unexpected build-phase exceptions:\n${errors.join('\n')}',
      );
    },
  );

  testWidgets(
    'HomeScreen while storefront is bootstrapping has no RenderFlex overflow',
    (tester) async {
      final hangingRepo = _HangingStorefrontRepo();
      final harness = buildFakeAppHarness(signedIn: false);
      final deps = AppDependencies.createDefault(
        config: harness.dependencies.config,
        authRepository: harness.authRepo,
        userRepository: harness.userRepo,
        storefrontRepository: hangingRepo,
        catalogRepository: harness.catalogRepo,
        reviewRepository: harness.reviewRepo,
        wishlistRepository: harness.wishlistRepo,
        cartRepository: harness.cartRepo,
        promotionRepository: harness.promoRepo,
        addressRepository: harness.addressRepo,
        checkoutRepository: harness.checkoutRepo,
        paymentRepository: harness.paymentRepo,
        orderRepository: harness.orderRepo,
        refundRepository: harness.refundRepo,
        recommendationRepository: harness.recommendationRepo,
      );

      // Start bootstrap so isBootstrapping == true on first frame.
      unawaited(deps.storefrontController.bootstrap());

      final errors = await pumpAndCollectFlutterErrors(
        tester,
        HomeScreen(onNavigateTab: (_) {}),
        deps: deps,
        size: const Size(360, 640),
      );

      expect(
        errors.where((e) => e.contains('overflowed')),
        isEmpty,
        reason: 'Unexpected overflow errors:\n${errors.join('\n')}',
      );

      hangingRepo.bannersCompleter.complete(const []);
      await tester.pumpAndSettle();
    },
  );
}
```

*(Note: verify the field names on `buildFakeAppHarness` in `test/helpers/fake_app_dependencies.dart` when implementing—if any repo field name differs, match it exactly.)*

**Step 2: Run test to verify both bugs reproduce**

Run:
```powershell
flutter test test/audit/lifecycle_and_overflow_audit_test.dart
```
Expected: FAIL — Test 1 captures `setState() or markNeedsBuild() called during build` referencing `WishlistController`; Test 2 captures `A RenderFlex overflowed by 1.00 pixels on the bottom.` ×6.

**Step 3: Commit baseline failing audit test (optional WIP or keep with Task 2)**

```powershell
git add test/audit/lifecycle_and_overflow_audit_test.dart
git commit -m "test(audit): reproduce build-phase notifyListeners and 1px wireframe overflow"
```

---

### Task 2: Fix Build-Time `notifyListeners()` / `setState()` Violations & Add `_isDisposed` Guards

**Files:**
- Modify: `lib/screens/wishlist/wishlist_screen.dart:50-63`
- Modify: `lib/screens/bag/shopping_bag_screen.dart:39-52`
- Modify: `lib/screens/category/category_screen.dart:34-43`
- Modify: `lib/screens/home/home_screen.dart:46-60`
- Modify: `lib/screens/checkout/checkout_screen.dart:47-69`
- Modify: `lib/screens/profile/saved_addresses_screen.dart:31-44`
- Modify: `lib/screens/splash/splash_screen.dart:65-71`
- Modify: `lib/screens/product/product_detail_screen.dart:77-112`
- Modify: `lib/controllers/wishlist_controller.dart`
- Modify: `lib/controllers/cart_controller.dart`
- Modify: `lib/controllers/address_controller.dart`
- Modify: `lib/controllers/storefront_controller.dart`

**Step 1: Defer all `ensureLoaded()` / `ensureDepartmentLoaded()` / `bootstrap()` / `_loadProductDetailAndReviews()` calls to post-frame callbacks**

In `lib/screens/wishlist/wishlist_screen.dart:50-63`:
```dart
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_didInit) return;
    _didInit = true;

    final deps = AppScope.of(context);
    if (deps.authController.isLoggedIn &&
        !deps.wishlistController.hasLoaded &&
        !deps.wishlistController.isLoading &&
        (deps.wishlistRepository is! RemoteWishlistRepository ||
            deps.config.hasSupabaseConfig)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (deps.authController.isLoggedIn &&
            !deps.wishlistController.hasLoaded &&
            !deps.wishlistController.isLoading) {
          deps.wishlistController.ensureLoaded();
        }
      });
    }
  }
```

In `lib/screens/bag/shopping_bag_screen.dart:39-52`:
```dart
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_didInit) return;
    _didInit = true;

    final deps = AppScope.of(context);
    if (deps.authController.isLoggedIn &&
        !deps.cartController.hasLoaded &&
        !deps.cartController.isLoading &&
        (deps.cartRepository is! RemoteCartRepository ||
            deps.config.hasSupabaseConfig)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (deps.authController.isLoggedIn &&
            !deps.cartController.hasLoaded &&
            !deps.cartController.isLoading) {
          deps.cartController.ensureLoaded();
        }
      });
    }
  }
```

In `lib/screens/category/category_screen.dart:34-43`:
```dart
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_didInitStorefront) {
      _didInitStorefront = true;
      final storefront = AppScope.of(context).storefrontController;
      if (storefront.departments.isNotEmpty) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          storefront.ensureDepartmentLoaded(_selectedDepartment);
        });
      }
    }
  }
```

In `lib/screens/home/home_screen.dart:46-60`:
```dart
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_didBootstrapStorefront) {
      _didBootstrapStorefront = true;
      final deps = AppScope.of(context);
      final storefront = deps.storefrontController;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (storefront.hasLoaded && _selectedGender != 'home') {
          storefront.ensureDepartmentLoaded(_selectedGender);
        }
        _triggerForYouLoad(deps);
      });
    }
  }
```

In `lib/screens/checkout/checkout_screen.dart:55-68`:
```dart
    final shouldEnsureAddresses =
        deps.authController.isLoggedIn &&
        !deps.addressController.hasLoaded &&
        !deps.addressController.isLoading &&
        (deps.addressRepository is! RemoteAddressRepository ||
            deps.config.hasSupabaseConfig);
    final initialAddress = _resolveActiveAddress(deps);
    if (shouldEnsureAddresses || initialAddress != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (shouldEnsureAddresses &&
            deps.authController.isLoggedIn &&
            !deps.addressController.hasLoaded &&
            !deps.addressController.isLoading) {
          deps.addressController.ensureLoaded();
        }
        if (initialAddress != null) {
          _maybeRequestPreview(deps, initialAddress);
        }
      });
    }
```

In `lib/screens/profile/saved_addresses_screen.dart:31-44`:
```dart
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_didInit) return;
    _didInit = true;

    final deps = AppScope.of(context);
    if (deps.authController.isLoggedIn &&
        !deps.addressController.hasLoaded &&
        !deps.addressController.isLoading &&
        (deps.addressRepository is! RemoteAddressRepository ||
            deps.config.hasSupabaseConfig)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (deps.authController.isLoggedIn &&
            !deps.addressController.hasLoaded &&
            !deps.addressController.isLoading) {
          deps.addressController.ensureLoaded();
        }
      });
    }
  }
```

In `lib/screens/splash/splash_screen.dart:65-71`:
```dart
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_didInitServices) {
      _didInitServices = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _initServices();
      });
    }
  }
```

In `lib/screens/product/product_detail_screen.dart:99-111`:
```dart
    if (shouldFetchRemote) {
      _isLoadingReviews = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _loadProductDetailAndReviews();
      });
    }
  }

  Future<void> _loadProductDetailAndReviews() async {
    final deps = AppScope.of(context);
    if (!mounted) return;
    if (!_isLoadingReviews) {
      setState(() => _isLoadingReviews = true);
    }
```

**Step 2: Add `_isDisposed` + `_safeNotify()` to the 4 unguarded controllers**

In each of `lib/controllers/wishlist_controller.dart`, `lib/controllers/cart_controller.dart`, `lib/controllers/address_controller.dart`, and `lib/controllers/storefront_controller.dart`:
- Add field: `bool _isDisposed = false;`
- Add helper:
  ```dart
  void _safeNotify() {
    if (!_isDisposed) notifyListeners();
  }
  ```
- Replace every `notifyListeners();` call with `_safeNotify();`.
- In `dispose()` (add `@override void dispose()` to `StorefrontController`), set `_isDisposed = true;` before calling `super.dispose();`.

**Step 3: Verify lifecycle tests and existing screen tests pass**

Run:
```powershell
flutter test test/audit/lifecycle_and_overflow_audit_test.dart test/screens/wishlist_screen_test.dart test/screens/shopping_bag_screen_test.dart test/screens/checkout_screen_test.dart test/screens/saved_addresses_screen_test.dart test/screens/product_detail_screen_test.dart test/splash_screen_test.dart
```
Expected: The build-phase test PASSES; all 6 existing screen tests PASS. (Only the Home wireframe overflow test may still fail until Task 3.)

**Step 4: Commit**

```powershell
git add lib/screens/wishlist/wishlist_screen.dart lib/screens/bag/shopping_bag_screen.dart lib/screens/category/category_screen.dart lib/screens/home/home_screen.dart lib/screens/checkout/checkout_screen.dart lib/screens/profile/saved_addresses_screen.dart lib/screens/splash/splash_screen.dart lib/screens/product/product_detail_screen.dart lib/controllers/wishlist_controller.dart lib/controllers/cart_controller.dart lib/controllers/address_controller.dart lib/controllers/storefront_controller.dart
git commit -m "fix(lifecycle): defer didChangeDependencies loads post-frame and guard disposed controllers"
```

---

### Task 3: Fix `AppWireframe.productCard` & `HomeScreen` Bootstrap `1.00px` Overflow (×6) + Home Widgets

**Files:**
- Modify: `lib/widgets/app_wireframe.dart:98-137`
- Modify: `lib/screens/home/home_screen.dart:531-539`
- Modify: `lib/screens/home/widgets/department_tab_bar.dart:23-62`
- Modify: `lib/screens/home/widgets/home_hero_carousel.dart:29, 76-254`
- Modify: `lib/screens/home/widgets/department_promo_banner.dart:21-55`
- Modify: `lib/screens/home/widgets/editorial_lookbook_card.dart:21-72`
- Modify: `lib/screens/home/widgets/category_horizontal_list.dart:157`
- Test: `test/audit/lifecycle_and_overflow_audit_test.dart`

**Step 1: Add failing Home overflow tests (320×568 & 360×640 @ 1.0x & 1.3x, all 5 tabs including `ACCESSORY`)**

Append tests to `test/audit/lifecycle_and_overflow_audit_test.dart` that render `HomeScreen` at `Size(320, 568)` and `Size(360, 640)` with `textScale: 1.0` and `1.3`, tap `'ACCESSORY'`, `'WOMEN'`, `'MEN'`, `'KIDS'`, and assert zero overflows.

**Step 2: Run audit test to confirm failures**

Run:
```powershell
flutter test test/audit/lifecycle_and_overflow_audit_test.dart
```
Expected: FAIL on `HomeScreen` bootstrapping `1.00px` ×6, `DepartmentPromoBanner`, `HomeHeroCarousel`, and `DepartmentTabBar`.

**Step 3: Apply fixes**

1. `lib/widgets/app_wireframe.dart` — make `productCard` adapt to bounded heights while keeping unbounded scroll views safe (`test/wireframe_and_checkout_test.dart:74`):
   ```dart
   static Widget productCard({double width = 160, double imageHeight = 140}) {
     return Container(
       width: width,
       padding: const EdgeInsets.all(AppSpacing.sm),
       decoration: BoxDecoration(
         color: AppColors.white,
         borderRadius: BorderRadius.circular(AppRadius.lg),
         border: Border.all(color: AppColors.border, width: 1.0),
       ),
       child: LayoutBuilder(
         builder: (context, constraints) {
           final imageSkeleton = AppWireframe.box(
             width: double.infinity,
             height: constraints.hasBoundedHeight ? null : imageHeight,
             borderRadius: AppRadius.md,
           );
           return Column(
             crossAxisAlignment: CrossAxisAlignment.start,
             mainAxisSize: constraints.hasBoundedHeight
                 ? MainAxisSize.max
                 : MainAxisSize.min,
             children: [
               if (constraints.hasBoundedHeight)
                 Expanded(child: imageSkeleton)
               else
                 imageSkeleton,
               const SizedBox(height: AppSpacing.sm),
               AppWireframe.text(width: 110, height: 14),
               const SizedBox(height: 6),
               AppWireframe.text(width: 70, height: 11),
               const SizedBox(height: AppSpacing.md),
               Row(
                 mainAxisAlignment: MainAxisAlignment.spaceBetween,
                 children: [
                   AppWireframe.text(width: 50, height: 16),
                   AppWireframe.box(
                     width: 32,
                     height: 32,
                     borderRadius: AppRadius.md,
                   ),
                 ],
               ),
             ],
           );
         },
       ),
     );
   }
   ```
   *(Wait: check `AppWireframe.box` signature — change `required double height` to `double? height` so `height: null` works cleanly when wrapped in `Expanded`.)*

2. `lib/screens/home/home_screen.dart:532` — bump `SizedBox(height: 240)` to `SizedBox(height: 252)`.

3. `lib/screens/home/widgets/department_tab_bar.dart` — inside `Column` children, replace bare `Text(dept.name, ...)` with:
   ```dart
   Padding(
     padding: const EdgeInsets.symmetric(horizontal: 2),
     child: FittedBox(
       fit: BoxFit.scaleDown,
       child: Text(
         dept.name,
         maxLines: 1,
         softWrap: false,
         style: AppTypography.badge.copyWith(
           fontSize: 12,
           letterSpacing: 1.1,
           fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
           color: isSelected ? AppColors.black : AppColors.textSecondary,
         ),
       ),
     ),
   ),
   ```

4. `lib/screens/home/widgets/home_hero_carousel.dart`:
   - Change `SizedBox(height: 250, ...)` to `SizedBox(height: 264, ...)`.
   - In `_buildSplitSlide`: change padding to `EdgeInsets.symmetric(horizontal: 14, vertical: 14)`, add `maxLines: 1, overflow: TextOverflow.ellipsis` on tag, wrap title in `FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(slide.title, maxLines: 2, ...))`, add `maxLines: 2, overflow: TextOverflow.ellipsis` on subtitle, and wrap CTA `Text` in `FittedBox(fit: BoxFit.scaleDown)`.
   - In `_buildFullBleedSlide`: change padding to `EdgeInsets.all(16)`, add `maxLines: 1, ellipsis` on tag, `maxLines: 2, ellipsis` on title and subtitle, `FittedBox(fit: BoxFit.scaleDown)` on CTA.

5. `lib/screens/home/widgets/department_promo_banner.dart`:
   - Replace `height: 170,` with `constraints: const BoxConstraints(minHeight: 170),` and wrap the `Row` in `IntrinsicHeight(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, ...))`.
   - Change inner `EdgeInsets.all(20.0)` to `EdgeInsets.all(16.0)`, add `maxLines: 2, overflow: TextOverflow.ellipsis` on `promo.title` and `maxLines: 3, overflow: TextOverflow.ellipsis` on `promo.subtitle`.
   - Remove `height: double.infinity` conflicts by keeping `AppImage` inside `ClipRRect` stretching naturally inside `IntrinsicHeight`.

6. `lib/screens/home/widgets/editorial_lookbook_card.dart`: change `height: 270` -> `276`, add `maxLines: 1, overflow: TextOverflow.ellipsis` on tag and `maxLines: 2, overflow: TextOverflow.ellipsis` on title.

7. `lib/screens/home/widgets/category_horizontal_list.dart:157`: change `height: 98` -> `106`.

**Step 4: Run tests to verify pass**

Run:
```powershell
flutter test test/audit/lifecycle_and_overflow_audit_test.dart test/widgets_test.dart test/wireframe_and_checkout_test.dart test/screens/recommendations_ui_test.dart
```
Expected: All PASS with 0 overflow errors.

**Step 5: Commit**

```powershell
git add lib/widgets/app_wireframe.dart lib/screens/home/home_screen.dart lib/screens/home/widgets/ test/audit/lifecycle_and_overflow_audit_test.dart
git commit -m "fix(home,wireframe): eliminate 1px wireframe overflow and responsive Home widget overflows"
```

---

### Task 4: Fix Wishlist Screen, `WishlistItemCard`, and `SizePickerBottomSheet` Overflows

**Files:**
- Modify: `lib/screens/wishlist/widgets/wishlist_item_card.dart:179-222, 255-343`
- Modify: `lib/screens/wishlist/wishlist_screen.dart:395-456, 611-731`
- Modify: `lib/screens/wishlist/widgets/size_picker_bottom_sheet.dart:287-445`
- Test: `test/audit/lifecycle_and_overflow_audit_test.dart`

**Step 1: Add failing Wishlist overflow tests**
Add tests for `WishlistScreen` with a multi-color long variant (`'Midnight Navy'`, `'XL'`, `$1,299.00` / `$1,599.00`, `-19%`) at `Size(320, 568)` and `Size(360, 640)` (`1.0x` and `1.3x`), plus `SizePickerBottomSheet` with 8 colors on `Size(320, 480)`.

**Step 2: Run test to verify failure**

Run: `flutter test test/audit/lifecycle_and_overflow_audit_test.dart`
Expected: FAIL with right overflow on `WishlistItemCard` actions/price `Row`s.

**Step 3: Apply fixes**

1. `lib/screens/wishlist/widgets/wishlist_item_card.dart`:
   - Replace price `Row` (line 179) with `Wrap(spacing: 6, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [...])`.
   - Replace actions `Row` (line 255) with:
     ```dart
     Wrap(
       spacing: 8,
       runSpacing: 8,
       alignment: WrapAlignment.spaceBetween,
       crossAxisAlignment: WrapCrossAlignment.center,
       children: [
         ConstrainedBox(
           constraints: const BoxConstraints(maxWidth: 165),
           child: InkWell(
             onTap: () => _openSizePicker(context, effectiveVariant),
             borderRadius: BorderRadius.circular(4),
             child: Container(
               padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
               decoration: BoxDecoration(
                 color: AppColors.surfaceLight,
                 borderRadius: BorderRadius.circular(4),
                 border: Border.all(color: AppColors.border),
               ),
               child: Row(
                 mainAxisSize: MainAxisSize.min,
                 children: [
                   Flexible(
                     child: Text(
                       pickerLabel,
                       maxLines: 1,
                       overflow: TextOverflow.ellipsis,
                       style: AppTypography.badge.copyWith(
                         fontSize: 11,
                         fontWeight: FontWeight.w700,
                         color: AppColors.textPrimary,
                         letterSpacing: 0.5,
                       ),
                     ),
                   ),
                   const SizedBox(width: 4),
                   const Icon(
                     Icons.keyboard_arrow_down,
                     size: 14,
                     color: AppColors.textSecondary,
                   ),
                 ],
               ),
             ),
           ),
         ),
         // Keep existing MOVE TO BAG InkWell unchanged (without Spacer)
       ],
     )
     ```
2. `lib/screens/wishlist/wishlist_screen.dart`:
   - Line 395 header: add `const SizedBox(width: 8)` and wrap `'${selectedIds.length} OF ${items.length} SELECTED'` in `Flexible(child: Text(..., maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.right))`.
   - Wrap `_buildGuestPrompt`, `_buildErrorState`, and `_buildEmptyState` bodies in `Center(child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(32, 24, 32, 110), child: Column(...)))`.
3. `lib/screens/wishlist/widgets/size_picker_bottom_sheet.dart`:
   - Wrap sheet `Container` with `constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.85)` and wrap the inner `Column` in `SingleChildScrollView`.

**Step 4: Run tests to verify pass**

Run: `flutter test test/audit/lifecycle_and_overflow_audit_test.dart test/screens/wishlist_screen_test.dart`
Expected: PASS.

**Step 5: Commit**

```powershell
git add lib/screens/wishlist/ test/audit/lifecycle_and_overflow_audit_test.dart
git commit -m "fix(wishlist): prevent horizontal and vertical overflows on cards, states, and size picker"
```

---

### Task 5: Fix Product Detail Screen & Product Widget Overflows

**Files:**
- Modify: `lib/screens/product/widgets/product_header_info.dart:44-72, 86-123, 173-201`
- Modify: `lib/screens/product/widgets/product_recommendations.dart:88-221`
- Modify: `lib/screens/product/widgets/product_size_selector.dart:36-92`
- Modify: `lib/screens/product/widgets/product_bottom_bar.dart:55-171`
- Modify: `lib/screens/product/widgets/product_reviews_section.dart:44-63`
- Modify: `lib/screens/product/widgets/rate_product_bottom_sheet.dart:155-245`
- Modify: `lib/screens/product/size_guide_sheet.dart:12-75`
- Test: `test/audit/lifecycle_and_overflow_audit_test.dart`

**Step 1: Add failing Product Detail + Sheets overflow tests**
Test `ProductDetailScreen` with a long brand name (`'MAISON ATELIER PARIS'`), high price (`$1,299/$1,599`), long SKU, reviews, and recommendations at `320×568` and `360×640` (`1.0x` and `1.3x`), plus `SizeGuideSheet` and `RateProductBottomSheet`.

**Step 2: Run test to verify failure**

Run: `flutter test test/audit/lifecycle_and_overflow_audit_test.dart`
Expected: FAIL on `ProductHeaderInfo` and `ProductRecommendations`.

**Step 3: Apply fixes**

1. `product_header_info.dart`:
   - Brand + rating `Row` -> `SizedBox(width: double.infinity, child: Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, spacing: 8, runSpacing: 4, children: [...]))`.
   - Price + original + `-XX% OFF` `Row` -> `Wrap(spacing: 10, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [...])`.
   - Stock badge + `SKU` `Row` -> wrap `SKU` `Text` in `Flexible(child: Text(..., maxLines: 1, overflow: TextOverflow.ellipsis))`.
2. `product_recommendations.dart`: bump `SizedBox(height: 274)` -> `284`, wrap image `Stack` in `Expanded`, change image container to `height: double.infinity`.
3. `product_size_selector.dart`: wrap size dropdown `InkWell` in `Flexible`, wrap label `Text` in `Flexible` with `maxLines: 1, overflow: TextOverflow.ellipsis`, add `const SizedBox(width: 8)` before `Size Guide`.
4. `product_bottom_bar.dart`: wrap size pill `Text` in `ConstrainedBox(constraints: const BoxConstraints(maxWidth: 80))` with `maxLines: 1, overflow: TextOverflow.ellipsis`.
5. `product_reviews_section.dart`: wrap `'CLIENT REVIEWS'` in `Expanded` with `const SizedBox(width: 8)` before stars.
6. `rate_product_bottom_sheet.dart`: add `constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.9)`, `SafeArea(top: false)`, wrap `AppRatingStars.interactive` in `FittedBox(fit: BoxFit.scaleDown)`.
7. `size_guide_sheet.dart`: add `constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.9)`, `SafeArea(top: false)`, wrap `'SIZE & FIT GUIDE'` title in `Expanded`, change silhouette box `height: 120` to `constraints: const BoxConstraints(minHeight: 120)`.

**Step 4: Run tests to verify pass**

Run: `flutter test test/audit/lifecycle_and_overflow_audit_test.dart test/screens/product_detail_screen_test.dart test/rating_feature_test.dart test/screens/recommendations_ui_test.dart`
Expected: PASS.

**Step 5: Commit**

```powershell
git add lib/screens/product/ test/audit/lifecycle_and_overflow_audit_test.dart
git commit -m "fix(product): prevent overflows across header, recommendations, selectors, and sheets"
```

---

### Task 6: Fix Shopping Bag Screen & Bag Widget Overflows

**Files:**
- Modify: `lib/screens/bag/shopping_bag_screen.dart:445-505, 508-606, 631-710`
- Modify: `lib/screens/bag/widgets/bag_item_card.dart:163-185`
- Modify: `lib/screens/bag/widgets/bag_order_summary.dart:134-174`
- Modify: `lib/screens/bag/widgets/bag_promo_code_input.dart:101-143`
- Modify: `lib/screens/bag/widgets/bag_empty_state.dart:15-57`
- Modify: `lib/screens/bag/widgets/quantity_picker_bottom_sheet.dart:68-156`
- Test: `test/audit/lifecycle_and_overflow_audit_test.dart`

**Step 1: Add failing Shopping Bag overflow tests**
Test `ShoppingBagScreen` with long titles, `$1,299/$1,599` prices, long promo code (`'SEASONALVIP2026'`), cross-sell rail at `320×568` and `360×640` (`1.0x` and `1.3x`), plus `QuantityPickerBottomSheet` on `320×480`.

**Step 2: Run test to verify failure**

Run: `flutter test test/audit/lifecycle_and_overflow_audit_test.dart`
Expected: FAIL on cross-sell rail / `BagItemCard` / `BagOrderSummary` / `BagPromoCodeInput`.

**Step 3: Apply fixes**

1. `shopping_bag_screen.dart`:
   - Cross-sell rail `SizedBox(height: 256)` -> `268`; wrap image `ClipRRect` in `Expanded` with `height: double.infinity`.
   - `_buildSelectAllHeader`: wrap selected count text in `Flexible` + `maxLines: 1, ellipsis` + `SizedBox(width: 8)`.
   - `_buildGuestPrompt` and `_buildErrorState`: wrap in `Center(child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(32, 24, 32, 110), ...))`.
2. `bag_item_card.dart`: replace price `Row` with `Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center)`.
3. `bag_order_summary.dart`: in `_priceRow`, wrap `label` in `Expanded` + `SizedBox(width: 12)`.
4. `bag_promo_code_input.dart`: wrap `appliedCode` `Text` in `Flexible` + `maxLines: 1, ellipsis`.
5. `bag_empty_state.dart`: wrap in `Center(child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(32, 24, 32, 110), ...))`.
6. `quantity_picker_bottom_sheet.dart`: add `constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.85)` + `SingleChildScrollView`.

**Step 4: Run tests to verify pass**

Run: `flutter test test/audit/lifecycle_and_overflow_audit_test.dart test/screens/shopping_bag_screen_test.dart test/shopping_bag_selection_test.dart`
Expected: PASS.

**Step 5: Commit**

```powershell
git add lib/screens/bag/ test/audit/lifecycle_and_overflow_audit_test.dart
git commit -m "fix(bag): prevent overflows in bag cards, summary, promo chip, cross-sell rail, and sheets"
```

---

### Task 7: Fix Category & Catalog (`ProductListScreen`, Cards, Toolbar, Filter Sheet) Overflows

**Files:**
- Modify: `lib/screens/category/widgets/category_department_switcher.dart:23-56`
- Modify: `lib/screens/category/category_screen.dart:259-330`
- Modify: `lib/screens/category/widgets/category_pillar_card.dart:57-121`
- Modify: `lib/screens/category/widgets/category_pillars_grid.dart:110-139`
- Modify: `lib/widgets/product_card.dart:183-205`
- Modify: `lib/widgets/horizontal_product_card.dart:125-147`
- Modify: `lib/screens/catalog/product_list_screen.dart:216, 246-254, 292-300, 402`
- Modify: `lib/screens/catalog/widgets/catalog_toolbar.dart:23-70`
- Modify: `lib/screens/catalog/filter_bottom_sheet.dart:74-125`
- Test: `test/audit/lifecycle_and_overflow_audit_test.dart`

**Step 1: Add failing Category & Catalog overflow tests**
Test `CategoryScreen` (list & grid views @ `320×568` & `360×640`, `1.0x` & `1.3x`), `ProductListScreen` (grid & list views, loading wireframe grid on `320px`, `$1,299/$1,599` product cards), and `FilterBottomSheet` on `320×480`.

**Step 2: Run test to verify failure**

Run: `flutter test test/audit/lifecycle_and_overflow_audit_test.dart`
Expected: FAIL on `CategoryDepartmentSwitcher`, `ProductCard`, and/or `ProductListScreen`.

**Step 3: Apply fixes**

1. `category_department_switcher.dart`: wrap label in `Padding(horizontal: 4)` + `FittedBox(fit: BoxFit.scaleDown, child: Text(dept, maxLines: 1, softWrap: false, ...))`.
2. `category_screen.dart`: wrap left `Column` (line 262) in `Expanded` + `SizedBox(width: 8)`, add `maxLines: 1, overflow: TextOverflow.ellipsis`.
3. `category_pillar_card.dart`: wrap left `Column` (line 61) in `Expanded` + `SizedBox(width: 8)`, add `maxLines: 2, overflow: TextOverflow.ellipsis`.
4. `category_pillars_grid.dart`: add `maxLines: 2, ellipsis` on title and `maxLines: 1, ellipsis` on subtitle.
5. `product_card.dart`: wrap price `Row` in `FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft)`.
6. `horizontal_product_card.dart`: replace price `Row` with `Wrap(spacing: 6, runSpacing: 2, crossAxisAlignment: WrapCrossAlignment.center)`.
7. `product_list_screen.dart`: `maxLines: 1, overflow: TextOverflow.ellipsis` on AppBar title; search bar `constraints: const BoxConstraints(minHeight: 46)`; chip list `SizedBox(height: 50)`; wrap error state in `Center(child: SingleChildScrollView(...))`.
8. `catalog_toolbar.dart`: wrap `'$itemCount ITEMS'` in `Expanded` + `SizedBox(width: 8)`.
9. `filter_bottom_sheet.dart`: add `constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.9)`, `SafeArea(top: false)`, wrap `'FILTER & SORT'` title in `Expanded`.

**Step 4: Run tests to verify pass**

Run: `flutter test test/audit/lifecycle_and_overflow_audit_test.dart test/screens/product_list_screen_test.dart test/widgets_test.dart`
Expected: PASS.

**Step 5: Commit**

```powershell
git add lib/screens/category/ lib/screens/catalog/ lib/widgets/product_card.dart lib/widgets/horizontal_product_card.dart test/audit/lifecycle_and_overflow_audit_test.dart
git commit -m "fix(catalog,category): prevent switcher, card price, toolbar, and filter sheet overflows"
```

---

### Task 8: Fix Checkout, Orders, and Payment Screen Overflows

**Files:**
- Modify: `lib/screens/checkout/checkout_screen.dart:422-444, 549-560, 812-842`
- Modify: `lib/screens/orders/order_history_screen.dart:331-376, 404-527`
- Modify: `lib/screens/orders/order_detail_screen.dart:675, 801-820, 871-903, 945-990`
- Modify: `lib/screens/payment/khqr_payment_screen.dart:531-639, 680-702`
- Test: `test/audit/lifecycle_and_overflow_audit_test.dart`

**Step 1: Add failing Checkout, Orders & Payment overflow tests**
Test `CheckoutScreen` (long promo code `'SUMMERFEST2026'`), `OrderHistoryScreen`, `OrderDetailScreen` (with timeline + long status/timestamp), and `KhqrPaymentScreen` at `320×568` and `360×640` (`1.0x` & `1.3x`).

**Step 2: Run test to verify failure**

Run: `flutter test test/audit/lifecycle_and_overflow_audit_test.dart`
Expected: FAIL on narrow/1.3x summary/timeline rows.

**Step 3: Apply fixes**

1. `checkout_screen.dart`:
   - Line 422: wrap summary header text in `Expanded` + `SizedBox(width: 8)`.
   - Line 553: change promo input `height: 44` to `constraints: const BoxConstraints(minHeight: 44)`.
   - Line 812 (`_summaryRow`): wrap `label` in `Expanded` + `SizedBox(width: 12)` and right-align `value`.
2. `order_history_screen.dart`:
   - Line 331: wrap left date/items `Text` in `Expanded` + `maxLines: 1, ellipsis` + `SizedBox(width: 8)`.
   - Line 361: wrap ship date `Text` in `Flexible`.
   - Wrap guest/error/empty states in `Center(child: SingleChildScrollView(...))`.
3. `order_detail_screen.dart`:
   - Line 675: add `const SizedBox(width: 8)` before item price.
   - Line 801: wrap timeline status `Text` in `Expanded` + `maxLines: 1, ellipsis` + `SizedBox(width: 8)`.
   - Line 871: wrap `_buildErrorState` in `Center(child: SingleChildScrollView(...))`.
   - Line 950 (`_CancelOrderDialog`): wrap `content` `Column` in `SingleChildScrollView`.
4. `khqr_payment_screen.dart`:
   - Wrap expired/failed/error states in `Center(child: SingleChildScrollView(...))`.
   - Line 680 (`_infoRow`): add `SizedBox(width: 12)` and wrap value in `Flexible(child: Text(..., textAlign: TextAlign.right))`.
   - **Invariant check:** Do NOT pass `duration` to `KhqrCardWidget` and do NOT change polling/cooldown timings.

**Step 4: Run tests to verify pass**

Run: `flutter test test/audit/lifecycle_and_overflow_audit_test.dart test/screens/checkout_screen_test.dart test/screens/orders_refunds_profile_screen_test.dart test/screens/khqr_payment_screen_test.dart`
Expected: PASS.

**Step 5: Commit**

```powershell
git add lib/screens/checkout/ lib/screens/orders/ lib/screens/payment/ test/audit/lifecycle_and_overflow_audit_test.dart
git commit -m "fix(checkout,orders,payment): prevent row and short-viewport overflows"
```

---

### Task 9: Fix Auth, Profile, Saved Addresses, `AppTextField`, `GlassFloatingNavBar`, and `SplashScreen` Overflows

**Files:**
- Modify: `lib/screens/auth/sign_in_screen.dart:183-211`
- Modify: `lib/screens/auth/sign_up_screen.dart:213-235`
- Modify: `lib/widgets/app_text_field.dart:39-48`
- Modify: `lib/screens/profile/widgets/profile_login_prompt.dart:11-101`
- Modify: `lib/screens/profile/widgets/profile_header.dart:111-170`
- Modify: `lib/screens/profile/saved_addresses_screen.dart:458-555`
- Modify: `lib/widgets/glass_nav_bar.dart:69-89, 146-148`
- Modify: `lib/screens/splash/splash_screen.dart:147-247`
- Test: `test/audit/lifecycle_and_overflow_audit_test.dart`

**Step 1: Add failing Auth, Profile, NavBar (`99+` badges @ `320px`), and Splash (`320×480`) overflow tests**

**Step 2: Run test to verify failure**

Run: `flutter test test/audit/lifecycle_and_overflow_audit_test.dart`
Expected: FAIL on narrow/1.3x auth rows, `GlassFloatingNavBar` with `99+` badges, and short `SplashScreen`.

**Step 3: Apply fixes**

1. `sign_in_screen.dart`, `sign_up_screen.dart`, `profile_login_prompt.dart`: replace bottom `Row` with `Wrap(alignment: WrapAlignment.center, crossAxisAlignment: WrapCrossAlignment.center)`.
2. `app_text_field.dart`: wrap label `Text` in `Expanded` with `maxLines: 1, overflow: TextOverflow.ellipsis` and add `if (widget.rightAction != null) const SizedBox(width: 8)`.
3. `profile_login_prompt.dart`: wrap body in `Center(child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(32, 24, 32, 110), ...))`.
4. `profile_header.dart`: add `textAlign: TextAlign.center` on display name & email; wrap `_statItem` label in `FittedBox(fit: BoxFit.scaleDown, child: Text(label, maxLines: 1, ...))`.
5. `saved_addresses_screen.dart`: wrap guest/error/empty states in `Center(child: SingleChildScrollView(...))`.
6. `glass_nav_bar.dart`: wrap each `_navItem` return in `Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: Semantics(...)))`.
7. `splash_screen.dart`: wrap `FadeTransition` child in:
   ```dart
   LayoutBuilder(
     builder: (context, constraints) => SingleChildScrollView(
       child: ConstrainedBox(
         constraints: BoxConstraints(minHeight: constraints.maxHeight),
         child: IntrinsicHeight(
           child: Column(...),
         ),
       ),
     ),
   )
   ```

**Step 4: Run tests to verify pass**

Run: `flutter test test/audit/lifecycle_and_overflow_audit_test.dart test/screens/auth_screens_test.dart test/screens/saved_addresses_screen_test.dart test/screens/orders_refunds_profile_screen_test.dart test/splash_screen_test.dart`
Expected: PASS.

**Step 5: Commit**

```powershell
git add lib/screens/auth/ lib/screens/profile/ lib/screens/splash/ lib/widgets/app_text_field.dart lib/widgets/glass_nav_bar.dart test/audit/lifecycle_and_overflow_audit_test.dart
git commit -m "fix(auth,profile,nav,splash): prevent narrow, badge, and short-viewport overflows"
```

---

### Task 10: Full Regression Verification

**Step 1: Run static analysis**

Run:
```powershell
flutter analyze
```
Expected: `No issues found!`

**Step 2: Run entire test suite**

Run:
```powershell
flutter test
```
Expected: All existing 197+ tests and the full new `test/audit/lifecycle_and_overflow_audit_test.dart` matrix PASS with 0 errors and 0 warnings.

---

## 4. Constraints & Pitfalls to Watch

1. **Unbounded height in `AppWireframe.productCard`:** `test/wireframe_and_checkout_test.dart:74` renders `AppWireframe.productCard(width: 140)` inside an unbounded `SingleChildScrollView`. The `LayoutBuilder` **must** check `constraints.hasBoundedHeight` before wrapping the image skeleton in `Expanded`, or Flutter will throw `RenderFlex children have non-zero flex but incoming height constraints are unbounded`.
2. **Post-frame callbacks in widget tests:** Existing tests (`wishlist_screen_test.dart`, `product_detail_screen_test.dart`, `shopping_bag_screen_test.dart`, `checkout_screen_test.dart`, `saved_addresses_screen_test.dart`) use `pumpAndSettle()`, so `addPostFrameCallback` executes cleanly on the first settled frame.
3. **`SplashScreen` timing:** `test/splash_screen_test.dart` pumps `500ms`, then `2000ms`, then `pumpAndSettle()`. Deferring `_initServices()` with `addPostFrameCallback` runs at frame 1 (`0ms`) and preserves animation timing.
4. **Preserve visible text verbatim:** `test/screens/recommendations_ui_test.dart` taps `find.text('S').first` on `ProductDetailScreen` and `find.text('Cashmere Knit Sweater')` on `ShoppingBagScreen`.
5. **Keep all 5 tabs visible in `DepartmentTabBar`:** `test/widgets_test.dart` expects all 5 department tabs rendered and tappable — use `FittedBox(fit: BoxFit.scaleDown)` inside `Expanded`, not horizontal scrolling.
6. **Preserve KHQR invariants:** Never pass `duration` to `KhqrCardWidget`, never pass a mismatched `currency` to `initiateKhqr`, and keep poll/cooldown intervals `>= 3500ms`.
