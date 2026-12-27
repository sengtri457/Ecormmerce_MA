# MA Atelier — Design System v2 (Quiet Luxury Editorial)

**Status:** Approved for phased implementation  
**Date:** 2026-12-27  
**Baseline Commit:** `b9ff1a2` (`origin/development`, post PRs `#68`–`#76`)  
**Supersedes:** Early Figma handoff draft in `docs/UI_SPEC_HANDOFF.md` (visual tokens, typography, and component anatomy only; engineering architecture and backend contracts remain unchanged)  
**Companion Plan:** [2026-12-27-ui-ux-v2-editorial-redesign-plan.md](plans/2026-12-27-ui-ux-v2-editorial-redesign-plan.md)

---

## 1. Overview & Brand Positioning

PRs `#68`–`#76` established a strong functional and accessibility floor: WCAG AA contrast compliance, 44px+ touch targets (`MinTapArea`), `Semantics`, reduced-motion handling, haptics, autofill hints, exact variant matching, cached images (`AppImage`), inline size chips, gallery zoom, active filter chips, sticky Bag/Checkout CTAs, Bakong KHQR safety guards, and Cash on Delivery (`CashDueSlip`).

Design System v2 elevates that functional baseline into a cohesive **Quiet Luxury Editorial** mobile storefront—prioritizing photography, calm warm-neutral surfaces, restrained typography, and tactile commerce micro-interactions.

### 1.1 Unified Brand Identity

| Surface | Previous State | v2 Standard |
| --- | --- | --- |
| Header / Splash logo | `assets/images/logoDevs.png` (hanger graphic reading "Dev Clothes") | **`AtelierWordmark`** typographic wordmark reading **`MA ATELIER`** |
| App title & copy | Mixed `MA Studio`, `MA Atelier`, and `Dev Clothes` | Unified **`MA Atelier`** / **`MA ATELIER`** (matching `PublicStoreSettings.storeName`) |
| Accent strategy | Heavy terracotta nav pill + bright `#D32F2F` promo boxes | Warm alabaster canvas, Obsidian ink, muted editorial promos, terracotta reserved as a rare signature accent |

### 1.2 E-Commerce Design Inspirations

| Reference App | Aesthetic / Domain | Patterns Adopted in `ecormmerce_ma` |
| --- | --- | --- |
| **COS / Massimo Dutti** | Quiet Luxury Minimalist Editorial | Warm alabaster canvas (`#FAF9F6`), full-bleed `4:5` Home hero with collapsing translucent top bar, serif Title Case headings, sleek docked frosted bottom navigation, generous vertical rhythm |
| **FARFETCH / SSENSE** | Multi-Brand Luxury Boutique | Borderless `3:4` studio-tinted product cards (`#F2EFEA`) with color swatch preview dots, brand-first eyebrow hierarchy, full-bleed PDP gallery with Hero zoom |
| **ZARA / H&M Studio** | Lookbook & Fast Visual Discovery | Asymmetric 2-column editorial bento category grid, 2-tap Quick-Add (`+`) directly from product grids opening `SizePickerBottomSheet`, recent + trending search discovery overlay |
| **Apple Store / Shop (Shopify)** | Frictionless Checkout & Fulfillment | 3-step checkout progress indicator, collapsible Order Items thumbnail strip, accordion Promo/Notes disclosures, smooth animated free-shipping progress bar, tactile KHQR/COD status cards |
| **Nike / Lululemon** | Tactile Mobile Micro-Interactions | Surface-scoped `Hero` transitions (Grid → PDP), spring heart-bounce on Wishlist toggle, `"ADD TO BAG"` → `"ADDED ✓"` button confirmation state, tap-active-tab scroll-to-top |

---

## 2. Verified Color System & WCAG 2.1 AA Contrast Matrix

All tokens target `lib/helpers/app_colors.dart` and the new semantic theme extension `lib/helpers/atelier_theme.dart` (`ThemeExtension<AtelierThemeTokens>`), preparing the app for future theme variants while keeping call sites clean.

### 2.1 Core Palette Tokens

#### Surfaces

| Token | Hex | Role |
| --- | --- | --- |
| `background` | `#FAF9F6` | Warm Alabaster app scaffold canvas |
| `white` | `#FFFFFF` | Elevated cards, bottom sheets, dialogs, sticky footers |
| `surfaceLight` | `#F6F4F0` | Warm Linen secondary surface (inputs, chips, summary cards) |
| `surfaceSubtle` | `#F2EFEA` | Studio photo backdrop for `3:4` product frames and recessed states |
| `tagBg` | `#FBF1EE` | Warm blush tint for low-stock / alert status chips |

#### Ink & Neutrals

| Token | Hex | Role |
| --- | --- | --- |
| `black` / `textPrimary` | `#111111` | Obsidian ink for headings, primary CTAs, active nav icon, and `CashDueSlip` background (keep `AppColors.black` alias mapped to `#111111` so existing callers inherit Obsidian cleanly) |
| `darkGrey` | `#27272A` | Secondary dark surface / tonal contrast ink |
| `textSecondary` | `#4A4A52` | Body copy, subtitles, secondary labels |
| `textMuted` | `#57534E` | Captions, metadata, SKUs, timestamps |
| `placeholder` | `#615D58` | Input hints, strikethrough original prices, inactive glyphs |

#### Borders & Hairlines

| Token | Hex | Role |
| --- | --- | --- |
| `border` | `#E8E4DD` | Default `1px` warm hairline divider and card outline |
| `borderLight` | `#EFECE6` | Subtle nested divider / pill border |
| `borderDark` | `#D5CFC4` | Outlined button border and light-swatch ring |

#### Accents & Status

| Token | Hex | Role |
| --- | --- | --- |
| `terracotta` / `activeNav` | `#864433` | Signature accent (low-stock urgent tag, active nav indicator dot, splash progress bar); never heavy full-width blocks |
| `saleRed` | `#B43B2A` | Standardized across **all** discount pills (`ProductCard`, `ProductGalleryCarousel`, `WishlistItemCard`), active discount rows, and inactive nav badges |
| `alertRed` | `#C62828` | Strictly destructive actions and error messages (validation errors, out-of-stock, cancel/log-out) |
| `success` | `#1F6F4A` | Confirmed payment, free-shipping unlocked, `"ADDED ✓"` accent |
| `starGold` | `#E5A93C` | Filled rating stars |
| `starUnrated` | `#D1D5DB` | Unfilled rating stars |
| `googleBlue` | `#4285F4` | Reserved for Google branding if social auth is reintroduced |

#### Photo Scrim

| Token | Value | Role |
| --- | --- | --- |
| `photoScrim` | `LinearGradient(topCenter → bottomCenter, [0x26000000, 0x8C000000, 0xCC000000], stops: [0, 0.4, 1])` | Ensures white editorial copy remains legible over photography |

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

| Foreground Token | `#FFFFFF` (`white`) | `#FAF9F6` (`background`) | `#F6F4F0` (`surfaceLight`) | `#F2EFEA` (`surfaceSubtle`) | `#FBF1EE` (`tagBg`) |
| --- | --- | --- | --- | --- | --- |
| `textPrimary` (`#111111`) | `18.88:1` | `17.94:1` | `17.19:1` | `16.46:1` | `17.01:1` |
| `textSecondary` (`#4A4A52`) | `8.78:1` | `8.34:1` | `7.99:1` | `7.65:1` | `7.91:1` |
| `textMuted` (`#57534E`) | `7.63:1` | `7.25:1` | `6.95:1` | `6.65:1` | `6.87:1` |
| `placeholder` (`#615D58`) | `6.53:1` | `6.20:1` | `5.95:1` | `5.70:1` | `5.88:1` |
| `terracotta` (`#864433`) | `7.27:1` | `6.91:1` | `6.62:1` | `6.34:1` | `6.55:1` |
| `saleRed` (`#B43B2A`) | `5.83:1` | `5.54:1` | `5.31:1` | `5.09:1` | `5.26:1` |
| `alertRed` (`#C62828`) | `5.62:1` | `5.34:1` | `5.12:1` | `4.90:1` | `5.06:1` |
| `success` (`#1F6F4A`) | `6.12:1` | `5.81:1` | `5.57:1` | `5.34:1` | `5.51:1` |

> **Test gate:** Update `test/audit/accessibility_contrast_test.dart` to include `AppColors.background` (`#FAF9F6`) inside its `surfaces` map so regressions on the new scaffold canvas are caught automatically.

### 2.4 Badge Standardization Rule

- Use `AppColors.saleRed` (`#B43B2A`) for **all** discount/sale tags (`-20%`, `SALE`) and bottom-nav count badges (with `AppColors.white` text).
- Reserve `AppColors.alertRed` (`#C62828`) exclusively for **error states, validation feedback, out-of-stock indicators, and destructive actions** (`LOG OUT`, `CANCEL ORDER`, `DELETE`).
- On `CashDueSlip` and primary buttons, keep `AppColors.white` on `AppColors.black` (`#111111`, `18.88:1`).

---

## 3. 2-Font Typography System (`Playfair Display` + `Inter`)

### 3.1 Font Pairing & Asset Rules

Consolidate from 3 families (`Playfair Display`, `Poppins`, `Inter`) to **2 families**:
- **`Playfair Display`** — editorial display headlines, section titles, lookbook titles, and PDP product titles.
- **`Inter`** — all UI labels, navigation, body copy, metadata, buttons, badges, and numeric prices.
- **Remove `Poppins`** from `AppTypography` (and delete `assets/google_fonts/Poppins-SemiBold.ttf` + `OFL-Poppins.txt` during implementation).

> **Bundled font constraint (`test/core/app_fonts_test.dart`):** Every style in `AppTypography.all` must map to a `.ttf` shipped inside `assets/google_fonts/`. Currently bundled weights:
> - `PlayfairDisplay-Bold.ttf` (`w700`)
> - `Inter-Regular.ttf` (`w400`), `Inter-Medium.ttf` (`w500`), `Inter-SemiBold.ttf` (`w600`), `Inter-Bold.ttf` (`w700`)
>
> Keep all `Playfair Display` styles at `w700` to reuse the bundled asset directly. If a `w600` or `w500` serif weight is ever desired, bundle the matching `.ttf` file and update `OFL-PlayfairDisplay.txt` in the same change.

### 3.2 Type Scale & Casing Rules

| Style Token | Family | Size | Weight | Line Height | Tracking | Casing | Usage |
| --- | --- | --- | --- | --- | --- | --- | --- |
| `displayLarge` | Playfair Display | `30` | `w700` | `1.15` | `-0.4` | Title Case | Hero banner title, Sign In / Sign Up title, Order Placed headline |
| `displayMedium` | Playfair Display | `24` | `w700` | `1.20` | `-0.2` | Title Case | Editorial section titles, PDP product title, Lookbook titles |
| `displaySmall` | Playfair Display | `20` | `w700` | `1.25` | `-0.1` | Title Case | Empty states, sub-screen editorial titles |
| `headingLarge` | Inter | `18` | `w600` | `1.25` | `-0.2` | Title / Sentence | Screen headers, checkout totals |
| `headingMedium` | Inter | `15` | `w600` | `1.30` | `0.0` | Title / Sentence | Card headers, modal sheet titles |
| `headingSmall` | Inter | `13` | `w600` | `1.35` | `0.0` | Title / Sentence | Product card names, list row titles |
| `bodyLarge` | Inter | `15` | `w400` | `1.50` | `0.0` | Sentence | Long-form descriptions, policy text |
| `bodyMedium` | Inter | `14` | `w400` | `1.45` | `0.0` | Sentence | Form inputs, order details, secondary copy |
| `bodySmall` | Inter | `12` | `w400` | `1.35` | `0.0` | Sentence | Captions, metadata, SKUs, timestamps |
| `price` | Inter | `14` (`18` on PDP) | `w700` | `1.20` | `0.0` | Numeric | All prices, totals, discounts — **must** include `fontFeatures: [FontFeature.tabularFigures()]` |
| `formLabel` | Inter | `11` | `w700` | `1.20` | `+1.0` | **UPPERCASE** | Input headers, eyebrow section tags, brand labels |
| `button` | Inter | `13` | `w600` | `1.20` | `+1.2` | **UPPERCASE** | Primary/secondary CTA buttons |
| `badge` | Inter | `10` | `w600` | `1.15` | `+0.5` | **UPPERCASE** | Status pills, discount tags, bottom-nav labels |

### 3.3 Casing Discipline

- **Never** use `w800`/`w900` ALL-CAPS for product names or long section headings — this creates visual shouting and reduces scannability.
- Reserve **UPPERCASE + wide tracking** strictly for micro-labels (`10–11px` eyebrows, brand names, form labels) and CTA buttons.
- **Never** render legible UI copy smaller than `10px`.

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

### 4.2 Unified 3-Tier Corner Radius Scale (`AppRadius`)

Consolidate existing ad-hoc radii (`2, 3, 4, 6, 8, 12, 16, 20, 24, 999`) into one strict hierarchy:

| Token | Value | Role |
| --- | --- | --- |
| `none` | `0.0` | Edge-to-edge full-bleed heroes & PDP galleries |
| `control` / `sm` | `4.0` | Buttons, inputs, filter/size chips, badges |
| `card` / `md` | `8.0` | Product studio photo frames, bento tiles, summary cards |
| `sheet` / `xl` | `16.0` | Bottom sheets, dialogs, promo modals |
| `circular` | `999.0` | Color swatches, circular icon buttons, Quick-Add `+`, indicator dots |

*(Legacy aliases `xs`, `lg`, `pill` may remain temporarily for gradual migration but should not be introduced in new or redesigned widgets.)*

### 4.3 Elevation & Glass Surfaces

- **Default elevation is `0`.** Separate surfaces with tonal shift (`#FAF9F6` canvas → `#FFFFFF` elevated card or `#F2EFEA` photo backdrop) and subtle `1px` `AppColors.border` hairlines (`#E8E4DD`).
- **Frosted blur (`BackdropFilter` `sigmaX: 16, sigmaY: 16`)** is restricted strictly to:
  1. Docked bottom navigation bar (`#FAF9F6` at `0.88` alpha + `1px` top `AppColors.border` hairline).
  2. Floating circular Back / Share / Heart buttons over full-bleed PDP photography (`#FFFFFF` at `0.88` alpha).

---

## 5. Motion, Micro-Interactions & Accessibility Rules

### 5.1 Motion Tokens & Timings

All animations **must** check `MediaQuery.disableAnimationsOf(context)` and collapse to `Duration.zero` (or static resting state) when reduced motion is enabled.

| Interaction | Duration | Curve | Implementation |
| --- | --- | --- | --- |
| Tab cross-fade & tap feedback | `150ms` | `Curves.easeOut` | `AnimatedOpacity` / `AnimatedContainer` keeping `IndexedStack` state alive |
| Chip, underline, indicator dot | `200ms` | `Curves.easeOutCubic` | `AnimatedContainer` |
| Wishlist heart toggle bounce | `250ms` | `Curves.easeOutBack` | `ScaleTransition` (`1.0 → 1.22 → 1.0`) |
| Add to Bag confirmation morph | `300ms` (hold `1400ms`) | `Curves.easeOutCubic` | `AnimatedSwitcher` (`"ADD TO BAG"` → `"ADDED ✓"` then reset) |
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
- **Screen readers:** Explicit `Semantics` labels on icon buttons, swatches (`label: color.name, selected: isSelected`), gallery frames (`Photo X of Y`), nav items (`Bag, 3`), and `CashDueSlip` (`MergeSemantics`).
- **Text scaling & compact viewports:** Zero overflows at `320×568`, `360×640`, and `390×844` across `1.0x`, `1.3x`, and `1.6x` text scale (`test/audit/lifecycle_and_overflow_audit_test.dart`).

---

## 6. Core Component Specifications

### 6.1 `AtelierWordmark` (`lib/widgets/atelier_wordmark.dart`)

- Replaces all `assets/images/logoDevs.png` usages (Splash, Home, Category, Sign In, Sign Up).
- Displays `storeName` (defaulting to `'MA ATELIER'`) in crisp tracked typography (`Inter` or `Playfair Display` `w700`), with size presets (`compact` for AppBars, `display` for Splash).
- Accepts an optional `color` so it works cleanly on both translucent dark hero overlays and opaque alabaster headers.

### 6.2 Docked Frosted Navigation Bar (`lib/widgets/glass_nav_bar.dart`)

- Replaces the tall (`68px`) floating capsule + heavy terracotta pill to eliminate the `~160px` double-chrome stack on Wishlist and Shopping Bag.
- **Height:** `58–60px` content height + bottom `SafeArea`.
- **Surface:** Frosted `#FAF9F6` (`alpha: 0.88`, `sigmaX: 16, sigmaY: 16`) with a `1px` top `AppColors.border` hairline.
- **Tabs (unchanged order):** `Home`, `Category`, `Wishlist`, `Bag`, `Account`.
- **Active indicator:** Obsidian (`#111111`) filled icon + bold `10px` label + centered `4×4px` circular `AppColors.terracotta` dot below the label. Inactive tabs use `AppColors.textMuted` (`#57534E`) outlined icons + `10px` labels.
- **Badges:** `Badge.count` using `AppColors.saleRed` background + `AppColors.white` text (`5.83:1`).
- **Tap-active-tab:** Tapping the currently active tab invokes an optional `onReselect(index)` callback to animate that tab's `ScrollController` back to `0`.

### 6.3 Editorial `ProductCard` (`lib/widgets/product_card.dart`)

- **Image Frame:** `AspectRatio(3 / 4)` on `AppColors.surfaceSubtle` (`#F2EFEA`) with `AppRadius.md` (`8px`), no border stroke, wrapped in `Hero(tag: heroTag)` when `heroTag != null`.
- **Overlays:**
  - Top-left: compact `NEW` (`#111111`) and `-XX%` (`AppColors.saleRed`) pills (`AppRadius.sm`).
  - Top-right: circular heart button (`44×44` hit target, `32×32` soft frosted disc) with `250ms` spring bounce.
  - Bottom-right (optional `onQuickAdd`): compact circular `+` button (`44×44` hit target, `30×30` white disc with subtle hairline) opening `SizePickerBottomSheet` directly.
- **Metadata Stack (below image):**
  1. **Color swatch dots** (when `product.colors.length > 1`): up to 4 `10px` circles with `1px` `AppColors.borderDark` ring + `"+N"` overflow label.
  2. **Brand** (`formLabel`, uppercase, `AppColors.textMuted`, 1 line).
  3. **Title** (`headingSmall`, Title Case, `AppColors.textPrimary`, 1–2 lines).
  4. **Price row** (`price`, tabular figures; original price struck through in `AppColors.placeholder`).
  5. Compact star rating (omitted when `reviewCount == 0` so new drops feel uncluttered).

### 6.4 Collapsing `SliverAppBar` (Home & PDP)

- **Home:** Starts translucent over the full-bleed `4:5` hero (white wordmark + search trigger + optional photo scrim), transitioning smoothly on scroll to solid `#FAF9F6` with Obsidian ink and a `1px` `AppColors.border` bottom hairline.
- **PDP:** Full-bleed `4:5` swipeable gallery inside `SliverAppBar.flexibleSpace` with floating frosted circular Back, Share, and Wishlist Heart buttons, collapsing to a crisp `#FAF9F6` bar showing the short product title.

### 6.5 Swipeable Multi-Image Lightbox (`_GalleryZoomScreen`)

- Upgraded from single-image viewer to a horizontal `PageView.builder` wrapped per page in `InteractiveViewer(maxScale: 4)`.
- Displays top-right Close button and bottom-center `'${index + 1} / ${images.length}'` pill.

### 6.6 Pinned-CTA `FilterBottomSheet`

- Uses `Column` with `Expanded(SingleChildScrollView(...))` for Sort, Price Range, Category, and Size sections, plus a **sticky non-scrolling bottom action bar** (`RESET` outlined + `APPLY FILTERS` primary) resting cleanly inside `SafeArea(top: false)`.

### 6.7 Checkout Progress Header & Collapsible Item Strip

- **3-Step Indicator:** `1 Bag` (done) → `2 Checkout` (active) → `3 Confirmed` (upcoming), connected by thin `1px` hairlines (`#111111` for completed, `#E8E4DD` for pending).
- **Collapsible Order Items:** Shows a compact row with up to 4 overlapping/spaced `44×56` thumbnails, `"N items"`, total, and a `"View"` toggle expanding the full itemized list on demand.
