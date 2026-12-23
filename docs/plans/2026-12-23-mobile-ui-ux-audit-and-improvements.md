# Mobile UI/UX Audit & Improvements Implementation Plan

> **For Claude:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Resolve all P0 broken shopper journeys, P1 conversion/navigation/merchandising friction, and P2 WCAG AA accessibility & mobile ergonomics defects in the MA Studio Flutter e-commerce app while preserving its luxury monochrome editorial brand identity.

**Architecture:** Phased, test-driven UX remediation across four tracks: (1) P0 journey & trust blockers (filter sheet route pop bug, wishlist footer nav-bar occlusion, silent wrong-variant fallback, sign-up return context wipe, KHQR cancel/exit guard, policy/copy contradictions), (2) P1 navigation, merchandising deep-links, PDP/Bag/Checkout/Orders conversion UX, (3) P2 WCAG AA contrast tokens, >=44px touch targets, Semantics, reduced-motion, keyboard autofill, and haptics, and (4) cached image pipeline + live render/golden Rule 0 re-audit.

**Tech Stack:** Flutter 3.x / Dart 3 (`ChangeNotifier` + `AppScope`), `google_fonts` (Playfair Display, Poppins, Inter), `khqr_sdk`, `cached_network_image` (Phase 4), `flutter_test`.

---

## 1. Executive UX/UI Verdict & Scorecard

**Verdict: Visually cohesive editorial foundation, NOT yet a good or production-ready mobile shopping UX.**

At first glance, the app projects a clean luxury monochrome gallery aesthetic (crisp `#FFFFFF` canvas, sharp `#000000` CTAs, `#864433` terracotta accent). Underneath, however, **6 P0 interaction/trust blockers break or corrupt core shopping journeys** and **systemic WCAG AA contrast + touch-target failures** affect nearly every screen.

| Dimension | Score | Rationale |
|---|---:|---|
| **Visual Aesthetic & Brand Direction** | **6.8 / 10** | Strong editorial monochrome + terracotta palette and clean photography framing, weakened by 3 competing font families, mixed corner radii/icon styles, raw backend enum labels, and a split brand identity (`MA STUDIO · NEW YORK · PARIS` vs `MA Atelier · +855 · Bakong KHQR`). |
| **Mobile Usability & Conversion Flow** | **4.4 / 10** | Critical P0 breaks in Wishlist (occluded CTA), Category Filter (self-popping route), Product Detail (silent wrong-variant add-to-bag), Sign-Up (wipes checkout/PDP context), KHQR Payment (`CANCEL` does not cancel the order), and direct shipping/return policy contradictions. |
| **Accessibility & Mobile Ergonomics (WCAG 2.2 / HIG / Material)** | **4.2 / 10** | Core text/error tokens fail WCAG AA (`#E74C3C` 3.82:1, `#959595` 3.00:1, `#9CA3AF` 2.54:1), active nav badge has 1.25:1 contrast, 10+ controls are 14–34px touch targets, icon-only bottom nav, only 2 `Semantics(` calls across `lib/`, 0 reduced-motion checks, 0 `HapticFeedback`, invisible white-on-grey loading spinner in `AppButton`, and missing keyboard `autofillHints`/`textInputAction`. |

### Audit Method Transparency (`design-ux` Rule 0)
- **Completed:** Full 23-screen static + controller + design-token audit, cross-checked by an **independent read-only UX Judge subagent** (fresh eyes — did not build the app), plus programmatic WCAG 2.1 luminance/contrast calculation and codebase ergonomics scan (`Semantics`, `disableAnimations`, `HapticFeedback`, hardcoded `Color(0x...)`).
- **Pending Live Gate:** Emulator/device rendering + golden screenshot re-scoring across `360px`, `390px`, `430px` viewports and `1.3x`–`1.6x` font scales is scheduled as **Task 15** (no UI fix should be declared complete without re-rendering and re-scoring).

### Primary Shopper Tasks Audited (`design-ux` Step 1)
1. First launch → Browse Home → Switch departments → Filter/Search Catalog → Inspect Product Detail → Select Color & Size → Add to Bag
2. Save items to Wishlist → Select variant → Add single/bulk items to Bag
3. Review Bag → Adjust quantity → Apply Promo → Checkout → Pay via Bakong KHQR → Track Order / Request Refund
4. Auth-gated Sign In / Sign Up → Manage Profile & Saved Addresses

### Genuine Strengths Worth Preserving
1. **Editorial monochrome + terracotta visual system** (`lib/helpers/app_colors.dart`, `lib/helpers/app_dimensions.dart`): `#FFFFFF` gallery canvas, `#F9FAFB`/`#F5F5F5` tonal surfaces, sharp `#000000` CTAs, and `#864433` terracotta accent (`7.27:1` contrast with white) immediately read as elevated minimalist fashion.
2. **Production-grade controller safeguards**: Checkout idempotency keys with conflict recovery (`checkout_controller.dart`), race-safe monotonic catalog request tokens (`catalog_controller.dart`), server-verified KHQR CRC/amount/currency validation + cooldown + KHR conversion (`khqr_payment_controller.dart`, `khqr_payment_screen.dart`), and optimistic cart/wishlist updates with clean rollback.
3. **Strong commerce architecture**: Personalized `FOR YOU` / `STYLE WITH` / `COMPLETE YOUR LOOK` feeds with impression/click tracking, verified-purchaser reviews with star-distribution histograms (`product_reviews_section.dart`), free-shipping progress bar (`bag_order_summary.dart`), selective Bag/Wishlist checkboxes, and an integrated Refund Request lifecycle.
4. **Clean modular sub-widgets & skeleton wireframes**: Focused screen sub-widgets and subtle `AppWireframe` pulse skeletons make targeted UX improvements fast without rewriting the visual language.

---

## 2. `ui-ux-pro-max` Benchmark Assessment (8 Priority Categories)

Benchmarked against the `ui-ux-pro-max` database (`ui-reasoning.csv` Row 4 `E-commerce Luxury` & Row 62 `Luxury/Premium Brand`, `colors.csv` Row 4, `typography.csv` Row 1 `Classic Elegant: Playfair Display + Inter`, `ux-guidelines.csv`, and `stacks/flutter.csv`). *(Note: Python CLI was unavailable in this Windows shell; CSV datasets were inspected directly.)*

### 1. Accessibility (CRITICAL) — FAIL
Verified WCAG 2.1 contrast ratios:

| Token Pair | Ratio | WCAG AA (4.5:1 Normal) |
|---|---:|---|
| `textPrimary` `#000000` on `white` `#FFFFFF` | `21.00:1` | PASS |
| `textSecondary` `#6B7280` on `white` `#FFFFFF` | `4.83:1` | PASS |
| `textSecondary` `#6B7280` on `surfaceLight` `#F9FAFB` | `4.63:1` | PASS |
| `textSecondary` `#6B7280` on `surfaceSubtle` `#F5F5F5` | `4.43:1` | **FAIL AA** |
| `textMuted` `#959595` on `white` `#FFFFFF` | `3.00:1` | **FAIL AA** (Large only) |
| `textMuted` `#959595` on `surfaceLight` `#F9FAFB` | `2.87:1` | **FAIL ALL** |
| `placeholder` `#9CA3AF` on `white` `#FFFFFF` | `2.54:1` | **FAIL ALL** |
| `placeholder` `#9CA3AF` on `surfaceSubtle` `#F5F5F5` | `2.33:1` | **FAIL ALL** |
| `alertRed` `#E74C3C` on `white` `#FFFFFF` | `3.82:1` | **FAIL AA** (Large only) |
| `alertRed` `#E74C3C` on `tagBg` `#FDF2F0` | `3.48:1` | **FAIL AA** (Large only) |
| `white` `#FFFFFF` on `alertRed` `#E74C3C` | `3.82:1` | **FAIL AA** (Large only) |
| `saleRed` `#B43B2A` on `white` `#FFFFFF` | `5.83:1` | PASS |
| `terracotta`/`activeNav` `#864433` on `white` `#FFFFFF` | `7.27:1` | PASS |
| `saleRed` `#B43B2A` badge on `activeNav` `#864433` | `1.25:1` | **FAIL ALL** |

Proposed passing replacements: `textMuted` `#595959` (`7.00:1` on white, `6.42:1` on `#F5F5F5`), `placeholder` `#6B7280` (`4.83:1` on white), `alertRed` `#C62828` (`5.62:1` on white, `5.12:1` on `#FDF2F0`).

Additional critical a11y gaps:
- Only **2** `Semantics(` occurrences across all of `lib/`.
- **0** `disableAnimations` / `accessibleNavigation` checks.
- **0** `HapticFeedback` occurrences.
- `AppTextField` (`lib/widgets/app_text_field.dart`) omits `autofillHints`, `textInputAction`, and `onFieldSubmitted`.
- `AppButton(isLoading: true)` (`lib/widgets/app_button.dart:99-119`) passes `onPressed: null`, rendering a white `CircularProgressIndicator` on Material's light grey disabled surface.

### 2. Touch & Interaction (CRITICAL) — FAIL
Sub-44px touch targets found across core shopping screens:
- `WishlistItemCard` checkbox: `22×22px` (`lib/screens/wishlist/widgets/wishlist_item_card.dart:85-111`)
- `WishlistItemCard` remove `×`: `~24×24px` (`146-157`)
- `ProductColorSelector` swatches: `32×32px` (`lib/screens/product/widgets/product_color_selector.dart:44-65`)
- `ProductGalleryCarousel` favorite button: `34×34px` (`lib/screens/product/widgets/product_gallery_carousel.dart:100-142`)
- `ProductRecommendations` favorite button: `28×28px` (`lib/screens/product/widgets/product_recommendations.dart:146-170`)
- `ProductBottomBar` `−` / `+` buttons: `34px` wide (`lib/screens/product/widgets/product_bottom_bar.dart:106-156`)
- `CategoryScreen` view toggles: `32–34px` (`lib/screens/category/category_screen.dart:295-336`)
- `CatalogToolbar` `FILTER` pill: `~32px` tall (`lib/screens/catalog/widgets/catalog_toolbar.dart:48-71`)
- `SavedAddressesScreen` `SELECT` / `EDIT` / `DELETE` links: `~21px` tall (`lib/screens/profile/saved_addresses_screen.dart:421-444`)
- `BagPromoCodeInput` `REMOVE`: `~14px` tall (`lib/screens/bag/widgets/bag_promo_code_input.dart:122-135`)

Missing loading/double-tap guards on `ProductBottomBar` `ADD TO BAG` and `WishlistScreen` bulk `ADD (N) TO BAG`.

### 3. Performance (HIGH) — PARTIAL
- `AppImage` (`lib/widgets/app_image.dart:72-86`) uses bare `Image.network` without `cached_network_image` (`stacks/flutter.csv #51`), no fade-in transition, and replaces loading state with a grey icon box instead of a subtle shimmer skeleton.
- `SplashScreen` enforces a fixed `2200ms` animation wait (`lib/screens/splash/splash_screen.dart:35-60`) even when startup data is already ready.
- `EditProfileScreen` triggers `setState(() {})` and a fresh `NetworkImage` fetch on every keystroke in the Avatar URL field (`lib/screens/profile/edit_profile_screen.dart:210`).

### 4. Layout & Responsive (HIGH) — PARTIAL
- Multi-viewport overflow stress tests pass (PR #45), **BUT**:
  - `WishlistScreen` sticky bottom footer collides directly underneath `MainNavScreen`'s `extendBody: true` floating `GlassFloatingNavBar`.
  - `KhqrPaymentScreen:187`, `CheckoutScreen`, `PaymentSuccessScreen:51`, and `OrderDetailScreen` omit bottom `SafeArea` insets.
  - Fixed-height horizontal rails (`HomeHeroCarousel` `264px`, `ProductHorizontalList` `310px`, `CategoryHorizontalList` `106px`) risk clipping under high system text scaling.

### 5. Typography & Color (MEDIUM) — PARTIAL
- Aligns with `ui-ux-pro-max` Pairing #1 (`Playfair Display + Inter`) but introduces a 3rd font (`Poppins`) for headings.
- `AppTypography.bodySmall` defaults to `AppColors.textMuted` (`#959595`, fails AA) at `12px` (`lib/helpers/app_typography.dart:60-64`).
- Micro text (`8–10px`) appears across badges, subtitles, and metadata.
- 20+ hardcoded `Color(0x...)` literals exist outside `app_colors.dart` (e.g., `0xFF2E7D32`, `0xFF1F6F4A`, `0xFFE5A93C`, `0xFFD1D5DB`, `0xFFD32F2F`).

### 6. Animation (MEDIUM) — PARTIAL
- 200ms implicit animations (`AnimatedContainer`, `AnimatedSwitcher`) are well-paced (`ux-guidelines.csv #8`).
- `AppWireframe` pulse animation and `SplashScreen` do not check `MediaQuery.disableAnimationsOf(context)` (`ux-guidelines.csv #9, #99`).

### 7. Style Consistency (MEDIUM) — PARTIAL
- Mixed corner radii (`2, 3, 4, 6, 8, 12, 16, 20, 24, 999`) instead of strict `AppRadius` tokens.
- `EditProfileScreen` and `RefundRequestScreen` use raw Material `TextFormField` instead of `AppTextField`.
- `GlassFloatingNavBar` uses PNG icons (with typo `assets/icons/whishlist.png` for the Bag tab!) while the rest of the app uses Material outlined icons.

### 8. Data & Visuals (LOW) — PASS WITH NOTES
- Star-distribution histogram (`product_reviews_section.dart`) and free-shipping progress bar (`bag_order_summary.dart`) are well-matched, except individual review cards render `5.0 (0)` and the Order Detail timeline connector (`height: 28`) detaches on multi-line notes.

---

## 3. `design-ux` Scored Heuristic Table (Nielsen's 10 + Interaction Add-Ons)

| Heuristic | Status | Severity | Located Finding | Concrete Fix |
|---|---|---|---|---|
| **#1 Visibility of system status** | Violation | **Blocker** | `AppButton(isLoading: true)` white spinner invisible on grey disabled background (`lib/widgets/app_button.dart:99-119`); `ProductBottomBar` `ADD TO BAG` & `WishlistScreen` bulk add lack loading feedback; `StorefrontController.ensureDepartmentLoaded` lacks per-department loading state (flashes empty state); `ProductReviewsSection` renders `5.0 (0)` on every individual review (`lib/screens/product/widgets/product_reviews_section.dart:262-265`); `ProductGalleryCarousel` lacks `1 / N` counter; `HomeScreen` AppBar bag icon has no badge (`home_screen.dart:302-310`); `CatalogToolbar` shows no active filter count. | Style disabled loading button to retain brand colors; add `_isAddingToBag` / `_isBulkAdding` spinners; add `isLoadingDepartment(slug)` state; pass `reviewCount: null` on individual review cards; add gallery counter + bag badge + filter count badge. |
| **#2 Match between system & real world** | Violation | **Blocker** | Raw API enums & dev copy exposed (`order_detail_screen.dart:371` `status.apiValue`, `377` `paymentMethod`, `refund_request_screen.dart:289,456`, `checkout_screen.dart:424` `AUTHORITATIVE SUMMARY`, `user_profile_screen.dart:307` `All v1 orders`); `TrustBadges:20-36` & `ProductAccordionSection:41,127` promise free shipping & 14-day returns contradicting `PublicStoreSettings` (`\$2.50` under `\$100`, 7-day refund window); split brand (`MA STUDIO · NEW YORK · PARIS` vs `MA Atelier · +855`); `EditProfileScreen` asks users for a raw `https://` Avatar URL. | Map all enums to human labels; bind `TrustBadges` & `ProductAccordionSection` dynamically to `PublicStoreSettings`; unify brand name/region copy; replace dev jargon; collapse/label Avatar URL cleanly until image upload exists. |
| **#3 User control & freedom** | Violation | **Blocker** | `FilterBottomSheet:268-281` invokes `onApplyWithSort` before `Navigator.pop`, so `CategoryScreen:106-127` pushes `ProductListScreen` and immediately pops it; `KhqrPaymentScreen:110-117,366-373` `"CANCEL & RETURN TO STORE"` only stops polling (order stays `PAYMENT_PENDING`) and back exits without confirmation; `SignUpScreen:74-78` calls `pushAndRemoveUntil` destroying PDP/Checkout auth-gate return stack; `WishlistItemCard:60-77` swipe-to-delete has no Undo/confirm; `RateProductBottomSheet:322-333` deletes review on 1 tap without confirmation. | Pop `FilterBottomSheet` *before* invoking navigation callback; separate `"Pay Later"` vs `"Cancel Order"` + add `PopScope` guard on KHQR; add `returnOnSuccess` to `SignUpScreen`; add Undo/confirm for wishlist remove & review delete. |
| **#4 Consistency & standards** | Violation | **Major** | All 4 non-Home root tabs show `<` AppBar back chevrons (`category_screen.dart:152`, `wishlist_screen.dart:288`, `user_profile_screen.dart:411`, `shopping_bag_screen.dart:224`); `GlassFloatingNavBar:23-29` places `Account` before `Bag` and loads `assets/icons/whishlist.png` for Bag; `ProfileHeader` `WISHLIST` stat is a dead tap (`user_profile_screen.dart:442-450`); `BagItemCard` isn't tappable; Wishlist `"MOVE TO BAG"` leaves item in wishlist; `Invoices & Receipts` only filters `OrderStatus.paid` (`user_profile_screen.dart:466`). | Hide back chevrons when embedded in `MainNavScreen`; fix Bag icon asset and nav order; wire `onWishlistTap`; make bag items open PDP; rename Wishlist `"MOVE TO BAG"` → `"ADD TO BAG"`; include all paid/fulfilled statuses in Receipts. |
| **#5 Error prevention** | Violation | **Blocker** | `Product.findVariant` (`lib/models/product.dart:127-142`) silently substitutes a different color/size variant when the exact combo is missing while SnackBar confirms the user's requested combo (`product_detail_screen.dart:461`); `SignUpScreen:23` pre-checks Terms without clickable links and hides password rules; `SignInScreen:60-86` `"Forgot?"` sends reset immediately or throws red SnackBar; `ProductListScreen` chip/filter sheet desync wipes active subcategory; `BagOrderSummary` doesn't block checkout on selected OOS items. | Add `findExactVariant` + `firstAvailableVariant`, fail safe with explicit unavailable state; uncheck Terms + link modal sheets + show password hints; convert `"Forgot?"` to guided dialog; sync `_selectedFilterCategory`; disable checkout if selected item is OOS. |
| **#6 Recognition over recall (Krug)** | Violation | **Major** | `GlassFloatingNavBar` hides labels completely (icon-only; `Tooltip` invisible on touch); `ProductSizeSelector` hides sizes & stock inside a `CupertinoPicker` modal; `CatalogEmptyState` says *"Try resetting filters"* without a button; `ProductColorSelector` white/ivory swatches lack border rings and OOS cues; `SplashScreen` tap-to-skip has no affordance. | Add `10px` visible labels to `GlassFloatingNavBar`; switch PDP sizes to 1-tap inline chips with OOS strikethrough; add `RESET FILTERS` button to `CatalogEmptyState`; add border ring to light color swatches. |
| **#7 Flexibility & efficiency (Fitts)** | Violation | **Major** | `BagItemCard:210-255` forces `CupertinoPicker` modal for ±1 quantity; `ShoppingBagScreen:387-401` buries `PROCEED TO CHECKOUT` below all items + promo; Home search doesn't auto-focus Catalog search input; Home & Catalog lack pull-to-refresh; Order Detail lacks `"Write a Review"` & tappable items; KHQR lacks `"Regenerate QR"` on expired state and `"Save QR Image"`. | Add inline `− N +` stepper in `BagItemCard`; pin sticky checkout bar in Bag & sticky `PLACE ORDER` bar in Checkout; pass `autofocusSearch: true` from Home search; add `RefreshIndicator` to Home & Catalog; add Order Detail item links & review shortcut; add expired `"REGENERATE QR"`. |
| **#8 Aesthetic & minimalist design** | Partial | **Minor/Major** | Strong gallery look, diluted by duplicate Home CTAs (`VIEW ALL >` + full-width `Shop Now` button), 10 warehouse order-status filter pills, redundant AppBar Bag/Wishlist icons duplicating bottom nav, hardcoded `DepartmentCategoryGrid` ignoring active gender, `CategoryScreen:282` `'3 CURATED PILLARS'`, `.take(3)`, and fabricated `'40+ ITEMS'` / `'35+ Items'` counts. | Remove duplicate `Shop Now` button; consolidate order filters to 5 shopper groups; pass active gender/live category data into `DepartmentCategoryGrid`; render true category/item counts dynamically without `.take(3)`. |
| **#9 Recognize, diagnose & recover from errors** | Violation | **Major** | `CatalogEmptyState` has zero action button; `CheckoutScreen:144-152,424-453` keeps stale preview total on invalid promo and buries error banner below Order Notes & Order Items; `CartController:124-138` silently clears `_appliedPromo` on quantity change; `KhqrPaymentScreen:446-482` expired state offers no retry/regenerate. | Wire `CatalogEmptyState` → `resetFilters()`; show promo feedback inline under the promo field and clear invalid promo state; surface amber re-validation notice in `CartController`; add `"REGENERATE QR"` on KHQR expired state. |
| **#10 Help & documentation** | Violation | **Minor** | `SizeGuideSheet:113-129` only shows Men's S–XXL in inches; `ProductAccordionSection:98` hardcodes `"Model is 188cm / 6'2\" and wears size Medium."` on all SKUs regardless of women's/kids'/accessories. | Conditionalize model-fit copy to only render when product metadata provides it; add `XS` and cm toggle / unisex disclaimer note in `SizeGuideSheet`. |
| **Interaction Add-Ons (Fitts / Overlap / Idempotency)** | Violation | **Blocker** | `WishlistScreen:559-609` sticky footer sits directly behind `MainNavScreen`'s `extendBody: true` `GlassFloatingNavBar`; checkout idempotency is **PASS** (`CheckoutController` key reuse/reset), but `ProductBottomBar` & `WishlistScreen` bulk add lack in-flight button disabling/spinners. | Reserve bottom clearance matching `GlassFloatingNavBar` height + `SafeArea` (or avoid `extendBody: true` on screens with sticky bottom bars); add client-side loading lock on all Add-to-Bag actions. |

---

## 4. Phased Bite-Sized Implementation Plan

### Phase 1 — P0 Blockers (Tasks 1–6)

---

### Task 1: Fix `FilterBottomSheet` Pop-Before-Callback Bug

**Files:**
- Modify: `lib/screens/catalog/filter_bottom_sheet.dart:263-282`
- Modify: `lib/screens/category/category_screen.dart:102-130`
- Test: `test/screens/category_filter_navigation_test.dart`

**Step 1: Write the failing test**

```dart
// test/screens/category_filter_navigation_test.dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ecormmerce_ma/screens/catalog/filter_bottom_sheet.dart';

void main() {
  testWidgets('FilterBottomSheet pops itself before invoking apply callback that pushes a route', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () {
                showModalBottomSheet(
                  context: context,
                  builder: (_) => FilterBottomSheet(
                    initialPrice: const RangeValues(0, 600),
                    onApplyWithSort: (_, _, _, _) {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const Scaffold(body: Text('CATALOG_DESTINATION')),
                        ),
                      );
                    },
                  ),
                );
              },
              child: const Text('OPEN FILTER'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('OPEN FILTER'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('APPLY FILTERS'));
    await tester.pumpAndSettle();

    expect(find.text('CATALOG_DESTINATION'), findsOneWidget);
    expect(find.text('FILTER & SORT'), findsNothing);
  });
}
```

**Step 2: Run test to verify it fails**

Run: `flutter test test/screens/category_filter_navigation_test.dart`
Expected: FAIL — `CATALOG_DESTINATION` is popped immediately and `FILTER & SORT` remains visible.

**Step 3: Write minimal implementation**

In `lib/screens/catalog/filter_bottom_sheet.dart`, pop the sheet *first*, then invoke callbacks using the captured values:

```dart
onPressed: () {
  final range = _currentRange;
  final category = _selectedCategory;
  final size = _selectedSize;
  final sort = _selectedSort;
  final onApplyWithSort = widget.onApplyWithSort;
  final onApply = widget.onApply;
  Navigator.pop(context);
  onApplyWithSort?.call(range, category, size, sort);
  onApply?.call(range, category, size);
},
```

**Step 4: Run test to verify it passes**

Run: `flutter test test/screens/category_filter_navigation_test.dart`
Expected: PASS.

**Step 5: Commit**

```bash
git add lib/screens/catalog/filter_bottom_sheet.dart test/screens/category_filter_navigation_test.dart
git commit -m "fix(catalog): pop filter sheet before invoking apply callback"
```

---

### Task 2: Fix `WishlistScreen` Occluded Sticky Footer, Bulk-Add Loading Lock, Label & Undo

**Files:**
- Modify: `lib/screens/wishlist/wishlist_screen.dart` (lines 209–271, 559–609)
- Modify: `lib/screens/wishlist/widgets/wishlist_item_card.dart` (lines 60–77, 325–345)
- Modify: `lib/screens/main_nav_screen.dart` (pass `bottomNavClearance: 88` or `isEmbeddedInNav: true`)
- Test: `test/screens/wishlist_ux_test.dart`

**Step 1: Write the failing test**

```dart
// test/screens/wishlist_ux_test.dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
// Verify WishlistScreen renders sticky footer above bottomNavClearance
// Verify button reads 'ADD TO BAG' (not 'MOVE TO BAG')
// Verify bulk add disables button while async callback is pending
// Verify swipe remove triggers Undo SnackBar before permanent removal
```

**Step 2: Run test to verify it fails**

Run: `flutter test test/screens/wishlist_ux_test.dart`
Expected: FAIL — footer overlaps bottom 88px, label reads `'MOVE TO BAG'`, no loading lock or Undo.

**Step 3: Write minimal implementation**

- Add `final bool isEmbeddedInNav;` (default `false`) to `WishlistScreen`.
- When `isEmbeddedInNav == true`, add `bottom: MediaQuery.paddingOf(context).bottom + 88` padding below the sticky footer (and `SnackBarBehavior.floating` with bottom margin `96`) so `ADD (N) TO BAG` / `GO TO BAG` sits cleanly above `GlassFloatingNavBar` and receives taps without occlusion.
- Add `bool _isBulkAdding = false;` guard in `_WishlistScreenState`: disable `ADD (N) TO BAG` with `isLoading: _isBulkAdding` during `_addSelectedToBag`.
- In `WishlistItemCard`, rename `'MOVE TO BAG'` → `'ADD TO BAG'` (since the item remains in Wishlist) and pass a confirmation/Undo callback on swipe remove (optimistically hide item, call `wishlist.removeProduct` only if Undo isn't tapped within 4s, or re-add via `toggleFavorite`).

**Step 4: Run test to verify it passes**

Run: `flutter test test/screens/wishlist_ux_test.dart`
Expected: PASS.

**Step 5: Commit**

```bash
git add lib/screens/main_nav_screen.dart lib/screens/wishlist/wishlist_screen.dart lib/screens/wishlist/widgets/wishlist_item_card.dart test/screens/wishlist_ux_test.dart
git commit -m "fix(wishlist): clear floating nav bar, guard bulk add, and rename add CTA"
```

---

### Task 3: Eliminate Silent Wrong-Variant Fallback & Add `ADD TO BAG` Loading State

**Files:**
- Modify: `lib/models/product.dart:127-143`
- Modify: `lib/screens/product/product_detail_screen.dart:66-75, 165-177, 387-481, 513-520`
- Modify: `lib/screens/product/widgets/product_bottom_bar.dart:8-30, 159-174`
- Test: `test/screens/product_detail_variant_ux_test.dart`

**Step 1: Write the failing test**

```dart
// test/screens/product_detail_variant_ux_test.dart
// 1. Product with only (Black, M) and (Ivory, L):
//    findExactVariant(colorName: 'Ivory', size: 'M') returns null (never Black, M!).
// 2. firstAvailableVariant skips stockQuantity == 0 variants and picks the first in-stock combo.
// 3. ProductDetailScreen shows unavailable state when selected combo doesn't exist
//    and shows spinner/disables ProductBottomBar while addItem Future is in flight.
```

**Step 2: Run test to verify it fails**

Run: `flutter test test/screens/product_detail_variant_ux_test.dart`
Expected: FAIL — `findExactVariant` not defined; `findVariant` silently returns `variants.first` / size-only match.

**Step 3: Write minimal implementation**

- In `lib/models/product.dart`, add:

```dart
ProductVariant? findExactVariant({
  required String colorName,
  required String size,
}) {
  if (variants.isEmpty) return null;
  final targetColor = colorName.trim().toLowerCase();
  final targetSize = size.trim().toLowerCase();
  for (final v in variants) {
    final colorOk = targetColor.isEmpty || v.colorName.toLowerCase() == targetColor;
    final sizeOk = targetSize.isEmpty || v.size.toLowerCase() == targetSize;
    if (colorOk && sizeOk) return v;
  }
  return null;
}

ProductVariant? get firstAvailableVariant {
  for (final v in variants) {
    if (v.inStock) return v;
  }
  return variants.isNotEmpty ? variants.first : null;
}
```

- Keep `findVariant` delegating to `findExactVariant` (breaking the dangerous fallback silently returning wrong SKU!).
- In `ProductDetailScreen`: initialize `_selectedColor` and `_selectedSize` from `_product.firstAvailableVariant` when variants are present. Track `bool _isLoadingDetail = false;` and `bool _isAddingToBag = false;`.
- Pass `isLoading: _isAddingToBag || _isLoadingDetail` and `isUnavailable: _product.hasVariants && selectedVariant == null` to `ProductBottomBar`, disabling `ADD TO BAG` with label `'UNAVAILABLE'` (when combo doesn't exist) or `'OUT OF STOCK'` (when `stockQuantity <= 0`).

**Step 4: Run test to verify it passes**

Run: `flutter test test/screens/product_detail_variant_ux_test.dart`
Expected: PASS.

**Step 5: Commit**

```bash
git add lib/models/product.dart lib/screens/product/product_detail_screen.dart lib/screens/product/widgets/product_bottom_bar.dart test/screens/product_detail_variant_ux_test.dart
git commit -m "fix(product): prevent silent wrong-variant add and add loading state"
```

---

### Task 4: Fix Auth-Gate Sign-Up Context Wipe, Terms Consent & Password Reset Dialog

**Files:**
- Modify: `lib/screens/auth/sign_in_screen.dart:60-86, 196-205`
- Modify: `lib/screens/auth/sign_up_screen.dart:10-25, 65-80, 160-200`
- Test: `test/screens/auth_flow_ux_test.dart`

**Step 1: Write the failing test**

```dart
// test/screens/auth_flow_ux_test.dart
// 1. Pushing SignInScreen(returnOnSuccess: true) -> tapping 'Sign Up' -> completing SignUp
//    pops back to caller with `true` instead of wiping stack to MainNavScreen.
// 2. SignUpScreen starts with Terms checkbox unchecked (_agreeTerms == false).
// 3. SignUpScreen displays inline password rule helper text before submit.
// 4. Tapping 'Forgot?' on SignInScreen opens a reset confirmation dialog with email field.
```

**Step 2: Run test to verify it fails**

Run: `flutter test test/screens/auth_flow_ux_test.dart`
Expected: FAIL — `SignUpScreen` lacks `returnOnSuccess`, Terms starts `true`, `Forgot?` shows error SnackBar immediately.

**Step 3: Write minimal implementation**

- Add `final bool returnOnSuccess;` (default `false`) to `SignUpScreen`.
- In `SignInScreen`: pass `returnOnSuccess: widget.returnOnSuccess` to `SignUpScreen`, and if `SignUpScreen` returns `true` while `widget.returnOnSuccess` is `true`, pop `SignInScreen` with `true`.
- In `SignUpScreen`: initialize `bool _agreeTerms = false;`, add clickable `TextSpan`s opening Terms & Privacy modal sheets, and add helper text `'At least 8 characters, no spaces'`.
- In `SignInScreen._handleForgotPassword`: open an `AlertDialog` pre-filled with `_emailController.text` and inline email validation before calling `auth.resetPassword(...)`.

**Step 4: Run test to verify it passes**

Run: `flutter test test/screens/auth_flow_ux_test.dart`
Expected: PASS.

**Step 5: Commit**

```bash
git add lib/screens/auth/sign_in_screen.dart lib/screens/auth/sign_up_screen.dart test/screens/auth_flow_ux_test.dart
git commit -m "fix(auth): preserve return flow on sign-up, fix terms consent, add reset dialog"
```

---

### Task 5: Fix `KhqrPaymentScreen` Cancel Semantics, Exit Guard, Expired Retry & Bottom `SafeArea`

**Files:**
- Modify: `lib/screens/payment/khqr_payment_screen.dart:110-118, 187, 366-373, 446-482`
- Modify: `lib/screens/checkout/checkout_screen.dart` (wrap body bottom with `SafeArea(top: false)`)
- Modify: `lib/screens/payment/payment_success_screen.dart:51` (add `SafeArea(top: false)`)
- Modify: `lib/screens/orders/order_detail_screen.dart` (add `SafeArea(top: false)`)
- Test: `test/screens/khqr_payment_ux_test.dart`

**Step 1: Write the failing test**

```dart
// test/screens/khqr_payment_ux_test.dart
// 1. Active KHQR screen shows 'PAY LATER & RETURN TO STORE' (not misleading 'CANCEL & RETURN TO STORE').
// 2. Pressing back while payment is pending prompts confirmation dialog ('Leave Payment?').
// 3. Expired KHQR state displays a 'REGENERATE QR' button alongside 'CHECK STATUS'.
// 4. Bottom content is wrapped in SafeArea(top: false).
```

**Step 2: Run test to verify it fails**

Run: `flutter test test/screens/khqr_payment_ux_test.dart`
Expected: FAIL — button still reads `'CANCEL & RETURN TO STORE'`, no exit confirmation, expired state lacks `'REGENERATE QR'`.

**Step 3: Write minimal implementation**

- Wrap `KhqrPaymentScreen`'s `Scaffold` in `PopScope(canPop: false, onPopInvokedWithResult: ...)` that shows a confirmation dialog when payment is active/pending explaining the order stays reserved and can be paid from Order History.
- Rename `'CANCEL & RETURN TO STORE'` → `'PAY LATER & RETURN TO STORE'`.
- Add a secondary `AppButton.outlined(text: 'CANCEL ORDER', ...)` wired to order cancellation with confirm dialog when cancellation is supported, or clearly link to Order Details.
- In `_buildExpiredState`: add `AppButton(text: 'REGENERATE QR', onPressed: () => controller.initiate(orderId: widget.order.orderId))` and move `CHECK STATUS` to outlined.
- Wrap scroll bodies in `SafeArea(top: false, child: ...)` on `KhqrPaymentScreen`, `CheckoutScreen`, `PaymentSuccessScreen`, and `OrderDetailScreen`.

**Step 4: Run test to verify it passes**

Run: `flutter test test/screens/khqr_payment_ux_test.dart`
Expected: PASS.

**Step 5: Commit**

```bash
git add lib/screens/payment/khqr_payment_screen.dart lib/screens/payment/payment_success_screen.dart lib/screens/checkout/checkout_screen.dart lib/screens/orders/order_detail_screen.dart test/screens/khqr_payment_ux_test.dart
git commit -m "fix(payment): clarify KHQR exit semantics, add expired QR retry, and safe areas"
```

---

### Task 6: Synchronize Shipping/Refund/Brand Copy & Strip Raw API Enums

**Files:**
- Modify: `lib/widgets/trust_badges.dart`
- Modify: `lib/screens/product/widgets/product_accordion_section.dart:41, 98, 127`
- Modify: `lib/screens/splash/splash_screen.dart:185, 248`
- Modify: `lib/screens/orders/order_detail_screen.dart:371, 377`
- Modify: `lib/screens/refunds/refund_request_screen.dart:289, 456`
- Modify: `lib/screens/profile/user_profile_screen.dart:307`
- Modify: `lib/screens/checkout/checkout_screen.dart:424`
- Test: `test/audit/copy_and_policy_consistency_test.dart`

**Step 1: Write the failing test**

```dart
// test/audit/copy_and_policy_consistency_test.dart
// Assert zero raw strings appear in shopper UI:
// - 'AUTHORITATIVE SUMMARY'
// - 'All v1 orders'
// - 'READY_FOR_PICKUP'
// - 'PAYMENT_PENDING'
// - '14-day' (when PublicStoreSettings.refundWindowDays == 7)
// - 'Complimentary on all orders' (when freeShippingThreshold == 100)
```

**Step 2: Run test to verify it fails**

Run: `flutter test test/audit/copy_and_policy_consistency_test.dart`
Expected: FAIL — all six forbidden strings currently present.

**Step 3: Write minimal implementation**

- `TrustBadges`: read `AppScope.maybeOf(context)?.storefrontController.settings` to render `'FREE OVER \$${settings.freeShippingThreshold.round()}'` and `'${settings.refundWindowDays}-DAY RETURNS'` (removing false `"Complimentary on all orders"` and `"14-day"` promises).
- `ProductAccordionSection`: render dynamic shipping/refund lines from `PublicStoreSettings`; remove hardcoded `"Model is 188cm / 6'2\" and wears size Medium."` unless provided by product metadata.
- `CheckoutScreen`: rename `'AUTHORITATIVE SUMMARY'` → `'ORDER SUMMARY'`.
- `OrderDetailScreen`: show `detail.status.label` instead of `detail.status.apiValue`; map `BAKONG_KHQR` → `'Bakong KHQR'`.
- `RefundRequestScreen`: show `refund.status.label` instead of `refund.status.apiValue`; replace enum list with `'paid, processing, ready for pickup, or delivered orders'`.
- `UserProfileScreen`: change `'All v1 orders'` → `'All orders'`.
- `SplashScreen`: align tagline/city copy to store settings (e.g., `settings.storeName.toUpperCase()` / `'CURATED FASHION & LIFESTYLE'`, removing conflicting `'NEW YORK • PARIS'`).

**Step 4: Run test to verify it passes**

Run: `flutter test test/audit/copy_and_policy_consistency_test.dart`
Expected: PASS.

**Step 5: Commit**

```bash
git add lib/widgets/trust_badges.dart lib/screens/product/widgets/product_accordion_section.dart lib/screens/splash/splash_screen.dart lib/screens/orders/order_detail_screen.dart lib/screens/refunds/refund_request_screen.dart lib/screens/profile/user_profile_screen.dart lib/screens/checkout/checkout_screen.dart test/audit/copy_and_policy_consistency_test.dart
git commit -m "fix(copy): sync shipping/refund policy to settings and remove dev jargon"
```

---

### Phase 2 — P1 Major Usability, Navigation & Conversion Fixes (Tasks 7–12)

---

### Task 7: Navigation Bar Labels, Active Badge Contrast, Root-Tab AppBars & Profile Wishlist Link

**Files:**
- Modify: `lib/widgets/glass_nav_bar.dart:23-29, 47, 118-168`
- Modify: `lib/screens/main_nav_screen.dart`
- Modify: `lib/screens/home/home_screen.dart:302-310`
- Modify: `lib/screens/category/category_screen.dart:149-158`
- Modify: `lib/screens/wishlist/wishlist_screen.dart:285-296`
- Modify: `lib/screens/bag/shopping_bag_screen.dart:221-232`
- Modify: `lib/screens/profile/user_profile_screen.dart:408-417, 442-450`
- Test: `test/widgets/glass_nav_bar_ux_test.dart`

**Step 1: Write the failing test**

Verify:
- `GlassFloatingNavBar` renders visible text labels (`Home`, `Category`, `Wishlist`, `Bag`, `Account`) and uses `Icons.shopping_bag_outlined` instead of `assets/icons/whishlist.png`.
- Active tab badge uses high-contrast `AppColors.white` background with `AppColors.black` text (`21:1` contrast, replacing `1.25:1` `saleRed`-on-`activeNav`).
- Root tabs in `MainNavScreen` omit the leading `<` back chevron (`automaticallyImplyLeading: false`).
- `HomeScreen` AppBar bag icon shows item count badge when logged in with items.
- Tapping `WISHLIST` stat in `ProfileHeader` switches to/opens Wishlist.

**Step 2: Run test to verify it fails**

Run: `flutter test test/widgets/glass_nav_bar_ux_test.dart`
Expected: FAIL.

**Step 3: Write minimal implementation**

- Refactor `GlassFloatingNavBar`: height `68`, clean Material outlined/filled icons + `10px` visible labels (using `Flexible` + `maxLines: 1`), high-contrast white badge pill on active tab, consistent tab order (`Home`, `Category`, `Wishlist`, `Bag`, `Account`). Note: keep `onNavigateTab` indices synchronized in `MainNavScreen` & `HomeScreen`!
- Add `bool showBackButton;` (default `true`, pass `false` from `MainNavScreen`) to `CategoryScreen`, `WishlistScreen`, `ShoppingBagScreen`, and `UserProfileScreen`.
- Add `Badge` to `HomeScreen` AppBar bag icon.
- Pass `onWishlistTap` to `ProfileHeader` in `UserProfileScreen` (navigating to tab or pushing `WishlistScreen`).
- Replace `Bag -> Wishlist -> Bag` push loop with `popUntil` / tab callback where embedded.

**Step 4: Run test to verify it passes**

Run: `flutter test test/widgets/glass_nav_bar_ux_test.dart`
Expected: PASS.

**Step 5: Commit**

```bash
git add lib/widgets/glass_nav_bar.dart lib/screens/main_nav_screen.dart lib/screens/home/home_screen.dart lib/screens/category/category_screen.dart lib/screens/wishlist/wishlist_screen.dart lib/screens/bag/shopping_bag_screen.dart lib/screens/profile/user_profile_screen.dart test/widgets/glass_nav_bar_ux_test.dart
git commit -m "feat(nav): add nav labels, fix active badge contrast, clean root app bars"
```

---

### Task 8: Fix Home & Category Merchandising Links, Loading Flash & Pull-to-Refresh

**Files:**
- Modify: `lib/controllers/storefront_controller.dart` (add per-department loading set `_loadingDeptIds` + `isLoadingDepartment(String slug)`)
- Modify: `lib/screens/home/home_screen.dart` (pass `isNew`, `isFeatured`, `autofocusSearch`, wrap in `RefreshIndicator`, remove duplicate `Shop Now` button, filter `DepartmentCategoryGrid` by `_selectedGender`)
- Modify: `lib/screens/category/category_screen.dart` (replace hardcoded `'3 CURATED PILLARS'` with live count)
- Modify: `lib/screens/category/widgets/category_pillars_grid.dart` (remove `.take(3)` truncation & fabricated `'35+ Items'`)
- Modify: `lib/screens/category/widgets/category_pillar_card.dart` (hide item count when `itemCount <= 0` instead of `'40+ ITEMS'`)
- Test: `test/screens/home_and_category_ux_test.dart`

**Step 1: Write the failing test**

Verify:
- Switching department before fetch resolves shows skeleton wireframe (`isLoadingDepartment == true`), NOT `"No products available"`.
- `CategoryScreen` displays `'${categories.length} CURATED PILLARS'` (not hardcoded `'3'`).
- `CategoryPillarCard` / `CategoryPillarsGrid` do not render `'40+ ITEMS'` or `'35+ Items'` when `category.itemCount == 0`, and grid renders all categories (not `.take(3)`).
- `HomeScreen` wraps body in `RefreshIndicator` and does not duplicate `'Shop Now'` underneath `'VIEW ALL'`.

**Step 2: Run test to verify it fails**

Run: `flutter test test/screens/home_and_category_ux_test.dart`
Expected: FAIL.

**Step 3: Write minimal implementation**

- Add `final Set<String> _loadingDeptIds = {};` and `bool isLoadingDepartment(String rawSlug)` in `StorefrontController`; notify before & after `ensureDepartmentLoaded`.
- In `HomeScreen`: wrap `SingleChildScrollView` in `RefreshIndicator(onRefresh: () => storefront.bootstrap(force: true))`, wire `isNew: true` for `NEW IN` CTAs, wire `StoreBanner.linkType`/`linkTarget` when present, remove the redundant full-width `'Shop Now'` button beneath `ProductHorizontalList`, and pass `autofocusSearch: true` when tapping the AppBar search icon.
- Map `CategoryHorizontalList` taps to matching live backend subcategory IDs instead of hardcoded English slugs.
- Remove hardcoded `.take(3)` and fabricated `'40+'`/`'35+'` counts in Category widgets.

**Step 4: Run test to verify it passes**

Run: `flutter test test/screens/home_and_category_ux_test.dart`
Expected: PASS.

**Step 5: Commit**

```bash
git add lib/controllers/storefront_controller.dart lib/screens/home/home_screen.dart lib/screens/category/category_screen.dart lib/screens/category/widgets/category_pillars_grid.dart lib/screens/category/widgets/category_pillar_card.dart test/screens/home_and_category_ux_test.dart
git commit -m "fix(discovery): add dept loading state, accurate counts, and home pull-to-refresh"
```

---

### Task 9: Fix Catalog Search Autofocus, Filter Sync, Active Badges & Empty-State Reset

**Files:**
- Modify: `lib/screens/catalog/product_list_screen.dart`
- Modify: `lib/screens/catalog/widgets/catalog_toolbar.dart`
- Modify: `lib/screens/catalog/widgets/catalog_empty_state.dart`
- Modify: `lib/screens/catalog/filter_bottom_sheet.dart` (expand max price range to `2000`)
- Test: `test/screens/catalog_filter_ux_test.dart`

**Step 1: Write the failing test**

Verify:
- `ProductListScreen(autofocusSearch: true)` focuses the search `TextField`.
- Selecting a subcategory chip syncs `_selectedFilterCategory` so opening & applying `FilterBottomSheet` preserves the subcategory.
- `CatalogToolbar(activeFilterCount: 2)` displays `'FILTER (2)'`.
- `CatalogEmptyState(onResetFilters: ...)` renders a tappable `'RESET FILTERS'` button that invokes the callback.

**Step 2: Run test to verify it fails**

Run: `flutter test test/screens/catalog_filter_ux_test.dart`
Expected: FAIL.

**Step 3: Write minimal implementation**

- Add `final bool autofocusSearch;` to `ProductListScreen` and wire to `TextField(autofocus: widget.autofocusSearch)`.
- Sync `_selectedFilterCategory = sub.id == 'all' ? 'All' : sub.name;` whenever a subcategory chip is tapped.
- Compute `activeFilterCount` (non-default price, size, subcategory, sort) and pass to `CatalogToolbar`; add removable active-filter `Chip` row underneath toolbar.
- Raise `FilterBottomSheet` default slider `max` from `600` to `2000` (with `'\$2000+'` label).
- Add `final VoidCallback? onResetFilters;` + `AppButton.outlined(text: 'RESET FILTERS', ...)` to `CatalogEmptyState`, and wrap catalog lists in `RefreshIndicator`.

**Step 4: Run test to verify it passes**

Run: `flutter test test/screens/catalog_filter_ux_test.dart`
Expected: PASS.

**Step 5: Commit**

```bash
git add lib/screens/catalog/product_list_screen.dart lib/screens/catalog/widgets/catalog_toolbar.dart lib/screens/catalog/widgets/catalog_empty_state.dart lib/screens/catalog/filter_bottom_sheet.dart test/screens/catalog_filter_ux_test.dart
git commit -m "feat(catalog): sync filters, add active badges, empty reset CTA, and refresh"
```

---

### Task 10: Upgrade Product Detail Conversion (Reviews Bug, Inline Sizes, Gallery Counter & Zoom, Swatches)

**Files:**
- Modify: `lib/screens/product/widgets/product_reviews_section.dart:262-265`
- Modify: `lib/screens/product/widgets/product_size_selector.dart`
- Modify: `lib/screens/product/widgets/product_gallery_carousel.dart`
- Modify: `lib/screens/product/widgets/product_color_selector.dart`
- Modify: `lib/screens/product/widgets/rate_product_bottom_sheet.dart:322-333`
- Modify: `lib/screens/product/product_detail_screen.dart:495`
- Test: `test/screens/product_detail_conversion_ux_test.dart`

**Step 1: Write the failing test**

Verify:
- Individual review card renders `'5.0'` without `'(0)'`.
- `ProductSizeSelector` renders direct 1-tap size chips (no modal needed) and visually marks out-of-stock sizes.
- `ProductGalleryCarousel` renders `'1 / N'` counter for multi-image galleries and a single floating favorite button.
- `RateProductBottomSheet` asks for confirmation before invoking `onDeleteReview`.

**Step 2: Run test to verify it fails**

Run: `flutter test test/screens/product_detail_conversion_ux_test.dart`
Expected: FAIL.

**Step 3: Write minimal implementation**

- In `product_reviews_section.dart:264`: remove `reviewCount: 0` (leave `null`) and render formatted `createdAt` date when available.
- Upgrade `ProductSizeSelector` to direct `Wrap` of `>= 44×44` tappable size chips showing strikethrough + muted style for out-of-stock sizes (keeping `Size Guide` link).
- Add `PageController`-tracked `'${index + 1} / ${images.length}'` pill + single favorite button on `ProductGalleryCarousel`, and tap-to-open full-screen `InteractiveViewer` lightbox.
- Add `1px` `AppColors.borderDark` ring around light color swatches in `ProductColorSelector` (so White/Ivory swatches don't vanish against `#FFFFFF`) plus `Semantics(label: c.name, selected: isSelected)`.
- Replace `bannerMen.gif` fallback at `product_detail_screen.dart:495` with empty string (uses `AppImage` placeholder).
- Add `AlertDialog` confirmation in `RateProductBottomSheet._deleteReview`.

**Step 4: Run test to verify it passes**

Run: `flutter test test/screens/product_detail_conversion_ux_test.dart`
Expected: PASS.

**Step 5: Commit**

```bash
git add lib/screens/product/widgets/product_reviews_section.dart lib/screens/product/widgets/product_size_selector.dart lib/screens/product/widgets/product_gallery_carousel.dart lib/screens/product/widgets/product_color_selector.dart lib/screens/product/widgets/rate_product_bottom_sheet.dart lib/screens/product/product_detail_screen.dart test/screens/product_detail_conversion_ux_test.dart
git commit -m "feat(product): fix review count, add inline size chips, gallery counter and zoom"
```

---

### Task 11: Streamline Shopping Bag & Checkout (Inline Stepper, Sticky CTAs, Promo Clarity)

**Files:**
- Modify: `lib/screens/bag/widgets/bag_item_card.dart:210-255`
- Modify: `lib/screens/bag/shopping_bag_screen.dart:340-405`
- Modify: `lib/controllers/cart_controller.dart:124-138`
- Modify: `lib/screens/checkout/checkout_screen.dart`
- Test: `test/screens/bag_and_checkout_ux_test.dart`

**Step 1: Write the failing test**

Verify:
- `BagItemCard` renders inline `−` and `+` buttons (`>= 44×44` tap zone) invoking `onQuantityChanged` directly without opening `QuantityPickerBottomSheet`.
- Tapping a bag item opens `ProductDetailScreen`.
- `ShoppingBagScreen` pins the checkout CTA in a sticky bottom bar (above `GlassFloatingNavBar` when embedded) and disables checkout if any selected item is unavailable/OOS.
- `CartController` populates an informative `promoFeedbackMessage` (`'Cart changed — please re-apply promo code'`) when auto-clearing a promo.
- `CheckoutScreen` pins `PLACE ORDER` in a sticky bottom bar and renders promo errors directly beneath the promo input.

**Step 2: Run test to verify it fails**

Run: `flutter test test/screens/bag_and_checkout_ux_test.dart`
Expected: FAIL.

**Step 3: Write minimal implementation**

- Replace `QTY: N` dropdown in `BagItemCard` with an inline `− N +` stepper respecting `item.availableStock`.
- Wire `onTap` on `BagItemCard` in `ShoppingBagScreen` to push `ProductDetailScreen`.
- Extract sticky bottom checkout bar in `ShoppingBagScreen` with `hasUnavailableSelectedItem` guard + clear message.
- Update `CartController._applyServerCart` to preserve a clear re-apply notice instead of silently wiping `_promoFeedbackMessage`.
- In `CheckoutScreen`: add a dedicated `'PAYMENT METHOD'` card (`Bakong KHQR`), display `previewError` inline beneath the promo field when promo is active, remove the competing `'BACK TO SHOPPING BAG'` button, and pin `PLACE ORDER` in a sticky bottom `SafeArea` container.

**Step 4: Run test to verify it passes**

Run: `flutter test test/screens/bag_and_checkout_ux_test.dart`
Expected: PASS.

**Step 5: Commit**

```bash
git add lib/screens/bag/widgets/bag_item_card.dart lib/screens/bag/shopping_bag_screen.dart lib/controllers/cart_controller.dart lib/screens/checkout/checkout_screen.dart test/screens/bag_and_checkout_ux_test.dart
git commit -m "feat(bag,checkout): add inline qty stepper, sticky CTAs, and promo feedback"
```

---

### Task 12: Improve Orders, Receipts & Edit Profile UX

**Files:**
- Modify: `lib/screens/orders/order_history_screen.dart:33-44`
- Modify: `lib/screens/orders/order_detail_screen.dart` (timeline connector `IntrinsicHeight`, tappable items, `'WRITE A REVIEW'` CTA)
- Modify: `lib/screens/profile/user_profile_screen.dart:461-470`
- Modify: `lib/screens/profile/edit_profile_screen.dart:170-230`
- Test: `test/screens/orders_and_profile_ux_test.dart`

**Step 1: Write the failing test**

Verify:
- `OrderHistoryScreen` exposes concise shopper-friendly filter chips (`All`, `Pending`, `Active`, `Delivered`, `Closed`).
- `OrderDetailScreen` status timeline vertical line scales with multi-line notes (using `IntrinsicHeight` instead of fixed `height: 28`).
- `OrderDetailScreen` items are tappable and delivered orders display a `'WRITE A REVIEW'` link.
- `EditProfileScreen` uses `AppTextField` styling and does not trigger `setState` on every Avatar URL keystroke.

**Step 2: Run test to verify it fails**

Run: `flutter test test/screens/orders_and_profile_ux_test.dart`
Expected: FAIL.

**Step 3: Write minimal implementation**

- Group warehouse statuses cleanly in `OrderHistoryScreen` while keeping backend query compatibility.
- Fix `Invoices & Receipts` in `UserProfileScreen` to include all paid/fulfilled orders (not strictly `OrderStatus.paid`).
- Wrap `OrderDetailScreen` timeline rows in `IntrinsicHeight` + `Expanded` vertical line, make order items open `ProductDetailScreen` when `productId > 0`, and add `'WRITE A REVIEW'` on delivered orders.
- Refactor `EditProfileScreen` inputs to `AppTextField` and move Avatar URL editing into an expandable `'Use Custom Avatar URL'` control with an explicit `'PREVIEW'` button.

**Step 4: Run test to verify it passes**

Run: `flutter test test/screens/orders_and_profile_ux_test.dart`
Expected: PASS.

**Step 5: Commit**

```bash
git add lib/screens/orders/order_history_screen.dart lib/screens/orders/order_detail_screen.dart lib/screens/profile/user_profile_screen.dart lib/screens/profile/edit_profile_screen.dart test/screens/orders_and_profile_ux_test.dart
git commit -m "feat(orders,profile): streamline filters, fix timeline line, unify profile form"
```

---

### Phase 3 — P2 Accessibility, Touch Targets & Mobile Ergonomics (Tasks 13–14)

---

### Task 13: Upgrade Color Tokens to WCAG AA & Fix `AppButton` Loading Contrast

**Files:**
- Modify: `lib/helpers/app_colors.dart`
- Modify: `lib/widgets/app_button.dart:99-125`
- Modify: hardcoded color sites in `bag_order_summary.dart`, `bag_promo_code_input.dart`, `order_detail_screen.dart`, `order_history_screen.dart`, `payment_success_screen.dart`, `refund_request_screen.dart`, `size_picker_bottom_sheet.dart`, `app_rating_stars.dart`
- Test: `test/audit/accessibility_contrast_test.dart`

**Step 1: Write the failing test**

```dart
// test/audit/accessibility_contrast_test.dart
// Compute WCAG 2.1 contrast ratio for all foreground/background token pairs:
// - textPrimary, textSecondary, textMuted, placeholder, alertRed, saleRed, success
//   against white, surfaceLight, surfaceSubtle, tagBg MUST be >= 4.5:1.
// - AppButton(isLoading: true, variant: primary) must retain dark background
//   so white spinner is clearly visible.
```

**Step 2: Run test to verify it fails**

Run: `flutter test test/audit/accessibility_contrast_test.dart`
Expected: FAIL — `textMuted`, `placeholder`, `alertRed`, and `textSecondary` on `surfaceSubtle` fail 4.5:1; `AppButton` loading state uses grey disabled surface.

**Step 3: Write minimal implementation**

- Update `lib/helpers/app_colors.dart`:
  - `textSecondary = Color(0xFF52525B);` (`7.35:1` on white, `6.74:1` on `#F5F5F5`)
  - `textMuted = Color(0xFF595959);` (`7.00:1` on white, `6.42:1` on `#F5F5F5`)
  - `placeholder = Color(0xFF6B7280);` (`4.83:1` on white)
  - `alertRed = Color(0xFFC62828);` (`5.62:1` on white, `5.12:1` on `#FDF2F0`)
  - Add `success = Color(0xFF1F6F4A);`, `starGold = Color(0xFFE5A93C);`, `starUnrated = Color(0xFFD1D5DB);`.
- Replace hardcoded `0xFF2E7D32`, `0xFF1F6F4A`, `0xFFE5A93C`, `0xFFD1D5DB` with semantic `AppColors` tokens.
- In `AppButton`, set `disabledBackgroundColor: isLoading ? bgColor : AppColors.surfaceSubtle` and `disabledForegroundColor: isLoading ? textColor : AppColors.textMuted` so loading spinners always remain legible.

**Step 4: Run test to verify it passes**

Run: `flutter test test/audit/accessibility_contrast_test.dart`
Expected: PASS.

**Step 5: Commit**

```bash
git add lib/helpers/app_colors.dart lib/widgets/app_button.dart lib/widgets/app_rating_stars.dart lib/screens/bag/widgets/bag_order_summary.dart lib/screens/bag/widgets/bag_promo_code_input.dart lib/screens/orders/order_detail_screen.dart lib/screens/orders/order_history_screen.dart lib/screens/payment/payment_success_screen.dart lib/screens/refunds/refund_request_screen.dart lib/screens/wishlist/widgets/size_picker_bottom_sheet.dart test/audit/accessibility_contrast_test.dart
git commit -m "fix(a11y): meet WCAG AA contrast tokens and fix AppButton loading spinner"
```

---

### Task 14: Enforce `>= 44×44` Touch Targets, `Semantics`, Autofill, Reduced Motion & Haptics

**Files:**
- Modify: `lib/screens/wishlist/widgets/wishlist_item_card.dart`
- Modify: `lib/screens/product/widgets/product_color_selector.dart`
- Modify: `lib/screens/product/widgets/product_gallery_carousel.dart`
- Modify: `lib/screens/product/widgets/product_recommendations.dart`
- Modify: `lib/screens/product/widgets/product_bottom_bar.dart`
- Modify: `lib/screens/category/category_screen.dart`
- Modify: `lib/screens/catalog/widgets/catalog_toolbar.dart`
- Modify: `lib/screens/profile/saved_addresses_screen.dart`
- Modify: `lib/screens/bag/widgets/bag_promo_code_input.dart`
- Modify: `lib/widgets/app_text_field.dart`
- Modify: `lib/widgets/app_wireframe.dart`
- Modify: `lib/screens/splash/splash_screen.dart`
- Test: `test/audit/accessibility_targets_and_motion_test.dart`

**Step 1: Write the failing test**

Verify:
- Interactive controls in `WishlistItemCard`, `ProductColorSelector`, `ProductGalleryCarousel`, `ProductBottomBar`, `CatalogToolbar`, `SavedAddressesScreen`, and `BagPromoCodeInput` expose `>= 44×44` hit boxes via `tester.getSize(...)`.
- `AppWireframe` stops repeating animation when `MediaQueryData(disableAnimations: true)`.
- `AppTextField` forwards `autofillHints`, `textInputAction`, and `onFieldSubmitted` and labels its password visibility toggle.

**Step 2: Run test to verify it fails**

Run: `flutter test test/audit/accessibility_targets_and_motion_test.dart`
Expected: FAIL.

**Step 3: Write minimal implementation**

- Wrap undersized icon/checkbox/swatch/link buttons in `SizedBox(width: 44, height: 44)` / `ConstrainedBox(constraints: BoxConstraints(minWidth: 44, minHeight: 44))` while preserving visual icon size.
- Add descriptive `Semantics(label: ..., button: true)` on icon-only buttons, favorites, and color swatches.
- Add `autofillHints`, `textInputAction`, `onFieldSubmitted` parameters to `AppTextField` and wire them in `SignInScreen`, `SignUpScreen`, and `AddressFormBottomSheet`.
- In `AppWireframe._AppWireframeState.didChangeDependencies`: stop `_animController` and set static opacity `0.65` when `MediaQuery.disableAnimationsOf(context)` is true.
- In `SplashScreen`: respect `disableAnimations` and navigate immediately once `_isDataReady` completes instead of stalling for `2200ms`.
- Add subtle `HapticFeedback.selectionClick()` on tab/variant switches and `HapticFeedback.lightImpact()` on Add-to-Bag and Wishlist toggle.

**Step 4: Run test to verify it passes**

Run: `flutter test test/audit/accessibility_targets_and_motion_test.dart`
Expected: PASS.

**Step 5: Commit**

```bash
git add lib/widgets/app_text_field.dart lib/widgets/app_wireframe.dart lib/screens/splash/splash_screen.dart lib/screens/wishlist/widgets/wishlist_item_card.dart lib/screens/product/widgets/product_color_selector.dart lib/screens/product/widgets/product_gallery_carousel.dart lib/screens/product/widgets/product_recommendations.dart lib/screens/product/widgets/product_bottom_bar.dart lib/screens/category/category_screen.dart lib/screens/catalog/widgets/catalog_toolbar.dart lib/screens/profile/saved_addresses_screen.dart lib/screens/bag/widgets/bag_promo_code_input.dart test/audit/accessibility_targets_and_motion_test.dart
git commit -m "feat(a11y): enforce 44px touch targets, semantics, autofill, reduced motion, haptics"
```

---

### Phase 4 — Media Pipeline & Rule 0 Live Visual Re-Audit (Task 15)

---

### Task 15: Add `cached_network_image` in `AppImage` & Run Live Visual Re-Audit

**Files:**
- Modify: `pubspec.yaml` (add `cached_network_image`)
- Modify: `lib/widgets/app_image.dart`
- Modify: `lib/screens/bag/widgets/bag_item_card.dart` & `lib/screens/wishlist/widgets/wishlist_item_card.dart` (remove misleading hardcoded Unsplash white t-shirt fallback URLs)
- Test: `flutter analyze`, `flutter test`, and live emulator / golden screenshot re-audit

**Step 1: Add dependency**

Run: `flutter pub add cached_network_image`

**Step 2: Update `AppImage._buildNetworkImage`**

Use `CachedNetworkImage` with `fadeInDuration: const Duration(milliseconds: 200)`, `placeholder: (_, _) => placeholder ?? AppWireframe.box()`, and `errorWidget: (_, _, _) => errorWidget ?? _buildPlaceholder()`.

**Step 3: Remove misleading fallback URLs**

Remove hardcoded `https://images.unsplash.com/photo-1521572267360-ee0c2909d518?...` in `BagItemCard` and `WishlistItemCard` so broken images show a clean neutral garment placeholder instead of the wrong product photo.

**Step 4: Run full verification suite**

Run: `flutter analyze; flutter test`
Expected: `No issues found!` and all tests passing.

**Step 5: Rule 0 Live Render & Re-Score Gate (`design-ux` Step 5)**

Run the app on an Android/iOS emulator (or golden screenshot harness) at:
- `360×800`, `390×844`, `430×932` viewports
- `1.0x`, `1.3x`, and `1.6x` text scale factors
Capture screenshots of Home, Category, Catalog, Product Detail, Wishlist (checking footer clearance above floating nav), Bag, Checkout, KHQR Payment, Order History, and Profile. Have an independent judge re-score all 10 Nielsen heuristics to confirm **0 Blockers** and WCAG AA compliance before merging.

**Step 6: Commit**

```bash
git add pubspec.yaml pubspec.lock lib/widgets/app_image.dart lib/screens/bag/widgets/bag_item_card.dart lib/screens/wishlist/widgets/wishlist_item_card.dart
git commit -m "perf(media): cache network images with fade-in and remove wrong fallback photos"
```
