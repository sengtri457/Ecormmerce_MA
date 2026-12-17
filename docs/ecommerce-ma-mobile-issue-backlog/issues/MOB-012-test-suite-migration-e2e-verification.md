# [MOB-012] Migrate test suite to mockable repositories and complete end-to-end backend verification

- **GitHub Issue:** [#25](https://github.com/sengtri457/Ecormmerce_MA/issues/25)
- **Priority:** P0
- **Area:** Quality
- **Milestone:** M6 — Test Migration & Release Verification
- **Dependencies:** MOB-001 through MOB-011
- **Target integration branch:** `development`
- **Backend reference:** `sengtri457/ecommerce-MA-backend` (`development`) + `docs/FLUTTER_MOBILE_INTEGRATION_GUIDE.md` + `backend/scripts/seed-dev-catalog.ps1`

## Objective

Migrate all legacy `MockDataService`-coupled tests to inject fake/in-memory repositories via `AppScope`, retire obsolete mock service code paths, and verify full static analysis, unit/widget test suite, debug build, and manual E2E flow against the live backend.

## Current behavior

All 10 existing `test/*.dart` files instantiate `MockDataService()` singleton directly and expect `assets/json/*.json` fixtures.

## Expected behavior

The entire `test/` suite runs deterministically offline using fake repositories injected via `AppScope`, `flutter analyze` reports 0 issues, `flutter test` passes 100%, and the app passes E2E verification against local `ecommerce-MA-backend` (`supabase` profile + `seed-dev-catalog.ps1`).

## Scope

- Update legacy tests (`rating_feature_test.dart`, `shopping_bag_selection_test.dart`, `splash_screen_test.dart`, `widget_test.dart`, `widgets_test.dart`, `wireframe_and_checkout_test.dart`) to use `AppScope` with fake repositories/controllers (zero live network calls in `flutter test`).
- Remove or archive obsolete `MockDataService` / unused `assets/json/` mock data once all screens and tests are migrated.
- Run full verification gate:
  - `flutter analyze`
  - `flutter test`
  - Target platform debug build (`flutter build apk --debug`)
- Execute manual E2E walkthrough against `ecommerce-MA-backend` (`--spring.profiles.active=supabase` + `.\backend\scripts\seed-dev-catalog.ps1`):
  - Guest storefront + catalog browse -> Sign Up / Sign In -> Filter/Search/Sort -> Product Detail + Variant Select -> Wishlist -> Bag + Promo (`FIRST20`, `VIP10`) -> Address CRUD -> Checkout Preview & Place Order -> KHQR Render/Verify -> Order History/Detail -> Refund Request -> Edit Profile.

## Acceptance criteria

- [ ] `flutter analyze` completes with `No issues found!`.
- [ ] `flutter test` passes 100% of unit and widget tests with zero live HTTP calls.
- [ ] Debug build succeeds cleanly.
- [ ] End-to-end manual checklist against `ecommerce-MA-backend` (`supabase` profile) passes and results are documented in the final PR.

## Test plan

- [ ] `flutter analyze`
- [ ] `flutter test`
- [ ] `flutter build apk --debug`
- [ ] Manual E2E verification checklist recorded.

## Definition of Done

- [ ] Implemented and reviewed.
- [ ] Tests pass with commands recorded.
- [ ] PR targets `development` (never `main`).
