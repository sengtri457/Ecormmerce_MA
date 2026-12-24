# UX P0 Blockers (#47–#52) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Fix the six P0 issues that break or mislead shoppers in filtering, wishlist, product detail, sign-up, KHQR payment and policy copy.

**Architecture:** Local fixes inside existing screens, one task per GitHub issue. There are no new packages, controllers or repositories. Two pieces of UI move to shared files because a second screen now needs them: the cancel-order dialog and the privacy sheet. One small helper turns `PublicStoreSettings` into policy copy.

**Tech Stack:** Flutter 3.41.6 / Dart 3.11, `ChangeNotifier` + `AppScope`, `khqr_sdk`, `flutter_test`.

**Spec:** GitHub issues #47, #48, #49, #50, #51, #52 (tracker #62), `sengtri457/Ecormmerce_MA`. This plan replaces Tasks 1–6 of `docs/plans/2026-12-23-mobile-ui-ux-audit-and-improvements.md`. Tasks 7–15 there (#53–#61) are not covered and need their own plans.

## Where this plan departs from the issues

Each claim was checked against the code, the sibling backend repo and throwaway widget tests on 2026-12-24.

| Issue says | What is true | This plan does |
|---|---|---|
| #48: the nav bar covers the Wishlist footer; add `isEmbeddedInNav` and `+ 88` padding | `extendBody: true` already feeds the nav height to `SafeArea`. At 390×844 with a 34 px inset, the button ends at y=710, the nav starts at y=734 and the tap works. The real cover is the SnackBar: since Flutter 3.41 a SnackBar **with an action never auto-dismisses**. 60 s after one add, it still blocks the footer button. | Sets `persist: false` on all five action SnackBars. No flag and no padding (88 px more would leave a blank band). A regression test pins the footer position. |
| #51: add `REGENERATE QR` to the expired state | `BakongPaymentServiceImpl.initiateKhqrPayment` returns 409 "Order payment window has expired." for every expired order, and `PaymentExpiryWorker` then cancels the order. The button could never succeed. | Expired state explains that the reservation ended and gives the support contact. `REGENERATE QR` stays on the corrupt-QR overlay, where it works. |
| #51: tell shoppers the order "stays reserved in Order History" | It is reserved only until `expiresAt` (15 minutes by default). | The dialog names the deadline. |
| #49: add `findExactVariant`, make `findVariant` delegate | Two names for one behaviour. | `findVariant` itself becomes exact. `stockFor` (no callers, returns 99 for a missing combination) is deleted. |
| #49: only `findVariant` picks the wrong SKU | The PDP size sheet also lets shoppers change **color**, but the PDP discards it. | PDP switches to `showForVariant` and applies both values. |
| #52: show the model-size line only when metadata supplies it | Neither the app model nor the backend has such a field. | The line is removed. |

## Global Constraints

- Follow `contribution.md`. Branch `fix/ux-p0-blockers` from the latest `origin/development`; PR against `development`. Never check out, pull, push or target `main`.
- Commits: `<type>: <imperative summary>` with no scope, because none of the scopes listed in `contribution.md` covers app code. No AI attribution in the subject, body or trailers.
- Stage files by name, never `git add .`. Never force-push.
- Work in a separate worktree so uncommitted local changes in the main checkout stay out of these commits.
- Imports use `package:ecormmerce_ma/...` (existing spelling).
- No new dependencies.
- Never send `currency` to KHQR initiate, and never poll verification faster than every 3.5 s.
- Tests use `buildFakeAppHarness()`. New fake behaviour is an opt-in field on the existing fake, like `failReads`.
- Before every commit: `flutter analyze` prints `No issues found!`. Before the PR: `flutter test` passes (baseline on clean `development`: 224 passed, 6 skipped, about 4 minutes).
- `Closes #N` does not close issues on merge to `development`. Close #47–#52 by hand and tick #62.

## Review Focus

1. Payment is confirmed while the "leave payment" dialog is open: the shopper lands on Payment Success, and Back must not return to the QR. (Task 5)
2. Cancelling fails (offline, or 409 because payment just landed): stay on the QR, show the error, keep polling. (Task 5)
3. The product detail request fails: the ADD TO BAG lock must release. (Task 3)
4. A variant has an empty color name: it must stay purchasable under exact matching. (Task 3)
5. Sign-up from an auth gate needs email confirmation: the shopper returns to Sign In, and signing in still resumes the original action. (Task 4)

## File Structure

| File | Change |
|---|---|
| `lib/helpers/store_policy_copy.dart` | Create: shipping/refund copy from `PublicStoreSettings` |
| `lib/widgets/policy_sheets.dart` | Create: `showPrivacySheet` (moved from Profile), `showTermsSheet` |
| `lib/screens/orders/widgets/cancel_order_dialog.dart` | Create: `CancelOrderDialog` (moved from Order Detail) |
| `test/helpers/fake_app_dependencies.dart` | Modify: opt-in fake behaviours, listed per task |
| Other screens and widgets | Modify, listed per task |

---

### Task 1: Category filter opens the catalog (#47)

**Files:**
- Modify: `lib/screens/catalog/filter_bottom_sheet.dart:263-281`
- Test: `test/screens/category_filter_navigation_test.dart`

- [ ] **Step 1: Write the failing test**

Pump `CategoryScreen` with `buildFakeAppHarness()` after `storefrontController.bootstrap()`, at 390×844.

```dart
testWidgets('applying filters from Category opens the catalog and closes the sheet', ...
  await tester.tap(find.byTooltip('Filter'));
  await tester.pumpAndSettle();
  await tester.ensureVisible(find.text('APPLY FILTERS'));
  await tester.tap(find.text('APPLY FILTERS'));
  await tester.pumpAndSettle();
  expect(find.byType(ProductListScreen), findsOneWidget);
  expect(find.text('FILTER & SORT'), findsNothing);
```

- [ ] **Step 2: Run it**

Run: `flutter test test/screens/category_filter_navigation_test.dart`
Expected: FAIL, 0 `ProductListScreen` found.

- [ ] **Step 3: Move `Navigator.pop(context)` to the first line of the APPLY FILTERS `onPressed`**

The callbacks stay as they are. `widget` and the state fields are still readable in the same synchronous call.

- [ ] **Step 4: Run the new test and `test/screens/product_list_screen_test.dart`**

Expected: PASS.

- [ ] **Step 5: Commit** — `fix: close filter sheet before opening results (#47)`

---

### Task 2: Wishlist footer, bulk add and undo (#48)

**Files:**
- Modify: `lib/widgets/app_button.dart` (`styleFrom`)
- Modify: `lib/screens/wishlist/wishlist_screen.dart:187-263, 525-552, 575-585`
- Modify: `lib/screens/wishlist/widgets/wishlist_item_card.dart:343`
- Modify (`persist: false`): `lib/screens/bag/shopping_bag_screen.dart:182`, `lib/screens/product/product_detail_screen.dart:513`, `lib/screens/wishlist/widgets/size_picker_bottom_sheet.dart:278`
- Modify: `test/helpers/fake_app_dependencies.dart`
- Test: `test/screens/wishlist_ux_test.dart`
- Update `MOVE TO BAG` → `ADD TO BAG`: `test/screens/shopping_bag_screen_test.dart:522`, `test/screens/wishlist_screen_test.dart:311,326`

**Interfaces:**
- Produces: `AppButton(isLoading: true)` keeps its brand background, so the spinner is visible (Tasks 3 and 5 rely on it). `FakeCartRepository.addItemGate` (`Completer<void>?`, awaited at the start of `addItem`) and `FakeCartRepository.addItemCalls` (`int`).

- [ ] **Step 1: Add the two fake fields, then write the tests**

Pump `MainNavScreen` signed in, with product 101 in the wishlist, at 390×844 and a bottom inset of 34. Open the tab with `find.byTooltip('Favorite')`.

```dart
testWidgets('footer button sits above the floating nav bar', ...
  final button = tester.getRect(find.widgetWithText(AppButton, 'GO TO BAG'));
  final nav = tester.getRect(find.byType(GlassFloatingNavBar));
  expect(button.bottom, lessThanOrEqualTo(nav.top));

testWidgets('add-to-bag SnackBar goes away and frees the footer', ...
  await tester.tap(find.text('ADD TO BAG'));
  await tester.pumpAndSettle();
  expect(find.byType(SnackBar), findsOneWidget);
  await tester.pump(const Duration(seconds: 5));
  await tester.pumpAndSettle();
  expect(find.byType(SnackBar), findsNothing);
  expect(find.widgetWithText(AppButton, 'GO TO BAG (1)').hitTestable(), findsOneWidget);

testWidgets('bulk add ignores a second tap and shows a visible spinner', ...
  harness.cartRepo.addItemGate = Completer<void>();
  await tester.tap(find.text('SELECT ALL'));
  await tester.pump();
  final center = tester.getCenter(find.text('ADD (1) TO BAG'));
  await tester.tapAt(center);
  await tester.pump();
  await tester.tapAt(center);
  await tester.pump();
  expect(harness.cartRepo.addItemCalls, 1);
  final spinner = find.byType(CircularProgressIndicator);
  expect(spinner, findsOneWidget);
  final button = tester.widget<ElevatedButton>(
    find.ancestor(of: spinner, matching: find.byType(ElevatedButton)));
  expect(button.style!.backgroundColor!.resolve({WidgetState.disabled}), AppColors.black);
  harness.cartRepo.addItemGate!.complete();
  await tester.pumpAndSettle();

testWidgets('swipe removes the item and UNDO restores it', ...
  await tester.drag(find.byType(Dismissible), const Offset(-500, 0));
  await tester.pumpAndSettle();
  expect(harness.wishlistRepo.items, isEmpty);
  await tester.tap(find.text('UNDO'));
  await tester.pumpAndSettle();
  expect(harness.wishlistRepo.items.single.productId, 101);
```

- [ ] **Step 2: Run them**

Run: `flutter test test/screens/wishlist_ux_test.dart`
Expected: the footer-position test PASSES (it guards against regressions); the other three FAIL.

- [ ] **Step 3: Implement**

- `AppButton`: `disabledBackgroundColor: isLoading ? bgColor : null`. The rest of #59 stays out of scope.
- Add `persist: false` to all five SnackBars that have a `SnackBarAction`. In the size picker and Bag, set it on the same SnackBar whose action is conditional.
- `WishlistItemCard`: change the label to `ADD TO BAG`. Leave the `onMoveToBag` parameter name.
- `_WishlistScreenState`: add `bool _isBulkAdding = false`. `_addSelectedToBag` returns early when it is true, sets it before the loop, and clears it in `finally` if mounted. Pass `isLoading: _isBulkAdding` to the `ADD (N) TO BAG` button.
- `onRemove`: capture the messenger before the await. On success, show `Removed "${item.title}" from wishlist` with action `UNDO` (`persist: false`) that calls `wishlist.addProduct(item.toProduct())`; if that returns false, show `wishlist.errorMessage ?? 'Unable to restore item.'`. Show it only after `removeProduct` completes, because `addProduct` rejects a product with a pending request. Stop clearing `_selectedVariants`, so an undone item keeps its chosen size.

- [ ] **Step 4: Update the three old labels, then run**

Run: `flutter test test/screens/wishlist_ux_test.dart test/screens/wishlist_screen_test.dart test/screens/shopping_bag_screen_test.dart`
Expected: PASS.

- [ ] **Step 5: Commit** — `fix: dismiss action snackbars, lock bulk add, add undo (#48)`

---

### Task 3: Never add the wrong variant (#49)

**Files:**
- Modify: `lib/models/product.dart:127-152`
- Modify: `lib/screens/product/product_detail_screen.dart:66-75, 103-215, 256-285, 419-530, 547-552, 688-712`
- Modify: `lib/screens/product/widgets/product_bottom_bar.dart`
- Modify: `test/helpers/fake_app_dependencies.dart`
- Test: `test/screens/product_detail_variant_ux_test.dart`, `test/models/storefront_dto_test.dart`
- Update: `test/screens/product_detail_screen_test.dart:245-260`, `test/integration/customer_journey_e2e_test.dart:69-80`, `test/screens/recommendations_ui_test.dart:125-135`

**Interfaces:**
- Consumes: `FakeCartRepository.addItemGate`, `addItemCalls` (Task 2).
- Produces: `ProductVariant? Product.findVariant({required String colorName, required String size})` (exact match; an empty argument matches anything), `ProductVariant? get firstAvailableVariant`, `ProductBottomBar.isLoading` and `.isUnavailable` (both `bool`, default `false`), `FakeCatalogRepository.detailGate` (`Completer<void>?`) and `.failDetail` (`bool`, throws a 503 `ApiException` from `getProductById`).

- [ ] **Step 1: Write the failing model tests**

Product variants: Black/S stock 0, Black/M stock 5, Ivory/L stock 4.

```dart
expect(product.findVariant(colorName: 'Ivory', size: 'M'), isNull);
expect(product.findVariant(colorName: 'ivory', size: 'l')!.colorName, 'Ivory');
expect(product.firstAvailableVariant!.size, 'M');
// every variant out of stock -> first variant; no variants -> null
```

- [ ] **Step 2: Write the failing widget tests, using the same product**

```dart
testWidgets('opens on the first in-stock variant', ...
  expect(find.text('ADD TO BAG'), findsOneWidget);
  expect(find.text('ONLY 5 LEFT'), findsOneWidget);

testWidgets('a missing combination is UNAVAILABLE and cannot be added', ...
  tester.widget<ProductColorSelector>(find.byType(ProductColorSelector))
      .onColorSelected('Ivory');            // Ivory + M does not exist
  await tester.pumpAndSettle();
  await tester.tap(find.text('UNAVAILABLE'));
  await tester.pumpAndSettle();
  expect(harness.cartRepo.addItemCalls, 0);

testWidgets('choosing a color in the size sheet updates the page color', ...
  // open the sheet, tap ChoiceChip 'Ivory', tap 'SELECT SIZE'
  expect(find.text('COLOR: IVORY'), findsOneWidget);
  // ADD TO BAG -> the cart item's variantId is the Ivory/L id

testWidgets('double tap adds once and confirms what was actually added', ...
  // gate addItem; tap ADD TO BAG twice at the same point;
  // call onColorSelected('Ivory') while pending; release the gate
  expect(harness.cartRepo.addItemCalls, 1);
  expect(find.textContaining('(Black, M)'), findsOneWidget);

testWidgets('ADD TO BAG is locked while variants load', ...
  // detailGate pending -> spinner in ProductBottomBar, no 'ADD TO BAG' text
  // complete the gate -> 'ADD TO BAG' is back

testWidgets('a failed detail request releases the lock', ...
  // failDetail = true -> 'ADD TO BAG' is shown after settling

testWidgets('a variant with an empty color name can be bought', ...
  // single variant: colorName '', size 'M', stock 3; tap ADD TO BAG
  expect(harness.cartRepo.addItemCalls, 1);
```

- [ ] **Step 3: Run both files**

Run: `flutter test test/screens/product_detail_variant_ux_test.dart test/models/storefront_dto_test.dart`
Expected: FAIL (`firstAvailableVariant` is not defined).

- [ ] **Step 4: Implement the model**

Delete both fallbacks at the end of `findVariant` and return `null`. Delete `stockFor`. Add `firstAvailableVariant`: first in-stock variant, else first variant, else `null`.

- [ ] **Step 5: Implement the screen**

- `initState`: take color and size from `firstAvailableVariant` when there is one; otherwise keep today's defaults.
- Add `bool _hasUserSelection`, set to true in the color callback, the size callback and the picker result.
- `_loadProductDetailAndReviews`: call `setState` with the product as soon as `detailFuture` completes, before awaiting reviews, so slow reviews do not hold the buy button. Clear `_isLoadingDetail` there; it is set to true wherever `shouldFetchRemote` is true. In that `setState`, re-select `firstAvailableVariant` if the previous product had no variants or `_hasUserSelection` is false. This replaces the two "not in the new list → first" blocks.
- `_openSizePicker`: use `SizePickerBottomSheet.showForVariant` with `initialSize` and `initialColor`; apply `result.size` and `result.color`.
- `_handleAddToCart`: set `_isAddingToBag` around the `cartController.addItem` call only, clearing it in `finally` if mounted. Capture the quantity before the await. Build the SnackBar from `variant.colorName` and `variant.size`, skipping empty values.
- `ProductBottomBar`: `isLoading: _isLoadingDetail || _isAddingToBag`, `isUnavailable: _product.hasVariants && selectedVariant == null`. Label priority is `UNAVAILABLE`, `OUT OF STOCK`, `ADD TO BAG`. An unavailable selection also disables the stepper.

- [ ] **Step 6: Update the three existing tests**

They assume the page opens on out-of-stock S.
- `product_detail_screen_test.dart`: assert `ONLY 3 LEFT` first. Open the picker from `find.text('M').first`, drag by `Offset(0, 44)` to S, confirm, and expect `OUT OF STOCK` twice. Pick M again and continue.
- `customer_journey_e2e_test.dart` and `recommendations_ui_test.dart`: delete the picker steps, since M is now preselected. Keep `expect(find.text('ONLY 5 LEFT'), findsOneWidget)` in the first.

- [ ] **Step 7: Run**

Run: `flutter test test/screens/product_detail_variant_ux_test.dart test/models/storefront_dto_test.dart test/screens/product_detail_screen_test.dart test/integration/customer_journey_e2e_test.dart test/screens/recommendations_ui_test.dart test/widgets_test.dart test/rating_feature_test.dart`
Expected: PASS.

- [ ] **Step 8: Commit** — `fix: match variants exactly and lock add to bag (#49)`

---

### Task 4: Sign-up returns to where the shopper was (#50)

**Files:**
- Create: `lib/widgets/policy_sheets.dart`
- Modify: `lib/screens/auth/sign_up_screen.dart`, `lib/screens/auth/sign_in_screen.dart:60-86, 194-203`
- Modify: `lib/screens/profile/widgets/profile_login_prompt.dart:86` (it wipes the stack too; the issue does not list it)
- Modify: `lib/screens/profile/user_profile_screen.dart:272-346` (move the privacy sheet out)
- Modify: `lib/widgets/app_text_field.dart`, `test/helpers/fake_app_dependencies.dart`
- Test: `test/screens/auth_flow_ux_test.dart`

**Interfaces:**
- Produces: `SignUpScreen({bool returnOnSuccess = false})`, `AppTextField.helperText` (`String?`), `void showPrivacySheet(BuildContext, PublicStoreSettings)`, `void showTermsSheet(BuildContext, PublicStoreSettings)`, `FakeAuthRepository.requireEmailConfirmation` (`bool`; `signUp` then returns a null user and `requiresEmailConfirmation: true`), `FakeAuthRepository.lastResetEmail` (`String?`).

- [ ] **Step 1: Write the failing tests**

Start each gate test as a guest on `ProductDetailScreen` (product 101), then tap `ADD TO BAG` → `Sign Up`.

```dart
testWidgets('sign-up from an auth gate returns to the product and finishes the add', ...
  // fill the form, tick the checkbox, tap CREATE ACCOUNT
  expect(find.byType(ProductDetailScreen), findsOneWidget);
  expect(find.byType(MainNavScreen), findsNothing);
  expect(deps.cartController.totalQuantity, 1);

testWidgets('email confirmation returns to Sign In, which still resumes the add', ...
  // requireEmailConfirmation = true; submit; now on SignInScreen; sign in
  expect(find.byType(ProductDetailScreen), findsOneWidget);
  expect(deps.cartController.totalQuantity, 1);

testWidgets('terms start unticked and submitting explains why', ...
  expect(tester.widget<Checkbox>(find.byType(Checkbox)).value, isFalse);
  // valid form, unticked, tap CREATE ACCOUNT
  expect(find.text('You must accept the terms and conditions'), findsOneWidget);
  expect(deps.authController.isLoggedIn, isFalse);

testWidgets('sign-up shows the password rule and opens both policies', ...
  expect(find.text('At least 8 characters, no spaces'), findsOneWidget);
  // tap 'Terms of Service' -> 'TERMS OF SERVICE'; close it
  // tap 'Privacy Policy' -> 'PRIVACY & SECURITY'

testWidgets('Forgot? opens a prefilled dialog and validates inline', ...
  // type 'bad' as the email, tap 'Forgot?'
  expect(find.text('RESET PASSWORD'), findsOneWidget);
  // tap 'SEND LINK'
  expect(find.text('Please enter a valid email address'), findsOneWidget);
  expect(harness.authRepo.lastResetEmail, isNull);
  // enter 'a@b.com' in the dialog, tap 'SEND LINK'
  expect(harness.authRepo.lastResetEmail, 'a@b.com');
```

- [ ] **Step 2: Run them**

Run: `flutter test test/screens/auth_flow_ux_test.dart`
Expected: FAIL.

- [ ] **Step 3: Implement**

- `SignUpScreen`: on success, if `returnOnSuccess && Navigator.canPop(context)`, pop with `true`; otherwise keep today's reset to `MainNavScreen`. The email-confirmation path is unchanged.
- `SignInScreen`: await `SignUpScreen(returnOnSuccess: widget.returnOnSuccess)`; if it returns `true` and `returnOnSuccess` is set, pop with `true`. `ProfileLoginPrompt` passes `returnOnSuccess: true`.
- Terms: `_agreeTerms = false`. Enable `CREATE ACCOUNT` whenever auth is not loading, so the existing `termsError` SnackBar can appear. Lay the sentence out as a `Wrap` of texts, with `Terms of Service` and `Privacy Policy` tappable and underlined.
- `policy_sheets.dart`: move `_showPrivacySheet` and `_policyBullet` here unchanged and call them from Profile. `showTermsSheet` uses the same layout, title `TERMS OF SERVICE`, and three bullets:
  - `Orders & Payment`: `Orders are paid with Bakong KHQR and reserved until the payment window shown at checkout closes. Unpaid orders are cancelled automatically.`
  - `Refunds`: `settings.refundPolicySummary`
  - `Contact`: `'${settings.storeName}: ${settings.supportEmail} · ${settings.supportPhone}'`
- `AppTextField.helperText` goes to `InputDecoration.helperText`.
- Reset dialog: a private `StatefulWidget` in `sign_in_screen.dart` that owns and disposes its controller, as the cancel-order dialog does. Title `RESET PASSWORD`, actions `CANCEL` and `SEND LINK`. It pops the trimmed email; `_handleForgotPassword` then runs the existing `resetPassword` and SnackBar code with that value.

- [ ] **Step 4: Run**

Run: `flutter test test/screens/auth_flow_ux_test.dart test/screens/auth_screens_test.dart test/screens/orders_refunds_profile_screen_test.dart test/wireframe_and_checkout_test.dart`
Expected: PASS.

- [ ] **Step 5: Commit** — `fix: return to the gated action after sign-up (#50)`

---

### Task 5: Honest KHQR exit, cancel and expiry (#51)

**Files:**
- Create: `lib/screens/orders/widgets/cancel_order_dialog.dart` (move `_CancelOrderDialog` from `order_detail_screen.dart:954-1031`, rename to `CancelOrderDialog`)
- Modify: `lib/screens/payment/khqr_payment_screen.dart`
- Modify (`SafeArea`): `lib/screens/checkout/checkout_screen.dart:303`, `lib/screens/payment/payment_success_screen.dart:51`, `lib/screens/orders/order_detail_screen.dart:268`
- Modify: `test/helpers/fake_app_dependencies.dart`
- Test: `test/screens/khqr_payment_ux_test.dart`
- Update: `test/integration/customer_journey_e2e_test.dart:288-289`

**Interfaces:**
- Consumes: visible loading spinner in `AppButton` (Task 2); existing `OrderController.cancelOrder(String, {String? note})`, `.isCancelling`, `.actionError`.
- Produces: `CancelOrderDialog({required String orderNumber})`, which pops the note (`String`, may be empty) or `null` when the order is kept. `FakeOrderRepository.failCancel` (`bool`, throws a 409 `ApiException` with message `Orders can only be cancelled by the customer while payment is pending.`), `FakePaymentRepository.startExpired` (`bool`).

- [ ] **Step 1: Write the failing tests**

Seed one `PAYMENT_PENDING` order in `initialOrders`. Push `KhqrPaymentScreen` from a host page showing the text `HOST`. The fake returns PAID on the first poll, so stay under 3.5 s unless payment is the point.

```dart
testWidgets('back asks before leaving an active payment', ...
  await tester.tap(find.byIcon(Icons.arrow_back_ios_new));
  await tester.pumpAndSettle();
  expect(find.text('LEAVE PAYMENT?'), findsOneWidget);
  // 'STAY' -> still on KhqrPaymentScreen; back again, 'LEAVE' -> HOST
  // repeat once with the system back: tester.binding.handlePopRoute()

testWidgets('PAY LATER leaves without a dialog and keeps the order', ...
  // tap 'PAY LATER & RETURN TO STORE' -> HOST
  expect(harness.orderRepo.orders['ord-1']!.status, OrderStatus.paymentPending);

testWidgets('CANCEL ORDER confirms, cancels and returns to the store', ...
  // tap 'CANCEL ORDER' -> 'CONFIRM CANCEL' -> HOST
  expect(harness.orderRepo.orders['ord-1']!.status, OrderStatus.cancelled);
  expect(find.text('Order cancelled.'), findsOneWidget);

testWidgets('a failed cancel stays on the QR and keeps polling', ...
  // failCancel = true; CANCEL ORDER -> CONFIRM CANCEL
  expect(find.byType(KhqrCardWidget), findsOneWidget);
  expect(find.textContaining('while payment is pending'), findsOneWidget);
  // pump 4 s -> PaymentSuccessScreen, because the poll was still running

testWidgets('payment confirmed behind the exit dialog lands on success', ...
  // open the exit dialog, pump 4 s, settle
  expect(find.byType(PaymentSuccessScreen), findsOneWidget);
  expect(find.text('LEAVE PAYMENT?'), findsNothing);
  // tap 'CONTINUE SHOPPING' -> HOST
  expect(find.byType(KhqrPaymentScreen, skipOffstage: false), findsNothing);

testWidgets('expired payment explains the outcome and leaves freely', ...
  // startExpired = true
  expect(find.text('PAYMENT EXPIRED'), findsOneWidget);
  expect(find.textContaining('concierge@ma-atelier.test'), findsOneWidget);
  expect(find.text('REGENERATE QR'), findsNothing);
  // back -> HOST with no dialog

testWidgets('last button clears a 34 px bottom inset on each screen', ...
  // 390x844, inset 34; drag each scroll view to its end
  // KHQR 'CANCEL ORDER', Checkout 'BACK TO SHOPPING BAG',
  // PaymentSuccess and OrderDetail 'CONTINUE SHOPPING'
  expect(tester.getRect(lastButton).bottom, lessThanOrEqualTo(844 - 34));
```

- [ ] **Step 2: Run them**

Run: `flutter test test/screens/khqr_payment_ux_test.dart`
Expected: FAIL.

- [ ] **Step 3: Implement the KHQR screen**

- Inside the body's `ListenableBuilder`, wrap the content in `PopScope(canPop: !needsConfirm)`, where `needsConfirm` is `controller.payment != null && !controller.isTerminal`. The AppBar back button calls `Navigator.maybePop`.
- Exit dialog (`showDialog<bool>`): title `LEAVE PAYMENT?`, actions `STAY` and `LEAVE`. Body: `Order {orderNumber} is reserved until {time}. Pay before then from Profile > Order History, or it will be cancelled automatically.` `{time}` is `payment.expiresAt` in local time through `MaterialLocalizations.formatTimeOfDay`. If `expiresAt` is null, use `is reserved for a limited time`. On `LEAVE`, call `Navigator.pop(context)`.
- `_maybeNavigateToSuccess`: before `pushReplacement`, run `Navigator.popUntil(context, (r) => r == ModalRoute.of(context))`. Without it, `pushReplacement` replaces the open dialog and leaves the QR underneath.
- Rename `CANCEL & RETURN TO STORE` to `PAY LATER & RETURN TO STORE` with the same handler. Below it add `AppButton.outlined(text: 'CANCEL ORDER')`: show `CancelOrderDialog`, then call `cancelOrder` on an `OrderController` from `deps.createOrderController()`, disposed with the screen. Add that controller to the `ListenableBuilder` and pass its `isCancelling` as `isLoading`.
  - Success: capture the messenger, stop polling, `popUntil(isFirst)`, show `Order cancelled.`
  - Failure: show `actionError` in a red SnackBar. Do not touch polling.
- Expired body text: `The payment window for order {orderNumber} has closed and your items are no longer reserved. If you already paid, contact {supportEmail} with this order number.` `BACK TO STORE` becomes the primary button and `CHECK STATUS` the outlined one.
- Wrap the body in one `SafeArea(top: false)`.

- [ ] **Step 4: Implement the rest**

- `CancelOrderDialog`: append to the existing sentence ` If you have already paid, keep the order and check the payment status instead.` The backend cancels without asking Bakong.
- Wrap the bodies of Checkout, Payment Success and Order Detail in `SafeArea(top: false)`.
- In the E2E test, replace `CANCEL & RETURN TO STORE` with `PAY LATER & RETURN TO STORE`.

- [ ] **Step 5: Run**

Run: `flutter test test/screens/khqr_payment_ux_test.dart test/screens/khqr_payment_screen_test.dart test/screens/checkout_screen_test.dart test/screens/orders_refunds_profile_screen_test.dart test/integration/customer_journey_e2e_test.dart`
Expected: PASS.

- [ ] **Step 6: Commit** — `fix: guard KHQR exit and make cancel real (#51)`

---

### Task 6: Policy, brand and status copy tell the truth (#52)

**Files:**
- Create: `lib/helpers/store_policy_copy.dart`
- Modify: `lib/widgets/trust_badges.dart`, `lib/screens/home/home_screen.dart:421`
- Modify: `lib/screens/product/widgets/product_accordion_section.dart:40, 100, 126-133`, `lib/screens/product/product_detail_screen.dart:627`
- Modify: `lib/screens/splash/splash_screen.dart:187, 250`, `lib/screens/auth/sign_up_screen.dart:136`
- Modify: `lib/models/order_models.dart`, `lib/screens/orders/order_detail_screen.dart:374, 380`
- Modify: `lib/screens/refunds/refund_request_screen.dart:301, 464`, `lib/screens/checkout/checkout_screen.dart:384`, `lib/widgets/policy_sheets.dart`
- Test: `test/audit/copy_and_policy_consistency_test.dart`
- Update: `test/widgets_test.dart:131-139`, `test/splash_screen_test.dart:21`, `test/screens/checkout_screen_test.dart:240`

**Interfaces:**
- Consumes: `showPrivacySheet` in `policy_sheets.dart` (Task 4).
- Produces: `extension StorePolicyCopy on PublicStoreSettings { String get shippingSummary; String get refundWindowTitle; }`, `String paymentMethodLabel(String raw)` in `order_models.dart`, `TrustBadges({required PublicStoreSettings settings, ...})`, `ProductAccordionSection.settings` (required).

- [ ] **Step 1: Write the failing tests**

```dart
test('shipping and refund copy follow the settings', () {
  const s = PublicStoreSettings();
  expect(s.shippingSummary, 'Free over \$100, otherwise \$2.50');
  expect(s.refundWindowTitle, '7-DAY REFUNDS');
  expect(const PublicStoreSettings(standardShippingFee: 0).shippingSummary, 'Free on every order');
  expect(const PublicStoreSettings(freeShippingThreshold: 0).shippingSummary, 'Free on every order');
  expect(const PublicStoreSettings(refundWindowDays: 0).refundWindowTitle, 'REFUND POLICY');
});

test('payment method label', () {
  expect(paymentMethodLabel('BAKONG_KHQR'), 'Bakong KHQR');
  expect(paymentMethodLabel('CASH_ON_DELIVERY'), 'CASH ON DELIVERY');
});
```

For the widget tests, collect the visible strings with
`tester.widgetList<Text>(find.byType(Text)).map((t) => t.data ?? '')`.

- `TrustBadges` with a 14-day, $50 threshold, $5 fee store shows `Free over $50, otherwise $5` and `14-DAY REFUNDS`.
- `ProductAccordionSection` with every tile expanded shows no text containing `14-day`, `Complimentary` or `188cm`.
- `OrderDetailScreen` (status `readyForPickup`) and `RefundRequestScreen` (an ineligible `dispatched` order) show no text matching `RegExp(r'\b[A-Z]+_[A-Z_]+\b')`. Order Detail shows `Ready for Pickup` and `Bakong KHQR`.
- `SplashScreen` shows `MA ATELIER` and no text containing `NEW YORK`.

- [ ] **Step 2: Run them**

Run: `flutter test test/audit/copy_and_policy_consistency_test.dart`
Expected: FAIL (`shippingSummary` is not defined).

- [ ] **Step 3: Implement the helpers**

`shippingSummary`: `Free on every order` when the fee or threshold is `<= 0`, matching the backend's `calculateShippingFee`; otherwise `Free over {threshold}, otherwise {fee}` through `toCurrency()`. `paymentMethodLabel`: `BAKONG_KHQR` → `Bakong KHQR`; anything else has underscores replaced by spaces.

- [ ] **Step 4: Replace the copy**

| Place | New copy |
|---|---|
| `TrustBadges` 1 | `DELIVERY` / `shippingSummary` |
| `TrustBadges` 2 | `refundWindowTitle` / `From payment confirmation` |
| `TrustBadges` 3 | unchanged |
| Accordion banner | `Delivery: {shippingSummary}. {refundPolicySummary}` |
| Accordion delivery bullets 1–2 | `• Delivery: {shippingSummary}.`, `• {refundPolicySummary}` |
| Accordion model line | removed |
| Splash name / footer | `{storeName}` uppercased / `EST. 2026` |
| Sign-up subtitle | `Join {storeName} for exclusive privileges and curated edits` |
| Order Detail rows | `detail.status.label`, `paymentMethodLabel(detail.paymentMethod)` |
| Refund badge | `refund.status.label.toUpperCase()` |
| Refund ineligible notice | same sentence with `Paid, Processing, Ready for Pickup, or Delivered` |
| Checkout heading | `ORDER SUMMARY` |
| Privacy sheet | `All orders are processed via Bakong KHQR. …` |

Remove `TrustBadges.items` and `defaultBadges`; nothing passes them. Home passes `storefront.settings`, which is already inside its `ListenableBuilder`. PDP passes `deps.storefrontController.settings`.

- [ ] **Step 5: Update the three existing tests**

- `widgets_test.dart`: pass `settings: PublicStoreSettings()`; expect `DELIVERY`, `7-DAY REFUNDS`, `AUTHENTIC & SECURE`.
- `splash_screen_test.dart`: `MA ATELIER`.
- `checkout_screen_test.dart`: `ORDER SUMMARY`.

- [ ] **Step 6: Run the whole suite**

Run: `flutter analyze` then `flutter test`
Expected: `No issues found!`, all tests pass, 6 skipped. The overflow audit also covers the longer badge copy at 320 px and 1.3x text.

- [ ] **Step 7: Commit** — `fix: take policy, brand and status text from real data (#52)`

---

### Before opening the PR

- [ ] Run the app on a device with gesture navigation (`.\scripts\run-dev.ps1`). Check: Category filter → results; Wishlist add → SnackBar disappears → footer works; PDP double tap; guest sign-up from PDP; KHQR back, pay later and cancel; Checkout's last button is above the gesture bar.
- [ ] Run the production build: `flutter build apk --release`. Expected: `Built build\app\outputs\flutter-apk\app-release.apk`.
- [ ] Push `fix/ux-p0-blockers` and open the PR against `development`. The description needs: summary, main files changed, technical decisions (link the departures table above), testing results with the commands that were run, screenshots of the changed screens, and known limitations.
- [ ] Post the completion report from section 7 of `contribution.md`. Do not approve or merge the PR; that needs review and authorization.

## Found but not planned

- `logoDevs.png`, shown on the splash and in app bars, reads "DevClothes", a third brand name beside MA Studio and MA Atelier.
- The accordion still makes claims with no data behind them: a default material of "100% Virgin Wool / Organic Cotton", "carbon-neutral" packaging, and "24/7" support, while the support dialog says Monday to Saturday, 9am–8pm.
- Wishlist bulk add says "out of stock" when the real cause is a network error.
- `RefundRequestScreen` and `OrderHistoryScreen` lack bottom insets too; #51 does not list them.
- Backend: the expiry worker and customer cancel do not check Bakong first, so a last-second payment can end on a cancelled order.
