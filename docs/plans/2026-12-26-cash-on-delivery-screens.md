# Cash on Delivery Screens Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Let a shopper choose cash on delivery at checkout, see exactly how much cash to have ready, and follow or cancel that order.

**Architecture:** The backend sends the list of payment methods, and `CheckoutController` holds the shopper's choice. A cash order skips the KHQR screen and opens a new confirmation screen. One new widget, `CashDueSlip`, shows the amount on that screen and in the order details until the order is delivered. No new packages, repositories or app-wide controllers.

**Tech Stack:** Flutter 3.41.6 / Dart 3.11, `ChangeNotifier` + `AppScope`, `RadioGroup`, `flutter_test`.

**Spec:** `docs/plans/2026-12-26-dual-payment-khqr-and-cod.md` in the backend folder `D:/Sv23/Flutter/MA/ecommerce-MA-backend`, plus the "Design" and "Backend contract" sections below.

## Status of the backend (26 Dec 2026)

Only Task 1 of 7 in the backend plan is written, and it is not committed. It adds the method names and settings, but no API returns or accepts them yet. The screens can be built and tested now with fake data. **Cash orders cannot work for real until backend Tasks 2 to 5 are merged and running.** Until then this app version keeps working as today, with KHQR only.

## Design

### Direction

The app is black, white and quiet, with Playfair Display for display text, Poppins for headings and Inter for everything else. That stays. The one bold element is the **cash slip**: a solid black slip with the amount in large white Playfair. It takes the place the QR card has in the KHQR flow, because for a cash order the amount is the thing the shopper needs at the door.

| Token | Value | Used for |
|---|---|---|
| `AppColors.black` | `#000000` | Slip background, selected radio |
| `AppColors.white` | `#FFFFFF` | Page, text on the slip |
| `AppColors.border` | `#ECECEC` | Card outlines, line between the two methods |
| `AppColors.textSecondary` | `#52525B` | Descriptions |
| `AppColors.textMuted` | `#595959` | Unavailable method |

- Existing titles and buttons are capitals, so new section titles and buttons are too. All other new text is sentence case.
- Content is left aligned. No motion is added.
- Rejected: a green tick in a circle (nothing is paid yet, so it would mislead), one card per method (the methods are one choice, so they share one card), and a perforated ticket edge (decoration only).

### Checkout: choose a method

```text
PAYMENT METHOD
┌────────────────────────────────────────┐
│ (•)  Cash on delivery                  │
│      Pay $84.50 in cash when your      │
│      order arrives.                    │
│ ────────────────────────────────────── │
│ ( )  Bakong KHQR              (greyed) │
│      Bakong is temporarily unavailable │
└────────────────────────────────────────┘
...
[        PLACE ORDER • $84.50            ]
```

Rows keep the backend's order. The whole row is tappable. An unavailable method stays visible, cannot be chosen, and shows the backend's reason.

### Order placed

```text
              ORDER PLACED
Pay when it arrives
Nothing to pay now. Have the cash ready
for the courier.
┌████████████████████████████████████████┐
█ Cash to have ready                     █
█ $84.50                                 █
█ About 346,500 riel                     █
█ ────────────────────────────────────── █
█ Order MA-20261226-001                  █
└████████████████████████████████████████┘
What happens next
1  We pack your order
   Estimated ship date: 2026-12-29
2  The courier brings it to you
   Sokha Vannak, +855 12 345 678
   No. 42, Preah Norodom Blvd, Phnom Penh
3  You pay in cash
   Hand over $84.50 when it arrives.

You can cancel from the order details while
we are still preparing it.
[          VIEW ORDER DETAILS            ]
[          CONTINUE SHOPPING             ]
```

The steps are numbered because they really happen in this order.

### Order details and history

- **Details:** the same slip sits under the summary card while cash is due. It disappears once the order is delivered, cancelled or refunded.
- **History:** a small chip reads `Pay $84.50 in cash on delivery`.

## Backend contract

Field names inside each method are not fixed in the backend plan, so this plan fixes them. The backend must match this:

```json
"availablePaymentMethods": [
  { "method": "CASH_ON_DELIVERY", "enabled": true,  "isDefault": true,  "unavailableReason": null },
  { "method": "BAKONG_KHQR",      "enabled": false, "isDefault": false, "unavailableReason": "Bakong is temporarily unavailable." }
]
```

- Returned by `GET /storefront/settings` and `POST /checkout/preview`. Extra fields such as `label` are ignored.
- `POST /checkout/preview` without `paymentMethod` must keep working and use the default method. The app never sends it there, because the price does not depend on the method and a disabled method would return 409.
- `POST /checkout/place-order` accepts `"paymentMethod": "CASH_ON_DELIVERY"`. A disabled method returns 409 `PAYMENT_METHOD_UNAVAILABLE`.
- A cash order returns `status: PROCESSING`, `paymentMethod: CASH_ON_DELIVERY`, `paymentExpiresAt: null`.
- **Release order:** app versions before this plan send no method and always open the KHQR screen. Do not make cash the default on the backend until shoppers have the new version.

## Global Constraints

- Branch `feat/cash-on-delivery` from the latest `origin/development`; one PR to `development`. Never touch `main`. No AI attribution in commits or the PR.
- Work in a separate worktree. The user's own folder has uncommitted work; do not change it.
- Method codes, exactly: `BAKONG_KHQR`, `CASH_ON_DELIVERY`. Labels, exactly: `Bakong KHQR`, `Cash on delivery`.
- An empty or missing `availablePaymentMethods` means an older backend: show KHQR only and send no `paymentMethod`.
- Riel is always shown as "About", rounded to the nearest 100, using the order's `exchangeRate`. Write the word `riel`; the `៛` sign is not in the bundled fonts.
- Do not state anything the backend does not provide: no courier phone call, no inspecting items first, no delivery date (it is a ship date).
- Touch targets are at least 44 px, choices use `HapticFeedback.selectionClick()`, and nothing overflows at 320 px width or 2x text.
- Light testing: run only the named test files in each task, and the full suite once at the end. Live checks in Chrome only, no emulator.

## Review Focus

1. The chosen method becomes unavailable between opening checkout and placing the order: the shopper chooses again; the app never switches them silently to another method. (Tasks 1 and 2)
2. A retry after a lost connection: same method keeps the same idempotency key, a different method gets a new one, so no duplicate order. (Task 2)
3. The old backend sends no method list: checkout looks and works as it does today. (Tasks 1 and 2)
4. A cash order still in `PROCESSING`: no refund button, no "Invoices & Receipts" entry and no "PAY NOW", because nothing was paid. (Tasks 1 and 4)
5. No exchange rate, or a currency other than USD: the riel line is hidden, never "0 riel". (Task 1)

## File Structure

| File | Responsibility |
|---|---|
| Create `lib/models/payment_method.dart` | Method enum, option parsing, rule for which method is selected |
| Create `lib/widgets/cash_due_slip.dart` | The black slip |
| Create `lib/screens/checkout/widgets/payment_method_selector.dart` | The card with both methods |
| Create `lib/screens/payment/cash_order_placed_screen.dart` | Confirmation for a cash order |
| Modify models, `CheckoutController`, `CheckoutRepository`, checkout, order detail, order history, cancel dialog, policy sheets | Listed per task |

---

### Task 1: Payment method rules

**Files:**
- Create: `lib/models/payment_method.dart`
- Modify: `lib/models/checkout_models.dart` (`CheckoutPreview`, `CheckoutOrder`), `lib/models/storefront_models.dart` (`PublicStoreSettings`), `lib/models/order_models.dart`, `lib/helpers/currency_helper.dart`, `lib/controllers/order_controller.dart:110`
- Test: create `test/models/payment_method_test.dart`; modify `test/currency_helper_test.dart`, `test/models/order_refund_models_test.dart`, `test/audit/copy_and_policy_consistency_test.dart:54`, `test/screens/orders_and_profile_ux_test.dart`

**Interfaces:**
- Produces:
  - `enum PaymentMethod { bakongKhqr, cashOnDelivery }` with `String apiValue`, `String label`, `static PaymentMethod? tryParse(String? raw)`
  - `class PaymentMethodOption { final PaymentMethod method; final bool enabled; final bool isDefault; final String? unavailableReason; }` with a const constructor (named parameters, `enabled = true`, `isDefault = false`) and `static List<PaymentMethodOption> listFromJson(Object? raw)`
  - `PaymentMethod? resolvePaymentMethod(List<PaymentMethodOption> options, PaymentMethod? chosen)`
  - `List<PaymentMethodOption> availablePaymentMethods` (default `const []`) on `CheckoutPreview` and `PublicStoreSettings`
  - `bool get isCashOnDelivery` on `CheckoutOrder`, `OrderSummary`, `OrderDetail`
  - `bool get isCashDue` on `OrderSummary`, `OrderDetail`
  - `bool get isRefundableStatus` on `OrderDetail`
  - `bool matches(OrderSummary order)` on `OrderFilter`
  - `static String? CurrencyHelper.formatRiel(num usd, double? exchangeRate, {String currency = 'USD'})`

- [ ] **Step 1: Write the failing tests**

```dart
// test/models/payment_method_test.dart
const cash = PaymentMethodOption(method: PaymentMethod.cashOnDelivery, isDefault: true);
const khqr = PaymentMethodOption(method: PaymentMethod.bakongKhqr);
const khqrOff = PaymentMethodOption(
  method: PaymentMethod.bakongKhqr, enabled: false, unavailableReason: 'Down');

test('parses options, both boolean spellings, and skips unknown methods', () {
  final options = PaymentMethodOption.listFromJson([
    {'method': 'CASH_ON_DELIVERY', 'enabled': true, 'default': true},
    {'method': 'BAKONG_KHQR', 'enabled': false, 'isDefault': false, 'unavailableReason': 'Down'},
    {'method': 'CREDIT_CARD', 'enabled': true},
  ]);
  expect(options.map((o) => o.method), [PaymentMethod.cashOnDelivery, PaymentMethod.bakongKhqr]);
  expect(options.first.isDefault, isTrue);
  expect(options.last.enabled, isFalse);
  expect(options.last.unavailableReason, 'Down');
  expect(PaymentMethodOption.listFromJson(null), isEmpty);
});

test('selects the default, keeps a choice, and never replaces a lost choice', () {
  expect(resolvePaymentMethod([khqr, cash], null), PaymentMethod.cashOnDelivery);
  expect(resolvePaymentMethod([khqr, cash], PaymentMethod.bakongKhqr), PaymentMethod.bakongKhqr);
  expect(resolvePaymentMethod([khqrOff, cash], PaymentMethod.bakongKhqr), isNull);
  expect(resolvePaymentMethod([khqrOff], null), isNull);
  expect(resolvePaymentMethod([khqr], null), PaymentMethod.bakongKhqr); // no default sent
  expect(resolvePaymentMethod(const [], null), PaymentMethod.bakongKhqr); // older backend
});

// test/currency_helper_test.dart
expect(CurrencyHelper.formatRiel(84.5, 4100), '346,500 riel');
expect(CurrencyHelper.formatRiel(1149, 4100), '4,710,900 riel');
expect(CurrencyHelper.formatRiel(84.5, null), isNull);
expect(CurrencyHelper.formatRiel(84.5, 0), isNull);
expect(CurrencyHelper.formatRiel(84.5, 4100, currency: 'KHR'), isNull);
```

In `order_refund_models_test.dart`, for an `OrderDetail` with `paymentMethod: 'CASH_ON_DELIVERY'`, check each status:

| Status | `canCancel` | `isCashDue` | `isRefundEligible()` | `canPayNow()` |
|---|---|---|---|---|
| processing | true | true | false | false |
| readyForPickup, dispatched, outForDelivery | false | true | false | false |
| delivered | false | false | true | false |
| cancelled, refunded | false | false | false | false |

Also check that a KHQR order in `processing` still has `canCancel == false`, `isCashDue == false`, `isRefundEligible() == true`. In `orders_and_profile_ux_test.dart`, add an undelivered cash order to the receipts test and expect it is not listed. In the copy test, change the expected label to `Cash on delivery`.

- [ ] **Step 2: Run them and see them fail**

Run: `flutter test test/models/payment_method_test.dart test/currency_helper_test.dart test/models/order_refund_models_test.dart test/audit/copy_and_policy_consistency_test.dart test/screens/orders_and_profile_ux_test.dart`
Expected: FAIL (undefined names, old label).

- [ ] **Step 3: Implement the interfaces above**

- `resolvePaymentMethod`: empty list → `bakongKhqr`; a choice returns itself if enabled, otherwise `null`; no choice → the enabled default, else the first enabled option, else `null`.
- `isCashDue`: cash order in `processing`, `readyForPickup`, `dispatched` or `outForDelivery`.
- `isRefundableStatus`: cash orders only when `delivered`; others use `status.isRefundEligibleStatus`. `isRefundEligible` uses it.
- `OrderFilter.matches`: `false` for `receipts` when `order.isCashDue`; otherwise the current status rule. `OrderController._fetchMatching` calls it.
- `paymentMethodLabel(raw)` uses `PaymentMethod.tryParse(raw)?.label` and keeps its fallback.

- [ ] **Step 4: Run the Step 2 command again.** Expected: PASS.

- [ ] **Step 5: Commit** `feat(checkout): add payment method options and cash order rules`

### Task 2: Choose the payment method at checkout

**Files:**
- Create: `lib/screens/checkout/widgets/payment_method_selector.dart`
- Modify: `lib/repositories/checkout_repository.dart`, `lib/controllers/checkout_controller.dart`, `lib/core/di/app_scope.dart:116` (`createCheckoutController`), `lib/screens/checkout/checkout_screen.dart` (replaces `_buildPaymentMethodCard`; button at line 520; refund line at 478)
- Modify fakes that implement `CheckoutRepository`: `test/helpers/fake_app_dependencies.dart`, `test/controllers/checkout_controller_test.dart`, `test/controllers/race_conditions_test.dart`, `test/screens/checkout_screen_test.dart`
- Test: `test/repositories/checkout_repository_test.dart`, `test/controllers/checkout_controller_test.dart`, `test/screens/bag_and_checkout_ux_test.dart`

**Interfaces:**
- Consumes: Task 1 names.
- Produces:
  - `CheckoutRepository.placeOrder({..., String? paymentMethod})`; `previewCheckout` is unchanged
  - `CheckoutController({..., List<PaymentMethodOption> initialPaymentMethods = const []})`, given `storefrontController.settings.availablePaymentMethods` by `createCheckoutController`
  - `List<PaymentMethodOption> get paymentMethods` (preview's list, or the initial one before a preview), `PaymentMethod? get selectedPaymentMethod`, `void selectPaymentMethod(PaymentMethod method)`
  - `PaymentMethodSelector({required List<PaymentMethodOption> options, required PaymentMethod? selected, required double total, required ValueChanged<PaymentMethod>? onChanged})`
  - `FakeCheckoutRepository.paymentMethods` (`List<PaymentMethodOption>`, default `const []`), returned in its preview. For `CASH_ON_DELIVERY` its `placeOrder` returns `status: 'PROCESSING'`, that method, `paymentExpiresAt: null` and `exchangeRate: 4100`

- [ ] **Step 1: Write the failing tests**

Repository:
- `placeOrder sends the payment method`: the body has `'paymentMethod': 'CASH_ON_DELIVERY'`; with `null` the key is absent.

Controller:
- `same method keeps the key, another method gets a new one`: a failed `placeOrder` followed by a retry reuses the key; after `selectPaymentMethod(PaymentMethod.cashOnDelivery)` the next call has a different key.
- `refreshing the preview keeps the key`: fail, `loadPreview`, retry; same key.
- `a method that was tried and then lost must be chosen again`: default KHQR, `placeOrder` fails with 409, the next preview has KHQR disabled; expect `selectedPaymentMethod` is `null`, not cash.
- `an older backend gets no payment method`: empty options; the repository receives `null`.

Screen (options: cash default and enabled, KHQR disabled with reason `Bakong is temporarily unavailable.`):
- `shows both methods and explains the unavailable one`: both labels and the reason are found; tapping `Bakong KHQR` leaves cash selected.
- `an older backend shows KHQR only`: `Cash on delivery` is not found, and `You get a QR code to scan after placing the order.` is.
- `no method left blocks the order`: both disabled; the button reads `CHOOSE A PAYMENT METHOD` and its `onPressed` is `null`.

- [ ] **Step 2: Run them and see them fail**

Run: `flutter test test/repositories/checkout_repository_test.dart test/controllers/checkout_controller_test.dart test/controllers/race_conditions_test.dart test/screens/checkout_screen_test.dart test/screens/bag_and_checkout_ux_test.dart`
Expected: FAIL (undefined names).

- [ ] **Step 3: Implement the repository and controller**

- `buildInputSignature` adds the selected method's `apiValue` as its last part, read inside the controller, so `loadPreview` and `placeOrder` always build the same signature.
- `placeOrder` remembers the selected method as the shopper's choice before sending. That is what makes a lost default require a new choice.
- `selectPaymentMethod` clears `placeOrderError`, notifies, and does nothing while an order is being placed.
- Send `paymentMethod` only when `paymentMethods` is not empty.

- [ ] **Step 4: Implement the selector and connect it**

- One white card, `AppRadius.card`, `AppColors.border`. Inside: `RadioGroup<PaymentMethod>` with one `RadioListTile` per option, a divider between them, and `enabled: false` for unavailable ones. Black when selected.
- With no options, show today's KHQR card unchanged (icon, name, description, no radio).
- Descriptions, exactly:
  - KHQR: `You get a QR code to scan after placing the order.`
  - Cash: `Pay {total} in cash when your order arrives.`
  - Unavailable: the backend's reason, or `Not available right now.` when it is empty.
- Pass `onChanged: null` while the order is being placed.
- Main button when nothing is selected: `CHOOSE A PAYMENT METHOD`, disabled. Otherwise unchanged.
- Refund line: `days from delivery.` for cash, `days from payment.` for KHQR.
- A 409 keeps using the existing `REFRESH PREVIEW` banner, which reloads the methods.

- [ ] **Step 5: Run the Step 2 command again.** Expected: PASS.

- [ ] **Step 6: Commit** `feat(checkout): let shoppers choose KHQR or cash on delivery`

### Task 3: Cash slip and "Order placed" screen

**Files:**
- Create: `lib/widgets/cash_due_slip.dart`, `lib/screens/payment/cash_order_placed_screen.dart`
- Modify: `lib/screens/checkout/checkout_screen.dart:181` (where the shopper goes after ordering)
- Test: create `test/screens/cash_on_delivery_test.dart`; modify `test/audit/lifecycle_and_overflow_audit_test.dart`

**Interfaces:**
- Consumes: `CheckoutOrder.isCashOnDelivery`, `CurrencyHelper.formatRiel`, `FakeCheckoutRepository.paymentMethods`.
- Produces:
  - `CashDueSlip({required double amount, required String currency, double? exchangeRate, required String orderNumber})`
  - `CashOrderPlacedScreen({required CheckoutOrder order})`

- [ ] **Step 1: Write the failing tests**

- `a cash order opens the order placed screen, not KHQR`: from `CheckoutScreen` with cash selected, tap the place order button; expect `CashOrderPlacedScreen` once and `KhqrPaymentScreen` never.
- `shows the cash to have ready`: order of 84.50 USD at rate 4100; expect `Cash to have ready`, `$84.50`, `About 346,500 riel`, the order number, the recipient and the address.
- `without a rate the riel line is hidden`: expect `find.textContaining('riel')` finds nothing.
- `VIEW ORDER DETAILS opens the order`: expect `OrderDetailScreen`.
- In the audit file, add `CashOrderPlacedScreen` to the `Checkout, Orders & KHQR screens have no overflow` test, using `_stressAddress()` data and a total of 1149.00.

- [ ] **Step 2: Run them and see them fail**

Run: `flutter test test/screens/cash_on_delivery_test.dart test/audit/lifecycle_and_overflow_audit_test.dart`
Expected: FAIL (undefined names).

- [ ] **Step 3: Implement `CashDueSlip`**

Full width, black, `AppRadius.card`, padding 20. In order:
1. `Cash to have ready`: `bodyMedium`, white.
2. The amount: `displayLarge` at 44, white, in a `FittedBox(fit: BoxFit.scaleDown)` aligned left. Add the currency code only when it is not USD.
3. `About {riel}`: `bodyMedium`, white; omitted when `formatRiel` returns `null`.
4. A 1 px line, white at 24% opacity.
5. `Order {orderNumber}`: `bodySmall`, white, `FontWeight.w600`.

Read it as one item with `MergeSemantics`.

- [ ] **Step 4: Implement `CashOrderPlacedScreen` and the routing**

- Use the copy and order from the "Order placed" wireframe exactly. The app bar matches `PaymentSuccessScreen`, with no back arrow. `Pay when it arrives` uses `displayMedium`; `What happens next` and the step titles use `headingSmall`.
- Leave out the ship date line when `estimatedShipDate` is empty, and the address lines when `shippingAddress` is `null`.
- Buttons: `VIEW ORDER DETAILS` and `CONTINUE SHOPPING`, with the same navigation as `PaymentSuccessScreen`.
- `_handlePlaceOrder` opens this screen when `order.isCashOnDelivery`, otherwise `KhqrPaymentScreen`. It decides from the order the backend returned, not from the shopper's tap.

- [ ] **Step 5: Run the Step 2 command again.** Expected: PASS.

- [ ] **Step 6: Commit** `feat(payment): add the cash order placed screen`

### Task 4: Order details, history and policy text

**Files:**
- Modify: `lib/screens/orders/order_detail_screen.dart` (body, `_buildSummaryCard`, `_buildActionsSection:515`, `_buildRefundPolicyCard:928`), `lib/screens/orders/order_history_screen.dart` (`_buildOrderCard`), `lib/screens/orders/widgets/cancel_order_dialog.dart`, `lib/widgets/policy_sheets.dart`
- Test: `test/screens/cash_on_delivery_test.dart`, `test/audit/copy_and_policy_consistency_test.dart`, `test/audit/lifecycle_and_overflow_audit_test.dart`

**Interfaces:**
- Consumes: `isCashDue`, `isCashOnDelivery`, `isRefundableStatus`, `CashDueSlip`, `PublicStoreSettings.availablePaymentMethods`.
- Produces: `CancelOrderDialog({required String orderNumber, bool isCashOnDelivery = false})`

- [ ] **Step 1: Write the failing tests**

- `a cash order being prepared shows the slip and can be cancelled`: status `processing`; expect `CashDueSlip` and `CANCEL ORDER`; expect no `PAY NOW` and no `REQUEST REFUND`.
- `a delivered cash order has no slip and can be refunded`: expect no `CashDueSlip`, no `Transaction ID`, and `REQUEST REFUND`.
- `cancelling a cash order does not mention paying`: open the dialog; expect `Cancel order MA-COD-1? You have not paid anything, so there is nothing to refund.`
- `history says how a cash order is paid`: expect `Pay $84.50 in cash on delivery` for `processing` and nothing similar for `delivered`.
- `policy text mentions cash only when the store offers it`: with cash enabled, expect `Pay with Bakong KHQR or cash on delivery. MA Atelier does not store card numbers on file.`; without it, today's text.
- In the audit file, add a cash order in `outForDelivery` to `initialOrders` and open its details.

- [ ] **Step 2: Run them and see them fail**

Run: `flutter test test/screens/cash_on_delivery_test.dart test/audit/copy_and_policy_consistency_test.dart test/audit/lifecycle_and_overflow_audit_test.dart`
Expected: FAIL.

- [ ] **Step 3: Implement**

- Details: put `CashDueSlip` straight after the summary card, 14 px below, when `detail.isCashDue`. Hide the `Transaction ID` row for cash orders, because `COD-{orderNumber}` only repeats the order number. Replace both remaining `status.isRefundEligibleStatus` checks with `detail.isRefundableStatus`.
- History: a chip in the style of the ship date chip with `Icons.payments_outlined`. Put both chips in one `Wrap`.
- Cancel dialog: the KHQR text stays as it is.
- Terms sheet, when cash is enabled, `Orders & Payment`: `Pay with Bakong KHQR when you order, or in cash when it arrives. Unpaid KHQR orders are cancelled automatically when the payment window closes.`

- [ ] **Step 4: Run the Step 2 command again.** Expected: PASS.

- [ ] **Step 5: Run everything once**

Run `flutter analyze` and `flutter test`.
Expected: no issues; every test passes except the skipped live ones.

- [ ] **Step 6: Commit** `feat(orders): show cash due, cancel and refund rules for cash orders`

- [ ] **Step 7: Look at it in Chrome**

Take screenshots of checkout (both methods; KHQR unavailable), the order placed screen and the order details, at 390 px and 320 px wide. Compare them with the wireframes and fix what differs. Use fake data if the backend is not ready, and say so in the PR.

- [ ] **Step 8: Push the branch and open one PR to `development`**

List what was not tested against the real backend.

## After backend Tasks 2 to 5 are merged

- [ ] Compare the real `/storefront/settings` and `/checkout/preview` replies with "Backend contract".
- [ ] In Chrome, place one cash order, check the slip, cancel it, and confirm the stock returns.
- [ ] Turn KHQR off in the admin settings while checkout is open, then place a KHQR order. Expect the banner, then a new choice.

## Not included

- Switching an existing unpaid KHQR order to cash. The backend plan has no endpoint for it; the shopper cancels and orders again.
- Admin screens for turning methods on and off.
- Cash limits, change requests ("I need change for $100") and delivery fees for cash. The backend plan has none of these.
