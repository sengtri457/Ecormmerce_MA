# [MOB-009] Build Checkout Preview and idempotent Order Placement flow

- **GitHub Issue:** [#22](https://github.com/sengtri457/Ecormmerce_MA/issues/22)
- **Priority:** P1
- **Area:** Checkout
- **Milestone:** M4 — Addresses, Checkout & KHQR Payment
- **Dependencies:** MOB-007, MOB-008
- **Target integration branch:** `development`
- **Backend reference:** `CheckoutController.java` (`/api/v1/checkout/preview`, `/api/v1/checkout/place-order`), `CheckoutPreviewResponse.java`, `CheckoutOrderResponse.java`

## Objective

Build `CheckoutScreen` backed by `POST /api/v1/checkout/preview` and idempotent `POST /api/v1/checkout/place-order` to display authoritative totals, estimated ship date, and refund policy notice before transitioning into Bakong KHQR payment.

## Current behavior

`ShoppingBagScreen._showCheckoutDialog()` clears selected cart items locally and shows a fake `#MA-99214` AlertDialog. No `CheckoutScreen` exists.

## Expected behavior

Customers review their selected shipping address, promo code, authoritative server subtotal/shipping/discount/total, `estimatedShipDate` (`YYYY-MM-DD`), and `refundWindowDays` notice via `/checkout/preview`, then place an order with a stable UUID v4 `Idempotency-Key` and navigate straight to `KhqrPaymentScreen`.

## Scope

- Create `lib/models/checkout_models.dart` (`CheckoutItemSnapshot`, `ShippingAddressSnapshot`, `CheckoutPreview`, `CheckoutOrder` including `estimatedShipDate`, `paymentExpiresAt`, `refundWindowDays`).
- Create `lib/repositories/checkout_repository.dart`:
  - `previewCheckout({required shippingAddressId, promoCode, notes})`
  - `placeOrder({required shippingAddressId, required idempotencyKey, promoCode, notes})` sending `Idempotency-Key` header.
- Create `lib/controllers/checkout_controller.dart`:
  - Generates one UUID v4 `Idempotency-Key` per checkout input signature (`shippingAddressId` + `promoCode` + `notes` + cart signature) and reuses it across retries; regenerates only when inputs change or a new checkout starts.
- Create `lib/screens/checkout/checkout_screen.dart`:
  - Auto-selects default address (or prompts to create/select via `SavedAddressesScreen`).
  - Triggers `/checkout/preview` on load and whenever address or promo changes.
  - Displays `Estimated Ship Date: YYYY-MM-DD` and `refundWindowDays` notice.
  - On Place Order (`201 Created`), refreshes `CartController` and pushes `KhqrPaymentScreen`.
  - Handles `409 Conflict` (insufficient stock / expired promo) and network retry cleanly.

## Acceptance criteria

- [ ] `CheckoutScreen` displays server-authoritative preview totals, `estimatedShipDate`, and refund window notice.
- [ ] `placeOrder` reuses the exact same UUID v4 `Idempotency-Key` on retry for identical inputs and generates a new key when inputs change.
- [ ] Successful order placement refreshes `CartController` and opens `KhqrPaymentScreen`.
- [ ] `409 Conflict` (e.g., stock shortage) surfaces clear actionable feedback.

## Test plan

- [ ] Unit tests for `CheckoutPreview` and `CheckoutOrder` DTO parsing.
- [ ] Unit tests for `CheckoutController` idempotency-key reuse on retry vs regeneration on input change.
- [ ] Widget tests for `CheckoutScreen` preview rendering and order placement navigation.

## Definition of Done

- [ ] Implemented and reviewed.
- [ ] Tests pass with commands recorded.
- [ ] PR targets `development` (never `main`).
