# Flutter Mobile Implementation Journey: Phase-by-Phase Execution Guide

**Target Repository**: `ecormmerce_ma`  
**Tech Stack**: Flutter 3.11+, Dart, Dio, Supabase Flutter, QR Flutter, FlutterMap / LatLong2.  
**Authoritative References**:
- Model Migration Guide: [`docs/FLUTTER_MODEL_MIGRATION_GUIDE.md`](file:///d:/Sv23/Flutter/MA/ecormmerce_ma/docs/FLUTTER_MODEL_MIGRATION_GUIDE.md)
- Gap Guide: [`docs/MOBILE_GAP_AND_MIGRATION_GUIDE.md`](file:///d:/Sv23/Flutter/MA/ecormmerce_ma/docs/MOBILE_GAP_AND_MIGRATION_GUIDE.md)

---

## Phase 1: Dependencies & Data Models Refactoring

### Goal
Add required network, payment, and map packages to `pubspec.yaml`, and refactor data models to support backend variant IDs and canonical addresses.

- [ ] **Step 1.1: Update `pubspec.yaml` Dependencies**
  - **File**: `pubspec.yaml`
  - **Dependencies to Add**:
    ```yaml
    dependencies:
      dio: ^5.7.0                     # REST HTTP client
      supabase_flutter: ^2.8.0        # Auth & Realtime WebSocket
      qr_flutter: ^4.1.0              # Bakong KHQR rendering
      url_launcher: ^6.3.1            # Banking deep links
      flutter_map: ^7.0.2             # OpenStreetMap / Mapbox vector maps
      latlong2: ^0.9.1                # Geolocation math
    ```
  - **Command**:
    ```bash
    flutter pub get
    ```

- [ ] **Step 1.2: Consolidate UserAddress Model**
  - **File**: Create `lib/models/user_address.dart`
  - **Action**: Combine `ShippingAddress` (from `cart_item.dart`) and `UserAddress` (from `user_profile.dart`) into a single canonical class matching PostgreSQL `user_addresses` (fields: `id`, `label`, `recipientName`, `phone`, `street`, `city`, `country`, `latitude`, `longitude`, `isDefault`).
  - **Delete**: Old `ShippingAddress` class in `cart_item.dart`.

- [ ] **Step 1.3: Update `CartItem` with `variantId`**
  - **File**: `lib/models/cart_item.dart`
  - **Action**: Add `final String variantId;` (UUID). Update `CartItem.fromJson()` and `toJson()` so shopping bag operations map to PostgreSQL `user_cart_items(variant_id)`.

- [ ] **Step 1.4: Update `Product` Model with Variants**
  - **File**: `lib/models/product.dart`
  - **Action**: Add `final List<ProductVariant> variants;` and `final String uuidId;` while keeping existing `colors` and `sizes` list helpers for UI chip compatibility.

---

## Phase 2: Network & Supabase Authentication Architecture

### Goal
Replace mock login flags with live Supabase Auth and configure a Dio client with JWT injection.

- [ ] **Step 2.1: Initialize Supabase in `main.dart`**
  - **File**: `lib/main.dart`
  - **Action**:
    ```dart
    await Supabase.initialize(
      url: 'https://<your-project>.supabase.co',
      anonKey: '<your-anon-key>',
    );
    ```

- [ ] **Step 2.2: Implement `ApiClient` (Dio Singleton)**
  - **File**: Create `lib/services/api_client.dart`
  - **Action**: Configure base URL (`http://10.0.2.2:8080/api/v1` for Android emulator or `http://localhost:8080/api/v1` for iOS). Add request interceptor attaching `Authorization: Bearer ${supabase.auth.currentSession?.accessToken}`.

- [ ] **Step 2.3: Implement `AuthService`**
  - **File**: Create `lib/services/auth_service.dart`
  - **Action**: Implement `signInWithEmail(email, password)` and `signUp(email, password, fullName)`. Update `sign_in_screen.dart` and `sign_up_screen.dart` to use `AuthService`.

---

## Phase 3: Live Catalog & Browsing Integration

### Goal
Connect home screen and category screens to live Spring Boot taxonomy and product catalog endpoints.

- [ ] **Step 3.1: Implement `CatalogService`**
  - **File**: Create `lib/services/catalog_service.dart`
  - **Methods**:
    - `getDepartments()`: Calls `GET /api/v1/departments`.
    - `getProducts({department, category, search, page})`: Calls `GET /api/v1/catalog/products`.
    - `getProductDetail(id)`: Calls `GET /api/v1/catalog/products/{id}`.

- [ ] **Step 3.2: Connect Home & Catalog Screens**
  - **Files**:
    - `lib/screens/home/home_screen.dart`
    - `lib/screens/catalog/product_list_screen.dart`
  - **Action**: Replace `MockDataService` product and category getters with `FutureBuilder` or state provider fetching from `CatalogService`.

---

## Phase 4: Shopping Bag & Missing Checkout Flow

### Goal
Replace the fake `AlertDialog` in the shopping bag with a full-fledged checkout flow.

- [ ] **Step 4.1: Implement `CartService`**
  - **File**: Create `lib/services/cart_service.dart`
  - **Methods**: `getCart()`, `addToCart(variantId, quantity)`, `updateQuantity(cartItemId, quantity)`, `removeItem(cartItemId)`.

- [ ] **Step 4.2: Build `CheckoutScreen`**
  - **Files to Create**:
    - `lib/screens/checkout/checkout_screen.dart`
    - `lib/screens/checkout/widgets/delivery_address_selector.dart`
    - `lib/screens/checkout/widgets/payment_method_selector.dart`
    - `lib/screens/checkout/widgets/checkout_order_summary.dart`
  - **Logic**:
    1. Loads saved addresses from `GET /api/v1/user/addresses`.
    2. Calls `POST /api/v1/checkout/preview` to calculate live totals with shipping and coupon discounts.
    3. Allows selecting between `BAKONG_KHQR` and `CASH_ON_DELIVERY`.
    4. "Place Order" button calls `POST /api/v1/checkout/place-order`. If Bakong KHQR, navigates to `KhqrPaymentScreen`.

- [ ] **Step 4.3: Connect Shopping Bag to Checkout**
  - **File**: `lib/screens/bag/shopping_bag_screen.dart`
  - **Action**: In `_handleCheckout()`, navigate directly to `CheckoutScreen`:
    ```dart
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const CheckoutScreen()),
    );
    ```

---

## Phase 5: Bakong KHQR Payment Screen

### Goal
Render the dynamic Bakong KHQR code, handle payment verification polling, and listen to realtime confirmation.

- [ ] **Step 5.1: Build `KhqrPaymentScreen`**
  - **File**: Create `lib/screens/checkout/khqr_payment_screen.dart`
  - **UI Elements**:
    1. `QrImageView` rendering `order.khqr.qrString`.
    2. Dual currency display: Total in USD ($342.00) and KHR (៛1,402,200).
    3. 15-minute countdown timer ticking towards `khqr.expiresAt`.
    4. "Open in Bakong App" button using `url_launcher` on `order.khqr.deepLink`.

- [ ] **Step 5.2: Payment Polling & Realtime Event Listener**
  - **Action**:
    - Subscribe to Supabase channel `order:${order.id}` listening for `payment_confirmed`.
    - Polling fallback: Run a 3-second timer calling `GET /api/v1/orders/{orderId}/check-payment`.
    - Once status changes to `PAID`, play success feedback and navigate to `OrderSuccessScreen`.

---

## Phase 6: Order History & Live Delivery Map Tracking

### Goal
Allow customers to view past orders and track their delivery driver on an interactive map.

- [ ] **Step 6.1: Build Order History & Detail Screens**
  - **Files to Create**:
    - `lib/screens/order/order_history_screen.dart`: List past orders with status badges.
    - `lib/screens/order/order_detail_screen.dart`: Items breakdown, delivery address, receipt summary, and "Track Courier on Live Map" button.

- [ ] **Step 6.2: Build `OrderTrackingScreen`**
  - **File**: Create `lib/screens/tracking/order_tracking_screen.dart`
  - **Logic**:
    1. Fetch initial tracking payload from `GET /api/v1/orders/{id}/tracking` (warehouse coordinate, customer coordinate, courier info, polyline).
    2. Render `FlutterMap` with tile layer and marker for courier vehicle.
    3. Subscribe to Supabase Realtime channel `tracking:order:{orderId}`:
       ```dart
       supabase.channel('tracking:order:$orderId')
         .onBroadcast(event: 'location_update', callback: (payload) {
             final lat = payload['latitude'];
             final lng = payload['longitude'];
             final bearing = payload['bearing'];
             // Smoothly animate vehicle marker on map
         }).subscribe();
       ```

---

## Phase 7: Deprecate MockDataService & Production Smoke Test

### Goal
Remove local asset dependencies and perform an end-to-end user checkout.

- [ ] **Step 7.1: Remove `MockDataService` from App Startup**
  - **File**: `lib/main.dart`
  - **Action**: Remove `await MockDataService().initialize();`. Ensure app starts via `ApiClient` and `Supabase.initialize()`.

- [ ] **Step 7.2: End-to-End Customer Journey Verification**
  1. Open app, browse live catalog from Spring Boot.
  2. Select size and color, add to bag (verifying `variantId`).
  3. Open bag, tap "Proceed to Checkout".
  4. Enter delivery address, choose `BAKONG_KHQR`.
  5. Scan QR code; confirm order transitions to `PAID`.
  6. Track order in Order History and view live courier dispatch on the tracking map.
