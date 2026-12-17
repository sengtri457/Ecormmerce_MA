# [MOB-001] Configure networking stack, environment config, Dio API client, and response envelopes

- **GitHub Issue:** [#14](https://github.com/sengtri457/Ecormmerce_MA/issues/14)
- **Priority:** P0
- **Area:** Networking
- **Milestone:** M1 — Foundation & Auth
- **Dependencies:** None
- **Target integration branch:** `development`
- **Backend reference:** `sengtri457/ecommerce-MA-backend` (`development`) — `ApiResponseUtil`, `SuccessResponse`, `PaginationResponse`, `ErrorResponse`, `CorsConfig`

## Objective

Establish the core networking, environment configuration, response-envelope parsing, idempotency key generation, and dependency injection foundation in `Ecormmerce_MA` so all feature modules can communicate cleanly with `ecommerce-MA-backend`.

## Current behavior

`pubspec.yaml` only includes UI/utility dependencies (`cupertino_icons`, `google_fonts`, `device_preview`, `email_validator`). `lib/main.dart` initializes `MockDataService().initialize()`, hardcodes `DevicePreview(enabled: true)`, and has no HTTP client, environment config, or DI container.

## Expected behavior

The app bootstraps `AppConfig`, `Supabase.initialize(...)` (when configured), and `AppScope` (`InheritedWidget`) holding repositories and `ChangeNotifier` controllers, while `ApiClient` handles `Dio` requests, Bearer JWT injection, `401` single-flight refresh, and typed `ErrorResponse` parsing.

## Scope

- Modify `pubspec.yaml` to add `dio`, `supabase_flutter`, `qr_flutter`, `uuid`, and `url_launcher`.
- Modify `lib/main.dart` to gate `DevicePreview(enabled: !kReleaseMode)` and bootstrap `AppConfig` + `Supabase.initialize(...)` + `AppScope`.
- Create `lib/core/config/app_config.dart` reading `--dart-define` values (`API_BASE_URL`, `SUPABASE_URL`, `SUPABASE_ANON_KEY`) with Android emulator (`http://10.0.2.2:8080/api/v1`) and desktop/iOS (`http://localhost:8080/api/v1`) defaults.
- Create `lib/core/network/api_envelope.dart` with `SuccessResponse<T>`, `PaginationResponse<T>`, and `ApiException` mapping backend `ErrorResponse` (`400 VALIDATION_ERROR`, `401 UNAUTHORIZED`, `403 FORBIDDEN`, `404 RESOURCE_NOT_FOUND`, `409 CONFLICT`, `429 RATE_LIMIT_EXCEEDED`).
- Create `lib/core/network/api_client.dart` wrapping `Dio` with timeouts, `X-Request-ID` UUID header, Bearer JWT injection, single-flight `401` token refresh retry, and uniform `DioException -> ApiException` conversion.
- Create `lib/core/network/idempotency.dart` and `lib/core/di/app_scope.dart`.

## Technical notes (Verified Backend Constraints)

- Query pagination uses **0-based** `?page=0&size=20&sort=createdAt,desc`, while `PaginationResponse.page` returned in JSON is **1-based** (`page.getNumber() + 1`). Always drive mobile pagination state off `hasNext` and a 0-based page counter.
- `CorsConfig.java` allows `Authorization`, `Origin`, `Content-Type`, `Accept`, `X-Request-ID`, `Idempotency-Key`.

## Acceptance criteria

- [ ] `AppConfig` resolves `--dart-define` variables with zero hardcoded secrets in source control.
- [ ] `SuccessResponse<T>` and `PaginationResponse<T>` accurately parse backend envelopes including `hasNext` and 1-based `page`.
- [ ] `ApiException` surfaces field-level `details` for `400 VALIDATION_ERROR` and exposes typed status helpers (`isUnauthorized`, `isForbidden`, `isConflict`, `isRateLimited`).
- [ ] `ApiClient` injects `Authorization: Bearer <jwt>` when authenticated and performs at most one refresh retry on `401`.
- [ ] `AppScope` cleanly injects repositories and controllers into the widget tree without breaking existing tests.

## Test plan

- [ ] Unit tests for `AppConfig` defaults and overrides (`test/core/app_config_test.dart`).
- [ ] Unit tests for `SuccessResponse`, `PaginationResponse`, and `ErrorResponse -> ApiException` parsing (`test/core/api_envelope_test.dart`).
- [ ] Unit tests for `ApiClient` using a mock `HttpClientAdapter` (`test/core/api_client_test.dart`).
- [ ] `flutter analyze` and `flutter test` pass.

## Definition of Done

- [ ] Implemented and reviewed.
- [ ] Tests pass with commands recorded.
- [ ] PR targets `development` (never `main`).
- [ ] No secrets or `.env` files committed.
