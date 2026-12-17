# [MOB-010] Build Bakong KHQR Payment screen, 3.5s verification polling, and Payment Success with Ship Date

- **GitHub Issue:** [#23](https://github.com/sengtri457/Ecormmerce_MA/issues/23)
- **Priority:** P1
- **Area:** Payment
- **Milestone:** M4 — Addresses, Checkout & KHQR Payment
- **Dependencies:** MOB-009
- **Target integration branch:** `development`
- **Backend reference:** `PaymentController.java` (`/api/v1/payments/khqr/**`), `BakongPaymentServiceImpl.java`, `KhqrPaymentResponse.java`

## Objective

Implement the complete Bakong KHQR payment flow (`initiate -> QR render + countdown -> rate-limit-safe verify polling -> Payment Successful with Estimated Ship Date & Refund Policy`).

## Current behavior

No KHQR payment screen or QR rendering exists in `Ecormmerce_MA`.

## Expected behavior

After order placement, `KhqrPaymentScreen` initiates KHQR payment, renders the EMVCo QR code (`qr_flutter`), counts down to `expiresAt`, polls `POST /api/v1/payments/khqr/verify/{orderId}` safely every `3.5` seconds, and upon `PAID` transitions to `PaymentSuccessScreen` displaying the order number, total paid, **`Estimated Ship Date: YYYY-MM-DD`**, and **`refundPolicySummary`**.

## Scope

- Create `lib/models/payment_models.dart` (`PaymentStatus`, `KhqrPayment`).
- Create `lib/repositories/payment_repository.dart`:
  - `initiateKhqr({required orderId, String? currency})` (`POST /api/v1/payments/khqr/initiate`)
  - `getPaymentStatus(orderId)` (`GET /api/v1/payments/khqr/status/{orderId}`)
  - `verifyPayment(orderId)` (`POST /api/v1/payments/khqr/verify/{orderId}`)
- Create `lib/controllers/khqr_payment_controller.dart`:
  - Maintains `MM:SS` countdown timer to `expiresAt`.
  - Polls `verifyPayment` at `>= 3500ms` intervals.
  - Handles `429 RATE_LIMIT_EXCEEDED` by backing off without crashing.
  - Stops all timers immediately on `dispose()`, timer expiry, or terminal state (`PAID`, `EXPIRED`, `CANCELLED`).
- Create `lib/screens/payment/khqr_payment_screen.dart`:
  - Renders `QrImageView` (`qr_flutter`) from `qrPayload`, amount + currency, `expiresAt` countdown, optional `Open in Bakong` button (`url_launcher`) when `deepLink != null`, manual `Check Payment Status` button (disabled during cooldown), and expired/cancel recovery actions.
- Create `lib/screens/payment/payment_success_screen.dart`:
  - Displays order number, total paid, **`Estimated Ship Date: YYYY-MM-DD`**, and **`refundPolicySummary`** from `StorefrontController.settings`.
  - Actions: `View Order Details` (`OrderDetailScreen`) and `Continue Shopping`.

## Technical notes (Verified Backend Constraints)

- **CRITICAL Currency Rule (`BakongPaymentServiceImpl.java:96-99`):** `initiateKhqrPayment` throws `400 Bad Request` (`"Requested currency must match order payment currency."`) if `"KHR"` is passed for a `"USD"` order. Always omit `currency` (or pass `order.currency`).
- **Verify Cooldown:** `PAYMENT_VERIFY_COOLDOWN_MS=3000`; polling faster returns `429`. Always space automatic & manual checks by `>= 3500ms`.
- **Explicit Exclusion:** Do NOT implement live delivery map, courier GPS tracking, or payment webhooks (not in backend v1).

## Acceptance criteria

- [ ] `KhqrPaymentController` never sends mismatched currency on `/initiate`.
- [ ] QR code, amount, currency, and live countdown render cleanly from `KhqrPaymentResponse`.
- [ ] Automatic polling runs at `>= 3500ms` and cancels cleanly when leaving the screen or reaching `PAID`/`EXPIRED`/`CANCELLED`.
- [ ] `429 RATE_LIMIT_EXCEEDED` is handled gracefully without breaking polling or crashing UI.
- [ ] `PaymentSuccessScreen` shows `estimatedShipDate` and `refundPolicySummary` (zero courier tracking UI).

## Test plan

- [ ] Unit tests for `KhqrPayment.fromJson`.
- [ ] Unit tests for `KhqrPaymentController` polling interval (`>= 3500ms`), `429` cooldown recovery, expiry stop, and `PAID` stop using fake async timers.
- [ ] Widget tests for `KhqrPaymentScreen` and `PaymentSuccessScreen`.

## Definition of Done

- [ ] Implemented and reviewed.
- [ ] Tests pass with commands recorded.
- [ ] PR targets `development` (never `main`).
