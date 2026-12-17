# [MOB-011] Build Order History, Order Detail, Cancel Order, Refund Requests, and complete User Profile

- **GitHub Issue:** [#24](https://github.com/sengtri457/Ecormmerce_MA/issues/24)
- **Priority:** P1
- **Area:** Orders, Profile
- **Milestone:** M5 — Orders, Refunds & Profile Completion
- **Dependencies:** MOB-002, MOB-008, MOB-010
- **Target integration branch:** `development`
- **Backend reference:** `CustomerOrderController.java` (`/api/v1/orders/**`), `CustomerRefundController.java` (`/api/v1/orders/{id}/refund-request`, `/api/v1/refunds`), `UserProfileController.java` (`PUT /api/v1/users/me`), `PublicStorefrontController.java` (`/settings`)

## Objective

Build the post-purchase Order History, Order Detail (with Cancel & Refund eligibility), Refund Request screens, Edit Profile screen, and wire all `UserProfileScreen` rows according to the v1 backend contract.

## Current behavior

`UserProfileScreen` has 8 empty stub rows (`onTap: () {}`), including `Payment Methods` and `Notifications` which have no backend v1 service. `ProfileHeader` reads static JSON counts instead of live backend counters. No order or refund screens exist.

## Expected behavior

Customers can browse paginated order history, inspect order details (items, shipping snapshot, status history, `estimatedShipDate`, `refundEligibleUntil`), pay pending orders, cancel `PAYMENT_PENDING` orders, submit/track idempotent refund requests, edit their profile, and view live concierge & refund policy info from `UserProfileScreen`.

## Scope

- Create `lib/models/order_models.dart` (`OrderStatus` enum, `OrderSummary`, `OrderDetail`, `OrderStatusHistoryEntry`) and `lib/models/refund_models.dart` (`RefundStatus` enum, `RefundModel`).
- Create `lib/repositories/order_repository.dart`, `lib/repositories/refund_repository.dart`, `lib/controllers/order_controller.dart`, `lib/controllers/refund_controller.dart` (with UUID v4 `Idempotency-Key` per refund submission).
- Create `lib/screens/orders/order_history_screen.dart` (status filter chips, paginated list, `estimatedShipDate` badge).
- Create `lib/screens/orders/order_detail_screen.dart`:
  - Items, shipping address snapshot, price breakdown, status timeline, `estimatedShipDate`, `refundPolicySummary` + `refundEligibleUntil`.
  - **Pay Now** button for unexpired `PAYMENT_PENDING` orders -> `KhqrPaymentScreen`.
  - **Cancel Order** button for `PAYMENT_PENDING` -> `POST /api/v1/orders/{orderId}/cancel`.
  - **Request Refund** / **View Refund Status** when status is in `{PAID, PROCESSING, READY_FOR_PICKUP, DELIVERED}` and `refundEligibleUntil` has not passed.
- Create `lib/screens/refunds/refund_request_screen.dart` (`reason`, optional `customerRefundAccount`, live refund status & review note display).
- Create `lib/screens/profile/edit_profile_screen.dart` (`PUT /api/v1/users/me` for `fullName`, `phoneNumber`, `avatarUrl`).
- Update `lib/screens/profile/user_profile_screen.dart` and `profile_header.dart`:
  - Read live `ordersCount`, `wishlistCount`, `addressesCount` from `AuthController.userProfile`.
  - Wire: `Order History`, `Invoices & Receipts` (`status=PAID`), `Personal Information`, `Saved Addresses`, `Customer Concierge` (`supportEmail`, `supportPhone`), `Refund Policy` (`refundPolicySummary`, `refundWindowDays`), `Privacy & Security`.
  - **Hide / remove** `Payment Methods` and `Notifications` per v1 scope.

## Acceptance criteria

- [ ] `OrderHistoryScreen` paginates and filters customer orders accurately.
- [ ] `OrderDetailScreen` displays `estimatedShipDate` (hidden/null on `CANCELLED`/`REFUNDED`) and enforces refund eligibility rules.
- [ ] `RefundRequestScreen` submits idempotent refund requests (`Idempotency-Key`) and displays existing refund status (`REQUESTED`, `APPROVED`, `REJECTED`, `COMPLETED`).
- [ ] `EditProfileScreen` persists changes via `PUT /api/v1/users/me` and refreshes `ProfileHeader`.
- [ ] `Payment Methods` and `Notifications` are hidden/removed from `UserProfileScreen`; no empty stub `onTap: () {}` rows remain.

## Test plan

- [ ] Unit tests for `OrderSummary`, `OrderDetail`, and `RefundModel` parsing.
- [ ] Unit tests for `OrderController` and `RefundController` (including `Idempotency-Key` and `409` duplicate refund handling).
- [ ] Widget tests for `OrderHistoryScreen`, `OrderDetailScreen`, `RefundRequestScreen`, `EditProfileScreen`, and `UserProfileScreen`.

## Definition of Done

- [ ] Implemented and reviewed.
- [ ] Tests pass with commands recorded.
- [ ] PR targets `development` (never `main`).
