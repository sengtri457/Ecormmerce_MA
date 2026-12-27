# UI/UX v2 Editorial Redesign Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Elevate the MA Atelier Flutter storefront from its clean functional MVP (`b9ff1a2`, post PRs `#68`–`#76`) to a **Quiet Luxury Editorial** shopping experience (Direction A — COS × Farfetch) across 5 incremental, test-verified phases without changing any backend API contracts or adding new pub dependencies.

**Architecture:** Token-first redesign anchored on `lib/helpers/app_colors.dart`, `lib/helpers/atelier_theme.dart` (`ThemeExtension`), 2-font `AppTypography` (`Playfair Display` + `Inter`), and unified `AppRadius`. Screens keep existing `ChangeNotifier` + `AppScope` controllers and `Navigator.push` routing while upgrading layout rhythm (`CustomScrollView` + collapsing `SliverAppBar`), card anatomy (`3:4` studio frames, `Hero`, swatch dots, Quick-Add), navigation chrome (docked frosted nav bar + scroll-to-top), and checkout scannability.

**Tech Stack:** Flutter 3.41.6 / Dart 3.11.4, `ChangeNotifier` + `AppScope`, `google_fonts` (bundled `.ttf`), `cached_network_image`, `khqr_sdk`, `flutter_test`. **No new dependencies.**

**Spec:** [docs/DESIGN_SYSTEM_V2.md](../DESIGN_SYSTEM_V2.md)

**Scope of this PR:** Documentation only (`docs/DESIGN_SYSTEM_V2.md` and this plan). Implementation follows in separate feature PRs targeting `development` (recommended: 1 PR per phase).

---

## Baseline Audit Summary (`b9ff1a2`)

### Already Solved (PRs `#68`–`#76`) — Keep Intact
- WCAG AA contrast tokens & `test/audit/accessibility_contrast_test.dart`
- `MinTapArea` (44px+ touch targets), `Semantics`, reduced-motion checks, `HapticFeedback`, autofill hints
- Exact variant matching (`findVariant`), variant stock clamp, Add-to-Bag loading lock
- Cached network images (`AppImage`) with fade-in and clean placeholders
- Inline PDP size chips, gallery counter, single-image zoom, active filter chips, empty-state reset CTA
- Sticky Bag/Checkout bars, Bakong KHQR exit/cancel guards, Cash on Delivery (`CashDueSlip`)

### Visual & Experiential Gaps Addressed in v2
1. **Brand clash:** `logoDevs.png` shows a "Dev Clothes" hanger; code mixes `MA Studio` and `MA Atelier`.
2. **Typography & palette:** 3 fonts (`Playfair Display`, `Poppins`, `Inter`) with heavy ALL-CAPS `w800`/`w900` headers; stark `#FFFFFF` canvas with `#ECECEC` boxes and 7+ mixed corner radii; `saleRed` vs `alertRed` mixed on discount badges.
3. **Redundant navigation chrome:** Root AppBars repeat Bag/Wishlist icons that live in the bottom nav; tall `68px` floating nav capsule stacks above Bag/Wishlist sticky bars (~160px combined bottom chrome).
4. **Home composition:** Padded `264px` hero box with harsh red split card; flat `26×26` PNG category icons; vertically stacked `145px` department strips.
5. **Product card & PDP:** No `Hero` transition, no color swatch dots, no Quick-Add (`+`), single-image-only zoom lightbox, padded `360px` PDP gallery, cramped 3-control bottom bar.
6. **Discovery & Checkout friction:** No recent/trending search view; `APPLY FILTERS` scrolls away in `FilterBottomSheet`; Bag/Wishlist initial loads show bare spinners instead of shimmer lists; Checkout presents a tall 6-card vertical wall.

---

## Target Wireframes

### Home Screen (Collapsing Hero + Editorial Feed)

```text
┌──────────────────────────────────────┐
│  [MA ATELIER]                  (⌕)   │  <- translucent over hero; solid #FAF9F6 on scroll
│                                      │
│        Full-Bleed 4:5 Hero           │
│     Autumn / Winter Collection       │
│  [ EXPLORE EDIT ]            • — •   │
├──────────────────────────────────────┤
│  Home   Women   Men   Kids  Access.  │  <- crisp underline indicator
│  ┌────────────────────────────────┐  │
│  │ ⌕  Search pieces, designers... │  │  <- tappable pill -> ProductListScreen(autofocusSearch)
│  └────────────────────────────────┘  │
│  (O) Coats  (O) Knit  (O) Bags  ...  │  <- photo thumbnails (monogram fallback)
│                                      │
│  For You                    View all │  <- Playfair Title Case + subtle link
│  ┌──────────┐  ┌──────────┐          │
│  │NEW    ♡  │  │-20%   ♡  │          │  <- 3:4 #F2EFEA studio frame, Hero tag
│  │       (+)│  │       (+)│          │  <- Quick-Add -> SizePickerBottomSheet
│  └──────────┘  └──────────┘          │
│  • • • +2      • •                   │  <- color swatch preview dots
│  MA ATELIER    MA ATELIER            │
│  Wool Blazer   Silk Shirt            │
│  $120.00       $68.00  $85.00        │  <- tabular Inter figures
│                                      │
│  Shop by Department                  │
│  ┌────────────────┐ ┌──────────────┐ │  <- asymmetric 2-col editorial bento
│  │                │ │    MEN       │ │
│  │     WOMEN      │ ├──────────────┤ │
│  │                │ │    KIDS      │ │
│  └────────────────┘ └──────────────┘ │
├──────────────────────────────────────┤
│  ⌂     ▦      ♡      🛍      ○       │  <- docked frosted bar (58px + SafeArea)
│ Home  Cat.   Wish   Bag    Acct      │     Obsidian active + 4px terracotta dot
│  •                                   │
└──────────────────────────────────────┘
```

### Product Detail Screen (Full-Bleed Gallery + Streamlined Buy Bar)

```text
┌──────────────────────────────────────┐
│ (‹)                         (↑)  (♡) │  <- floating frosted 44x44 buttons
│                                      │
│        Full-Bleed 4:5 Gallery        │  <- Hero reception + tap -> multi-image zoom
│                              [1 / 4] │
├──────────────────────────────────────┤
│ MA ATELIER                 ★ 4.8 (14)│
│ Architectural Wool Blazer            │  <- Playfair Display displayMedium (Title Case)
│ $120.00  $150.00  [-20%]             │  <- tabular figures + saleRed pill
│ [ONLY 3 LEFT]                        │
│                                      │
│ COLOR · OBSIDIAN                     │
│ (●) ( ) ( )                          │  <- 44x44 hit targets, hairline ring on light
│                                      │
│ SIZE                     Size Guide  │
│ [XS] [S] [M] [L] [XL]                │  <- inline chips, OOS strikethrough
│                                      │
│ ▸ Details & Care                     │
│ ▸ Delivery & Returns                 │
├──────────────────────────────────────┤
│ [   Size: M ▾  ] [ ADD TO BAG · $120]│  <- morphs to "ADDED ✓" for 1.4s
└──────────────────────────────────────┘
```

### Filter Bottom Sheet (Pinned Action Bar)

```text
┌──────────────────────────────────────┐
│                ───                   │
│ Filter & Sort                        │
├──────────────────────────────────────┤
│ Sort by                              │  <- scrollable region
│ [Newest] [Price ↑] [Price ↓] ...     │
│ Price Range        $0 — $2000+       │
│ ──●────────────────────────────●──   │
│ Category                             │
│ [All] [Coats] [Dresses] [Knitwear]   │
│ Size                                 │
│ [XS] [S] [M] [L] [XL]                │
├──────────────────────────────────────┤
│ [ RESET ]       [ APPLY FILTERS ]    │  <- pinned inside SafeArea(top: false)
└──────────────────────────────────────┘
```

### Checkout Screen (3-Step Progress + Collapsible Items)

```text
┌──────────────────────────────────────┐
│ ‹  Checkout                          │
│   (✓) Bag ─── (2) Checkout ─── (3)   │  <- clean 3-step progress bar
├──────────────────────────────────────┤
│ SHIPPING ADDRESS            Change   │
│ Sokha Vannak · +855 12 345 678       │
│                                      │
│ PAYMENT METHOD                       │
│ (•) Cash on delivery  /  ( ) KHQR    │  <- existing PaymentMethodSelector
│                                      │
│ ORDER ITEMS (3)              View ▾  │  <- collapsible thumbnail strip
│ [img][img][img]             $184.50  │
│                                      │
│ ▸ Have a promo code?                 │  <- collapsed unless initialPromoCode set
│ ▸ Add order notes                    │
│                                      │
│ ORDER SUMMARY                        │
│ Subtotal · Shipping · Total          │
├──────────────────────────────────────┤
│ [       PLACE ORDER · $184.50      ] │  <- StickyBottomBar
└──────────────────────────────────────┘
```

---

## Global Constraints & Backend Contract Boundaries

- **Zero backend changes.** Do not add or assume new endpoints or request parameters.
- **`CatalogProductQuery` limit:** `lib/repositories/catalog_repository.dart` supports `searchTerm`, `departmentId`, `categoryId`, `subcategoryId`, `minPrice`, `maxPrice`, `sizes`, `isNew`, `isFeatured`, `page`, `size`, `sort`. It does **not** accept a `colors` filter parameter — do **not** add a fake client-side-only color filter to `FilterBottomSheet`.
- **Keep `package:ecormmerce_ma/...` import spelling** throughout.
- **No new pub dependencies.** Shimmer, Hero, spring bounce, frosted glass, and tabular numbers use built-in Flutter widgets and `dart:ui`.
- **Preserve core commerce invariants:**
  - `CashDueSlip` remains dark (`#111111`) with white Playfair amount and `"About ... riel"`.
  - Never send `currency` to KHQR initiate; never poll verification faster than `3.5s`.
  - Keep `CheckoutController` idempotency key reuse rules intact.
  - Keep session isolation (`_isSessionValid`, `_safeNotify`) and post-frame loads intact.
- **Git workflow (`contribution.md`):** Branch from `origin/development`; open PRs against `development`; never touch `main`; no AI attribution in commits or PRs; run `flutter analyze` and `flutter test` before every PR.

---

## Review Focus (Known Pitfalls & Test Contracts)

1. **Duplicate `Hero` tags on Home:** The same product ID can appear in `FOR YOU`, `EXCLUSIVE OFFERS`, and `BEST SELLING` simultaneously. Always construct `'hero_${heroScope}_${product.id}'` and pass that exact string to `ProductDetailScreen(heroTag: ...)`. (Tasks 6–7)
2. **WCAG AA contrast gate (`test/audit/accessibility_contrast_test.dart`):** Warm alabaster surfaces (`#FAF9F6`, `#F6F4F0`, `#F2EFEA`) have slightly lower luminance than pure white. All v2 tokens are verified `>= 4.90:1`; add `AppColors.background` to the test's `surfaces` map. (Task 1)
3. **Bundled font asset manifest (`test/core/app_fonts_test.dart`):** Every weight in `AppTypography.all` must match a `.ttf` in `assets/google_fonts/`. Dropping `Poppins` removes `Poppins-SemiBold.ttf` + `OFL-Poppins.txt`. Keep `Playfair Display` at `w700` unless bundling additional `.ttf` weights. (Task 1)
4. **Root tab vs pushed AppBar actions (`test/widgets/glass_nav_bar_ux_test.dart`):** Hide duplicate AppBar Bag/Wishlist icons when `showBackButton == false` (root tab inside `MainNavScreen`), but **keep them** when `showBackButton == true` (standalone pushed screen) so `Bag <-> Wishlist` navigation and `GO TO BAG` SnackBar tests stay valid. Update the Home AppBar bag badge assertion to reflect the cleaner Home header. (Task 3)
5. **Docked nav + `StickyBottomBar` layout (`test/screens/wishlist_ux_test.dart`):** Changing `MainNavScreen` from floating `extendBody: true` capsule to a docked frosted bar removes double chrome. Confirm `WishlistScreen` footer and `ShoppingBagScreen` sticky bar sit flush above the docked bar with no overlap or blank gap at `390×844` (34px bottom inset) and `320×568`. (Task 3)
6. **Overflow stress audit (`test/audit/lifecycle_and_overflow_audit_test.dart`):** Every redesigned screen/widget must pass zero overflow at `320×568` & `360×640` at `1.0x`, `1.3x`, and `1.6x` text scale, and `320×480 @ 1.3x` for bottom sheets and nav bar. (Tasks 1–12)

---

## File Structure Summary

| Phase | Action | File | Responsibility |
| --- | --- | --- | --- |
| 1 | Modify | `lib/helpers/app_colors.dart` | Warm Alabaster, Obsidian, hairline borders, unified `saleRed` |
| 1 | Create | `lib/helpers/atelier_theme.dart` | `AtelierThemeTokens` (`ThemeExtension`) |
| 1 | Modify | `lib/helpers/app_typography.dart` | 2-font system (`Playfair Display` + `Inter`), drop `Poppins`, add tabular `price` helper |
| 1 | Modify | `lib/helpers/app_dimensions.dart` | Unified 3-tier `AppRadius` tokens |
| 1 | Modify | `lib/services/department_repository.dart` | Editorial department promo colors (no harsh `#D32F2F`) |
| 1 | Modify | `lib/main.dart` | Wire `AtelierThemeTokens` & warm `ThemeData` |
| 1 | Delete | `assets/google_fonts/Poppins-SemiBold.ttf`, `OFL-Poppins.txt` | Remove dropped 3rd font family |
| 1 | Create | `lib/widgets/atelier_wordmark.dart` | Unified `MA ATELIER` typographic wordmark |
| 1 | Modify | `lib/widgets/app_wireframe.dart` | Directional linear-gradient shimmer sweep (reduced-motion safe) |
| 1 | Modify | `lib/widgets/app_button.dart` | Haptic press + animated `isSuccess` (`ADDED ✓`) confirmation state |
| 1 | Modify | `lib/screens/splash/splash_screen.dart`, `sign_in_screen.dart`, `sign_up_screen.dart` | Replace `logoDevs.png` with `AtelierWordmark`; update copy |
| 2 | Modify | `lib/widgets/glass_nav_bar.dart` | Docked frosted nav bar (`58px` + `SafeArea`), terracotta active dot, `onReselect` |
| 2 | Modify | `lib/screens/main_nav_screen.dart` | Remove `extendBody: true`, add `150ms` tab fade & scroll-to-top wiring |
| 2 | Modify | `lib/screens/home/home_screen.dart` | `CustomScrollView` + collapsing `SliverAppBar`, inline search pill, remove duplicate bag icon |
| 2 | Modify | `lib/screens/home/widgets/home_hero_carousel.dart` | Full-bleed `4:5` hero & refined Obsidian/Terracotta split slides |
| 2 | Modify | `lib/screens/home/widgets/category_horizontal_list.dart` | Circular/portrait photo thumbnails + monogram fallback |
| 2 | Modify | `lib/screens/home/widgets/department_category_grid.dart` | Asymmetric 2-column editorial bento grid |
| 2 | Modify | `lib/screens/home/widgets/home_section_header.dart` | Playfair Title Case header + optional eyebrow |
| 2 | Modify | `lib/screens/home/widgets/editorial_lookbook_card.dart`, `department_promo_banner.dart` | Align radius, serif typography, and calm promo styling |
| 3 | Modify | `lib/widgets/product_card.dart` | `3:4` studio frame, `heroScope`, swatch dots, heart bounce, `+` Quick-Add |
| 3 | Modify | `lib/screens/product/product_detail_screen.dart` | Collapsing `SliverAppBar` gallery, `heroTag` reception, `"ADDED ✓"` buy feedback |
| 3 | Modify | `lib/screens/product/widgets/product_gallery_carousel.dart` | Full-bleed `4:5` gallery, frosted floating actions, swipeable multi-image zoom lightbox |
| 3 | Modify | `lib/screens/product/widgets/product_header_info.dart` | Playfair Title Case title, tabular prices, unified `saleRed` badge |
| 3 | Modify | `lib/screens/product/widgets/product_bottom_bar.dart` | Streamlined `"ADD TO BAG — $XX.XX"` sticky bar + `isSuccess` state |
| 3 | Modify | `lib/screens/product/widgets/product_recommendations.dart`, `home/widgets/product_horizontal_list.dart` | Forward unique `heroScope` & Quick-Add callback |
| 4 | Create | `lib/services/recent_searches_store.dart` | In-memory capped recent searches ring buffer (max 8) |
| 4 | Modify | `lib/core/di/app_scope.dart` | Wire `recentSearchesStore` into `AppDependencies` |
| 4 | Modify | `lib/screens/catalog/product_list_screen.dart` | Recent + trending search overlay when focused & empty |
| 4 | Modify | `lib/screens/catalog/filter_bottom_sheet.dart` | Pinned sticky bottom CTA (`RESET` + `APPLY FILTERS`) |
| 4 | Modify | `lib/screens/category/category_screen.dart`, `widgets/category_pillar_card.dart` | `AtelierWordmark`, hide duplicate root bag icon, quieter hairline pills |
| 5 | Modify | `lib/screens/bag/shopping_bag_screen.dart`, `lib/screens/wishlist/wishlist_screen.dart` | `AppWireframe.listTile()` shimmer loaders, hide duplicate root icons |
| 5 | Modify | `lib/screens/bag/widgets/bag_order_summary.dart` | Smooth animated free-shipping bar + unlocked badge |
| 5 | Create | `lib/screens/checkout/widgets/checkout_step_header.dart` | 3-step `Bag → Checkout → Confirmed` progress bar |
| 5 | Modify | `lib/screens/checkout/checkout_screen.dart` | Step header, collapsible item thumbnail strip, accordion Promo/Notes |
| 5 | Modify | `lib/screens/orders/*`, `lib/screens/payment/*`, `lib/screens/profile/*` | Surface, hairline, `saleRed`, and serif heading consistency polish |
| 1–5 | Modify | Existing tests listed per task + new widget tests | Guard contrast, fonts, Hero uniqueness, nav chrome, and overflow |

---

## Phase 1 — Design System v2, Semantic Theme & Brand Unification

*Recommended branch:* `feat/ui-v2-design-system` off `origin/development`

### Task 1: Warm Alabaster Palette, Semantic Theme Extension & 2-Font Typography

**Files:**
- Modify: `lib/helpers/app_colors.dart`, `lib/helpers/app_typography.dart`, `lib/helpers/app_dimensions.dart`, `lib/services/department_repository.dart`, `lib/main.dart`
- Create: `lib/helpers/atelier_theme.dart`
- Delete: `assets/google_fonts/Poppins-SemiBold.ttf`, `assets/google_fonts/OFL-Poppins.txt`
- Test: `test/audit/accessibility_contrast_test.dart`, `test/core/app_fonts_test.dart`

**Steps:**
- [ ] **Step 1: Update failing audit tests**
  - Add `'background': AppColors.background` to `surfaces` in `test/audit/accessibility_contrast_test.dart`.
  - Add a check in `test/core/app_fonts_test.dart` asserting none of `AppTypography.all` uses `Poppins`, and that `AppTypography.price()` includes `FontFeature.tabularFigures()`.
- [ ] **Step 2: Run tests to observe failure**
  - `flutter test test/audit/accessibility_contrast_test.dart test/core/app_fonts_test.dart`
- [ ] **Step 3: Implement tokens & theme**
  - Update `AppColors` to the exact hex values in `docs/DESIGN_SYSTEM_V2.md` §2.1 (`background: #FAF9F6`, `black/textPrimary: #111111`, `surfaceLight: #F6F4F0`, `surfaceSubtle: #F2EFEA`, `border: #E8E4DD`, etc.).
  - Create `AtelierThemeTokens` (`ThemeExtension`) exposing `studioBackdrop`, `hairline`, `editorialCanvas`, `accent`, and `sale`.
  - Remove all `Poppins` references in `lib/helpers/app_typography.dart`; switch `headingLarge/Medium/Small` to `Inter` `w600`; keep `Playfair Display` at `w700` (Title Case); add `static TextStyle price({double fontSize = 14, FontWeight fontWeight = FontWeight.w700, Color color = AppColors.textPrimary})`.
  - Add `AppRadius.none = 0.0`, `control = 4.0`, `sheet = 16.0` in `app_dimensions.dart`.
  - Update `DepartmentRepository` promo colors to `#1C1917`, `#864433`, `#27272A`, `#5C3A2E`, `#4A3423`.
  - Wire `AtelierThemeTokens` and updated `ColorScheme` / `AppBarTheme` / `DividerThemeData` in `lib/main.dart`.
  - Delete `assets/google_fonts/Poppins-SemiBold.ttf` and `OFL-Poppins.txt`.
- [ ] **Step 4: Verify**
  - `flutter analyze && flutter test test/audit/accessibility_contrast_test.dart test/core/app_fonts_test.dart`
- [ ] **Step 5: Commit**
  - `feat(design-system): adopt warm alabaster palette, 2-font typography, and AtelierThemeTokens`

---

### Task 2: `AtelierWordmark`, Directional Shimmer & Button Micro-States

**Files:**
- Create: `lib/widgets/atelier_wordmark.dart`
- Modify: `lib/widgets/app_wireframe.dart`, `lib/widgets/app_button.dart`
- Modify: `lib/screens/splash/splash_screen.dart`, `lib/screens/auth/sign_in_screen.dart`, `lib/screens/auth/sign_up_screen.dart`
- Test: create `test/widgets/atelier_wordmark_and_button_test.dart`

**Interfaces:**
- `AtelierWordmark({String? text, double fontSize = 17, Color color = AppColors.textPrimary, double letterSpacing = 4.2})` (defaults to `AppScope.maybeOf(context)?.storefrontController.settings.storeName.toUpperCase() ?? 'MA ATELIER'`).
- `AppButton.isSuccess` (`bool`, default `false`) and `AppButton.successText` (`String`, default `'ADDED ✓'`).

**Steps:**
- [ ] **Step 1: Write failing widget tests**
  - `AtelierWordmark` renders `MA ATELIER` with no `Image.asset('assets/images/logoDevs.png')` on Splash, SignIn, and SignUp.
  - `AppButton(isSuccess: true)` renders `ADDED ✓` with `AppColors.success` background and retains readable contrast.
  - `AppWireframe` disables shimmer repeating animation when `MediaQuery.disableAnimations == true`.
- [ ] **Step 2: Run test to verify failure**
- [ ] **Step 3: Implement**
  - Build `AtelierWordmark` cleanly using `AppTypography.headingLarge` (or `Playfair Display` on Splash).
  - Replace `logoDevs.png` on Splash, SignIn, and SignUp (Home and Category follow in Tasks 4 and 8).
  - Upgrade `AppWireframe` state with a horizontal `ShaderMask` / `LinearGradient` shimmer sweep driven by a single `1400ms` `AnimationController` (paused when `disableAnimations` is true).
  - Add `isSuccess` / `successText` + `AnimatedSwitcher` (`200ms`) and optional `HapticFeedback.lightImpact()` inside `AppButton`.
- [ ] **Step 4: Verify**
  - `flutter analyze && flutter test test/widgets/atelier_wordmark_and_button_test.dart test/splash_screen_test.dart test/screens/auth_screens_test.dart test/audit/accessibility_contrast_test.dart`
- [ ] **Step 5: Commit**
  - `feat(widgets): add AtelierWordmark, directional shimmer, and button success state`

---

## Phase 2 — Navigation Shell & Editorial Home Redesign

*Recommended branch:* `feat/ui-v2-nav-and-home` off `origin/development`

### Task 3: Docked Frosted Bottom Nav, Tab Cross-Fade & De-Duplicated Root AppBars

**Files:**
- Modify: `lib/widgets/glass_nav_bar.dart`, `lib/screens/main_nav_screen.dart`
- Modify: `lib/screens/category/category_screen.dart`, `lib/screens/wishlist/wishlist_screen.dart`, `lib/screens/bag/shopping_bag_screen.dart`
- Test: update `test/widgets/glass_nav_bar_ux_test.dart`, `test/screens/wishlist_ux_test.dart`

**Interfaces:**
- `GlassFloatingNavBar`: keep class name to minimize churn (or add doc note explaining docked frosted visual treatment), add optional `ValueChanged<int>? onReselect`.
- Root screens (`showBackButton == false`) hide redundant AppBar Bag / Wishlist shortcuts; pushed routes (`showBackButton == true`) retain them.

**Steps:**
- [ ] **Step 1: Update failing tests in `glass_nav_bar_ux_test.dart` and `wishlist_ux_test.dart`**
  - Verify active tab shows `4px` terracotta dot indicator and `AppColors.black` icon (no heavy terracotta filled pill).
  - Verify active and inactive badges both use `AppColors.saleRed` with `AppColors.white` text.
  - Verify tapping the active tab fires `onReselect(currentIndex)`.
  - Verify `CategoryScreen(showBackButton: false)`, `WishlistScreen(showBackButton: false)`, and `ShoppingBagScreen(showBackButton: false)` omit duplicate Bag/Wishlist AppBar icons, while `showBackButton: true` keeps them.
  - Verify `WishlistScreen` sticky footer ends cleanly at `navRect.top` (no gap, no overlap) at `390×844` with 34px bottom inset.
- [ ] **Step 2: Run tests to verify failure**
- [ ] **Step 3: Implement**
  - Redesign `GlassFloatingNavBar` as a docked frosted `58px` + `SafeArea(top: false)` bar with `1px` top `AppColors.border` hairline and `BackdropFilter(sigmaX: 16, sigmaY: 16)`.
  - Update `MainNavScreen`: set `extendBody: false`, keep `IndexedStack` so tab scroll positions stay alive, add subtle `150ms` `AnimatedOpacity` transition (skipped when `disableAnimations`), and pass scroll-to-top `VoidCallback`s for Home / Category / Wishlist / Bag.
  - Gate redundant AppBar icons behind `if (widget.showBackButton)` on Category, Wishlist, and Bag.
- [ ] **Step 4: Verify**
  - `flutter analyze && flutter test test/widgets/glass_nav_bar_ux_test.dart test/screens/wishlist_ux_test.dart test/audit/lifecycle_and_overflow_audit_test.dart`
- [ ] **Step 5: Commit**
  - `feat(nav): dock frosted bottom bar, add scroll-to-top, and remove duplicate root icons`

---

### Task 4: Editorial Home Shell (`SliverAppBar` + Inline Search Pill + Full-Bleed `4:5` Hero)

**Files:**
- Modify: `lib/screens/home/home_screen.dart`, `lib/screens/home/widgets/home_hero_carousel.dart`, `lib/screens/home/widgets/department_tab_bar.dart`
- Test: update `test/screens/home_and_category_ux_test.dart`

**Steps:**
- [ ] **Step 1: Write failing tests**
  - Verify `HomeScreen` uses `CustomScrollView` + `SliverAppBar` with `AtelierWordmark` (no `logoDevs.png`, no duplicate AppBar Bag icon).
  - Verify tapping the inline search pill pushes `ProductListScreen(autofocusSearch: true)`.
  - Verify `HomeHeroCarousel` uses full-bleed width (zero horizontal outer padding) and scales height cleanly at `1.3x`–`1.6x` text scale without overflow.
- [ ] **Step 2: Run tests to verify failure**
- [ ] **Step 3: Implement**
  - Convert `HomeScreen` body to `CustomScrollView` wrapped in `RefreshIndicator`; bind a `ScrollController` (shared with `MainNavScreen` `onReselect`) to cross-fade the `SliverAppBar` from translucent (white ink + subtle gradient) to solid `#FAF9F6` with bottom hairline.
  - Add a clean `#FFFFFF` / `1px #E8E4DD` inline Search Bar pill directly beneath `DepartmentTabBar`.
  - Upgrade `HomeHeroCarousel` to full-bleed `4:5` aspect-ratio clamped nicely for short/tablet viewports (e.g., `(screenWidth * 1.05).clamp(320.0, 520.0)` + text-scale growth), `AppRadius.none`, refined `Playfair Display` Title Case overlay, and understated editorial indicator bars.
  - Refresh `DepartmentTabBar` with `#FAF9F6` canvas and `1.5px` Obsidian underline.
- [ ] **Step 4: Verify**
  - `flutter analyze && flutter test test/screens/home_and_category_ux_test.dart test/audit/lifecycle_and_overflow_audit_test.dart`
- [ ] **Step 5: Commit**
  - `feat(home): rebuild Home with collapsing SliverAppBar, search pill, and full-bleed hero`

---

### Task 5: Photo Category Shortcuts, Asymmetric Bento Grid & Editorial Headers

**Files:**
- Modify: `lib/screens/home/widgets/category_horizontal_list.dart`, `lib/screens/home/widgets/department_category_grid.dart`, `lib/screens/home/widgets/home_section_header.dart`, `lib/screens/home/widgets/editorial_lookbook_card.dart`, `lib/screens/home/widgets/department_promo_banner.dart`
- Test: update `test/screens/home_and_category_ux_test.dart`

**Steps:**
- [ ] **Step 1: Write failing tests**
  - `DepartmentCategoryGrid` renders a 2-column asymmetric bento layout when `banners.length >= 3` (1 tall feature tile on left + 2 stacked tiles on right) and clean 2-column pairs for 2/4+ tiles.
  - `CategoryHorizontalList` renders circular photo frames (`64×64`) with monogram fallback when icon URL is empty (no raw PNG clipart box).
  - `HomeSectionHeader` displays `Playfair Display` Title Case title + optional uppercase eyebrow (`formLabel`).
- [ ] **Step 2: Run tests to verify failure**
- [ ] **Step 3: Implement**
  - Refactor `CategoryHorizontalList` to circular studio-tinted frames using `AppImage` + clean typographic monogram fallback.
  - Refactor `DepartmentCategoryGrid` into a responsive asymmetric 2-column bento layout using `AppRadius.md` and `AppColors.photoScrim`.
  - Update `HomeSectionHeader`, `EditorialLookbookCard`, and `DepartmentPromoBanner` to `Playfair Display` Title Case, optional uppercase eyebrow, and unified `AppRadius.md`.
- [ ] **Step 4: Verify**
  - `flutter analyze && flutter test test/screens/home_and_category_ux_test.dart test/audit/lifecycle_and_overflow_audit_test.dart`
- [ ] **Step 5: Commit**
  - `feat(home): add photo category strip, asymmetric bento grid, and editorial headers`

---

## Phase 3 — Product Card & Immersive Product Detail Page

*Recommended branch:* `feat/ui-v2-product-experience` off `origin/development`

### Task 6: Editorial `ProductCard` (`3:4` Studio Frame, `Hero`, Swatches, Quick-Add & Heart Bounce)

**Files:**
- Modify: `lib/widgets/product_card.dart`, `lib/screens/home/widgets/product_horizontal_list.dart`, `lib/screens/product/widgets/product_recommendations.dart`
- Test: create `test/widgets/product_card_v2_test.dart`

**Interfaces:**
- Add optional parameters to `ProductCard`:
  - `final String? heroScope;` (computes `'hero_${heroScope}_${product.id}'` when non-null)
  - `final VoidCallback? onQuickAdd;` (renders compact bottom-right `+` circular button when provided)
- Keep `onTap` and `isHorizontal` backward-compatible.

**Steps:**
- [ ] **Step 1: Write failing widget tests**
  - Two `ProductCard`s for the same product ID with different `heroScope` values (`'home_new'` vs `'home_trending'`) produce distinct `Hero.tag` values (zero assertion errors).
  - Product with 6 colors displays 4 swatch dots and `'+2'` text.
  - Discount badge uses `AppColors.saleRed` (`#B43B2A`).
  - Tapping `+` triggers `onQuickAdd` without triggering `onTap`.
  - Heart toggle triggers `ScaleTransition` animation (skipped under `disableAnimations`).
- [ ] **Step 2: Run tests to verify failure**
- [ ] **Step 3: Implement**
  - Use `AspectRatio(aspectRatio: 3 / 4)` studio frame on `AppColors.surfaceSubtle` (`#F2EFEA`) with `AppRadius.md` (guarding `Expanded` inside bounded grid cells cleanly so `childAspectRatio` never overflows).
  - Add optional `Hero`, spring heart bounce (`SingleTickerProviderStateMixin` or extracted `_AnimatedHeartButton`), `+` Quick-Add (`44×44` hit target), swatch dot row, and tabular `AppTypography.price(...)`.
  - Pass distinct `heroScope` values from `ProductHorizontalList`, `ProductListScreen`, and `ProductRecommendations`, and wire `onQuickAdd` to `SizePickerBottomSheet.showForVariant` + `cartController.addItem`.
- [ ] **Step 4: Verify**
  - `flutter analyze && flutter test test/widgets/product_card_v2_test.dart test/widgets_test.dart test/audit/lifecycle_and_overflow_audit_test.dart`
- [ ] **Step 5: Commit**
  - `feat(product-card): add 3:4 frame, scoped Hero, swatch dots, quick-add, and heart bounce`

---

### Task 7: Immersive Product Detail Page (Full-Bleed `SliverAppBar`, Multi-Image Zoom, Streamlined Buy Bar)

**Files:**
- Modify: `lib/screens/product/product_detail_screen.dart`
- Modify: `lib/screens/product/widgets/product_gallery_carousel.dart`, `lib/screens/product/widgets/product_header_info.dart`, `lib/screens/product/widgets/product_bottom_bar.dart`
- Test: update `test/screens/product_detail_conversion_ux_test.dart`, `test/screens/product_detail_variant_ux_test.dart`

**Interfaces:**
- Add optional `final String? heroTag;` to `ProductDetailScreen` and `ProductGalleryCarousel`.
- Add optional `final double? unitPrice;` and `final bool isSuccess;` to `ProductBottomBar`.

**Steps:**
- [ ] **Step 1: Write failing widget tests**
  - `ProductGalleryCarousel` wraps slide 0 in `Hero` when `heroTag` is supplied, uses `AppColors.saleRed` for discount pill, and opens a swipeable `PageView` lightbox displaying `'1 / N'` and updating to `'2 / N'` on swipe.
  - `ProductBottomBar` renders `'ADD TO BAG · $120.00'` (tabular figures), preserves `'UNAVAILABLE'` / `'OUT OF STOCK'` / `isLoading` locks, and morphs to `'ADDED ✓'` when `isSuccess == true`.
  - `ProductDetailScreen` renders `ProductHeaderInfo` title in `Playfair Display` (`displayMedium`).
- [ ] **Step 2: Run tests to verify failure**
- [ ] **Step 3: Implement**
  - Refactor `ProductDetailScreen` scroll region to `CustomScrollView` + collapsing `SliverAppBar` hosting full-bleed `4:5` `ProductGalleryCarousel` with floating frosted Back / Share / Heart buttons (`44×44`).
  - Upgrade `_GalleryZoomScreen` to a swipeable `PageView.builder` initialized at `initialIndex` with per-page `InteractiveViewer(maxScale: 4)` and `'${current + 1} / ${images.length}'` counter pill.
  - Update `ProductHeaderInfo` to `Playfair Display` Title Case product title, tabular prices, and `AppColors.saleRed` discount pill.
  - Streamline `ProductBottomBar`: remove the cramped inline `− 1 +` stepper from the main bar (keep compact `Size ▾` selector + dominant `Expanded` `"ADD TO BAG · $XX.XX"` button; users adjust quantities effortlessly in Bag via existing inline stepper). Trigger `1.4s` `"ADDED ✓"` button confirmation state on successful add.
  - Update existing tests that previously tapped the PDP bottom-bar stepper (if any) to match the streamlined bar.
- [ ] **Step 4: Verify**
  - `flutter analyze && flutter test test/screens/product_detail_conversion_ux_test.dart test/screens/product_detail_variant_ux_test.dart test/screens/product_detail_screen_test.dart test/audit/lifecycle_and_overflow_audit_test.dart`
- [ ] **Step 5: Commit**
  - `feat(product): add full-bleed gallery, swipeable zoom lightbox, and streamlined buy bar`

---

## Phase 4 — Discovery, Search Experience, Category Index & Pinned Filter Sheet

*Recommended branch:* `feat/ui-v2-discovery-and-filters` off `origin/development`

### Task 8: Recent/Trending Search Overlay & Editorial Category Index

**Files:**
- Create: `lib/services/recent_searches_store.dart`
- Modify: `lib/core/di/app_scope.dart`
- Modify: `lib/screens/catalog/product_list_screen.dart`
- Modify: `lib/screens/category/category_screen.dart`, `lib/screens/category/widgets/category_pillar_card.dart`
- Test: update `test/screens/catalog_filter_ux_test.dart`, `test/screens/home_and_category_ux_test.dart`

**Interfaces:**
- `RecentSearchesStore` (in-memory ring buffer, max `8` trimmed unique case-insensitive terms, `record(String query)`, `remove(String query)`, `clear()`, `List<String> get items`).

**Steps:**
- [ ] **Step 1: Write failing tests**
  - `RecentSearchesStore` deduplicates case-insensitively, caps at 8 most-recent-first, and supports remove/clear.
  - `ProductListScreen` shows curated Trending search chips and Recent Searches when search input is focused and empty; tapping a chip populates the search field and queries `CatalogController`.
  - `CategoryScreen` displays `AtelierWordmark` (no `logoDevs.png`).
- [ ] **Step 2: Run tests to verify failure**
- [ ] **Step 3: Implement**
  - Add `RecentSearchesStore` and expose on `AppDependencies`.
  - Add a clean discovery panel in `ProductListScreen` shown only when `_searchFocus.hasFocus && _searchController.text.trim().isEmpty`; clear on blur or query entry.
  - Refresh `CategoryScreen` and `CategoryPillarCard` with `AtelierWordmark`, `AppRadius.md`, warm linen surfaces, and hairline subcategory pills.
- [ ] **Step 4: Verify**
  - `flutter analyze && flutter test test/screens/catalog_filter_ux_test.dart test/screens/home_and_category_ux_test.dart test/audit/lifecycle_and_overflow_audit_test.dart`
- [ ] **Step 5: Commit**
  - `feat(discovery): add recent/trending search panel and refresh editorial category index`

---

### Task 9: Pinned-CTA `FilterBottomSheet`

**Files:**
- Modify: `lib/screens/catalog/filter_bottom_sheet.dart`
- Test: update `test/screens/catalog_filter_ux_test.dart`, `test/screens/category_filter_navigation_test.dart`

**Steps:**
- [ ] **Step 1: Write failing test**
  - At short viewport `320×480` with `1.3x` text scale, `APPLY FILTERS` remains visible and hit-testable **without scrolling** `FilterBottomSheet`.
- [ ] **Step 2: Run test to verify failure**
- [ ] **Step 3: Implement**
  - Restructure `FilterBottomSheet` into `Column(mainAxisSize: MainAxisSize.min, children: [handle + header, Flexible(SingleChildScrollView(sections)), Divider + StickyBottomRow(RESET, APPLY FILTERS)])`.
  - Keep `Navigator.pop(context)` strictly **before** invoking `onApplyWithSort` / `onApply` (preserving PR fix `#47`).
  - Do **not** add a color filter (backend `CatalogProductQuery` has no `colors` parameter).
- [ ] **Step 4: Verify**
  - `flutter analyze && flutter test test/screens/catalog_filter_ux_test.dart test/screens/category_filter_navigation_test.dart test/audit/lifecycle_and_overflow_audit_test.dart`
- [ ] **Step 5: Commit**
  - `feat(catalog): pin filter sheet action bar and refine hairline layout`

---

## Phase 5 — Bag, Streamlined Checkout, Orders Polish & Visual QA

*Recommended branch:* `feat/ui-v2-bag-checkout-polish` off `origin/development`

### Task 10: Shimmer Loading Lists & Animated Free-Shipping Bar

**Files:**
- Modify: `lib/screens/bag/shopping_bag_screen.dart`, `lib/screens/wishlist/wishlist_screen.dart`, `lib/screens/bag/widgets/bag_order_summary.dart`
- Test: update `test/screens/shopping_bag_screen_test.dart`, `test/screens/wishlist_ux_test.dart`

**Steps:**
- [ ] **Step 1: Write failing tests**
  - Initial loading state in `ShoppingBagScreen` and `WishlistScreen` renders `AppWireframe` shimmer rows instead of bare centered `CircularProgressIndicator`.
  - `BagOrderSummary` displays unlocked check icon in `AppColors.success` when `subtotal >= freeShippingThreshold`.
- [ ] **Step 2: Run tests to verify failure**
- [ ] **Step 3: Implement**
  - Replace loading spinners with `ListView.builder(itemCount: 3, itemBuilder: (_, _) => AppWireframe.listTile())`.
  - Upgrade `BagOrderSummary` progress indicator with `TweenAnimationBuilder<double>` (`350ms`, `Duration.zero` under `disableAnimations`) and tabular currency rows.
- [ ] **Step 4: Verify**
  - `flutter analyze && flutter test test/screens/shopping_bag_screen_test.dart test/screens/wishlist_ux_test.dart`
- [ ] **Step 5: Commit**
  - `feat(bag,wishlist): use shimmer skeletons and animate free-shipping progress bar`

---

### Task 11: Streamlined Checkout (3-Step Header + Collapsible Items + Accordion Disclosures) & Orders/Profile Harmonization

**Files:**
- Create: `lib/screens/checkout/widgets/checkout_step_header.dart`
- Modify: `lib/screens/checkout/checkout_screen.dart`
- Modify: `lib/screens/orders/order_history_screen.dart`, `lib/screens/orders/order_detail_screen.dart`, `lib/screens/payment/khqr_payment_screen.dart`, `lib/screens/payment/cash_order_placed_screen.dart`, `lib/screens/profile/user_profile_screen.dart`
- Test: update `test/screens/checkout_screen_test.dart`, `test/screens/bag_and_checkout_ux_test.dart`, `test/screens/cash_on_delivery_test.dart`

**Steps:**
- [ ] **Step 1: Write failing tests**
  - `CheckoutScreen` renders `CheckoutStepHeader` showing `Bag`, `Checkout`, `Confirmed`.
  - Order Items section starts collapsed to a thumbnail strip displaying item count and expands on tap to reveal individual line items.
  - Promo section starts expanded **only** when `initialPromoCode` is non-empty (preserving promo UX tests); Order Notes starts collapsed.
  - `CashDueSlip`, KHQR exit/cancel guards, and `OrderFilter.receipts` behavior stay unchanged.
- [ ] **Step 2: Run tests to verify failure**
- [ ] **Step 3: Implement**
  - Build `CheckoutStepHeader` with hairline connectors and accessible status labels.
  - Add `_itemsExpanded = false`, `_promoExpanded = initialPromoCode?.isNotEmpty == true`, `_notesExpanded = false` inside `CheckoutScreen`.
  - Harmonize card backgrounds (`#FFFFFF`), `AppColors.border` hairlines, tabular amounts, and `Playfair Display` headline hierarchy across Orders, KHQR, Cash Order Placed, and Profile.
- [ ] **Step 4: Verify**
  - `flutter analyze && flutter test test/screens/checkout_screen_test.dart test/screens/bag_and_checkout_ux_test.dart test/screens/cash_on_delivery_test.dart test/screens/khqr_payment_ux_test.dart test/screens/orders_and_profile_ux_test.dart`
- [ ] **Step 5: Commit**
  - `feat(checkout,orders): add step progress, collapsible items, and harmonize post-purchase UI`

---

### Task 12: Final Audit, Chrome Visual QA & Full Suite Verification

**Files:**
- Modify: `test/audit/lifecycle_and_overflow_audit_test.dart` (include `CheckoutStepHeader`, quick-add `ProductCard`, swipeable zoom lightbox, search discovery overlay)

**Steps:**
- [ ] **Step 1: Run full automated checks**
  - `flutter analyze` → `No issues found!`
  - `flutter test` → all offline tests pass (live backend tests skipped)
- [ ] **Step 2: Visual check in Chrome (`.\scripts\run-dev.ps1 -d chrome`)**
  - Inspect Splash, Home (all 5 tabs + scrolled sticky header), Category bento/index, Catalog search + pinned Filter sheet, PDP (gallery, lightbox, buy bar), Bag, Checkout, Cash Order Placed, and Profile at `390×844` and `320×568`.
- [ ] **Step 3: Verify production build**
  - `flutter build apk --release` (if disk space allows; otherwise note clearly in the PR).
- [ ] **Step 4: Commit & open PR to `development`**
  - Include before/after screenshots of Home, Product Card, PDP, Filter Sheet, Bag, and Checkout.

---

## Out of Scope / Future Enhancements

- **Server-side color swatch filter (`colors` query parameter)** — requires backend update to `GET /api/v1/catalog/products`.
- **Dark mode palette** — `AtelierThemeTokens` lays the foundation cleanly, but dark theme UI is deferred to a separate cycle.
- **Custom brand SVG icon pack** — using consistent Material outlined/filled icons keeps bundle size small and accessibility predictable.
- **Legal Terms of Service copy replacement** — requires final legal text from stakeholders.
- **Real-time courier tracking / saved credit cards / push notifications** — outside v1/v2 storefront scope.
