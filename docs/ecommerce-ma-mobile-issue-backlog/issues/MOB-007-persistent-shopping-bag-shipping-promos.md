# [MOB-007] Integrate persistent Shopping Bag, server shipping estimates, move-to-wishlist, and promo validation

- **GitHub Issue:** [#20](https://github.com/sengtri457/Ecormmerce_MA/issues/20)
- **Priority:** P1
- **Area:** Cart
- **Milestone:** M3 — Wishlist, Bag & Promotions
- **Dependencies:** MOB-002, MOB-005
- **Target integration branch:** `development`
- **Backend reference:** `CartController.java` (`/api/v1/cart/**`), `CartResponse.java`, `CartItemResponse.java`, `PromotionController.java` (`POST /api/v1/promotions/validate`), `ValidatePromotionRequest.java`

## Objective

Replace local `cart.json` and client-side promo math in `MockDataService` with live backend cart persistence, server-calculated shipping estimates (`$2.50` / free `>= $100.00`), atomic move-to-wishlist, and live promo code validation.

## Current behavior

`MockDataService` pre-seeds 2 items from `assets/json/cart.json`, hardcodes promo codes (`FIRST20`, `VIP10`, `SAVE100`), pre-fills `'FIRST20'` in `ShoppingBagScreen`, and lacks a visible Move-to-Wishlist button in `BagItemCard`. Checkout shows a mock `#MA-99214` dialog.

## Expected behavior

Authenticated users manage a persistent server cart with live stock validation, server-computed shipping/totals, atomic move-to-wishlist, real promo validation, and checkout navigation to `CheckoutScreen`.

## Scope

- Upgrade `lib/models/cart_item.dart` (`CartModel` with `estimatedSubtotal`, `estimatedShippingFee`, `freeShippingThreshold`, `estimatedTotal`, `currency`, `pricingNote`; `CartItem` with `id` UUID, `variantId` UUID, `productId` `int`, `sku`, `colorName`, `colorHex`, `size`, `displayUnitPrice`, `originalPrice`, `lineTotal`, `availableStock`, `available`, `selected`).
- Create `lib/models/promotion_validation.dart` (`PromotionValidation`).
- Create `lib/repositories/cart_repository.dart` and `lib/repositories/promotion_repository.dart`.
- Create `lib/controllers/cart_controller.dart` (auto-sync on sign-in, clear on sign-out, rollback on error, clear applied promo if selected subtotal changes).
- Wire `ShoppingBagScreen`, `BagItemCard`, `BagOrderSummary`, `BagPromoCodeInput`, `QuantityPickerBottomSheet`, and `MainNavScreen` bag badge:
  - Toggle item selection (`PUT /api/v1/cart/items/{id}`) and select-all (`PATCH /api/v1/cart/select-all?selected=...`).
  - Cap quantity updates to `item.availableStock`.
  - Add visible **Move to Wishlist** action on `BagItemCard` calling `POST /api/v1/cart/items/{cartItemId}/move-to-wishlist`.
  - Remove pre-filled `'FIRST20'` default; validate promo codes via `POST /api/v1/promotions/validate`.
  - Route `PROCEED TO CHECKOUT` to `CheckoutScreen` (prompting `SignInScreen(returnOnSuccess: true)` if unauthenticated).

## Technical notes (Verified Backend Constraints)

- **CRITICAL DTO Field Name:** `ValidatePromotionRequest.java` expects **`{ "code": "...", "subtotal": 120.00 }`** — the field is **`subtotal`**, NOT `orderSubtotal` (which is misstated in `docs/FLUTTER_MOBILE_INTEGRATION_GUIDE.md`).
- Shipping estimate: backend computes `$2.50` standard fee and `$0.00` when selected subtotal `<= $0.00` or `>= $100.00`.

## Acceptance criteria

- [ ] Cart items, selection state, and quantities persist via `/api/v1/cart/**`.
- [ ] `PromotionRepository` sends `{ "code": ..., "subtotal": ... }` and surfaces `discountAmount` and server `message`.
- [ ] `BagItemCard` exposes a working Move-to-Wishlist button using the atomic `/move-to-wishlist` endpoint.
- [ ] `BagOrderSummary` displays `estimatedSubtotal`, `estimatedShippingFee`, `freeShippingThreshold` progress, and `estimatedTotal`.
- [ ] `PROCEED TO CHECKOUT` opens `CheckoutScreen`.

## Test plan

- [ ] Unit tests for `CartModel` / `CartItem` / `PromotionValidation` JSON parsing.
- [ ] Unit tests verifying `PromotionRepository` sends `"subtotal"` (not `"orderSubtotal"`).
- [ ] Unit & widget tests for `CartController` and `ShoppingBagScreen`.

## Definition of Done

- [ ] Implemented and reviewed.
- [ ] Tests pass with commands recorded.
- [ ] PR targets `development` (never `main`).
