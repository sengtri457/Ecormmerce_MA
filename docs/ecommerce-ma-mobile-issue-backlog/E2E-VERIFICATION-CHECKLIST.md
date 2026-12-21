# E2E Verification Checklist — MA Studio Flutter App (MOB-012)

This checklist records both the **automated offline full-journey E2E verification** and the **manual live-backend runbook** against `sengtri457/ecommerce-MA-backend` (`development`).

## 1. Automated Verification (CI / Offline)

- Zero live HTTP calls; all repositories injected via `AppScope` using `test/helpers/fake_app_dependencies.dart`.
- `MockDataService`, `HomeService`, and `assets/json/` fixtures retired from `lib/`, `test/`, and `pubspec.yaml`.
- Automated full-journey test: `test/integration/customer_journey_e2e_test.dart`.
- Verification commands & recorded results:
  - `Select-String ... "MockDataService|HomeService|assets/json"` → `ZERO_MOCK_REFS` (`0` matches in `lib/` and `test/`)
  - `flutter analyze` → `No issues found! (ran in 17.4s)` (`ANALYZE_EXIT=0`)
  - `flutter test` → `+132: All tests passed!` (`TEST_EXIT=0`)
  - `flutter build apk --debug` → skipped per user instruction (pending local build)

## 2. Live Backend Startup Runbook (`.env`)

1. Start `ecommerce-MA-backend` with the `supabase` JWT profile (`dev-basic` fails `CurrentUserService.getUserId()`):
   ```powershell
   .\mvnw.cmd spring-boot:run "-Dspring-boot.run.profiles=supabase"
   ```
2. Seed the dev catalog:
   ```powershell
   .\backend\scripts\seed-dev-catalog.ps1
   ```
3. Configure your local `.env` (gitignored):
   ```powershell
   Copy-Item .env.example .env
   ```
   Set `API_BASE_URL` (`http://localhost:8080/api/v1` for Desktop/Web/iOS Sim, `http://10.0.2.2:8080/api/v1` for Android Emulator, or `http://<LAN-IP>:8080/api/v1` for a physical phone) and optionally `SUPABASE_URL` / `SUPABASE_ANON_KEY`.
4. Verify live backend connectivity from `.env`:
   ```powershell
   .\scripts\test-backend.ps1
   ```
5. Launch the Flutter app with `.env`:
   ```powershell
   .\scripts\run-dev.ps1 -d chrome   # auto-adds --web-port=3000 for backend CORS
   # or directly:
   flutter run -d chrome --web-port=3000 --dart-define-from-file=.env
   ```
   *(Spring Boot CORS whitelists `http://localhost:3000` and `http://localhost:5173`. Or select **`ecormmerce_ma (.env Web :3000)`** / **`ecormmerce_ma (.env)`** in VS Code Run & Debug.)*

## 3. Manual E2E Walkthrough Checklist

| # | Flow | Expected Result | Status |
|---|---|---|---|
| 1 | Guest storefront & catalog browse | Banners, store settings, departments, and featured products load without login | Automated (`✓`) / Live (pending local backend) |
| 2 | Sign Up / Sign In | Supabase JWT issued, `GET /api/v1/users/me` auto-provisions profile | Automated (`✓`) / Live (pending local backend) |
| 3 | Filter / Search / Sort / Pagination | `?page=0&size=20` returns 1-based page metadata and `hasNext` loads next page | Automated (`✓`) / Live (pending local backend) |
| 4 | Product Detail + SKU Variant & Stock | Out-of-stock variant blocked, `priceOverride` displayed, verified-purchase review gated | Automated (`✓`) / Live (pending local backend) |
| 5 | Wishlist & Move to Bag | Persistent wishlist badge updates, size/color picker sends `variantId` UUID | Automated (`✓`) / Live (pending local backend) |
| 6 | Shopping Bag & Promo (`FIRST20`, `VIP10`) | Sends `"subtotal"` (not `"orderSubtotal"`), server shipping estimate shown, move-to-wishlist works | Automated (`✓`) / Live (pending local backend) |
| 7 | Saved Addresses CRUD | Creates/updates/sets default (`"isDefault"`/`"default"`), `409 Conflict` surfaced on deleting default | Automated (`✓`) / Live (pending local backend) |
| 8 | Checkout Preview & Idempotent Order | `Idempotency-Key` UUID v4 reused on retry, `Estimated Ship Date` & refund window shown | Automated (`✓`) / Live (pending local backend) |
| 9 | Bakong KHQR Render & Verify Polling | QR renders, deep link launches, polls `POST /verify/{orderId}` at `>= 3500ms`, transitions to `PAID` | Automated (`✓`) / Live (pending local backend) |
| 10 | Payment Success & Order Detail | Displays `Estimated Ship Date` and `refundPolicySummary`; **no GPS / courier map** | Automated (`✓`) / Live (pending local backend) |
| 11 | Order History / Cancel / Refund Request | Filters by status, hides `Estimated Ship Date` on `CANCELLED`/`REFUNDED`, idempotent refund request + `409` duplicate handling | Automated (`✓`) / Live (pending local backend) |
| 12 | Edit Profile & User Profile v1 Scope | `PUT /api/v1/users/me` updates `ProfileHeader`; `Payment Methods` and `Notifications` remain hidden | Automated (`✓`) / Live (pending local backend) |

## 4. Confirmed v1 Scope Exclusions

- No live courier GPS tracking or delivery map (`modules/delivery` unimplemented in backend v1).
- No saved credit/debit cards (`Payment Methods` hidden in `UserProfileScreen`).
- No push notifications (`Notifications` hidden in `UserProfileScreen`).
- No payment webhooks (app uses `>= 3500ms` verify polling).
