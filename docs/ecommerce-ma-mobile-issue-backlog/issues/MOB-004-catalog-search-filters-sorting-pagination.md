# [MOB-004] Integrate server-side catalog search, filters, sorting, and pagination

- **GitHub Issue:** [#17](https://github.com/sengtri457/Ecormmerce_MA/issues/17)
- **Priority:** P1
- **Area:** Catalog
- **Milestone:** M2 — Catalog & Storefront
- **Dependencies:** MOB-001, MOB-003
- **Target integration branch:** `development`
- **Backend reference:** `PublicCatalogController.java` (`GET /api/v1/catalog/products`, `GET /api/v1/catalog/sizes`), `ProductFilterRequest.java`

## Objective

Replace client-side in-memory product filtering in `ProductListScreen` and `FilterBottomSheet` with server-side search, department/category/subcategory filtering, price range, size chips, sorting, and paginated scrolling.

## Current behavior

`ProductListScreen` filters `MockDataService().products` in memory, ignores the `cat` argument in `FilterBottomSheet.onApply(price, cat, size)`, has no sort selector despite `'FILTER & SORT'`, and has no pagination, loading, or error states.

## Expected behavior

`CatalogController` queries `GET /api/v1/catalog/products` and `GET /api/v1/catalog/sizes`, supports debounced search, full filter/sort controls, infinite scrolling via `hasNext`, and clean loading/empty/error-retry states.

## Scope

- Create `lib/repositories/catalog_repository.dart`:
  - `getProducts(...)` calling `GET /api/v1/catalog/products` with query params `searchTerm`, `departmentId`, `categoryId`, `subcategoryId`, `minPrice`, `maxPrice`, `sizes`, `isNew`, `isFeatured`, 0-based `page`, `size`, `sort`.
  - `getAvailableSizes()` calling `GET /api/v1/catalog/sizes`.
- Create `lib/controllers/catalog_controller.dart` managing filter state, debounced search, sort option (`createdAt,desc`, `basePrice,asc`, `basePrice,desc`, `rating,desc`), `hasNext` infinite-scroll pagination, loading/load-more states, and error retry.
- Wire `ProductListScreen` and `FilterBottomSheet`:
  - Pass `category` / `subcategoryId` selection properly (fixing current bug where `cat` parameter in `onApply` is ignored).
  - Add sort selector matching `'FILTER & SORT'` header.
  - Render loading, empty, and error-retry UI states.

## Technical notes (Verified Backend Constraints)

- Request query `page` is **0-based** (`page=0`), while `PaginationResponse.page` in the JSON body is **1-based** (`page: 1`); drive pagination off `hasNext` and an internal zero-based page counter.

## Acceptance criteria

- [ ] Search, department/category/subcategory filters, price range, size filter, and sort query the backend accurately.
- [ ] `FilterBottomSheet` applies category/subcategory, price, and size without dropping any argument.
- [ ] Scrolling loads additional pages when `hasNext == true` and stops cleanly at the last page.
- [ ] Loading, empty, and error-retry UI states are handled cleanly.

## Test plan

- [ ] Unit tests for `CatalogRepository` query-string serialization (`sizes`, UUID filters, 0-based `page`, `sort`).
- [ ] Unit tests for `CatalogController` pagination, reset-on-filter-change, and error recovery.
- [ ] Widget tests for `ProductListScreen` and `FilterBottomSheet`.

## Definition of Done

- [ ] Implemented and reviewed.
- [ ] Tests pass with commands recorded.
- [ ] PR targets `development` (never `main`).
