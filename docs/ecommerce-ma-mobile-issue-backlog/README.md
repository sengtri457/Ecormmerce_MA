# E-Commerce MA Flutter App — Engineering Issue Backlog

- **Mobile Repository:** `sengtri457/Ecormmerce_MA`
- **Backend Repository:** `sengtri457/ecommerce-MA-backend` (`development` @ PR #48)
- **Target Integration Branch:** `development` (**NEVER** touch `main`)
- **Master Roadmap Issue:** [#26 `[ROADMAP] E-Commerce MA Flutter App — Backend Integration Implementation Tracker`](https://github.com/sengtri457/Ecormmerce_MA/issues/26)
- **Implementation Plan:** [`docs/plans/2026-12-17-flutter-backend-integration.md`](../plans/2026-12-17-flutter-backend-integration.md)

---

## Purpose

This backlog translates the audit of `ecommerce-MA-backend` (`development`) and `Ecormmerce_MA` (`development`) into 12 incremental, test-verified GitHub Issues (`MOB-001` through `MOB-012`) plus the `#26` Roadmap tracker. Each issue can be implemented on its own feature branch off `development`, verified with `flutter analyze` and `flutter test`, and merged via Pull Request into `development`.

---

## Scope & v1 Customer Journey

```text
Auth -> Browse -> Wishlist -> Shopping Bag -> Promo -> Checkout -> Bakong KHQR Payment Successful (PAID) -> Estimated Ship Date -> Refund Policy / Refund Request
```

**Explicit v1 Exclusions (Do NOT implement):**
- No live courier GPS tracking or delivery map (`modules/delivery` is unimplemented in backend v1).
- No saved credit/debit card vault (`Payment Methods` row hidden in `UserProfileScreen`).
- No push notification service (`Notifications` row hidden in `UserProfileScreen`).
- No webhooks.

---

## Issue Index

| ID | GitHub Issue | Priority | Milestone | Area | Depends on |
|---|---|---|---|---|---|
| `MOB-001` | [#14 Configure networking stack, environment config, Dio API client, and response envelopes](https://github.com/sengtri457/Ecormmerce_MA/issues/14) | P0 | M1 — Foundation & Auth | `area:networking` | None |
| `MOB-002` | [#15 Integrate Supabase Auth, JWT Bearer interceptor, and user auto-provisioning](https://github.com/sengtri457/Ecormmerce_MA/issues/15) | P0 | M1 — Foundation & Auth | `area:auth` | `MOB-001` |
| `MOB-003` | [#16 Integrate public storefront CMS (banners, store settings) and live Home/Category taxonomy](https://github.com/sengtri457/Ecormmerce_MA/issues/16) | P1 | M2 — Catalog & Storefront | `area:catalog` | `MOB-001` |
| `MOB-004` | [#17 Integrate server-side catalog search, filters, sorting, and pagination](https://github.com/sengtri457/Ecormmerce_MA/issues/17) | P1 | M2 — Catalog & Storefront | `area:catalog` | `MOB-001`, `MOB-003` |
| `MOB-005` | [#18 Upgrade Product Detail with live SKU variants, stock validation, and verified-purchase reviews](https://github.com/sengtri457/Ecormmerce_MA/issues/18) | P1 | M2 — Catalog & Storefront | `area:catalog` | `MOB-002`, `MOB-004` |
| `MOB-006` | [#19 Integrate persistent Wishlist with variant-aware move-to-bag](https://github.com/sengtri457/Ecormmerce_MA/issues/19) | P1 | M3 — Wishlist, Bag & Promotions | `area:wishlist` | `MOB-002`, `MOB-005` |
| `MOB-007` | [#20 Integrate persistent Shopping Bag, server shipping estimates, move-to-wishlist, and promo validation](https://github.com/sengtri457/Ecormmerce_MA/issues/20) | P1 | M3 — Wishlist, Bag & Promotions | `area:cart` | `MOB-002`, `MOB-005` |
| `MOB-008` | [#21 Build Saved Addresses CRUD and checkout address selection](https://github.com/sengtri457/Ecormmerce_MA/issues/21) | P1 | M4 — Addresses, Checkout & KHQR | `area:profile` | `MOB-002` |
| `MOB-009` | [#22 Build Checkout Preview and idempotent Order Placement flow](https://github.com/sengtri457/Ecormmerce_MA/issues/22) | P1 | M4 — Addresses, Checkout & KHQR | `area:checkout` | `MOB-007`, `MOB-008` |
| `MOB-010` | [#23 Build Bakong KHQR Payment screen, 3.5s verification polling, and Payment Success with Ship Date](https://github.com/sengtri457/Ecormmerce_MA/issues/23) | P1 | M4 — Addresses, Checkout & KHQR | `area:payment` | `MOB-009` |
| `MOB-011` | [#24 Build Order History, Order Detail, Cancel Order, Refund Requests, and complete User Profile](https://github.com/sengtri457/Ecormmerce_MA/issues/24) | P1 | M5 — Orders, Refunds & Profile | `area:orders`, `area:profile` | `MOB-002`, `MOB-008`, `MOB-010` |
| `MOB-012` | [#25 Migrate test suite to mockable repositories and complete end-to-end backend verification](https://github.com/sengtri457/Ecormmerce_MA/issues/25) | P0 | M6 — Test Migration & Release | `area:quality` | `MOB-001`–`MOB-011` |

---

## Source-Verified Backend Contract Rules (Do Not Violate)

1. **Promo Validation Field (`ValidatePromotionRequest.java`):** Send `{ "code": "...", "subtotal": 120.00 }` — the JSON field is **`subtotal`**, NOT `orderSubtotal`.
2. **Lombok Primitive Boolean Serialization:**
   - `AddressResponse.java` (`boolean isDefault`) serializes **`"default"`**, while `AddressRequest.java` (`Boolean isDefault`) expects **`"isDefault"`** plus required non-blank `recipientName` & `phone`.
   - `BannerResponse.java` (`boolean isActive`) serializes **`"active"`**.
   - Parse defensively in Flutter: `json['isDefault'] ?? json['default'] ?? false` and `json['isActive'] ?? json['active'] ?? true`.
3. **KHQR Currency Validation (`BakongPaymentServiceImpl.java`):** Checkout creates orders in `"USD"`; passing `"currency": "KHR"` on `POST /api/v1/payments/khqr/initiate` returns `400 Bad Request`. Omit `currency` or match `order.currency`.
4. **KHQR Verify Cooldown:** Backend enforces `PAYMENT_VERIFY_COOLDOWN_MS=3000` (`429 RATE_LIMIT_EXCEEDED` if polled faster). Poll at **`>= 3500ms`** and cancel timers immediately on `dispose()`, expiry, or terminal state (`PAID`, `EXPIRED`, `CANCELLED`).
5. **Pagination Indexing:** Requests send **0-based** `?page=0&size=20&sort=createdAt,desc`; responses return **1-based** `"page": 1` plus `"hasNext"`.
6. **Backend Auth Mode:** Authenticated mobile endpoints call `CurrentUserService.getUserId()` expecting a UUID subject. Always run `ecommerce-MA-backend` with `--spring.profiles.active=supabase` (`supabase-jwt`), not `dev-basic`.

---

## Mandatory Git Workflow (Mirrors `ecommerce-MA-backend/contribution.md`)

`development -> feat/MOB-XXX-... -> Implement -> Test (flutter analyze & flutter test) -> Commit -> Push -> PR to development -> Review -> Merge into development`

- **`development`** is the ONLY authorized base branch and PR target.
- **NEVER touch `main`** (never checkout, pull, merge, push, or open a PR targeting `main`).
- Never commit `.env`, Supabase keys, or Bakong tokens. Inject runtime config via `--dart-define`.
