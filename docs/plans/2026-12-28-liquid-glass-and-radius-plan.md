# Liquid Glass & Soft Radius Refinement Implementation Plan

> **For Claude:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Refine MA Atelier's Quiet Luxury v2 storefront (`6eddc64`) with a reusable `AtelierGlassSurface` primitive, a floating **Liquid Glass** capsule bottom navbar with a sliding Smoked-Obsidian active pill, floating frosted Bag/Wishlist action docks (zero white skirt), and a harmonized soft-radius ladder (`6 / 12 / 16 / 24 / 32px`) while maintaining WCAG 2.1 AA contrast (`>= 4.5:1`) and 60fps scroll performance.

**Architecture:** Introduce one lightweight `AtelierGlassSurface` widget (`lib/widgets/atelier_glass_surface.dart`) that composes `ClipRRect`, optional `BackdropFilter`, vertical sheen gradient, specular white rim, and ambient shadow. Apply real `BackdropFilter` blur strictly to static floating chrome (max 3 live blur layers per viewport: bottom navbar, floating CTA dock, collapsing app bar / PDP floating controls) and use `AtelierGlassSurface.lightweight` (zero blur cost) inside repeating grid/list cards. Re-enable `extendBody: true` on `MainNavScreen` while converting `StickyBottomBar` into a floating glass dock on root tabs so content genuinely glides behind the glass chrome without a solid white skirt.

**Tech Stack:** Flutter 3.41.6 / Dart 3.11.4, `dart:ui` (`ImageFilter.blur`), `ChangeNotifier` + `AppScope`, `flutter_test`. **No new dependencies.**

**Spec:** [docs/DESIGN_SYSTEM_V2.md](../DESIGN_SYSTEM_V2.md) (v2.1 §2.5, §4.2, §4.3, §6.2, §6.8)

**Baseline Commit:** `6eddc64` (`origin/development`, post PRs `#78`–`#83`)

**Scope of this PR:** Documentation only (`docs/DESIGN_SYSTEM_V2.md` and this plan). Implementation follows in separate feature PR(s) targeting `development`.

---

## 1. Design Rationale & UX Guardrails

The `ui-ux-pro-max` luxury e-commerce rulebook pairs **`E-commerce Luxury`** directly with **`Liquid Glass + Glassmorphism`**. Adding multi-layer frosted glass and softer radii gives MA Atelier a more tactile, contemporary feel than sharp `4px` boxes—provided four UX guardrails are enforced:

| Risk / Trap | Why It Breaks UX | Guardrail in This Plan |
| --- | --- | --- |
| **Low-contrast glass over dark photos** | Translucent glass (`<= 0.72` opacity) causes `#4A4A52` to drop to `4.19:1` over `#000000` photos (FAIL AA). | Lock text-bearing glass to `#FAF9F6` at **`alpha = 0.82`** (`sigma: 24`). Even over pitch-black `#000000`, `#4A4A52` stays **`5.47:1`** (AA) and `#111111` stays **`11.77:1`** (AAA). |
| **Solid white skirt behind floating navbar** | With `extendBody: true`, an opaque `StickyBottomBar` with internal `SafeArea` paints a solid white slab beneath the floating navbar—killing the glass look and eating vertical space. | `StickyBottomBar(floating: true)` puts `SafeArea(top: false)` **outside** the rounded `AtelierGlassSurface` card so the bottom inset beneath the pill stays **100% transparent**. |
| **GPU jank from `BackdropFilter` in grids** | Blurring inside every scrolling `ProductCard` causes heavy offscreen raster passes on mid-range Android phones. | **Max 3 live blur layers per viewport.** Use `AtelierGlassSurface.lightweight` (translucent fill + specular border, zero `BackdropFilter`) on repeating cards. |
| **Over-rounded "toy-like" UI** | Huge radii on checkboxes or micro-badges erode luxury editorial poise. | Strict **Soft Luxury Radius Ladder**: `6px` micro → `12px` control → `16px` card → `24px` sheet/dock → `32px` capsule → `999px` circular. |

---

## 2. Target Wireframes

### Floating Liquid Glass Capsule Bottom Navbar

```text
   ╭───────────────────────────────────────────────╮  <- 1px specular rim (white @ 0.80)
   │  ╭─────────╮                                  │  <- 24px BackdropFilter + #FAF9F6 @ 0.82
   │  │   ⌂     │    ▦       ♡       🛍       ○    │  <- Sliding Smoked-Obsidian Pill (#111111 @ 0.90)
   │  │  Home   │  Cat.    Wish     Bag     Acct   │     white icon/label (14.55:1); white badge (18.88:1)
   │  ╰─────────╯                                  │  <- height: 64, radius: 32, margin: 16 H / 10 B
   ╰───────────────────────────────────────────────╯
```

### Floating Frosted Bag / Wishlist CTA Dock Above Glass Nav

```text
   ... scrolling product items flow smoothly behind both frosted pills ...

   ╭───────────────────────────────────────────────╮  <- StickyBottomBar(floating: true)
   │  ╭─────────────────────────────────────────╮  │     AtelierGlassSurface(radius: 24, sigma: 20)
   │  │      PROCEED TO CHECKOUT • $184.50      │  │     AppButton(borderRadius: AppRadius.capsule)
   │  ╰─────────────────────────────────────────╯  │
   ╰───────────────────────────────────────────────╯
                        (8px)                         <- transparent gap (no white skirt!)
   ╭───────────────────────────────────────────────╮
   │    ⌂       ▦       ♡     ╭─────────╮     ○    │  <- GlassFloatingNavBar (extendBody: true)
   │  Home    Cat.    Wish    │   Bag   │   Acct   │
   │                          ╰─────────╯          │
   ╰───────────────────────────────────────────────╯
```

---

## 3. Global Constraints & Existing Test Contracts (`6eddc64`) — Review Focus

1. **Worst-case glass contrast (`test/audit/accessibility_contrast_test.dart`):**
   - Must test foreground tokens on blended `#FAF9F6 @ 0.82` over both `#000000` (`#CDCCCA`) and `#FFFFFF` (`#FBFAF8`), plus `white` on `#111111 @ 0.90` over `#FFFFFF` (`#292929`).
2. **Existing nav test contract (`test/widgets/glass_nav_bar_ux_test.dart`):**
   - On `6eddc64`, test `'the open tab has dark ink and a small dot, not a fill'` asserts the flat docked v2 bar. Update it to assert the new Floating Liquid Glass capsule (`AtelierGlassSurface` + `BackdropFilter`), sliding Smoked-Obsidian active pill (`white` icon/label, `white` badge with `black` text on active tab, `saleRed` badge on inactive tabs), and keep `onReselect` + `320px @ 1.6x` 44px target checks.
3. **Existing Wishlist footer contract (`test/screens/wishlist_ux_test.dart`):**
   - On `6eddc64`, test `'footer sits flush on the docked nav bar'` checks `expect(button.bottom, nav.top - 12)`. Update it for `StickyBottomBar(floating: true)` to assert `footerRect.bottom <= navRect.top` with at least `8px` breathing room and confirm the `SafeArea` sits outside `AtelierGlassSurface` (transparent clearance).
4. **Root-tab scroll clearance under `extendBody: true`:**
   - Ensure `HomeScreen`, `CategoryScreen`, `UserProfileScreen`, `WishlistScreen`, and `ShoppingBagScreen` include bottom scroll padding accounting for `MediaQuery.paddingOf(context).bottom` so the last item scrolls completely clear of the floating capsule navbar.
5. **Overflow stress audit (`test/audit/lifecycle_and_overflow_audit_test.dart`):**
   - Must stay zero overflow at `320×568`, `360×640`, and `320×480 @ 1.3x` (including `GlassFloatingNavBar` with `120` and `150` badge counts).
6. **Unchanged constraints:**
   - Zero new pub packages, zero backend changes, keep `package:ecormmerce_ma/...` spelling.
   - Preserve `CashDueSlip`, Bakong KHQR rules (`>= 3.5s` poll, no `currency` on initiate), idempotency keys, and session isolation.
   - Respect `MediaQuery.disableAnimationsOf(context)` on the sliding active pill (`Duration.zero`).

---

## 4. File Structure

| Action | File | Responsibility |
| --- | --- | --- |
| Modify | `lib/helpers/app_dimensions.dart` | Update `AppRadius` to Soft Luxury ladder (`micro=6, control=12, card=16, sheet=24, capsule=32`) |
| Create | `lib/widgets/atelier_glass_surface.dart` | Reusable glass container (`blurEnabled` + `.lightweight()` factory) |
| Modify | `lib/widgets/glass_nav_bar.dart` | Floating Liquid Glass capsule navbar (`height: 64`) with sliding Obsidian active pill |
| Modify | `lib/screens/main_nav_screen.dart` | Re-enable `extendBody: true` while preserving `_scrollControllers` & `150ms` tab fade |
| Modify | `lib/widgets/sticky_bottom_bar.dart` | Add `floating` mode using `AtelierGlassSurface` with external `SafeArea` |
| Modify | `lib/widgets/app_button.dart` | Update primary default radius to `AppRadius.capsule` (`32px`), outlined default to `AppRadius.control` (`12px`) |
| Modify | `lib/screens/wishlist/wishlist_screen.dart` | Migrate inline footer container to `StickyBottomBar(floating: !widget.showBackButton)` |
| Modify | `lib/screens/bag/shopping_bag_screen.dart` | Pass `floating: !widget.showBackButton` to `StickyBottomBar` |
| Modify | `lib/screens/home/home_screen.dart`, `category_screen.dart`, `user_profile_screen.dart` | Ensure bottom scroll clearance for floating navbar under `extendBody: true`; add glass search pill & hero refinements |
| Modify | `lib/screens/home/widgets/home_hero_carousel.dart` | Glass CTA pill + glass indicator capsule + `AppRadius.card` (`16px`) |
| Modify | `lib/widgets/wishlist_heart_button.dart` | Add `bool useBlur = false` (`.lightweight()` on cards, real blur on PDP header) |
| Modify | `lib/widgets/product_card.dart` | `16px` studio frame, `6px` micro-pills, `.lightweight()` `+` Quick-Add disc |
| Modify | `lib/screens/product/product_detail_screen.dart`, `widgets/product_gallery_carousel.dart` | `AtelierGlassSurface(blurSigma: 16)` floating circular Back/Share/Heart controls + frosted `1 / N` counter |
| Modify | `lib/screens/catalog/filter_bottom_sheet.dart`, `wishlist/widgets/size_picker_bottom_sheet.dart`, `product/size_guide_sheet.dart`, `product/widgets/rate_product_bottom_sheet.dart` | Inherit `AppRadius.sheet` (`24px`) top corners; subtle frosted pinned footer on `FilterBottomSheet` |
| Create | `test/widgets/atelier_glass_surface_test.dart` | Unit/widget tests for real blur vs lightweight glass modes |
| Modify | `test/audit/accessibility_contrast_test.dart`, `test/widgets/glass_nav_bar_ux_test.dart`, `test/screens/wishlist_ux_test.dart`, `test/screens/bag_and_checkout_ux_test.dart`, `test/audit/lifecycle_and_overflow_audit_test.dart` | Guard worst-case glass contrast, sliding pill, transparent skirt, and zero overflows |

---

## 5. Bite-Sized TDD Tasks

### Task 1: Soft Radius Ladder & `AtelierGlassSurface` Primitive

**Files:**
- Modify: `lib/helpers/app_dimensions.dart`
- Create: `lib/widgets/atelier_glass_surface.dart`
- Create: `test/widgets/atelier_glass_surface_test.dart`
- Modify: `test/audit/accessibility_contrast_test.dart`

**Step 1: Write the failing tests**

```dart
// test/widgets/atelier_glass_surface_test.dart
import 'package:ecormmerce_ma/helpers/app_dimensions.dart';
import 'package:ecormmerce_ma/widgets/atelier_glass_surface.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('AtelierGlassSurface renders BackdropFilter when blurEnabled is true', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: AtelierGlassSurface(
            borderRadius: AppRadius.capsule,
            child: Text('Glass'),
          ),
        ),
      ),
    );
    expect(find.byType(BackdropFilter), findsOneWidget);
    expect(find.text('Glass'), findsOneWidget);
  });

  testWidgets('AtelierGlassSurface.lightweight omits BackdropFilter for scrolling grids', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: AtelierGlassSurface.lightweight(
            borderRadius: AppRadius.circular,
            child: Icon(Icons.favorite_border),
          ),
        ),
      ),
    );
    expect(find.byType(BackdropFilter), findsNothing);
    expect(find.byIcon(Icons.favorite_border), findsOneWidget);
  });
}
```

In `test/audit/accessibility_contrast_test.dart`, add:

```dart
test('frosted warm-alabaster glass stays readable over black and white', () {
  final overDark = Color.alphaBlend(
    AppColors.background.withValues(alpha: 0.82),
    const Color(0xFF000000),
  );
  final overLight = Color.alphaBlend(
    AppColors.background.withValues(alpha: 0.82),
    AppColors.white,
  );
  for (final bg in [overDark, overLight]) {
    expect(_contrast(AppColors.textPrimary, bg), _isReadable);
    expect(_contrast(AppColors.textSecondary, bg), _isReadable);
    expect(_contrast(AppColors.textMuted, bg), _isReadable);
    expect(_contrast(AppColors.terracotta, bg), _isReadable);
  }
  final activePill = Color.alphaBlend(
    AppColors.black.withValues(alpha: 0.90),
    AppColors.white,
  );
  expect(_contrast(AppColors.white, activePill), _isReadable);
});
```

**Step 2: Run tests to verify failure**

Run: `flutter test test/widgets/atelier_glass_surface_test.dart test/audit/accessibility_contrast_test.dart`
Expected: FAIL (`atelier_glass_surface.dart` and `AppRadius.capsule` undefined).

**Step 3: Write minimal implementation**

Update `AppRadius` in `lib/helpers/app_dimensions.dart`:

```dart
class AppRadius {
  AppRadius._();

  static const double none = 0.0; // full-bleed photos
  static const double micro = 6.0; // micro-pills, checkboxes, progress tracks
  static const double control = 12.0; // inputs, chips, outlined/secondary buttons
  static const double card = 16.0; // photo frames, tiles, summary cards
  static const double sheet = 24.0; // bottom sheets, dialogs, floating docks
  static const double capsule = 32.0; // floating navbar, primary pill CTAs, search pill
  static const double circular = 999.0;

  static const double sm = control;
  static const double md = card;
  static const double xl = sheet;

  // Older aliases retained for compatibility.
  static const double xs = micro;
  static const double lg = card;
  static const double pill = capsule;
}
```

Create `lib/widgets/atelier_glass_surface.dart`:

```dart
import 'dart:ui';

import 'package:flutter/material.dart';
import '../helpers/app_colors.dart';
import '../helpers/app_dimensions.dart';

/// Multi-layer frosted glass container tuned for light-mode contrast.
/// Use [AtelierGlassSurface.lightweight] inside scrolling lists/grids to avoid
/// per-card [BackdropFilter] GPU overhead.
class AtelierGlassSurface extends StatelessWidget {
  final Widget child;
  final double borderRadius;
  final BorderRadius? customBorderRadius;
  final double blurSigma;
  final double opacity;
  final bool blurEnabled;
  final EdgeInsetsGeometry? padding;
  final double? height;
  final double? width;
  final Color tintColor;
  final bool showShadow;

  const AtelierGlassSurface({
    super.key,
    required this.child,
    this.borderRadius = AppRadius.capsule,
    this.customBorderRadius,
    this.blurSigma = 24,
    this.opacity = 0.82,
    this.blurEnabled = true,
    this.padding,
    this.height,
    this.width,
    this.tintColor = AppColors.background,
    this.showShadow = true,
  });

  const AtelierGlassSurface.lightweight({
    super.key,
    required this.child,
    this.borderRadius = AppRadius.circular,
    this.customBorderRadius,
    this.opacity = 0.86,
    this.padding,
    this.height,
    this.width,
    this.tintColor = AppColors.white,
    this.showShadow = true,
  }) : blurSigma = 0,
       blurEnabled = false;

  @override
  Widget build(BuildContext context) {
    final radius = customBorderRadius ?? BorderRadius.circular(borderRadius);
    final topAlpha = (opacity + 0.04).clamp(0.0, 1.0);
    final bottomAlpha = (opacity - 0.04).clamp(0.0, 1.0);

    final decoration = BoxDecoration(
      borderRadius: radius,
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          tintColor.withValues(alpha: topAlpha),
          tintColor.withValues(alpha: bottomAlpha),
        ],
      ),
      border: Border.all(
        color: AppColors.white.withValues(alpha: 0.80),
        width: 1.0,
      ),
    );

    Widget content = Container(
      width: width,
      height: height,
      padding: padding,
      decoration: decoration,
      child: child,
    );

    if (blurEnabled && blurSigma > 0) {
      content = ClipRRect(
        borderRadius: radius,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
          child: content,
        ),
      );
    }

    if (!showShadow) return content;

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: AppColors.black.withValues(alpha: 0.08),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: content,
    );
  }
}
```

**Step 4: Run tests to verify pass**

Run: `flutter analyze && flutter test test/widgets/atelier_glass_surface_test.dart test/audit/accessibility_contrast_test.dart`
Expected: `No issues found!`, PASS.

**Step 5: Commit**

`git add lib/helpers/app_dimensions.dart lib/widgets/atelier_glass_surface.dart test/widgets/atelier_glass_surface_test.dart test/audit/accessibility_contrast_test.dart`
`git commit -m "feat(design-system): add soft radius ladder and AtelierGlassSurface primitive"`

---

### Task 2: Floating Liquid Glass Capsule `GlassFloatingNavBar` with Sliding Active Pill

**Files:**
- Modify: `lib/widgets/glass_nav_bar.dart`
- Modify: `lib/screens/main_nav_screen.dart`
- Modify: `test/widgets/glass_nav_bar_ux_test.dart`

**Step 1: Update failing tests in `test/widgets/glass_nav_bar_ux_test.dart`**

Replace `'the open tab has dark ink and a small dot, not a fill'` with:

```dart
testWidgets('uses a floating Liquid Glass capsule with sliding obsidian active pill', (tester) async {
  await pumpBar(tester, currentIndex: 3);

  expect(find.byType(AtelierGlassSurface), findsOneWidget);
  expect(find.byType(BackdropFilter), findsOneWidget);
  expect(
    tester.widget<Icon>(inNav(find.byIcon(Icons.shopping_bag))).color,
    AppColors.white,
  );
  Badge badgeOf(String count) => tester.widget<Badge>(
    find.ancestor(of: find.text(count), matching: find.byType(Badge)),
  );
  expect(badgeOf('3').backgroundColor, AppColors.white);
  expect(badgeOf('3').textColor, AppColors.black);
  expect(badgeOf('99+').backgroundColor, AppColors.saleRed);
  expect(badgeOf('99+').textColor, AppColors.white);
});
```

Keep `'shows labels in order and reports the tapped index'`, `'tapping the open tab again reports a reselect'`, `'each tab is announced once, with its count'`, and `'fits a 320px phone with large text'` passing.

**Step 2: Run tests to verify failure**

Run: `flutter test test/widgets/glass_nav_bar_ux_test.dart`
Expected: FAIL (flat docked bar does not use `AtelierGlassSurface`, active icon is black instead of white).

**Step 3: Write minimal implementation**

In `lib/widgets/glass_nav_bar.dart`:
- Wrap bar inside `MediaQuery.withClampedTextScaling(maxScaleFactor: 1.3)` → `SafeArea(top: false)` → `Padding(padding: EdgeInsets.fromLTRB(16, 0, 16, 10))` → `AtelierGlassSurface(height: 64, borderRadius: AppRadius.capsule, blurSigma: 24, opacity: 0.82, padding: EdgeInsets.all(4))`.
- Inside `AtelierGlassSurface`, use `LayoutBuilder` + `Stack`:
  - Background layer: `AnimatedPositioned` (`duration: reduceMotion ? Duration.zero : const Duration(milliseconds: 260)`, `curve: Curves.easeOutCubic`, `left: slotWidth * currentIndex`, `width: slotWidth`, `top: 0`, `bottom: 0`) rendering a `Container` with `color: AppColors.black.withValues(alpha: 0.90)`, `borderRadius: BorderRadius.circular(24)`, and subtle top border `Border.all(color: AppColors.white.withValues(alpha: 0.14), width: 0.75)`.
  - Foreground layer: `Row` of 5 `Expanded` tab items with `HapticFeedback.selectionClick()`, `onReselect` support, `Semantics`, `Tooltip`, white active icon/label/badge (`AppColors.black` badge text), and `AppColors.textSecondary` inactive icon/label with `AppColors.saleRed` badge.

In `lib/screens/main_nav_screen.dart`:
- Re-enable `extendBody: true` on `Scaffold` so scrolling lists glide smoothly beneath the floating Liquid Glass capsule. Keep `_scrollControllers`, `IndexedStack`, and `150ms` `AnimatedOpacity` fade untouched.

**Step 4: Run tests to verify pass**

Run: `flutter analyze && flutter test test/widgets/glass_nav_bar_ux_test.dart test/audit/lifecycle_and_overflow_audit_test.dart`
Expected: PASS with zero overflows.

**Step 5: Commit**

`git add lib/widgets/glass_nav_bar.dart lib/screens/main_nav_screen.dart test/widgets/glass_nav_bar_ux_test.dart`
`git commit -m "feat(nav): upgrade GlassFloatingNavBar to Liquid Glass capsule with sliding active pill"`

---

### Task 3: Floating Frosted `StickyBottomBar`, Pill Primary CTAs & Scroll Clearance

**Files:**
- Modify: `lib/widgets/sticky_bottom_bar.dart`
- Modify: `lib/widgets/app_button.dart`
- Modify: `lib/screens/wishlist/wishlist_screen.dart`
- Modify: `lib/screens/bag/shopping_bag_screen.dart`
- Modify: `lib/screens/home/home_screen.dart`, `lib/screens/category/category_screen.dart`, `lib/screens/profile/user_profile_screen.dart`
- Modify: `test/screens/wishlist_ux_test.dart`, `test/screens/bag_and_checkout_ux_test.dart`

**Step 1: Update failing tests**

In `test/screens/wishlist_ux_test.dart`, update `'footer sits flush on the docked nav bar'` to:

```dart
testWidgets('floating glass footer sits above the floating nav with no white skirt', (tester) async {
  await _pumpWishlistTab(tester);

  final footer = tester.getRect(find.byType(StickyBottomBar));
  final button = tester.getRect(find.widgetWithText(AppButton, 'GO TO BAG'));
  final nav = tester.getRect(find.byType(GlassFloatingNavBar));
  expect(find.descendant(of: find.byType(StickyBottomBar), matching: find.byType(AtelierGlassSurface)), findsOneWidget);
  expect(button.bottom, lessThanOrEqualTo(nav.top));
  expect(footer.bottom, lessThanOrEqualTo(nav.top));
});
```

In `test/screens/bag_and_checkout_ux_test.dart`, verify root-tab `ShoppingBagScreen(showBackButton: false)` renders `StickyBottomBar` with `floating: true` while standalone `CheckoutScreen` / `ShoppingBagScreen(showBackButton: true)` dock cleanly (`floating: false`).

**Step 2: Run tests to verify failure**

Run: `flutter test test/screens/wishlist_ux_test.dart test/screens/bag_and_checkout_ux_test.dart`
Expected: FAIL (`StickyBottomBar` lacks `floating` mode and `AtelierGlassSurface`).

**Step 3: Write minimal implementation**

- Update `StickyBottomBar` to accept `final bool floating;` (default `false`):
  - When `floating == true`: wrap `Padding(fromLTRB(16, 0, 16, 8))` + `AtelierGlassSurface(borderRadius: AppRadius.sheet, blurSigma: 20, opacity: 0.82, padding: EdgeInsets.fromLTRB(12, 10, 12, 10))` **inside** `SafeArea(top: false)` so the bottom inset matching the floating navbar height remains **100% transparent**.
  - When `floating == false`: render a docked rounded-top sheet (`BorderRadius.vertical(top: Radius.circular(AppRadius.sheet))`) with internal `SafeArea(top: false)`.
- Migrate `WishlistScreen`'s inline footer `Container` to `StickyBottomBar(floating: !widget.showBackButton, children: [...])`.
- Pass `floating: !widget.showBackButton` to `StickyBottomBar` in `ShoppingBagScreen`.
- Update `AppButton`: default `borderRadius` to `AppRadius.capsule` (`32.0`) for primary/secondary buttons, and `AppRadius.control` (`12.0`) in `AppButton.outlined`.
- Ensure root-tab bottom scroll padding on `HomeScreen`, `CategoryScreen`, and `UserProfileScreen` uses `MediaQuery.paddingOf(context).bottom + 24` so final elements clear the floating glass navbar completely.

**Step 4: Run tests to verify pass**

Run: `flutter analyze && flutter test test/screens/wishlist_ux_test.dart test/screens/bag_and_checkout_ux_test.dart test/audit/lifecycle_and_overflow_audit_test.dart`
Expected: PASS.

**Step 5: Commit**

`git add lib/widgets/sticky_bottom_bar.dart lib/widgets/app_button.dart lib/screens/wishlist/wishlist_screen.dart lib/screens/bag/shopping_bag_screen.dart lib/screens/home/home_screen.dart lib/screens/category/category_screen.dart lib/screens/profile/user_profile_screen.dart test/screens/wishlist_ux_test.dart test/screens/bag_and_checkout_ux_test.dart`
`git commit -m "feat(widgets): float frosted StickyBottomBar above glass nav and soften button radii"`

---

### Task 4: Selective Glass & Soft Radius Polish on Photography Overlays & Sheets

**Files:**
- Modify: `lib/widgets/wishlist_heart_button.dart`
- Modify: `lib/widgets/product_card.dart`
- Modify: `lib/screens/home/home_screen.dart`, `lib/screens/home/widgets/home_hero_carousel.dart`
- Modify: `lib/screens/product/product_detail_screen.dart`, `lib/screens/product/widgets/product_gallery_carousel.dart`
- Modify: `lib/screens/catalog/filter_bottom_sheet.dart`, `lib/screens/wishlist/widgets/size_picker_bottom_sheet.dart`, `lib/screens/product/size_guide_sheet.dart`, `lib/screens/product/widgets/rate_product_bottom_sheet.dart`
- Test: `test/widgets/product_card_v2_test.dart`, `test/screens/product_detail_conversion_ux_test.dart`, `test/audit/lifecycle_and_overflow_audit_test.dart`

**Step 1: Write/update failing tests**
- Assert `ProductCard` uses `AppRadius.card` (`16px`) and renders **zero** `BackdropFilter` widgets (keeps scrolling grids smooth).
- Assert `ProductDetailScreen` floating circular Back / Share / Heart buttons use real `AtelierGlassSurface` (`BackdropFilter`).
- Assert `FilterBottomSheet` top border radius equals `AppRadius.sheet` (`24px`).

**Step 2: Run tests to verify failure**

Run: `flutter test test/widgets/product_card_v2_test.dart test/screens/product_detail_conversion_ux_test.dart`
Expected: FAIL.

**Step 3: Write minimal implementation**
- Add `final bool useBlur;` (default `false`) to `WishlistHeartButton`: use `AtelierGlassSurface(blurSigma: 16)` when `true` (PDP header) and `AtelierGlassSurface.lightweight` when `false` (ProductCard).
- Update `ProductCard` overlays to `AtelierGlassSurface.lightweight` (`+` Quick-Add disc, heart disc), `AppRadius.card` (`16px`), and `AppRadius.micro` (`6px`) discount/`NEW` pills.
- Update `HomeHeroCarousel` CTA pill and indicator dots wrapper to subtle translucent glass (`AtelierGlassSurface.lightweight` over photography to avoid carousel blur lag).
- Upgrade `ProductDetailScreen` / `ProductGalleryCarousel` floating Back / Share / Heart controls to `AtelierGlassSurface(blurSigma: 16, borderRadius: AppRadius.circular)` and counter pill to subtle frosted pill.
- Ensure `FilterBottomSheet`, `SizePickerBottomSheet`, `SizeGuideSheet`, and `RateProductBottomSheet` use `AppRadius.sheet` (`24px`) top corners.

**Step 4: Run tests to verify pass**

Run: `flutter analyze && flutter test test/widgets/product_card_v2_test.dart test/screens/product_detail_conversion_ux_test.dart test/screens/catalog_filter_ux_test.dart test/audit/lifecycle_and_overflow_audit_test.dart`
Expected: PASS.

**Step 5: Commit**

`git add lib/widgets/wishlist_heart_button.dart lib/widgets/product_card.dart lib/screens/home/home_screen.dart lib/screens/home/widgets/home_hero_carousel.dart lib/screens/product/product_detail_screen.dart lib/screens/product/widgets/product_gallery_carousel.dart lib/screens/catalog/filter_bottom_sheet.dart lib/screens/wishlist/widgets/size_picker_bottom_sheet.dart lib/screens/product/size_guide_sheet.dart lib/screens/product/widgets/rate_product_bottom_sheet.dart test/widgets/product_card_v2_test.dart test/screens/product_detail_conversion_ux_test.dart`
`git commit -m "feat(ui): apply selective glass overlays and soft radii across cards, PDP, and sheets"`

---

### Task 5: Final Verification & Visual QA in Chrome

**Step 1: Run full static & offline test suite**
- `flutter analyze` → `No issues found!`
- `flutter test` → all offline tests pass (live tests skipped)

**Step 2: Visual check in Chrome (`.\scripts\run-dev.ps1 -d chrome`)**
- Check `390×844` and `320×568` for:
  - Content scrolling smoothly behind the floating Liquid Glass capsule navbar on Home, Category, Wishlist, Bag, and Account.
  - Sliding Smoked-Obsidian active pill transition when tapping between tabs (and instant jump under reduced motion).
  - Transparent gap (no white skirt) between floating `StickyBottomBar` and `GlassFloatingNavBar` on Wishlist & Bag.
  - Glass contrast over both dark and bright product photography.
  - Soft `24px` bottom sheets and crisp `16px` `3:4` product cards with zero scroll stutter.

**Step 3: Open PR to `development`**
- Include before/after screenshots of Home, Wishlist, Bag, and PDP showing the Liquid Glass navbar and soft radii.

---

## 6. Out of Scope

- Changing backend APIs or adding new pub packages.
- True refraction/chromatic aberration shaders (excessive GPU cost on Android webview/mid-range devices).
- Applying `BackdropFilter` inside scrolling lists or grids.
- Dark mode theme toggle (foundation exists in `AtelierThemeTokens`).
