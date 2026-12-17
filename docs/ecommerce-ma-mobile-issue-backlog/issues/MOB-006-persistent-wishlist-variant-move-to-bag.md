# [MOB-006] Integrate persistent Wishlist with variant-aware move-to-bag

- **GitHub Issue:** [#19](https://github.com/sengtri457/Ecormmerce_MA/issues/19)
- **Priority:** P1
- **Area:** Wishlist
- **Milestone:** M3 — Wishlist, Bag & Promotions
- **Dependencies:** MOB-002, MOB-005
- **Target integration branch:** `development`
- **Backend reference:** `WishlistController.java` (`/api/v1/wishlist/**`), `WishlistItemResponse.java`

## Objective

Replace in-memory `wishlistProductIds` in `MockDataService` with authenticated backend persistence (`GET/POST/DELETE /api/v1/wishlist/**`) and variant-aware Move-to-Bag from `WishlistScreen`.

## Current behavior

`MockDataService.wishlistProductIds` is pre-seeded with `{1, 5}` in memory with no auth guard and no backend sync. `SizePickerBottomSheet` only selects a size string rather than a `variantId` UUID.

## Expected behavior

Authenticated users load their server-persisted wishlist with active `variants`, toggle favorites across screens (`WishlistCheckResponse` / optimistic toggle with rollback), and move items to their shopping bag using a real `variantId` UUID. Guests are prompted to sign in before mutating wishlist state.

## Scope

- Create `lib/models/wishlist_item.dart` (`WishlistItem` with `productId`, `productUuid`, `title`, `brand`, `basePrice`, `originalPrice`, `discountPercent`, `rating`, `reviewCount`, `primaryImageUrl`, `inStock`, `List<ProductVariant> variants`, `addedAt`).
- Create `lib/repositories/wishlist_repository.dart`:
  - `GET /api/v1/wishlist` (paginated)
  - `POST /api/v1/wishlist/{productId}`
  - `DELETE /api/v1/wishlist/{productId}`
  - `GET /api/v1/wishlist/check/{productId}`
- Create `lib/controllers/wishlist_controller.dart` (auto-loads on sign-in, clears on sign-out, supports optimistic toggle with rollback on failure).
- Wire `WishlistScreen`, `WishlistItemCard`, `SizePickerBottomSheet`, and `MainNavScreen` wishlist badge:
  - Prompt `SignInScreen(returnOnSuccess: true)` when unauthenticated.
  - Resolve selected `(size, color)` to `variants[].id` (`variantId` UUID) before calling `CartController.addToCart`.

## Acceptance criteria

- [ ] Wishlist items sync across app restarts and login sessions via backend APIs.
- [ ] Guests tapping favorite/wishlist are prompted to sign in cleanly.
- [ ] Moving an item to bag from `WishlistScreen` resolves a real `variantId` UUID from `WishlistItemResponse.variants`.
- [ ] `GlassFloatingNavBar` wishlist badge reflects live `WishlistController` count.

## Test plan

- [ ] Unit tests for `WishlistItem.fromJson` (including `variants`) and `WishlistController` toggle/rollback.
- [ ] Widget tests for `WishlistScreen` (authenticated list, empty state, guest prompt, size-to-variant move-to-bag).

## Definition of Done

- [ ] Implemented and reviewed.
- [ ] Tests pass with commands recorded.
- [ ] PR targets `development` (never `main`).
