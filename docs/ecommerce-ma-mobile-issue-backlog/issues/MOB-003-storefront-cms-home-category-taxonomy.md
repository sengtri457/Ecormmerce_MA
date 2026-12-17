# [MOB-003] Integrate public storefront CMS (banners, store settings) and live Home/Category taxonomy

- **GitHub Issue:** [#16](https://github.com/sengtri457/Ecormmerce_MA/issues/16)
- **Priority:** P1
- **Area:** Catalog
- **Milestone:** M2 — Catalog & Storefront
- **Dependencies:** MOB-001
- **Target integration branch:** `development`
- **Backend reference:** `PublicStorefrontController.java` (`/api/v1/storefront/banners`, `/settings`), `PublicTaxonomyController.java` (`/api/v1/catalog/departments`, `/departments/{id}/categories`, `/subcategories`), `PublicCatalogController.java` (`/products/homepage`, `/departments/{id}/products`)

## Objective

Replace hardcoded home banners, store settings, and local JSON taxonomy with live public backend APIs (`GET /api/v1/storefront/**` and `GET /api/v1/catalog/**`) while ensuring all network images render reliably.

## Current behavior

`HomeScreen` reads static `DepartmentRepository` data and local JSON `MockDataService`. `CategoryScreen` hardcodes `['WOMEN', 'MEN', 'KIDS']` and drops filter arguments in `_openFilter()`. `DepartmentCategoryGrid` and `CategoryHorizontalList` use `Image.asset(...)` directly instead of `AppImage`.

## Expected behavior

`HomeScreen` and `CategoryScreen` load live storefront banners, store settings, departments (`WOMEN`, `MEN`, `KIDS`, `ACCESSORIES`), categories, subcategories, and homepage/department products from the backend, rendering network/CDN images through `AppImage`.

## Scope

- Create `lib/models/storefront_models.dart`:
  - `StoreBanner` (`id`, `title`, `subtitle`, `imageUrl`, `linkType`, `linkTarget`, `displayOrder`, `isActive` parsing `json['isActive'] ?? json['active'] ?? true`, `startsAt`, `expiresAt`).
  - `PublicStoreSettings` (`storeName`, `supportEmail`, `supportPhone`, `currency`, `exchangeRateKhr`, `standardShippingFee`, `freeShippingThreshold`, `estimatedShipBusinessDays`, `refundWindowDays`, `refundPolicySummary`).
- Update `lib/models/department_taxonomy.dart`, `lib/models/category_item.dart`, and `lib/models/subcategory.dart` to parse backend UUID taxonomy (`DepartmentResponse`, `CategoryResponse`, `SubcategoryResponse`).
- Create `lib/repositories/storefront_repository.dart` and `lib/controllers/storefront_controller.dart`.
- Wire `HomeScreen`: load live hero banners, store settings, departments, homepage `exclusiveProducts` / `bestSellingProducts`, and department `newProducts` / `trendingProducts`. Normalize `'accessory'` <-> `'accessories'` when matching seeded department slugs.
- Fix image loading bypasses: replace hardcoded `Image.asset` in `lib/screens/home/widgets/department_category_grid.dart` and `lib/screens/home/widgets/category_horizontal_list.dart` with `AppImage`.
- Wire `CategoryScreen` to load all backend departments dynamically (`WOMEN`, `MEN`, `KIDS`, `ACCESSORIES`) and fix `_openFilter()` so applied filter parameters are passed through to `ProductListScreen`.

## Technical notes (Verified Backend Constraints)

- `BannerResponse.java` uses primitive `boolean isActive`, so Jackson serializes it as **`"active"`** in JSON; `StoreBanner.fromJson` must read `json['isActive'] ?? json['active'] ?? true`.
- Seeded backend departments (`seed-dev-catalog.sql`) use slug `'accessories'`, whereas `DepartmentRepository` uses `'accessory'`.
- Guest browsing requires no JWT on `GET /api/v1/storefront/**` and `GET /api/v1/catalog/**`.

## Acceptance criteria

- [ ] Guest users can browse Home and Category screens populated entirely from live backend APIs.
- [ ] `StoreBanner` parses both `active` and `isActive` keys cleanly.
- [ ] `HomeScreen` department tabs map cleanly to backend department UUIDs (including `accessories`).
- [ ] `DepartmentCategoryGrid` and `CategoryHorizontalList` use `AppImage` so network/CDN URLs render without crashing.
- [ ] `CategoryScreen` filter action forwards selected price/category/size to `ProductListScreen`.

## Test plan

- [ ] Unit tests for `StoreBanner`, `PublicStoreSettings`, and taxonomy DTOs.
- [ ] Unit tests for `StorefrontController` department/homepage loading and slug normalization.
- [ ] Widget tests for `HomeScreen` and `CategoryScreen` rendering with fake repositories.

## Definition of Done

- [ ] Implemented and reviewed.
- [ ] Tests pass with commands recorded.
- [ ] PR targets `development` (never `main`).
