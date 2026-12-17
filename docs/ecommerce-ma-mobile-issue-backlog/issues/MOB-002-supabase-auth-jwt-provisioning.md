# [MOB-002] Integrate Supabase Auth, JWT Bearer interceptor, and user auto-provisioning

- **GitHub Issue:** [#15](https://github.com/sengtri457/Ecormmerce_MA/issues/15)
- **Priority:** P0
- **Area:** Auth
- **Milestone:** M1 — Foundation & Auth
- **Dependencies:** MOB-001
- **Target integration branch:** `development`
- **Backend reference:** `SecurityConfig.java`, `SupabaseJwtAuthenticationConverter.java`, `UserProvisioningServiceImpl.java`, `UserProfileController.java` (`GET/PUT /api/v1/users/me`)

## Objective

Integrate real Supabase Auth (email/password sign-in, sign-up with `full_name` metadata, password reset, session restoration) and connect `AuthController` to Spring Boot `/api/v1/users/me` auto-provisioning.

## Current behavior

`SignInScreen` pre-fills `sengtri@example.com` / `password123` and flips `MockDataService().isLoggedIn` after a 600ms delay. `SignUpScreen` ignores user input. Neither screen uses `Form` or `lib/helpers/validators.dart`. `SplashScreen` only loads local JSON fixtures.

## Expected behavior

`SplashScreen` restores active Supabase sessions and fetches `/api/v1/users/me`. `SignInScreen` and `SignUpScreen` validate inputs with `Validators`, authenticate via Supabase Auth, pass `full_name` metadata on sign-up, and trigger automatic user provisioning in Spring Boot on the first authenticated request.

## Scope

- Update `lib/models/user_profile.dart` (`UserProfile` with `phoneNumber`, `role`, `active`, `addressesCount`; `UserAddress` with `recipientName`, `phone`, `postalCode`, `latitude`, `longitude`, defensive `json['isDefault'] ?? json['default'] ?? false`).
- Create `lib/repositories/auth_repository.dart` wrapping `SupabaseClient.auth` (`signInWithPassword`, `signUp` passing `data: {'full_name': fullName.trim()}`, `resetPasswordForEmail`, `signOut`, `authStateChanges`).
- Create `lib/repositories/user_repository.dart` (`GET /api/v1/users/me`, `PUT /api/v1/users/me`).
- Create `lib/controllers/auth_controller.dart` (`ChangeNotifier`) managing session state, loading/error state, and auto-loading `/api/v1/users/me` on sign-in.
- Wire `SplashScreen` to restore Supabase session + bootstrap public storefront data.
- Wire `SignInScreen` and `SignUpScreen` to `Form` + `Validators`, remove hardcoded mock credentials, wire real error feedback and password reset, and remove fake social login stubs.

## Technical notes (Verified Backend Constraints)

- Authenticated customer routes require running `ecommerce-MA-backend` with `--spring.profiles.active=supabase` (`app.security.mode=supabase-jwt`), because `dev-basic` uses non-UUID principal `'customer'` which fails `CurrentUserService.getUserId()`.
- `SignUpScreen` must send `data: {'full_name': fullName.trim()}` so `UserProvisioningServiceImpl` populates `public.users.full_name` on first authenticated request.
- `AddressResponse.java` uses primitive `boolean isDefault`, so Jackson serializes `"default"` in JSON; `UserAddress.fromJson` must read `json['isDefault'] ?? json['default'] ?? false`.

## Acceptance criteria

- [ ] `SplashScreen` restores active Supabase sessions automatically on app launch.
- [ ] `SignInScreen` and `SignUpScreen` validate all inputs using `Validators` before network calls.
- [ ] Signing up creates a Supabase Auth user with `full_name` metadata and provisions a `public.users` row via `GET /api/v1/users/me`.
- [ ] `AuthController.signOut()` clears Supabase session and user profile state cleanly.
- [ ] No hardcoded mock credentials or fake social sign-in stubs remain.

## Test plan

- [ ] Unit tests for `UserProfile` / `UserAddress` DTO parsing (`test/models/user_profile_dto_test.dart`).
- [ ] Unit tests for `AuthController` sign-in, sign-up, error handling, and sign-out (`test/controllers/auth_controller_test.dart`).
- [ ] Widget tests for `SignInScreen` & `SignUpScreen` validation and submission (`test/screens/auth_screens_test.dart`).

## Definition of Done

- [ ] Implemented and reviewed.
- [ ] Tests pass with commands recorded.
- [ ] PR targets `development` (never `main`).
