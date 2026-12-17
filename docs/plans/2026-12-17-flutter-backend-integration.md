# Flutter Backend Integration Implementation Plan

> **For Claude:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Replace `MockDataService` local JSON fixtures in `Ecormmerce_MA` with live `ecommerce-MA-backend` REST APIs and Supabase Auth across the complete v1 customer lifecycle (`Auth -> Browse -> Wishlist -> Shopping Bag -> Promo -> Checkout -> Bakong KHQR -> Estimated Ship Date -> Refund Request`).

**Architecture:** Lightweight modular `ChangeNotifier` controllers backed by a `Dio` repository layer, injected cleanly through an `AppScope` (`InheritedWidget`) without heavy state-management codegen. Public storefront/catalog endpoints (`GET /api/v1/storefront/**`, `GET /api/v1/catalog/**`) operate unauthenticated, while customer endpoints attach the active Supabase JWT `Bearer` token via a `Dio` interceptor with single-flight `401` session refresh.

**Tech Stack:** Flutter `3.41.6` / Dart `3.11.4`, `dio`, `supabase_flutter`, `qr_flutter`, `uuid`, `url_launcher`; Backend (`sengtri457/ecommerce-MA-backend` `development` @ PR #48): Spring Boot `4.1.2` (Java 21), PostgreSQL 16 + PostGIS (`V1`–`V1_9`), Supabase Auth (ES256 JWKS), NBC Bakong KHQR.

---

## Brainstorming Record & Decision Log

### Understanding Summary
- **What is being built:** End-to-end API and authentication integration connecting `Ecormmerce_MA` to `ecommerce-MA-backend` and Supabase Auth, completing 8 existing screens and building 8 missing customer screens (`SavedAddressesScreen`, `CheckoutScreen`, `KhqrPaymentScreen`, `PaymentSuccessScreen`, `OrderHistoryScreen`, `OrderDetailScreen`, `RefundRequestScreen`, `EditProfileScreen`).
- **Why it exists:** `ecommerce-MA-backend` (`development`) has completed all customer v1 commerce, KHQR payment, and refund endpoints; `Ecormmerce_MA` currently runs exclusively on static `assets/json/*.json` fixtures via `MockDataService`.
- **Who it is for:** Mobile shoppers (guest catalog browsing + authenticated Supabase customers).
- **Key constraints:** Follow `ecommerce-MA-backend/contribution.md` (`development`-only branching, never touch `main`), inject secrets/URLs via `--dart-define` only, keep `flutter analyze` and `flutter test` green at every step with zero live HTTP calls in unit/widget tests.
- **Explicit non-goals (v1):** No live delivery map or courier GPS tracking (`modules/delivery` is unimplemented in backend), no saved credit/debit cards (hide `Payment Methods`), no push notifications (hide `Notifications`), no webhooks, and no changes to backend `main`.

### Decision Log

| # | Decision | Alternatives Considered | Why Chosen |
|---|---|---|---|
| **D1** | **Full end-to-end phased rollout** across 6 milestones (`MOB-001`–`MOB-012`) | Phase 1 MVP only; concurrent backend PRs | Backend `development` (PR #48) already implements 100% of customer v1 APIs; phased vertical slices ship cleanly with tests at every step. |
| **D2** | **Modular `ChangeNotifier` controllers + `Dio` Repository layer** via `AppScope` (`InheritedWidget`) | `provider`, `flutter_riverpod`, `flutter_bloc` | Matches existing `ChangeNotifier` + `ListenableBuilder` patterns in `Ecormmerce_MA`, avoids codegen bloat, and enables fake `HttpClientAdapter` / repository injection in tests. |
| **D3** | **Mirror backend Git workflow:** branch from synced `development`, open PRs targeting `development` (never touch `main`) | Working directly on `working-sengtri-branch` | Prevents drift and enforces consistent branch protection across both repositories. |
| **D4** | **Verify contracts directly against Java DTOs/Controllers** | Relying solely on markdown guides | Direct Java inspection caught 6 live contract discrepancies listed below. |

---

## Verified Backend Contract Rules & Audit Findings

> Every rule below was verified by inspecting the Java controllers and DTOs on `sengtri457/ecommerce-MA-backend` (`development` branch).

1. **Promo Validation Field (`ValidatePromotionRequest.java`):**
   - `docs/FLUTTER_MOBILE_INTEGRATION_GUIDE.md` mentions `orderSubtotal`, **but the Java DTO actually declares `private BigDecimal subtotal;`**.
   - Flutter MUST send `{ "code": code, "subtotal": subtotal }` to `POST /api/v1/promotions/validate`.
2. **Lombok Primitive Boolean Serialization:**
   - `AddressResponse.java` declares `boolean isDefault;` -> Jackson serializes JSON key **`"default"`**.
   - `AddressRequest.java` declares `Boolean isDefault;` -> Jackson expects JSON key **`"isDefault"`** (plus `@NotBlank` `recipientName` and `phone`).
   - `BannerResponse.java` declares `boolean isActive;` -> Jackson serializes JSON key **`"active"`**.
   - Flutter `fromJson` parsers MUST read `json['isDefault'] ?? json['default'] ?? false` and `json['isActive'] ?? json['active'] ?? true`.
3. **KHQR Currency Validation (`BakongPaymentServiceImpl.java:96-99`):**
   - `CheckoutServiceImpl` creates orders with `paymentCurrency = "USD"`.
   - `BakongPaymentServiceImpl.initiateKhqrPayment` rejects requests where `request.getCurrency()` differs from `order.getPaymentCurrency()` with `400 Bad Request`.
   - Flutter MUST omit `currency` or pass `order.currency` (`"USD"`).
4. **Verify Polling Cooldown (`PAYMENT_VERIFY_COOLDOWN_MS=3000`):**
   - Calling `POST /api/v1/payments/khqr/verify/{orderId}` faster than every 3 seconds returns `429 RATE_LIMIT_EXCEEDED`.
   - Flutter MUST poll at **`>= 3500ms`**, disable manual re-check during cooldown, and cancel timers on `dispose()`, expiry, or terminal state (`PAID`, `EXPIRED`, `CANCELLED`).
5. **Pagination Indexing:**
   - Request query uses **0-based** `?page=0&size=20&sort=createdAt,desc`.
   - Response `PaginationResponse` returns **1-based** `"page": 1` and `"hasNext"`. Drive mobile pagination using `hasNext` and a zero-based `_nextPage` counter.
6. **Backend Security Profile & No Simulator Endpoint:**
   - Backend `local` (`dev-basic`) uses non-UUID principal `"customer"`, which fails `CurrentUserService.getUserId()`. Run the backend with `--spring.profiles.active=supabase` (`supabase-jwt`) for all authenticated mobile flows.
   - Root `ReadMe.md` mentions `/api/v1/test/simulate-bakong-payment/{orderId}` and Realtime GPS tracking — neither exists on `development`.

---

## Local Backend Runbook (For Integration Testing)

From the `ecommerce-MA-backend` repository (`development` branch):
1. Start Docker PostgreSQL + PostGIS:
   ```powershell
   docker compose up -d
   ```
   *(If port `5432` is already occupied on Windows, set `DB_PORT=5433`.)*
2. Configure `.env` with `SUPABASE_PROJECT_REF`, `SUPABASE_URL`, `SUPABASE_SERVICE_ROLE_KEY`, `SUPABASE_DB_HOST`, `SUPABASE_DB_USER`, `SUPABASE_DB_PASSWORD`, and `BAKONG_API_TOKEN`, then start Spring Boot with the `supabase` profile:
   ```powershell
   .\backend\mvnw.cmd -f .\backend\pom.xml spring-boot:run -Dspring-boot.run.profiles=supabase
   ```
3. Seed catalog, banners, promo codes (`FIRST20`, `VIP10`), and settings:
   ```powershell
   .\backend\scripts\seed-dev-catalog.ps1
   ```
4. Verify health & public storefront:
   - `GET http://localhost:8080/actuator/health` -> `200 OK`
   - `GET http://localhost:8080/api/v1/storefront/settings` -> `200 OK`
   - Interactive API docs: `http://localhost:8080/scalar`

Run Flutter against local backend:
```powershell
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8080/api/v1 --dart-define=SUPABASE_URL=https://<ref>.supabase.co --dart-define=SUPABASE_ANON_KEY=<anon-key>
```

---

## Target Architecture (`lib/`)

```text
lib/
├── core/
│   ├── config/app_config.dart
│   ├── di/app_scope.dart
│   └── network/
│       ├── api_client.dart
│       ├── api_envelope.dart
│       └── idempotency.dart
├── models/
├── repositories/
│   ├── address_repository.dart
│   ├── auth_repository.dart
│   ├── cart_repository.dart
│   ├── catalog_repository.dart
│   ├── checkout_repository.dart
│   ├── order_repository.dart
│   ├── payment_repository.dart
│   ├── promotion_repository.dart
│   ├── refund_repository.dart
│   ├── review_repository.dart
│   ├── storefront_repository.dart
│   ├── user_repository.dart
│   └── wishlist_repository.dart
├── controllers/
│   ├── address_controller.dart
│   ├── auth_controller.dart
│   ├── cart_controller.dart
│   ├── catalog_controller.dart
│   ├── checkout_controller.dart
│   ├── khqr_payment_controller.dart
│   ├── order_controller.dart
│   ├── refund_controller.dart
│   ├── storefront_controller.dart
│   └── wishlist_controller.dart
└── screens/
    ├── ... (existing screens wired to controllers)
    ├── checkout/checkout_screen.dart
    ├── orders/
    │   ├── order_detail_screen.dart
    │   └── order_history_screen.dart
    ├── payment/
    │   ├── khqr_payment_screen.dart
    │   └── payment_success_screen.dart
    ├── profile/
    │   ├── edit_profile_screen.dart
    │   └── saved_addresses_screen.dart
    └── refunds/refund_request_screen.dart
```

---

## Bite-Sized Implementation Tasks

### Phase 1: Core Networking, Envelopes & DI (`MOB-001` — [Issue #14](https://github.com/sengtri457/Ecormmerce_MA/issues/14))

#### Task 1.1: Dependencies & `AppConfig`
**Files:**
- Modify: `pubspec.yaml` (add `dio`, `supabase_flutter`, `qr_flutter`, `uuid`, `url_launcher`)
- Create: `lib/core/config/app_config.dart`
- Test: `test/core/app_config_test.dart`

**Step 1: Write failing test (`test/core/app_config_test.dart`)**
```dart
import 'package:ecormmerce_ma/core/config/app_config.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('AppConfig uses platform-safe default API base URL', () {
    final androidConfig = AppConfig.resolve(isAndroid: true);
    final desktopConfig = AppConfig.resolve(isAndroid: false);

    expect(androidConfig.apiBaseUrl, 'http://10.0.2.2:8080/api/v1');
    expect(desktopConfig.apiBaseUrl, 'http://localhost:8080/api/v1');
    expect(androidConfig.hasSupabaseConfig, isFalse);
  });
}
```
**Step 2: Run test to verify it fails**
Run: `flutter test test/core/app_config_test.dart` -> Expected: FAIL (`app_config.dart` not found).

**Step 3: Implement `pubspec.yaml` + `lib/core/config/app_config.dart`**
```dart
class AppConfig {
  final String apiBaseUrl;
  final String supabaseUrl;
  final String supabaseAnonKey;

  const AppConfig({
    required this.apiBaseUrl,
    required this.supabaseUrl,
    required this.supabaseAnonKey,
  });

  bool get hasSupabaseConfig =>
      supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;

  factory AppConfig.resolve({required bool isAndroid}) {
    const envBaseUrl = String.fromEnvironment('API_BASE_URL');
    const envSupabaseUrl = String.fromEnvironment('SUPABASE_URL');
    const envSupabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

    final fallbackBaseUrl = isAndroid
        ? 'http://10.0.2.2:8080/api/v1'
        : 'http://localhost:8080/api/v1';

    return AppConfig(
      apiBaseUrl: envBaseUrl.isNotEmpty ? envBaseUrl : fallbackBaseUrl,
      supabaseUrl: envSupabaseUrl,
      supabaseAnonKey: envSupabaseAnonKey,
    );
  }
}
```
**Step 4: Run tests**
Run: `flutter pub get; flutter test test/core/app_config_test.dart` -> Expected: PASS.

**Step 5: Commit**
```powershell
git add pubspec.yaml pubspec.lock lib/core/config/app_config.dart test/core/app_config_test.dart
git commit -m "feat(core): add networking dependencies and AppConfig"
```

---

#### Task 1.2: Response Envelopes & `ApiException`
**Files:**
- Create: `lib/core/network/api_envelope.dart`
- Test: `test/core/api_envelope_test.dart`

**Step 1: Write failing test (`test/core/api_envelope_test.dart`)**
```dart
import 'package:ecormmerce_ma/core/network/api_envelope.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('PaginationResponse preserves 1-based page and hasNext', () {
    final page = PaginationResponse<String>.fromJson(
      {
        'statusCode': 200,
        'message': 'OK',
        'page': 1,
        'size': 20,
        'totalElements': 25,
        'totalPages': 2,
        'hasNext': true,
        'hasPrevious': false,
        'payload': ['a', 'b'],
      },
      (item) => item.toString(),
    );

    expect(page.page, 1);
    expect(page.hasNext, isTrue);
    expect(page.payload, ['a', 'b']);
  });

  test('ApiException parses ErrorResponse details', () {
    final err = ApiException.fromJson({
      'statusCode': 400,
      'message': 'Request validation failed',
      'error': 'VALIDATION_ERROR',
      'details': {'phone': 'Phone cannot be empty'},
      'path': '/api/v1/address',
    });

    expect(err.statusCode, 400);
    expect(err.errorCode, 'VALIDATION_ERROR');
    expect(err.fieldErrors['phone'], 'Phone cannot be empty');
  });
}
```
**Step 2: Run test -> Expected FAIL.**

**Step 3: Implement `lib/core/network/api_envelope.dart`**
Implement `SuccessResponse<T>`, `PaginationResponse<T>`, and `ApiException` (`isUnauthorized`, `isForbidden`, `isNotFound`, `isConflict`, `isRateLimited`, `firstMessage`).

**Step 4: Run test** -> `flutter test test/core/api_envelope_test.dart` -> Expected PASS.

**Step 5: Commit**
```powershell
git add lib/core/network/api_envelope.dart test/core/api_envelope_test.dart
git commit -m "feat(core): add backend envelope parsers and ApiException"
```

---

#### Task 1.3: `ApiClient`, `Idempotency`, `AppScope`, and `main.dart` Bootstrap
**Files:**
- Create: `lib/core/network/api_client.dart`
- Create: `lib/core/network/idempotency.dart`
- Create: `lib/core/di/app_scope.dart`
- Modify: `lib/main.dart`
- Test: `test/core/api_client_test.dart`

**Key Implementation Requirements:**
- `ApiClient` attaches `X-Request-ID: Uuid().v4()` on every request and `Authorization: Bearer <token>` when `accessTokenProvider()` is non-empty.
- On `401`, if `refreshSession()` succeeds, retries the failed request once; otherwise throws `ApiException(statusCode: 401, ...)`.
- `IdempotencyKeyGenerator` returns `Uuid().v4()`.
- `lib/main.dart` sets `DevicePreview(enabled: !kReleaseMode, ...)`, initializes Supabase when `config.hasSupabaseConfig`, constructs `AppDependencies`, and wraps `EcormmerceApp` in `AppScope`.

**Verify & Commit:**
Run: `flutter test test/core/api_client_test.dart; flutter analyze` -> Expected: PASS & `No issues found!`.

---

### Phase 2: Supabase Auth & User Provisioning (`MOB-002` — [Issue #15](https://github.com/sengtri457/Ecormmerce_MA/issues/15))

#### Task 2.1: Update Identity Models (`UserProfile`, `UserAddress`)
**Files:**
- Modify: `lib/models/user_profile.dart`
- Test: `test/models/user_profile_dto_test.dart`

**Critical Contract Snippet (`UserAddress.fromJson` & `toJson`):**
```dart
factory UserAddress.fromJson(Map<String, dynamic> json) {
  return UserAddress(
    id: json['id'] as String? ?? '',
    label: json['label'] as String? ?? '',
    recipientName: json['recipientName'] as String? ?? '',
    phone: json['phone'] as String? ?? '',
    isDefault: (json['isDefault'] ?? json['default']) as bool? ?? false,
    street: json['street'] as String? ?? '',
    city: json['city'] as String? ?? '',
    country: json['country'] as String? ?? '',
    postalCode: json['postalCode'] as String?,
    latitude: (json['latitude'] as num?)?.toDouble(),
    longitude: (json['longitude'] as num?)?.toDouble(),
  );
}

Map<String, dynamic> toJson() => {
  'label': label,
  'recipientName': recipientName,
  'phone': phone,
  'street': street,
  'city': city,
  'country': country,
  if (postalCode != null && postalCode!.isNotEmpty) 'postalCode': postalCode,
  'isDefault': isDefault,
  if (latitude != null) 'latitude': latitude,
  if (longitude != null) 'longitude': longitude,
};
```
**Verify & Commit:** `flutter test test/models/user_profile_dto_test.dart`.

---

#### Task 2.2: `AuthRepository`, `UserRepository`, and `AuthController`
**Files:**
- Create: `lib/repositories/auth_repository.dart`
- Create: `lib/repositories/user_repository.dart`
- Create: `lib/controllers/auth_controller.dart`
- Test: `test/controllers/auth_controller_test.dart`

**Key Implementation:**
- `signUp` MUST pass `data: {'full_name': fullName.trim()}` so `UserProvisioningServiceImpl` populates `public.users.full_name` on the first API call.
- `AuthController` refreshes `GET /api/v1/users/me` on sign-in and session restore, and clears profile state on sign-out.

**Verify & Commit:** `flutter test test/controllers/auth_controller_test.dart`.

---

#### Task 2.3: Wire `SplashScreen`, `SignInScreen`, and `SignUpScreen`
**Files:**
- Modify: `lib/screens/splash/splash_screen.dart`
- Modify: `lib/screens/auth/sign_in_screen.dart`
- Modify: `lib/screens/auth/sign_up_screen.dart`
- Test: `test/screens/auth_screens_test.dart`

**Key Changes:**
- `SplashScreen` awaits `authController.restoreSession()` + `storefrontController.bootstrap()` before navigating to `MainNavScreen`.
- `SignInScreen` & `SignUpScreen`: wrap fields in `Form`, validate with `Validators`, remove hardcoded credentials (`sengtri@example.com`/`password123`), wire `AuthController`, implement `Forgot?` via `resetPasswordForEmail`, and remove fake Google/Apple stubs.

**Verify & Commit:** `flutter analyze; flutter test test/screens/auth_screens_test.dart`.

---

### Phase 3: Storefront CMS, Taxonomy, Catalog & Reviews (`MOB-003`, `MOB-004`, `MOB-005`)

#### Task 3.1: Storefront, Taxonomy & Product/Review DTOs (`#16`, `#18`)
**Files:**
- Create: `lib/models/storefront_models.dart` (`StoreBanner` parsing `json['isActive'] ?? json['active'] ?? true`, `PublicStoreSettings`)
- Create: `lib/models/review_models.dart`
- Modify: `lib/models/department_taxonomy.dart`, `lib/models/category_item.dart`, `lib/models/subcategory.dart`
- Modify: `lib/models/product.dart` (add `ProductImage`, `ProductVariant`, `uuidId`, `subcategoryId`, `Product.fromApiJson`, `findVariant`, `effectivePriceFor`)
- Test: `test/models/catalog_dto_test.dart`

**Verify & Commit:** `flutter test test/models/catalog_dto_test.dart`.

#### Task 3.2: `StorefrontRepository`, `CatalogRepository`, `ReviewRepository` & Controllers (`#16`, `#17`, `#18`)
**Files:**
- Create: `lib/repositories/storefront_repository.dart`
- Create: `lib/repositories/catalog_repository.dart`
- Create: `lib/repositories/review_repository.dart`
- Create: `lib/controllers/storefront_controller.dart` (normalizes `'accessory' -> 'accessories'`)
- Create: `lib/controllers/catalog_controller.dart` (0-based `_nextPage`, `hasNext`, debounced search, sort, filters)
- Test: `test/repositories/catalog_repository_test.dart`, `test/controllers/catalog_controller_test.dart`

**Verify & Commit:** `flutter test test/repositories/catalog_repository_test.dart test/controllers/catalog_controller_test.dart`.

#### Task 3.3: Wire `HomeScreen`, `CategoryScreen`, `ProductListScreen`, `FilterBottomSheet` (`#16`, `#17`)
**Files:**
- Modify: `lib/screens/home/home_screen.dart`
- Modify: `lib/screens/home/widgets/department_category_grid.dart` (replace `Image.asset` with `AppImage`)
- Modify: `lib/screens/home/widgets/category_horizontal_list.dart` (replace `Image.asset` with `AppImage`)
- Modify: `lib/screens/category/category_screen.dart` (dynamic backend departments + pass filter params)
- Modify: `lib/screens/catalog/product_list_screen.dart` & `lib/screens/catalog/filter_bottom_sheet.dart` (server filters, sort, `/catalog/sizes`, infinite scroll, loading/error states)

**Verify & Commit:** `flutter analyze; flutter test`.

#### Task 3.4: Wire `ProductDetailScreen` & Verified-Purchase Reviews (`#18`)
**Files:**
- Modify: `lib/screens/product/product_detail_screen.dart`
- Modify: `lib/screens/product/widgets/rate_product_bottom_sheet.dart`
- Create: `lib/screens/product/widgets/product_reviews_section.dart`
- Modify: `lib/screens/product/widgets/product_recommendations.dart`

**Key Changes:** Fetch full product detail & related items, map `(color, size) -> ProductVariant` UUID, enforce `stockQuantity > 0`, wire `Clipboard.setData` share, interactive wishlist toggles on recommendations, and full Create/Edit/Delete verified-purchase reviews (`403` handled cleanly).

**Verify & Commit:** `flutter analyze; flutter test`.

---

### Phase 4: Wishlist, Shopping Bag & Promotions (`MOB-006`, `MOB-007`)

#### Task 4.1: Wishlist, Cart & Promotion DTOs, Repositories & Controllers (`#19`, `#20`)
**Files:**
- Create: `lib/models/wishlist_item.dart`, `lib/models/promotion_validation.dart`
- Modify: `lib/models/cart_item.dart` (`CartModel`, `CartItem` with `variantId` UUID, `availableStock`, `estimatedSubtotal`, `estimatedShippingFee`, `freeShippingThreshold`, `estimatedTotal`)
- Create: `lib/repositories/wishlist_repository.dart`, `lib/repositories/cart_repository.dart`, `lib/repositories/promotion_repository.dart`
- Create: `lib/controllers/wishlist_controller.dart`, `lib/controllers/cart_controller.dart`
- Test: `test/models/cart_wishlist_dto_test.dart`, `test/controllers/cart_controller_test.dart`, `test/controllers/wishlist_controller_test.dart`

**Critical Contract Snippet (`PromotionRepository`):**
```dart
Future<PromotionValidation> validate({
  required String code,
  required double subtotal,
}) async {
  final res = await _apiClient.post(
    '/promotions/validate',
    data: {'code': code.trim(), 'subtotal': subtotal}, // Must be 'subtotal', NOT 'orderSubtotal'
  );
  return PromotionValidation.fromJson(res.data['payload'] as Map<String, dynamic>);
}
```
**Verify & Commit:** `flutter test test/models/cart_wishlist_dto_test.dart test/controllers/cart_controller_test.dart test/controllers/wishlist_controller_test.dart`.

#### Task 4.2: Wire `MainNavScreen`, `WishlistScreen`, and `ShoppingBagScreen` (`#19`, `#20`)
**Files:**
- Modify: `lib/screens/main_nav_screen.dart` (bind badges to `CartController` & `WishlistController`)
- Modify: `lib/screens/wishlist/wishlist_screen.dart` & `lib/screens/wishlist/widgets/size_picker_bottom_sheet.dart`
- Modify: `lib/screens/bag/shopping_bag_screen.dart`, `lib/screens/bag/widgets/bag_item_card.dart`, `lib/screens/bag/widgets/bag_order_summary.dart`, `lib/screens/bag/widgets/bag_promo_code_input.dart`

**Key Changes:** Add Move-to-Wishlist button on `BagItemCard` (`POST /api/v1/cart/items/{id}/move-to-wishlist`), remove hardcoded `'FIRST20'` default, resolve variant UUIDs in `SizePickerBottomSheet`, and route `PROCEED TO CHECKOUT` -> `CheckoutScreen`.

**Verify & Commit:** `flutter analyze; flutter test`.

---

### Phase 5: Addresses, Checkout & Bakong KHQR (`MOB-008`, `MOB-009`, `MOB-010`)

#### Task 5.1: `AddressRepository`, `AddressController` & `SavedAddressesScreen` (`#21`)
**Files:**
- Create: `lib/repositories/address_repository.dart`, `lib/controllers/address_controller.dart`
- Create: `lib/screens/profile/saved_addresses_screen.dart`
- Test: `test/screens/saved_addresses_screen_test.dart`

**Verify & Commit:** `flutter test test/screens/saved_addresses_screen_test.dart`.

#### Task 5.2: `CheckoutRepository`, `CheckoutController` & `CheckoutScreen` (`#22`)
**Files:**
- Create: `lib/models/checkout_models.dart`, `lib/repositories/checkout_repository.dart`, `lib/controllers/checkout_controller.dart`
- Create: `lib/screens/checkout/checkout_screen.dart`
- Test: `test/controllers/checkout_controller_test.dart`, `test/screens/checkout_screen_test.dart`

**Key Rule:** Reuse one UUID v4 `Idempotency-Key` across retries of the same checkout attempt; regenerate only when `shippingAddressId`, `promoCode`, `notes`, or selected cart items change.

**Verify & Commit:** `flutter test test/controllers/checkout_controller_test.dart test/screens/checkout_screen_test.dart`.

#### Task 5.3: `PaymentRepository`, `KhqrPaymentController`, `KhqrPaymentScreen`, `PaymentSuccessScreen` (`#23`)
**Files:**
- Create: `lib/models/payment_models.dart`, `lib/repositories/payment_repository.dart`, `lib/controllers/khqr_payment_controller.dart`
- Create: `lib/screens/payment/khqr_payment_screen.dart`, `lib/screens/payment/payment_success_screen.dart`
- Test: `test/controllers/khqr_payment_controller_test.dart`, `test/screens/khqr_payment_screen_test.dart`

**Critical Polling & Currency Guard (`KhqrPaymentController`):**
```dart
static const Duration pollInterval = Duration(milliseconds: 3500); // > backend 3000ms cooldown

Future<void> initiate(String orderId) async {
  // Omit currency so backend uses order.paymentCurrency ("USD") and avoids 400 mismatch
  _payment = await _repo.initiateKhqr(orderId: orderId);
  _startCountdownAndPolling(orderId);
}
```
On `PaymentStatus.paid`, stop all timers immediately and push `PaymentSuccessScreen` displaying order number, total paid, **`Estimated Ship Date: YYYY-MM-DD`**, and **`refundPolicySummary`** (NO live courier map).

**Verify & Commit:** `flutter test test/controllers/khqr_payment_controller_test.dart test/screens/khqr_payment_screen_test.dart`.

---

### Phase 6: Orders, Refunds & Profile Completion (`MOB-011` — [Issue #24](https://github.com/sengtri457/Ecormmerce_MA/issues/24))

#### Task 6.1: Order & Refund Repositories, Controllers & Screens
**Files:**
- Create: `lib/models/order_models.dart`, `lib/models/refund_models.dart`
- Create: `lib/repositories/order_repository.dart`, `lib/repositories/refund_repository.dart`
- Create: `lib/controllers/order_controller.dart`, `lib/controllers/refund_controller.dart`
- Create: `lib/screens/orders/order_history_screen.dart`, `lib/screens/orders/order_detail_screen.dart`, `lib/screens/refunds/refund_request_screen.dart`
- Create: `lib/screens/profile/edit_profile_screen.dart`
- Modify: `lib/screens/profile/user_profile_screen.dart`, `lib/screens/profile/widgets/profile_header.dart`
- Test: `test/controllers/order_refund_controller_test.dart`, `test/screens/orders_and_refunds_test.dart`, `test/screens/profile_screen_test.dart`

**Key Profile Matrix:**
- Wire `Order History`, `Invoices & Receipts` (`status=PAID`), `Personal Information` (`EditProfileScreen`), `Saved Addresses`, `Customer Concierge` (`supportEmail`/`supportPhone`), `Refund Policy`, `Privacy & Security`.
- **Hide / Remove** `Payment Methods` and `Notifications` per v1 scope.

**Verify & Commit:** `flutter analyze; flutter test`.

---

### Phase 7: Legacy Test Migration & Final E2E Verification (`MOB-012` — [Issue #25](https://github.com/sengtri457/Ecormmerce_MA/issues/25))

#### Task 7.1: Migrate Legacy Tests & Remove Dead Mock Code
**Files:**
- Modify: `test/rating_feature_test.dart`, `test/shopping_bag_selection_test.dart`, `test/splash_screen_test.dart`, `test/widget_test.dart`, `test/widgets_test.dart`, `test/wireframe_and_checkout_test.dart`
- Retire/remove obsolete `MockDataService` paths once unreferenced.

#### Task 7.2: Verification Gate & PR to `development`
```powershell
flutter analyze
if ($LASTEXITCODE -ne 0) { throw "flutter analyze failed" }
flutter test
if ($LASTEXITCODE -ne 0) { throw "flutter test failed" }
flutter build apk --debug
if ($LASTEXITCODE -ne 0) { throw "flutter build failed" }
```
Expected: `No issues found!`, 100% test pass, clean debug build, and manual E2E verification against `ecommerce-MA-backend` (`--spring.profiles.active=supabase` + `seed-dev-catalog.ps1`). Open PR targeting **`development`** (never `main`).

---

## Execution Handoff

Plan complete and saved to `docs/plans/2026-12-17-flutter-backend-integration.md`. Two execution options:

1. **Subagent-Driven (this session)** — Dispatch fresh subagent per task (`MOB-001` through `MOB-012`), review between tasks, fast iteration.
2. **Parallel Session (separate)** — Open new session in a feature branch/worktree off `development` with `executing-plans`, executing issue-by-issue with PRs targeting `development`.
