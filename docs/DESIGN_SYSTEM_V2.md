# ClothesDev — Design System v2.1 (Quiet Luxury × Liquid Glass & Soft Radius)

**Status:** Approved for phased implementation (v2.1 Liquid Glass & Soft Radius refinement)  
**Date:** 2026-12-28  
**Baseline Commit:** `6eddc64` (`origin/development`, post PRs `#78`–`#83`)  
**Supersedes:** Early Figma handoff draft in `docs/UI_SPEC_HANDOFF.md` (visual tokens, typography, and component anatomy only; engineering architecture and backend contracts remain unchanged)  
**Companion Plans:** [2026-12-28-liquid-glass-and-radius-plan.md](plans/2026-12-28-liquid-glass-and-radius-plan.md) · [2026-12-27-ui-ux-v2-editorial-redesign-plan.md](plans/2026-12-27-ui-ux-v2-editorial-redesign-plan.md)

---

> **Brand update:** the shop is **ClothesDev**, and the colours follow its logo (reddish-brown and black). The neutral colours are back to white, grey and black, and the open tab in the nav bar is `activeNav` `#864433`. Sections 3 and 6 describe the current type, cards and bars. Where other text still says "alabaster", "obsidian" or "serif", the code in `lib/helpers/` wins.

## 1. Overview & Brand Positioning

PRs `#68`–`#76` established a strong functional and accessibility floor: WCAG AA contrast compliance, 44px+ touch targets (`MinTapArea`), `Semantics`, reduced-motion handling, haptics, autofill hints, exact variant matching, cached images (`AppImage`), inline size chips, gallery zoom, active filter chips, sticky Bag/Checkout CTAs, Bakong KHQR safety guards, and Cash on Delivery (`OrderPaymentSection`).

Design System v2 elevates that functional baseline into a cohesive **Quiet Luxury Editorial** mobile storefront—prioritizing photography, calm warm-neutral surfaces, restrained typography, and tactile commerce micro-interactions.

### 1.1 Unified Brand Identity

| Surface | Previous State | v2 Standard |
| --- | --- | --- |
| Header / Splash logo | `assets/images/logoDevs.png` (hanger graphic reading "Dev Clothes") | **`AtelierWordmark`**: hanger mark (`assets/images/logo_mark.png`, no lettering) beside **`ClothesDev`** |
| App title & copy | Mixed `MA Studio`, `MA Atelier`, and `Dev Clothes` | Unified **`ClothesDev`** (matching `PublicStoreSettings.storeName`) |
| Accent strategy | Heavy terracotta nav pill + bright `#D32F2F` promo boxes | Warm alabaster canvas, Obsidian ink, muted editorial promos, terracotta reserved as a rare signature accent |

### 1.2 E-Commerce Design Inspirations

| Reference App | Aesthetic / Domain | Patterns Adopted in `ecormmerce_ma` |
| --- | --- | --- |
| **COS / Massimo Dutti** | Quiet Luxury Minimalist Editorial | Warm alabaster canvas (`#FFFFFF`), full-bleed `4:5` Home hero with collapsing translucent top bar, sentence case headings, sleek docked frosted bottom navigation, generous vertical rhythm |
| **FARFETCH / SSENSE** | Multi-Brand Luxury Boutique | Borderless `3:4` studio-tinted product cards (`#F5F5F5`) with color swatch preview dots, brand-first eyebrow hierarchy, full-bleed PDP gallery with Hero zoom |
| **ZARA / H&M Studio** | Lookbook & Fast Visual Discovery | Asymmetric 2-column editorial bento category grid, 2-tap Quick-Add (`+`) directly from product grids opening `SizePickerBottomSheet`, recent + trending search discovery overlay |
| **Apple Store / Shop (Shopify)** | Frictionless Checkout & Fulfillment | 3-step checkout progress indicator, collapsible Order Items thumbnail strip, accordion Promo/Notes disclosures, smooth animated free-shipping progress bar, tactile KHQR/COD status cards |
| **Nike / Lululemon** | Tactile Mobile Micro-Interactions | Surface-scoped `Hero` transitions (Grid → PDP), spring heart-bounce on Wishlist toggle, `"Add to bag"` → `"Added to bag"` button confirmation state, tap-active-tab scroll-to-top |

---

## 2. Verified Color System & WCAG 2.1 AA Contrast Matrix

All tokens target `lib/helpers/app_colors.dart` and the new semantic theme extension `lib/helpers/atelier_theme.dart` (`ThemeExtension<AtelierThemeTokens>`), preparing the app for future theme variants while keeping call sites clean.

### 2.1 Core Palette Tokens

#### Surfaces

| Token | Hex | Role |
| --- | --- | --- |
| `background` | `#FFFFFF` | White app scaffold canvas |
| `white` | `#FFFFFF` | Elevated cards, bottom sheets, dialogs, sticky footers |
| `surfaceLight` | `#F9FAFB` | Light grey secondary surface (inputs, chips, summary cards) |
| `surfaceSubtle` | `#F5F5F5` | Studio photo backdrop for `3:4` product frames and recessed states |
| `tagBg` | `#FDF2F0` | Warm blush tint for low-stock / alert status chips |

#### Ink & Neutrals

| Token | Hex | Role |
| --- | --- | --- |
| `black` / `textPrimary` | `#000000` | Black for headings, primary CTAs, and active nav icon (keep `AppColors.black` alias mapped to `#000000` so existing callers keep working) |
| `darkGrey` | `#1E1E1E` | Secondary dark surface / tonal contrast ink |
| `textSecondary` | `#52525B` | Body copy, subtitles, secondary labels |
| `textMuted` | `#595959` | Captions, metadata, SKUs, timestamps |
| `placeholder` | `#69707E` | Input hints, strikethrough original prices, inactive glyphs |

#### Borders & Hairlines

| Token | Hex | Role |
| --- | --- | --- |
| `border` | `#ECECEC` | Default `1px` warm hairline divider and card outline |
| `borderLight` | `#F0F0F0` | Subtle nested divider / pill border |
| `borderDark` | `#D9D9D9` | Outlined button border and light-swatch ring |

#### Accents & Status

| Token | Hex | Role |
| --- | --- | --- |
| `terracotta` / `activeNav` | `#864433` | Signature accent (low-stock urgent tag, active nav indicator dot, splash progress bar); never heavy full-width blocks |
| `saleRed` | `#B43B2A` | Standardized across **all** discount pills (`ProductCard`, `ProductGalleryCarousel`, `WishlistItemCard`), active discount rows, and inactive nav badges |
| `alertRed` | `#C62828` | Strictly destructive actions and error messages (validation errors, out-of-stock, cancel/log-out) |
| `success` | `#1F6F4A` | Confirmed payment, free-shipping unlocked, `"Added to bag"` accent |
| `starGold` | `#E5A93C` | Filled rating stars |
| `starUnrated` | `#D1D5DB` | Unfilled rating stars |
| `googleBlue` | `#4285F4` | Reserved for Google branding if social auth is reintroduced |

#### Photo Scrim

| Token | Value | Role |
| --- | --- | --- |
| `photoScrim` | `LinearGradient(topCenter → bottomCenter, [0x26000000, 0x8C000000, 0x99000000], stops: [0, 0.4, 1])` | Keeps white text readable on photos. The text sits below the second stop |

### 2.2 Editorial Department Promo Banner Palette

Replaces harsh `#D32F2F` / `#6B4423` promo backgrounds in `lib/services/department_repository.dart`:

| Department | Background Hex | White Text Contrast Ratio | WCAG 2.1 AA |
| --- | --- | --- | --- |
| `home` | `#1C1917` | `17.49:1` | PASS |
| `women` | `#864433` | `7.27:1` | PASS |
| `men` | `#27272A` | `14.89:1` | PASS |
| `kids` | `#5C3A2E` | `10.00:1` | PASS |
| `accessory` | `#4A3423` | `11.62:1` | PASS |

### 2.3 Verified WCAG 2.1 AA Contrast Matrix

Every foreground text/status token achieves **≥ 4.90:1** across all five light surfaces (exceeding the `4.5:1` WCAG 2.1 AA minimum for normal text):

| Foreground Token | `#FFFFFF` (`white`) | `#FFFFFF` (`background`) | `#F9FAFB` (`surfaceLight`) | `#F5F5F5` (`surfaceSubtle`) | `#FDF2F0` (`tagBg`) |
| --- | --- | --- | --- | --- | --- |
| `textPrimary` (`#000000`) | `21.00:1` | `21.00:1` | `20.10:1` | `19.26:1` | `19.14:1` |
| `textSecondary` (`#52525B`) | `7.73:1` | `7.73:1` | `7.40:1` | `7.09:1` | `7.04:1` |
| `textMuted` (`#595959`) | `7.00:1` | `7.00:1` | `6.70:1` | `6.42:1` | `6.38:1` |
| `placeholder` (`#69707E`) | `4.98:1` | `4.98:1` | `4.76:1` | `4.56:1` | `4.53:1` |
| `terracotta` (`#864433`) | `7.27:1` | `7.27:1` | `6.96:1` | `6.67:1` | `6.63:1` |
| `saleRed` (`#B43B2A`) | `5.83:1` | `5.83:1` | `5.58:1` | `5.35:1` | `5.32:1` |
| `alertRed` (`#C62828`) | `5.62:1` | `5.62:1` | `5.38:1` | `5.16:1` | `5.12:1` |
| `success` (`#1F6F4A`) | `6.12:1` | `6.12:1` | `5.86:1` | `5.61:1` | `5.58:1` |

> **Test gate:** Update `test/audit/accessibility_contrast_test.dart` to include `AppColors.background` (`#FFFFFF`) inside its `surfaces` map so regressions on the new scaffold canvas are caught automatically.

### 2.4 Badge Standardization Rule

- Use `AppColors.saleRed` (`#B43B2A`) for **all** discount/sale tags (`-20%`, `SALE`) and bottom-nav count badges (with `AppColors.white` text).
- Reserve `AppColors.alertRed` (`#C62828`) exclusively for **error states, validation feedback, out-of-stock indicators, and destructive actions** (`LOG OUT`, `CANCEL ORDER`, `DELETE`).
- On primary buttons, keep `AppColors.white` on `AppColors.black` (`#000000`, `21.00:1`).

### 2.5 Verified Worst-Case Liquid Glass Contrast Matrix

Frosted white glass (`#FFFFFF` at `alpha = 0.82`, `sigmaX: 24, sigmaY: 24` blur) tested against both solid pitch-black photography (`#000000` → blended `#D1D1D1`) and pure white (`#FFFFFF` → blended `#FFFFFF`):

| Foreground Token | Over `#000000` Photo (`#D1D1D1`) | Over `#FFFFFF` (`#FFFFFF`) | WCAG 2.1 |
| --- | --- | --- | --- |
| `textPrimary` (`#000000`) | `13.75:1` | `21.00:1` | PASS AAA |
| `textSecondary` (`#52525B`, inactive nav tab) | `5.06:1` | `7.73:1` | PASS AA |
| `textMuted` (`#595959`) | `4.59:1` | `7.00:1` | PASS AA |
| `terracotta` (`#864433`) | `4.76:1` | `7.27:1` | PASS AA |

Active nav pill (`activeNav` `#864433`, solid):

| Foreground Token | On Active Pill (`#864433`) | WCAG 2.1 |
| --- | --- | --- |
| `AppColors.white` icon / label | `7.27:1` | PASS AAA |
| Active count badge (`AppColors.black` on `AppColors.white`) | `21.00:1` | PASS AAA |

> **Opacity floor invariant:** Never drop text-bearing glass opacity below `0.80`. At `alpha = 0.72` over dark photography (`#B8B8B8`), `textSecondary` (`#52525B`) drops to `3.90:1` (FAIL AA), `textMuted` (`#595959`) drops to `3.53:1`, and `terracotta` (`#864433`) drops to `3.67:1`. Even at `alpha = 0.78`, `textMuted` (`4.14:1`) and `terracotta` (`4.30:1`) fail AA over `#000000`. Lock frosted text-bearing chrome to **`alpha = 0.82`**.
>
> Glass that holds only a black icon over a photo (the product page's round buttons) uses `AtelierGlassSurface.iconOpacity` (`0.60`), which keeps the icon above `3:1` over black. The filled heart is black there too, because red is too faint.

---

## 3. Typography (`Instrument Sans`)

One family carries the whole app: titles, labels, body text and prices. It is declared in `pubspec.yaml` from `assets/google_fonts/` with the three weights the app uses, `w400`, `w500` and `w600`. A weight without its file is drawn as a thickened regular, and `test/core/app_fonts_test.dart` fails if a style asks for one.

| Style | Size | Weight | Usage |
| --- | --- | --- | --- |
| `displayLarge` | 28 | `w600` | Hero title, Sign in title |
| `displayMedium` | 22 | `w600` | Home sections, product name on its page |
| `displaySmall` | 18 | `w600` | Empty states, tiles on photos |
| `headingMedium` | 16 | `w600` | Screen titles (set once in the app theme), section headings |
| `headingSmall` | 14 | `w600` | Product names on cards, row titles, small buttons |
| `bodyLarge` / `bodyMedium` / `bodySmall` | 16 / 14 / 12 | `w400` | Text, form values, captions |
| `price()` | 14 (16 in lists, 18 for totals) | `w600` | Every amount, with tabular figures |
| `formLabel` | 14 | `w500` | Labels above fields |
| `button` | 16 | `w600` | Main buttons |
| `badge` | 11 | `w600` | Tags, count badges and nav labels only |

- Pick a style by its role. Change its color or weight with `copyWith`, not its size or letter spacing.
- Write in sentence case ("Add to bag"). No capitals for emphasis, and no small label above a heading.
- Use an icon, not a text symbol such as an arrow or a tick.
- One word for one thing: Wishlist, Bag, Accessories, Subtotal, Shipping, Total.
- Prices always show cents (`$120.00`), through `CurrencyHelper`.

---

## 4. Spacing, Radius & Elevation Discipline

### 4.1 4pt / 8pt Spacing Scale (`AppSpacing`)

| Token | Value | Primary Usage |
| --- | --- | --- |
| `xs` | `4.0` | Tight icon-text gaps, badge internal vertical padding |
| `sm` | `8.0` | Element spacing, chip gaps, badge internal horizontal padding |
| `md` | `12.0` | Grid gutters, vertical card element rhythm, compact padding |
| `lg` | `16.0` | Standard screen horizontal margin, section inner padding |
| `xl` | `20.0` | Bottom sheet horizontal padding, prominent card padding |
| `xxl` | `24.0` | Standard vertical spacing between editorial sections |
| `xxxl` | `32.0` | Major layout breaks, auth header top spacing |
| `huge` | `48.0` | Hero / empty-state vertical breathing room |

### 4.2 Soft Luxury Corner Radius Ladder (`AppRadius`)

Harmonizes sharp v2 editorial geometry into a tactile **Soft Luxury × Liquid Glass** radius ladder (replacing the earlier `4px / 8px / 16px` scale):

| Token | Value | Role |
| --- | --- | --- |
| `none` | `0.0` | Edge-to-edge full-bleed heroes & PDP galleries |
| `micro` | `6.0` | Discount/`NEW` micro-pills, checkboxes, progress tracks |
| `control` (`sm`) | `12.0` | Text inputs, filter/size chips, outlined/secondary buttons |
| `card` (`md`) | `16.0` | `3:4` product photo frames, bento tiles, summary cards, promo banners |
| `sheet` (`xl`) | `24.0` | Bottom sheets, dialogs |
| `capsule` | `32.0` | Floating Liquid Glass Navbar, primary pill CTAs, search pill |
| `circular` | `999.0` | Color swatches, floating circular glass buttons, Quick-Add `+`, indicator dots |

*(Legacy aliases `sm = control`, `md = card`, and `xl = sheet` stay mapped to the new values so existing callers adopt the softer ladder automatically. Avoid introducing ad-hoc numeric radii in new widgets.)*

### 4.3 Elevation & Liquid Glass GPU Performance Budget

- **Default elevation is `0`.** Separate surfaces with tonal shift (`#FFFFFF` canvas → `#FFFFFF` elevated card or `#F5F5F5` photo backdrop), subtle `1px` hairlines (`#ECECEC`), and selective floating glass depth (`blurRadius: 24`, `offset: (0, 8)`, `alpha: 0.08`).
- **Strict `BackdropFilter` GPU budget (max 3 live blur layers per viewport):**
  1. **Real `BackdropFilter` (`AtelierGlassSurface`):** Reserved exclusively for static floating chrome:
     - Floating Liquid Glass Bottom Navbar (`sigmaX: 24, sigmaY: 24`, `opacity: 0.82`)
     - Notices above the floating Bag button
     - Product page Back / Share / Heart buttons while they are over the photo (`sigmaX: 16, sigmaY: 16`, `opacity: 0.60`)
  2. **Lightweight Glass Simulation (`AtelierGlassSurface.lightweight`, NO `BackdropFilter`):** Mandatory for repeating/scrolling grid elements (the `ProductCard` heart disc, carousel overlay badges). Uses translucent `#FFFFFF` (`alpha: 0.86`) + `1px` specular white border + soft shadow to sustain 60/120fps scrolling on mid-range Android devices.

---

## 5. Motion, Micro-Interactions & Accessibility Rules

### 5.1 Motion Tokens & Timings

All animations **must** check `MediaQuery.disableAnimationsOf(context)` and collapse to `Duration.zero` (or static resting state) when reduced motion is enabled.

| Interaction | Duration | Curve | Implementation |
| --- | --- | --- | --- |
| Tab cross-fade & tap feedback | `150ms` | `Curves.easeOut` | `AnimatedOpacity` / `AnimatedContainer` keeping `IndexedStack` state alive |
| Chip, underline, indicator dot | `200ms` | `Curves.easeOutCubic` | `AnimatedContainer` |
| Wishlist heart toggle bounce | `250ms` | `Curves.easeOutBack` | `ScaleTransition` (`1.0 → 1.22 → 1.0`) |
| Add to Bag confirmation morph | `300ms` (hold `1400ms`) | `Curves.easeOutCubic` | `AnimatedSwitcher` (`"Add to bag"` → `"Added to bag"` then reset) |
| Free-shipping progress bar fill | `350ms` | `Curves.easeOutCubic` | `TweenAnimationBuilder<double>` |
| Shimmer skeleton sweep | `1400ms` repeat | `Curves.linear` | Directional `LinearGradient` transform inside `AppWireframe` (static `0.65` opacity when reduced motion is on) |
| Grid → PDP `Hero` transition | Platform route default | Platform default | Surface-scoped unique tag: `'hero_${heroScope}_${product.id}'` |

> **Duplicate `Hero` tag invariant:** Because Home displays `FOR YOU`, `EXCLUSIVE OFFERS`, and `BEST SELLING` concurrently, the same product ID can render in multiple rails at once. Never use raw `'product_${product.id}'` as a Hero tag. Always pass `heroScope` (e.g., `'home_for_you'`, `'home_new'`, `'home_trending'`, `'catalog'`, `'pdp_similar'`, `'bag_cross_sell'`) and forward the exact computed tag to `ProductDetailScreen(heroTag: ...)`.

### 5.2 Haptic Feedback

- `HapticFeedback.selectionClick()`: bottom-nav tab switches, department tabs, size chips, color swatches, filter chips.
- `HapticFeedback.lightImpact()`: Add to Bag, Quick-Add, Wishlist heart toggle, Checkout `PLACE ORDER`.

### 5.3 Accessibility Gates

- **Contrast:** `>= 4.5:1` on all text/surface combinations (verified in `test/audit/accessibility_contrast_test.dart`).
- **Touch targets:** `>= 44×44` logical px on every interactive control via `MinTapArea` or `minimumSize: Size.square(44)`.
- **Screen readers:** Explicit `Semantics` labels on icon buttons, swatches (`label: color.name, selected: isSelected`), gallery frames (`Photo X of Y`), nav items (`Bag, 3`), and the amount on `OrderPaymentSection` (`MergeSemantics`).
- **Text scaling & compact viewports:** Zero overflows at `320×568`, `360×640`, and `390×844` across `1.0x`, `1.3x`, and `1.6x` text scale (`test/audit/lifecycle_and_overflow_audit_test.dart`).

---

## 6. Core Component Specifications

### 6.1 `AtelierWordmark` (`lib/widgets/atelier_wordmark.dart`)

- Replaces all `assets/images/logoDevs.png` usages (Splash, Home, Category, Sign In, Sign Up).
- Displays the hanger mark, brown and black on light headers and white over photos, beside `storeName` (defaulting to `'ClothesDev'`) as written, in `displayMedium`, with size presets (`compact` for AppBars, `display` for Splash).
- Accepts an optional `color` so it works cleanly on both translucent dark hero overlays and opaque alabaster headers.

### 6.2 Floating Liquid Glass Capsule Bottom Navbar (`lib/widgets/glass_nav_bar.dart`)

Upgrades the v2 docked flat bar back to a true multi-layer **Floating Liquid Glass Capsule** without the double-chrome skirt problem (paired with floating `StickyBottomBar` in §6.8):

- **`MainNavScreen` layout:** `extendBody: true` so scroll views genuinely glide behind the translucent glass capsule on all 5 tabs.
- **Dimensions & positioning:** `height: 64`, `borderRadius: AppRadius.capsule` (`32px`), outer margin `left: 16, right: 16, bottom: 10` inside `SafeArea(top: false)`.
- **Glass layers (`AtelierGlassSurface(blurSigma: 24, opacity: 0.82)`):**
  - `ClipRRect` + `BackdropFilter(sigmaX: 24, sigmaY: 24)`
  - Vertical sheen gradient (`#FFFFFF` at `0.86` top → `0.78` bottom)
  - `1px` specular white rim (`Colors.white.withValues(alpha: 0.80)`)
  - Soft ambient elevation shadow (`Colors.black.withValues(alpha: 0.08)`, `blurRadius: 24`, `offset: Offset(0, 8)`)
- **Sliding Active Pill:** `AppColors.activeNav` (brown) capsule (`borderRadius: AppRadius.capsule`, like the bar) glides smoothly behind the 5 equal slots (`260ms Curves.easeOutCubic`; `Duration.zero` when `disableAnimations`).
- **Active / Inactive States:**
  - Active tab: `AppColors.white` filled icon + `11px` label (`7.27:1`) + `AppColors.white` count badge with `AppColors.black` text (`21.00:1`).
  - Inactive tabs: `AppColors.textSecondary` (`#52525B`, `>= 5.06:1` even over `#000000` photos) outlined icons + `11px` label + `AppColors.saleRed` (`#B43B2A`) count badge with `AppColors.white` text.
- **Behavior:** Unchanged tab order (`Home`, `Category`, `Wishlist`, `Bag`, `Account`), `onReselect(index)` tap-active-tab scroll-to-top, `HapticFeedback.selectionClick()`, explicit `Semantics`, and `>= 44×44` tap targets.

### 6.3 Editorial `ProductCard` (`lib/widgets/product_card.dart`)

- **Photo:** `3:4` on `AppColors.surfaceSubtle` with `AppRadius.card`, wrapped in a `Hero` when `heroScope` is set. It carries one tag at most (the discount, else `New`) and the heart.
- **Below the photo:** name (`headingSmall`), brand (`bodySmall`), then the price with the round `+` beside it (`44×44` hit target), then color dots. The dots come last, so neighbouring names and prices line up whether or not a product has colors.
- Stars appear only on the product page, and only when there is at least one review.
- `ProductCard.heightFor` is the height a list must give the card.

### 6.4 Collapsing `SliverAppBar` (Home & PDP)

- **Home:** Starts translucent over the full-bleed `4:5` hero (white wordmark + photo scrim), transitioning smoothly on scroll to solid `#FFFFFF` with black ink, a search icon and a `1px` `AppColors.border` hairline. The icon waits until then because the search field is on screen before.
- **PDP:** Full-bleed `4:5` swipeable gallery inside `SliverAppBar.flexibleSpace` with floating frosted circular Back, Share, and Wishlist Heart buttons, collapsing to a white bar with the product name and plain icons without circles.

### 6.5 Swipeable Multi-Image Lightbox (`_GalleryZoomScreen`)

- Upgraded from single-image viewer to a horizontal `PageView.builder` wrapped per page in `InteractiveViewer(maxScale: 4)`.
- Displays top-right Close button and bottom-center `'${index + 1} / ${images.length}'` pill.

### 6.6 Pinned-CTA `FilterBottomSheet`

- Uses `Column` with `Expanded(SingleChildScrollView(...))` for Sort, Price Range, Category, and Size sections, plus a **sticky non-scrolling bottom action bar** (`Reset` outlined + `Apply filters` primary) resting cleanly inside `SafeArea(top: false)`.

### 6.7 Checkout Progress Header & Collapsible Item Strip

- **3-Step Indicator:** `1 Bag` (done) → `2 Checkout` (active) → `3 Confirmed` (upcoming), connected by thin `1px` hairlines (`#000000` for completed, `#ECECEC` for pending).
- **Collapsible Order Items:** Shows a compact row with up to 4 overlapping/spaced `44×56` thumbnails, `"N items"`, total, and a `"View"` toggle expanding the full itemized list on demand.

### 6.8 `AtelierGlassSurface` & Floating Frosted `StickyBottomBar`

- **`AtelierGlassSurface` (`lib/widgets/atelier_glass_surface.dart`):** Reusable glass container supporting real blur (`blurEnabled: true`, default `blurSigma: 24, opacity: 0.82`) and list-safe simulated glass (`AtelierGlassSurface.lightweight(...)`, `blurEnabled: false, opacity: 0.86`) with vertical sheen gradient, `1px` specular white rim, and ambient shadow.
- **`StickyBottomBar(floating: true)` (`lib/widgets/sticky_bottom_bar.dart`):** The button floats above the nav bar with nothing painted behind it. The Bag tab always shows it; the Wishlist shows it only while items are selected. Notices above the button bring their own `AtelierGlassSurface`, because the items scroll behind them.
- **`StickyBottomBar(floating: false)` (default):** Used on pushed screens (`CheckoutScreen`, standalone `ShoppingBagScreen(showBackButton: true)`), rendering a docked sheet (`BorderRadius.vertical(top: Radius.circular(AppRadius.sheet))`) cleanly clearing the system gesture bar.
