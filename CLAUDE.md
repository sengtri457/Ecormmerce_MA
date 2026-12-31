# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

Flutter storefront app (MA Studio) backed by a separate Spring Boot repo, `ecommerce-MA-backend`, with Supabase Auth. The package name is spelled `ecormmerce_ma`; keep that spelling in imports.

## Commands

```powershell
flutter pub get
flutter analyze
flutter test                                                  # offline; live backend tests are skipped
flutter test test/controllers/cart_controller_test.dart       # one file
flutter test test/widget_test.dart --plain-name "App smoke test"   # one test

Copy-Item .env.example .env          # first-time setup
.\scripts\run-dev.ps1                # run with .env; extra args go to flutter run
.\scripts\run-dev.ps1 -d chrome      # adds --web-port=3000 (backend CORS allows only :3000 and :5173)
.\scripts\test-backend.ps1           # probe the backend and run the live contract test
```

`run-dev.ps1` also sets up `adb reverse` for physical Android devices when `API_BASE_URL` is a localhost URL. Without the script, use `flutter run --dart-define-from-file=.env`.

Run the backend with the `supabase` Spring profile. `dev-basic` does not satisfy the authenticated endpoints, which need a UUID subject.

## Configuration

- `.env` is compiled in through `--dart-define-from-file`, not read at runtime, so changes need a full restart.
- `AppConfig` rewrites localhost URLs to `10.0.2.2` on Android emulators only. `MainActivity.kt` detects emulators over a method channel.
- With blank Supabase values the app runs in guest mode (`NoOpAuthRepository`): storefront and catalog browsing work, account features do not.
- Leave `ENABLE_DEVICE_PREVIEW=false`; device_preview 1.3.1 crashes on Flutter 3.41+.

## Architecture

Screens → controllers (`ChangeNotifier`) → repositories (abstract class plus `Remote*` implementation) → `ApiClient` (Dio). There is no state management package or named routing: screens use `ListenableBuilder` and `Navigator.push`.

**Dependency injection:** `lib/core/di/app_scope.dart` wires everything. `AppDependencies.createDefault` builds the graph and accepts repository overrides; widgets read it with `AppScope.of(context)`.
- App-wide controllers are fields: auth, storefront, wishlist, cart, address, recommendation.
- Per-screen controllers come from `create*Controller()` factories and must be disposed by the screen: catalog, checkout, KHQR payment, order, refund.
- A new repository needs its interface and `Remote*` class, wiring in `AppDependencies`, and a fake in `test/helpers/fake_app_dependencies.dart`.

**Networking:** `ApiClient` adds the bearer token and `X-Request-ID`, retries once after a 401 using a single shared session refresh, and maps every Dio failure to `ApiException` (`statusCode` 0 means a network error). Repositories unwrap responses with `SuccessResponse` or `PaginationResponse`.

**Session isolation:** user-scoped controllers listen to `AuthController`, reset when the user changes, and drop responses that belong to an earlier session (`_isSessionValid`). They notify through `_safeNotify` so nothing fires after disposal. Follow this pattern in new async methods; `session_isolation_test.dart` and `race_conditions_test.dart` cover it.

**Screen loading:** loads started from `didChangeDependencies` are deferred with `addPostFrameCallback`, because controllers notify synchronously and would otherwise trigger build-phase exceptions.

**Curated content:** `lib/services/department_repository.dart` is hardcoded editorial content for the home tabs, not an API repository like those in `lib/repositories/`.

## Backend contract rules

- Pagination requests are 0-based, but the `page` in responses is 1-based. Use `hasNext` and a local next-page counter.
- Bag items are added by `variantId`, not product ID.
- Placing an order and requesting a refund send an `Idempotency-Key`. `CheckoutController` reuses the key while address, promo, notes and cart are unchanged; keep that so retries cannot create duplicate orders.
- Omit `currency` when initiating KHQR payments; the backend uses the order's currency and rejects a mismatch.
- Poll KHQR verification no faster than every 3.5 s (the backend returns 429 below 3 s), and stop on expiry, a terminal state or dispose.
- Promo validation sends `subtotal`, not `orderSubtotal`.
- Boolean fields can lose their `is` prefix in responses (`default`, `active`), while address requests expect `isDefault`. Parse both forms.

## Tests

- Build widget and controller tests on `buildFakeAppHarness()`, or `buildFakeAppDependencies()` when you don't need the individual fakes. Pass `signedIn: true` for account flows.
- `test/audit/lifecycle_and_overflow_audit_test.dart` checks screens for overflow and build-phase errors at small viewports and larger text scales. Add new screens to it.

## Git workflow

Branch from `development` and open PRs against `development`. `development` is the GitHub default branch; `main` was removed, so do not recreate it. Run `flutter analyze` and `flutter test` before committing.

## Docs

- `docs/ecommerce-ma-mobile-issue-backlog/README.md`: v1 scope and exclusions (no courier tracking, saved cards, push notifications or webhooks), contract rules and Git workflow.
- `docs/plans/`: dated implementation plans.
- `docs/DATABASE_CANONICAL_SCHEMA.md`: the authoritative database schema.
- `MOBILE_GAP_AND_MIGRATION_GUIDE.md` and `FLUTTER_MODEL_MIGRATION_GUIDE.md` describe the earlier mock-JSON app, not the current code.
