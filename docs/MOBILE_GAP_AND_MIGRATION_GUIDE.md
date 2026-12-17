# Flutter Mobile App: Gap Analysis & Backend Migration Guide

**Target Application**: `ecormmerce_ma` (Flutter Mobile)  
**Current Tech Stack**: Flutter 3.11+, Dart, Device Preview, Google Fonts, MockDataService (`assets/json/*.json`).  
**Purpose**: Document all missing screens, incomplete checkout and payment flows, model incompatibilities, and network migration steps required to connect the Flutter mobile app to the unified Spring Boot + Supabase backend.

---

## 1. Executive Summary of Mobile Gaps

The mobile app currently has clean, high-fidelity UI screens for catalog browsing, product details, and the shopping bag. However, it is an offline demo running completely on static JSON assets. The entire post-bag commerce journey is absent:

```
[ Browsing & Catalog ]  ✅ IMPLEMENTED
        ↓
[ Product Detail Screen ] ✅ IMPLEMENTED
        ↓
[ Shopping Bag Screen ]   ✅ IMPLEMENTED (Needs Variant ID)
        ↓
[ Checkout Screen ]       ❌ MISSING (Currently shows fake AlertDialog)
        ↓
[ Bakong KHQR Payment ]   ❌ MISSING (No QR generation, MD5 poll, or timer)
        ↓
[ Order Confirmation ]    ❌ MISSING
        ↓
[ Order History & Detail] ❌ MISSING
        ↓
[ Live GPS Order Map ]    ❌ MISSING (No Mapbox/FlutterMap + Supabase Realtime)
```

| Area | Current Mobile State | Backend Canonical Requirement | Action Required |
| :--- | :--- | :--- | :--- |
| **Checkout Flow** | `_handleCheckout()` in `shopping_bag_screen.dart` clears cart and pops an `AlertDialog` | Needs address selection, coupon calculation, price summary, and `POST /checkout/place-order` | **Build `CheckoutScreen`** |
| **Bakong KHQR Payment** | Non-existent | Generates NBC Bakong KHQR payload with deep linking, MD5 status polling, and timer | **Build `KhqrPaymentScreen`** with `qr_flutter` |
| **Order History** | Non-existent | Customers need to view past orders and track their delivery status | **Build `OrderHistoryScreen` & `OrderDetailScreen`** |
| **Live Order Tracking** | Non-existent | Live GPS broadcast of courier coordinates over Supabase Realtime channel | **Build `OrderTrackingScreen`** with interactive map |
| **Cart Model** | Keyed by `productId: int` + `color` + `size` | Keyed by `variantId: UUID` (FK to `product_variants.id`) | **Add `variantId` to `CartItem`** |
| **Address Model** | Duplicated: `ShippingAddress` (in `cart_item.dart`) and `UserAddress` (in `user_profile.dart`) | Canonical schema has one `user_addresses` table | **Consolidate into canonical `UserAddress`** |
| **Product Model** | `id: int`, no `variants` list (only flat color/size strings) | Canonical schema uses dual `id SERIAL` + `uuid_id UUID` with `variants: List<ProductVariant>` | **Update `Product` model** to bridge backend variant SKUs and stock |
| **Networking & Auth** | No HTTP client in `pubspec.yaml`; mock login with boolean flags | Requires `dio` with JWT interceptor and `supabase_flutter` for real auth sessions | **Integrate `dio` + `supabase_flutter`** |

---

## 2. Dependencies Update (`pubspec.yaml`)

Add the following production libraries to [`pubspec.yaml`](file:///d:/Sv23/Flutter/MA/ecormmerce_ma/pubspec.yaml):

```yaml
dependencies:
  flutter:
    sdk: flutter
  cupertino_icons: ^1.0.8
  google_fonts: ^8.2.1
  device_preview: ^1.3.1
  email_validator: ^2.0.0

  # --- NETWORK & SERVERLESS BACKEND ---
  dio: ^5.7.0                           # REST HTTP Client with functional interceptors
  supabase_flutter: ^2.8.0              # Supabase Auth, Storage, & Realtime WebSockets
  flutter_secure_storage: ^9.2.2        # Secure token persistence on iOS/Android

  # --- PAYMENTS & HARDWARE ---
  qr_flutter: ^4.1.0                    # Dynamic Bakong KHQR QR code rendering
  url_launcher: ^6.3.1                  # Launch Bakong mobile banking deep links

  # --- GEOLOCATION & LIVE TRACKING ---
  flutter_map: ^7.0.2                   # OpenStreetMap / Mapbox vector tile rendering
  latlong2: ^0.9.1                      # Coordinates and distance utilities
```

Run:
```bash
flutter pub get
```

---

## 3. Data Model Refactoring Specifications

### 3.1 Canonical Address Model (`lib/models/user_address.dart`)
Delete `ShippingAddress` from `cart_item.dart` and `UserAddress` from `user_profile.dart`. Replace with a single authoritative model:

```dart
class UserAddress {
  final String id;              // UUID from PostgreSQL user_addresses.id
  final String label;           // e.g. 'Home', 'Work', 'Atelier'
  final String recipientName;   // Full recipient name
  final String phone;           // Phone number for courier contact
  final String street;          // Street, building, room
  final String city;            // City (e.g. 'Phnom Penh')
  final String country;         // 'Cambodia'
  final String? postalCode;
  final double? latitude;       // PostGIS latitude
  final double? longitude;      // PostGIS longitude
  final bool isDefault;

  UserAddress({
    required this.id,
    this.label = 'Home',
    required this.recipientName,
    required this.phone,
    required this.street,
    required this.city,
    this.country = 'Cambodia',
    this.postalCode,
    this.latitude,
    this.longitude,
    this.isDefault = false,
  });

  factory UserAddress.fromJson(Map<String, dynamic> json) {
    return UserAddress(
      id: json['id'] as String? ?? '',
      label: json['label'] as String? ?? 'Home',
      recipientName: json['recipientName'] as String? ?? json['recipient_name'] as String? ?? '',
      phone: json['phone'] as String? ?? '',
      street: json['street'] as String? ?? '',
      city: json['city'] as String? ?? '',
      country: json['country'] as String? ?? 'Cambodia',
      postalCode: json['postalCode'] as String?,
      latitude: (json['latitude'] as num?)?.toDouble(),
      longitude: (json['longitude'] as num?)?.toDouble(),
      isDefault: json['isDefault'] as bool? ?? json['is_default'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'label': label,
    'recipientName': recipientName,
    'phone': phone,
    'street': street,
    'city': city,
    'country': country,
    'postalCode': postalCode,
    'latitude': latitude,
    'longitude': longitude,
    'isDefault': isDefault,
  };
}
```

### 3.2 Updating `CartItem` (`lib/models/cart_item.dart`)
Inject `variantId` so shopping bag operations sync with PostgreSQL `user_cart_items`:

```dart
class CartItem {
  final String id;              // UUID from user_cart_items
  final String variantId;       // UUID from product_variants.id (CRITICAL FOR BACKEND)
  final int productId;          // Integer ID for Flutter UI navigation
  final String title;
  final String brand;
  final double price;
  final double originalPrice;
  final String color;
  final String colorHex;
  final String size;
  int quantity;
  final String imageUrl;
  bool isSelected;

  CartItem({
    required this.id,
    required this.variantId,
    required this.productId,
    required this.title,
    required this.brand,
    required this.price,
    required this.originalPrice,
    required this.color,
    this.colorHex = '#111111',
    required this.size,
    required this.quantity,
    required this.imageUrl,
    this.isSelected = true,
  });

  factory CartItem.fromJson(Map<String, dynamic> json) {
    return CartItem(
      id: json['id'] as String? ?? '',
      variantId: json['variantId'] as String? ?? json['variant_id'] as String? ?? '',
      productId: json['productId'] is num
          ? (json['productId'] as num).toInt()
          : int.tryParse(json['productId']?.toString() ?? '0') ?? 0,
      title: json['title'] as String? ?? '',
      brand: json['brand'] as String? ?? '',
      price: (json['price'] as num?)?.toDouble() ?? 0.0,
      originalPrice: (json['originalPrice'] as num?)?.toDouble() ?? 0.0,
      color: json['color'] as String? ?? '',
      colorHex: json['colorHex'] as String? ?? '#111111',
      size: json['size'] as String? ?? '',
      quantity: (json['quantity'] as num?)?.toInt() ?? 1,
      imageUrl: json['imageUrl'] as String? ?? '',
      isSelected: json['isSelected'] as bool? ?? true,
    );
  }

  Map<String, dynamic> toJson() => {
    'variantId': variantId,
    'quantity': quantity,
    'isSelected': isSelected,
  };
}
```

---

## 4. Blueprints for Missing Screen Flows

### Flow 1: Checkout Screen (`lib/screens/checkout/checkout_screen.dart`)
Replace the fake `AlertDialog` in [`shopping_bag_screen.dart`](file:///d:/Sv23/Flutter/MA/ecormmerce_ma/lib/screens/bag/shopping_bag_screen.dart) with navigation to `CheckoutScreen`:

```dart
Navigator.push(
  context,
  MaterialPageRoute(builder: (context) => const CheckoutScreen()),
);
```

**Checkout Screen Responsibilities**:
1. **Delivery Address Selector**: Display user's saved addresses from `GET /api/v1/user/addresses`. Let user choose one or tap "Add New Address".
2. **Order Preview API Call**: Call `POST /api/v1/checkout/preview` with `{ shippingAddressId, couponCode }` to get calculated discount, shipping fee, and tax from Spring Boot.
3. **Payment Method Selector**: Radio buttons for:
   - **Bakong KHQR** (Instant QR payment in USD or KHR via Cambodian banks)
   - **Cash on Delivery (COD)**
4. **Place Order Trigger**: On tap "Place Order ($342.00)", call `POST /api/v1/checkout/place-order`. On response `201 Created`, if `paymentMethod == 'BAKONG_KHQR'`, navigate immediately to `KhqrPaymentScreen`.

---

### Flow 2: Bakong KHQR Payment Screen (`lib/screens/checkout/khqr_payment_screen.dart`)

**UI & Logic Structure**:
1. **Dynamic QR Code**: Use `QrImageView` (`package:qr_flutter`) to render `orderResponse.khqr.qrString`.
2. **Dual-Currency Total**: Display total in USD ($342.00) and Cambodian Riel (៛1,402,200) with exchange rate (e.g. 4,100 KHR/USD).
3. **Deep Link Launcher**: "Open in Bakong App" button using `url_launcher` targeting `orderResponse.khqr.deepLink`.
4. **Countdown Timer**: 15-minute countdown ticking until `khqr.expiresAt`.
5. **Real-Time Payment Listener**:
   - Subscribe to Supabase channel: `supabase.channel('order:${order.id}')`.
   - Listen for broadcast event `payment_confirmed`.
   - Polling fallback: Run a 3-second timer calling `GET /api/v1/orders/{orderId}/check-payment`.
   - As soon as status flips to `PAID`, play a success haptic and push to `OrderSuccessScreen`.

---

### Flow 3: Order History & Details (`lib/screens/order/order_history_screen.dart`)
1. Fetch past orders via `GET /api/v1/orders`.
2. Display card for each order with order number (`MA-20261105-0812`), items thumbnail preview, date, total, and status badge (`PAID`, `PROCESSING`, `READY_FOR_PICKUP`, `OUT_FOR_DELIVERY`, `DELIVERED`).
3. Tapping an active order opens `OrderDetailScreen` with a prominent "Track Courier on Live Map" button when status is `DISPATCHED` or `OUT_FOR_DELIVERY`.

---

### Flow 4: Live Delivery Map Tracking (`lib/screens/tracking/order_tracking_screen.dart`)
1. Fetch initial tracking payload from `GET /api/v1/orders/{orderId}/tracking`:
   - Warehouse pickup coordinate
   - Customer destination coordinate
   - Courier profile (name, photo, vehicle type, license plate number, rating)
   - Route polyline decoded into map coordinates
2. **Map Rendering**: Render map with `flutter_map` (OpenStreetMap / Mapbox tiles).
3. **Real-Time Telemetry Stream**:
   - Connect to Supabase Realtime channel `tracking:order:{orderId}`.
   - On incoming `{ latitude, longitude, bearing, speed }` coordinates, smoothly animate the courier vehicle marker along the route without restarting the map.
   - Update estimated remaining delivery minutes dynamically.

---

## 5. Network Architecture Migration

Replace the singleton `MockDataService` with clean, injectable services in `lib/services/`:

```
lib/services/
├── api_client.dart            // Configured Dio singleton with Auth Bearer interceptor
├── auth_service.dart          // Supabase Auth wrapper (sign in, sign up, session stream)
├── catalog_service.dart       // GET /catalog/products, GET /departments
├── cart_service.dart          // GET/POST/PATCH/DELETE /cart/items
├── checkout_service.dart      // POST /checkout/preview, POST /checkout/place-order
└── tracking_service.dart      // GET /orders/{id}/tracking + Supabase Realtime subscription
```

### Configured Dio Client Example (`lib/services/api_client.dart`)
```dart
import 'package:dio/dio.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class ApiClient {
  static final ApiClient _instance = ApiClient._internal();
  factory ApiClient() => _instance;

  late final Dio dio;

  ApiClient._internal() {
    dio = Dio(
      BaseOptions(
        baseUrl: 'http://10.0.2.2:8080/api/v1', // 10.0.2.2 for Android emulator, localhost for iOS
        connectTimeout: const Duration(seconds: 10),
        receiveTimeout: const Duration(seconds: 10),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
      ),
    );

    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          final session = Supabase.instance.client.auth.currentSession;
          if (session?.accessToken != null) {
            options.headers['Authorization'] = 'Bearer ${session!.accessToken}';
          }
          return handler.next(options);
        },
      ),
    );
  }
}
```
