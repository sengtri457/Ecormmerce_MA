# ecormmerce_ma

MA Studio E-Commerce Flutter application integrated with `ecommerce-MA-backend`.

## Local Environment Setup (`.env`)

1. Copy the template to a local, gitignored `.env` file:
   ```powershell
   Copy-Item .env.example .env
   ```
2. Edit `.env` with your target backend URL and optional Supabase Auth credentials:

| Target Platform | `API_BASE_URL` |
|---|---|
| Windows / macOS / Web / iOS Simulator | `http://localhost:8080/api/v1` |
| Android Emulator | `http://10.0.2.2:8080/api/v1` |
| Physical phone (same Wi-Fi) | `http://<YOUR_PC_LAN_IP>:8080/api/v1` |

- Leave `SUPABASE_URL` and `SUPABASE_ANON_KEY` blank to test guest storefront and catalog browsing.
- Fill both (supports legacy anon keys or `sb_publishable_...` keys) to enable sign-in, wishlist, bag, checkout, KHQR payments, orders, and profile editing.
- Never commit `.env` or real keys — `.env` is gitignored.

## Start the Backend

In your `ecommerce-MA-backend` repo, start Spring Boot with the `supabase` profile (`dev-basic` does not satisfy `CurrentUserService.getUserId()`):

```powershell
.\mvnw.cmd spring-boot:run "-Dspring-boot.run.profiles=supabase"
.\backend\scripts\seed-dev-catalog.ps1
```

## Test Backend Connection

Run the one-command connectivity check (probes storefront/catalog endpoints, optional Supabase health check, and runs the live Flutter repository contract test):

```powershell
.\scripts\test-backend.ps1
```

Or run the opt-in live Dart test directly:

```powershell
flutter test test/live/backend_connection_test.dart --dart-define-from-file=.env --dart-define=RUN_LIVE_BACKEND_TEST=true
```

Normal offline tests (`flutter test`) skip live backend checks and make zero network calls.

## Run the App with `.env`

```powershell
# PowerShell helper (validates .env, auto-sets --web-port=3000 for Web CORS)
.\scripts\run-dev.ps1
.\scripts\run-dev.ps1 -d chrome
.\scripts\run-dev.ps1 -d emulator-5554

# Or directly with Flutter CLI (include --web-port=3000 for Chrome/Edge Web
# because ecommerce-MA-backend CORS whitelists http://localhost:3000 & :5173)
flutter run --dart-define-from-file=.env
flutter run -d chrome --web-port=3000 --dart-define-from-file=.env
```

In VS Code, press **F5** using **`ecormmerce_ma (.env)`** (or **`ecormmerce_ma (.env Web :3000)`** when targeting Chrome/Edge Web).
