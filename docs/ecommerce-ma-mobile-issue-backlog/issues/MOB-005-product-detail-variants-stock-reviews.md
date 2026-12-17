# [MOB-005] Upgrade Product Detail with live SKU variants, stock validation, and verified-purchase reviews

- **GitHub Issue:** [#18](https://github.com/sengtri457/Ecormmerce_MA/issues/18)
- **Priority:** P1
- **Area:** Catalog
- **Milestone:** M2 — Catalog & Storefront
- **Dependencies:** MOB-002, MOB-004
- **Target integration branch:** `development`
- **Backend reference:** `PublicCatalogController.java` (`GET /api/v1/catalog/products/{id}`), `PublicReviewController.java`, `CustomerReviewController.java` (`/api/v1/products/{productId}/reviews/**`)

## Objective

Upgrade `Product` and `ProductDetailScreen` to support backend SKU variants (`variantId` UUID, live `stockQuantity`, `priceOverride`), related products, and authenticated verified-purchase reviews (list, summary, eligibility check, create, edit, delete).

## Current behavior

`Product` has only `colors` and `sizes` strings with no variant UUIDs or stock counts. `RateProductBottomSheet` updates an in-memory map with star rating only. Share only shows a SnackBar without copying to clipboard, and `ProductRecommendations` renders a non-interactive favorite icon.

## Expected behavior

`ProductDetailScreen` fetches full SKU variants, displays variant stock/price overrides, disables out-of-stock combinations, passes `variantId` UUID to cart operations, renders real public reviews & rating summaries, and gates Create/Edit/Delete reviews via `/api/v1/products/{productId}/reviews/me`.

## Scope

- Upgrade `lib/models/product.dart`:
  - Add `ProductImage` (`id`, `imageUrl`, `displayOrder`) and `ProductVariant` (`id` UUID, `sku`, `colorName`, `colorHex`, `size`, `stockQuantity`, `priceOverride`).
  - Add `uuidId`, `subcategoryId`, `variants`, `findVariant(colorName, size)`, `effectivePriceFor(variant)`, and `Product.fromApiJson(...)` (mapping `basePrice -> price`, sorted `images[].imageUrl`, derived `colors` and `sizes`).
- Create `lib/models/review_models.dart` (`ProductReview`, `ProductRatingSummary`, `CustomerProductReviewStatus`).
- Create `lib/repositories/review_repository.dart` (`getProductReviews`, `getRatingSummary`, `getMyReviewStatus`, `createReview`, `updateReview`, `deleteReview`).
- Wire `ProductDetailScreen`:
  - Fetch full detail (`GET /api/v1/catalog/products/{id}`) and related products (`GET /api/v1/catalog/products?categoryId=...&size=6`).
  - Resolve `(selectedColor, selectedSize) -> ProductVariant` (`variantId` UUID) for Add to Bag, display variant `priceOverride ?? basePrice`, and disable/badge out-of-stock variants (`stockQuantity <= 0`).
  - Wire real `Clipboard.setData` on Share and interactive wishlist toggles on `ProductRecommendations`.
- Upgrade `RateProductBottomSheet` and add a product reviews section:
  - Support `rating` (1.0–5.0), `title`, and `comment`.
  - Check `/api/v1/products/{productId}/reviews/me` when authenticated to show Create / Edit / Delete or explain `403` verified-purchaser rule (`PAID` or `DELIVERED` order required).

## Acceptance criteria

- [ ] `ProductDetailScreen` resolves an exact `variantId` UUID and prevents adding out-of-stock variants to the bag.
- [ ] Public reviews and rating distribution summary load for both guests and signed-in users.
- [ ] Verified purchasers can create, edit, and delete their review; non-purchasers see clear feedback instead of a crash on `403`/`409`.
- [ ] Share copies a real link/text via `Clipboard.setData`.

## Test plan

- [ ] Unit tests for `Product.fromApiJson` and `findVariant` / `effectivePriceFor`.
- [ ] Unit tests for `ReviewRepository` endpoints and `403`/`409` handling.
- [ ] Widget tests for `ProductDetailScreen` variant stock gating and `RateProductBottomSheet` validation.

## Definition of Done

- [ ] Implemented and reviewed.
- [ ] Tests pass with commands recorded.
- [ ] PR targets `development` (never `main`).
