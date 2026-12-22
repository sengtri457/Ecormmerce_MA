# Smart Recommendations — Full-Stack Design & Agent Handoff Specification

> **Status:** Design approved — ready for cross-repo implementation.  
> **Date:** 2026-12-22  
> **Target Branches:** `development` in both repositories.  
> **Backend Repo (Phase 1):** https://github.com/sengtri457/ecommerce-MA-backend (`Spring Boot 4.1.2`, `Java 21`, `PostgreSQL / Supabase`, `Flyway` through `V1_9`)  
> **Mobile Repo (Phase 2):** https://github.com/sengtri457/Ecormmerce_MA (`Flutter 3.41.6`, `Dart 3.11.4`, `ChangeNotifier` + `AppScope` / `AppDependencies`)

---

## 1. Agent Handoff Overview

This document is the single canonical spec for implementing **Smart Recommendations** across the Spring Boot backend and the Flutter mobile app.

- **Phase 1 — Backend Agent (`ecommerce-MA-backend`)**: Implement Tasks **B1–B7** in Section 10 on a feature branch off `development` (e.g., `feat/recommendations-module`). Follow all Flyway, RLS, `CurrentUserService`, `ApiResponseUtil`, and H2/PostgreSQL test conventions documented below.
- **Phase 2 — Flutter Agent (`Ecormmerce_MA`)**: Implement Tasks **M1–M6** in Section 10 on a feature branch off `development` (e.g., `feat/smart-recommendations-ui`). Mobile work can begin immediately against the exact REST contract in Section 6 using fake repositories, then verify end-to-end once Phase 1 lands on `development`.

---

## 2. Understanding Summary

- **What is being built:** A zero-cost **Smart Recommendation** system spanning Spring Boot + PostgreSQL APIs and Flutter UI across three surfaces:
  1. **Home Screen** — personalized **`"FOR YOU"`** horizontal product rail (`HOME_FOR_YOU`).
  2. **Product Detail Screen** — upgraded **`"STYLE WITH"`** / similar items replacing the placeholder store-wide newest-6 query in `lib/screens/product/product_detail_screen.dart` (`PRODUCT_SIMILAR`).
  3. **Shopping Bag Screen** — **`"COMPLETE YOUR LOOK"`** cross-sell rail tailored to items currently in the bag (`BAG_CROSS_SELL`).
- **Why it exists:** Help fashion shoppers discover relevant, in-stock products faster without knowing exact search queries, and measure engagement with lightweight impression/click/add-to-bag CTR tracking.
- **Target users:**
  - **Authenticated customers:** Full hybrid personalization from paid/delivered orders, active bag items, wishlist items, and server-stored product views.
  - **Guests & brand-new accounts (cold start):** Device-local recent view history passed on query params + best-selling/featured in-stock fallback.
- **Hard quality invariants:**
  1. Recommend **only active, non-deleted products** (`p.is_active = TRUE AND p.deleted_at IS NULL`).
  2. Recommend **only in-stock products** (`EXISTS` non-deleted variant with `stock_quantity > 0`).
  3. Exclude the source product on `PRODUCT_SIMILAR`.
  4. Exclude items already in the cart on `HOME_FOR_YOU` and `BAG_CROSS_SELL`, and exclude items purchased in the last 30 days on `HOME_FOR_YOU` (unless catalog backfill is required to meet `limit`).
- **Constraints:** Full-stack zero-cost architecture (Spring Boot + PostgreSQL/Supabase + Flutter). No paid ML/LLM APIs and no separate Python inference service.
- **Explicit non-goals (v1):**
  - No neural embeddings / `pgvector` pipeline.
  - No real-time A/B experimentation platform.
  - No manual Admin Portal pinning UI.
  - No push/email recommendation campaigns.
  - No changes to checkout, pricing, inventory reservation, or Bakong KHQR payment flows.

---

## 3. Non-Functional Requirements & Explicit Assumptions

| Dimension | Target / Constraint | Status |
| :--- | :--- | :--- |
| **Performance** | `< 200 ms` p95 for all recommendation `GET` endpoints; Flutter loads asynchronously without blocking Home, Product Detail, or Bag rendering. | Assumption |
| **Scale** | `< 10,000` products, `< 50,000` users, `< 100` RPS — indexed PostgreSQL SQL + Caffeine in-memory cache is sufficient (no Redis/Kafka). | Assumption |
| **Security & Privacy** | Logged-in views/events resolve `user_id` strictly from Supabase JWT via `CurrentUserService` (never from request body). Both new tables enable PostgreSQL RLS and revoke direct mutations from `anon`/`authenticated` matching `V1_2`. Guest views stay device-local (capped at 10 product IDs, zero PII). All user-scoped local state clears on sign-out and direct account switch. | Requirement |
| **Reliability** | **Non-blocking graceful degradation** — if any recommendation endpoint fails, times out, or returns empty, Home/Detail/Bag stay 100% functional by hiding the rail silently. Fire-and-forget view/event endpoints never block navigation or add-to-bag. | Requirement |
| **Maintenance** | Scoring weights live in one typed `@ConfigurationProperties(prefix = "app.recommendations")` class so tuning requires zero schema or API changes. | Requirement |

---

## 4. Decision Log

| # | Decision | Alternatives Considered | Why Chosen |
| :-: | :--- | :--- | :--- |
| 1 | Focus on **Smart Recommendations** across Home, Product Detail, and Bag | Recently Viewed only, Instant Search Assist, Shop the Look | Highest discovery & conversion impact; directly replaces the placeholder `STYLE WITH` feed in Flutter |
| 2 | **Full-stack zero-cost** (Spring Boot + PostgreSQL + Flutter) | Paid ML / `pgvector` service, Flutter-only heuristics | Fits zero-cost constraint while keeping scoring & stock filtering authoritative on the server |
| 3 | **Hybrid signals + lightweight view tracking + guest fallback** | Existing DB signals only, Admin manual pinning | Reacts quickly to browsing while gracefully handling cold-start guests |
| 4 | **In-stock filtering + cart/owned exclusions + CTR/add-to-bag events** | AOV-only focus, no analytics | Prevents dead-end out-of-stock clicks and provides basic engagement visibility |
| 5 | **Option A: Dedicated `com.ma.backend.modules.recommendation` module + live hybrid SQL scoring (`V1_10`)** | Option B: Scheduled precomputed batch tables; Option C: Stateless endpoints inside `catalog` | Clean module boundary, real-time reactivity, zero extra infra, and easy future swap to batch/embeddings without breaking API contracts |
| 6 | **Upsert-on-view `PRIMARY KEY (user_id, product_id)`** on `user_product_views` | Append-only view log table | Bounds storage to at most 1 row per user×product with fast `(user_id, last_viewed_at DESC)` lookup |
| 7 | **`CurrentUserService.getOptionalUserId()` + `permitAll()` on read/event routes** | Separate `/public` vs `/private` duplicate endpoints | One clean contract for both guests and signed-in users while keeping `POST /views` strictly authenticated |
| 8 | **Reuse existing `ProductResponse` inside recommendation DTOs** | Custom stripped `RecommendedProductCard` DTO | Zero duplication; Flutter reuses `Product.fromApiJson(...)`, variant stock checks, wishlist hearts, and `ProductDetailScreen` navigation unchanged |

---

## 5. Backend Architecture & Database Schema (`ecommerce-MA-backend`)

### 5.1 Package Layout

Create a dedicated module matching existing sibling modules (`catalog`, `wishlist`, `cart`, `order`, `review`):

```text
backend/src/main/java/com/ma/backend/modules/recommendation/
├── config/
│   ├── RecommendationCacheConfig.java       # Caffeine CacheManager beans (5m / 60s TTLs)
│   └── RecommendationProperties.java        # @ConfigurationProperties("app.recommendations")
├── controller/
│   └── RecommendationController.java        # /api/v1/recommendations/**
├── dto/
│   ├── request/
│   │   ├── RecordProductViewRequest.java    # { Integer productId }
│   │   └── RecommendationEventRequest.java  # surface, eventType, productId, sourceProductId?, strategy, position?, sessionKey?
│   └── response/
│       ├── RecommendationFeedResponse.java  # surface, strategy, List<RecommendedProductResponse>
│       └── RecommendedProductResponse.java  # ProductResponse product, String reason, double score, String strategy
├── entity/
│   ├── UserProductView.java
│   ├── UserProductViewId.java               # @Embeddable (userId UUID, productId Integer)
│   └── RecommendationEvent.java
├── enums/
│   ├── RecommendationEventType.java         # IMPRESSION, CLICK, ADD_TO_BAG
│   ├── RecommendationStrategy.java          # HYBRID, SIMILAR, CO_PURCHASE, COMPLEMENTARY, TRENDING_FALLBACK
│   └── RecommendationSurface.java           # HOME_FOR_YOU, PRODUCT_SIMILAR, BAG_CROSS_SELL
├── repository/
│   ├── UserProductViewRepository.java
│   ├── RecommendationEventRepository.java
│   └── RecommendationQueryRepository.java   # JdbcTemplate / EntityManager native SQL for hybrid scoring
└── service/
    ├── RecommendationService.java
    ├── RecommendationEventService.java
    └── impl/
        ├── RecommendationServiceImpl.java
        └── RecommendationEventServiceImpl.java
```

*(Reuse existing `com.ma.backend.modules.catalog.mapper` / `ProductService` mapping helpers to convert matched `Product` rows with ordered `images` and active `variants` into `ProductResponse` without N+1 queries.)*

### 5.2 Flyway Migration — `V1_10__recommendations_and_events.sql`

> Latest migration on `development` is `V1_9__analytics_reporting_indexes.sql`. Name the new migration **`V1_10__recommendations_and_events.sql`**.  
> Existing PK types verified from entities: `users.id` is `UUID`, `products.id` is `INTEGER`.

```sql
-- ============================================================================
-- MA E-Commerce: Smart Recommendations & View/Event Tracking (V1.10)
-- Apply after: V1_9__analytics_reporting_indexes.sql
-- ============================================================================

-- 1. Authenticated user product views (upsert-on-view; bounded 1 row per user x product)
CREATE TABLE user_product_views (
    user_id        UUID        NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    product_id     INTEGER     NOT NULL REFERENCES products(id) ON DELETE CASCADE,
    view_count     INTEGER     NOT NULL DEFAULT 1,
    last_viewed_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    PRIMARY KEY (user_id, product_id),
    CONSTRAINT chk_user_product_views_count_positive CHECK (view_count >= 1)
);

CREATE INDEX idx_user_product_views_user_recent
    ON user_product_views (user_id, last_viewed_at DESC);

-- 2. Recommendation engagement telemetry (nullable user_id supports guests)
CREATE TABLE recommendation_events (
    id                UUID        PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id           UUID        NULL REFERENCES users(id) ON DELETE SET NULL,
    session_key       VARCHAR(64) NULL,
    surface           VARCHAR(32) NOT NULL,
    event_type        VARCHAR(32) NOT NULL,
    product_id        INTEGER     NOT NULL REFERENCES products(id) ON DELETE CASCADE,
    source_product_id INTEGER     NULL REFERENCES products(id) ON DELETE SET NULL,
    strategy          VARCHAR(32) NOT NULL,
    position          SMALLINT    NULL,
    created_at        TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT chk_rec_events_surface CHECK (
        surface IN ('HOME_FOR_YOU', 'PRODUCT_SIMILAR', 'BAG_CROSS_SELL')
    ),
    CONSTRAINT chk_rec_events_type CHECK (
        event_type IN ('IMPRESSION', 'CLICK', 'ADD_TO_BAG')
    ),
    CONSTRAINT chk_rec_events_position_non_negative CHECK (
        position IS NULL OR position >= 0
    )
);

CREATE INDEX idx_rec_events_surface_type_created
    ON recommendation_events (surface, event_type, created_at DESC);

CREATE INDEX idx_rec_events_product_created
    ON recommendation_events (product_id, created_at DESC);

-- 3. PostgREST security & RLS guardrails (matches V1_2__security_and_rls_guardrails.sql)
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'anon') THEN
        REVOKE INSERT, UPDATE, DELETE, TRUNCATE ON TABLE user_product_views, recommendation_events FROM anon;
    END IF;

    IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'authenticated') THEN
        REVOKE INSERT, UPDATE, DELETE, TRUNCATE ON TABLE user_product_views, recommendation_events FROM authenticated;
    END IF;
END $$;

ALTER TABLE user_product_views ENABLE ROW LEVEL SECURITY;
ALTER TABLE recommendation_events ENABLE ROW LEVEL SECURITY;
```

### 5.3 Security Updates

1. **`CurrentUserService.java`**: Add an optional helper alongside `getUserId()`:
   ```java
   public Optional<UUID> getOptionalUserId() {
       Authentication authentication = SecurityContextHolder.getContext().getAuthentication();
       if (authentication == null || !authentication.isAuthenticated()
               || authentication instanceof AnonymousAuthenticationToken) {
           return Optional.empty();
       }
       String principalName = (authentication instanceof JwtAuthenticationToken jwtAuth)
               ? jwtAuth.getName()
               : authentication.getName();
       try {
           return Optional.of(UUID.fromString(principalName));
       } catch (IllegalArgumentException | NullPointerException ex) {
           return Optional.empty();
       }
   }
   ```
2. **`SecurityConfig.java`**: Add rules **above** `.anyRequest().authenticated()`:
   ```java
   .requestMatchers(HttpMethod.GET, "/api/v1/recommendations/**").permitAll()
   .requestMatchers(HttpMethod.POST, "/api/v1/recommendations/events").permitAll()
   ```
   *(Do **not** permit `POST /api/v1/recommendations/views` — it must remain authenticated.)*

   > **Important:** In `dev-basic` mode and `supabase-jwt` mode alike, Spring Security's `oauth2ResourceServer().jwt(...)` / `httpBasic()` still populates `SecurityContextHolder` when a valid `Authorization` header is sent on a `permitAll()` route, so `getOptionalUserId()` cleanly resolves logged-in callers and returns `Optional.empty()` for guests. Verify this with a MockMvc test covering both authenticated and anonymous calls.

### 5.4 Caching & Test-Profile Notes

- **Caching:** Add `spring-boot-starter-cache` and `com.github.ben-manes.caffeine:caffeine` to `backend/pom.xml` (both zero-cost, in-process).
  - `similarProducts`: TTL `5 minutes`, max `500` entries, key `productId + ":" + limit`.
  - `trendingFallback`: TTL `5 minutes`, max `50` entries, key `(departmentId ?: "all") + ":" + limit`.
  - `forYou` / `cartCrossSell`: TTL `60 seconds`, max `1,000` entries (or skip caching initially — at `< 100 RPS` indexed SQL is already fast), evicted per user on view/cart/wishlist change if cached.
- **H2 vs PostgreSQL in `backend/pom.xml`:** `surefire.excludedGroups` defaults to `postgres`. Keep unit/MockMvc tests H2-compatible and tag real Postgres native-SQL / Flyway verification tests with `@Tag("postgres")` so default `mvn test` stays green.

---

## 6. REST API Contract & Hybrid Scoring Engine

### 6.1 Response Envelope

All `GET` endpoints return standard `ApiResponseUtil.success("Recommendations retrieved successfully", payload)`:

```json
{
  "statusCode": 200,
  "message": "Recommendations retrieved successfully",
  "timestamp": "2026-12-22T08:30:00Z",
  "payload": {
    "surface": "HOME_FOR_YOU",
    "strategy": "HYBRID",
    "items": [
      {
        "product": {
          "id": 104,
          "uuidId": "c1f8c4d2-...",
          "title": "Merino Turtleneck",
          "brand": "MA ATELIER",
          "basePrice": 85.00,
          "originalPrice": 110.00,
          "discountPercent": 23,
          "rating": 4.8,
          "reviewCount": 14,
          "isNew": true,
          "isFeatured": false,
          "images": [],
          "variants": [],
          "subcategory": { "id": "...", "slug": "knits", "name": "Knits" }
        },
        "reason": "Because you saved Coats",
        "score": 84.5,
        "strategy": "HYBRID"
      }
    ]
  }
}
```

### 6.2 Endpoints

| Method & Path | Auth | Query / Body Parameters | Response |
| :--- | :--- | :--- | :--- |
| `GET /api/v1/recommendations/for-you` | Optional | `limit` (int, default `8`, min `1`, max `20`), `departmentId` (UUID, optional), `recentProductIds` (CSV of positive ints, optional, max `10`), `excludeProductIds` (CSV of positive ints, optional, max `20`) | `200 OK` `SuccessResponse<RecommendationFeedResponse>` (`surface: HOME_FOR_YOU`) |
| `GET /api/v1/recommendations/products/{productId}/similar` | Optional | `productId` (path, positive int), `limit` (int, default `6`, min `1`, max `20`) | `200 OK` `SuccessResponse<RecommendationFeedResponse>` (`surface: PRODUCT_SIMILAR`), or `404` if `productId` does not exist / is deleted |
| `GET /api/v1/recommendations/cart-cross-sell` | Optional | `limit` (int, default `6`, min `1`, max `20`), `seedProductIds` (CSV of positive ints, optional, max `20` — used when guest or explicit override) | `200 OK` `SuccessResponse<RecommendationFeedResponse>` (`surface: BAG_CROSS_SELL`). Returns empty `items: []` when bag/seeds are empty |
| `POST /api/v1/recommendations/views` | **Required** | `{ "productId": 101 }` (`@NotNull @Positive`) | `204 No Content`. Upserts `(user_id, product_id)`, increments `view_count`, sets `last_viewed_at = now()`. Return `404` if product is missing/deleted |
| `POST /api/v1/recommendations/events` | Optional | `{ "surface": "HOME_FOR_YOU", "eventType": "CLICK", "productId": 104, "sourceProductId": null, "strategy": "HYBRID", "position": 0, "sessionKey": "guest-uuid" }` | `202 Accepted` (empty body). Validates enum values, `productId > 0`, `position >= 0` if set, `sessionKey.length <= 64`. Sets `user_id` from JWT when authenticated |

### 6.3 Shared Candidate Eligibility Invariant

Every recommendation read query **must** enforce:

```sql
p.is_active = TRUE
AND p.deleted_at IS NULL
AND EXISTS (
    SELECT 1
    FROM product_variants pv
    WHERE pv.product_id = p.id
      AND pv.deleted_at IS NULL
      AND pv.stock_quantity > 0
)
```

*(Optionally filter `c.department_id = :departmentId` when `departmentId` is passed on `for-you`.)*

### 6.4 Hybrid Scoring Formulas (`RecommendationProperties`)

All numeric weights live in `app.recommendations.*` (`application.yml` defaults below):

#### A. `PRODUCT_SIMILAR` ("STYLE WITH")
Exclude `p.id = :productId`. Let `src` be the source product joined through `subcategories → categories → departments`.

| Signal | Score | Reason Label (first highest-signal match) |
| :--- | :---: | :--- |
| Same `subcategory_id` | `+40` | `"Similar style"` |
| Same `category_id` (different subcategory) | `+22` | `"More in {categoryName}"` |
| Same `department_id` (different category — complementary) | `+12` | `"Style with"` |
| Same `LOWER(TRIM(brand))` | `+15` | `"More from {brand}"` |
| Price proximity (`ABS(p.base_price - src.base_price) / NULLIF(src.base_price, 0) <= 0.30`) | `+15` | *(boost only)* |
| Co-purchase count across non-cancelled orders containing both `src` and `p` | `+LEAST(co_count * 10, 30)` | `"Frequently bought together"` |
| Quality tie-breaker | `+(p.rating * 2) + (is_featured ? 3 : 0)` | *(tie-breaker)* |

- **Diversity cap:** When `limit >= 4`, cap items from the exact same `subcategory_id` at `3` so `"STYLE WITH"` mixes close alternatives with complementary pieces.
- **Strategy label:** `CO_PURCHASE` if co-purchase dominates the item's score; otherwise `SIMILAR`.

#### B. `HOME_FOR_YOU`
Build a lightweight in-memory affinity profile from signals in the last **90 days** (top 20 per source):

| Signal Source | Base Weight | Notes |
| :--- | :---: | :--- |
| Paid / Delivered `order_items` (last 90d) | `5.0` | Strongest intent |
| Active `user_cart_items` | `4.0` | High current intent |
| `user_wishlist` | `3.0` | Explicit taste |
| `user_product_views` (top 20 by `last_viewed_at DESC`) | `2.0` (`<=7d`), `1.0` (`8–30d`), `0.5` (`>30d`) | Recency decay |
| Query `recentProductIds` (guest or fallback) | `2.0` | Ignored if product ID invalid/inactive |

For each candidate product:
- **Exclusions:** Exclude items in `user_cart_items`, items in `order_items` from the last 30 days (non-cancelled), and any `excludeProductIds`.
- **Affinity score:** Sum matching normalized weights across `subcategory_id` (`×1.0`), `category_id` (`×0.6`), `department_id` (`×0.3`), `brand` (`×0.5`), plus median-price-band bonus (`+10` if within `±35%` of user's weighted median price).
- **Popularity boost:** `+LEAST(sales_30d * 2, 20) + (p.rating * 2) + (is_featured ? 3 : 0)`.
- **Cold-start & backfill (`TRENDING_FALLBACK`):** If no signals exist (guest with no local views, brand-new account) or fewer than `limit` items have affinity score `> 0`, backfill remaining slots with top in-stock products ordered by `(sales_30d DESC, is_featured DESC, rating DESC, created_at DESC)`. If `items` were backfilled completely, set feed `strategy = TRENDING_FALLBACK`.
- **Reason text:** e.g. `"Because you saved Coats"`, `"Inspired by your recent views"`, or `"Trending now"` for fallback items.

#### C. `BAG_CROSS_SELL`
- **Seeds:** Authenticated user's active `user_cart_items` product IDs (plus optional `seedProductIds` when guest). If no seeds exist, return `items: []`.
- **Exclusions:** All seed/bag product IDs.
- **Score:**
  - Co-purchase with any seed product: `+LEAST(co_count * 12, 35)` → reason `"Often paired with your bag"`.
  - **Complementary category** in same `department_id` (`category_id NOT IN seedCategoryIds`, e.g., Clothes → Shoes/Accessories): `+28` → reason `"Complete your look"`.
  - Same `brand` as a seed product: `+10`.
  - **Optional free-shipping nudge bonus:** If authenticated cart subtotal `< store_settings.free_shipping_threshold` and candidate `base_price` is between `(gap * 0.5)` and `(gap * 1.5)`, add `+8`.
  - Quality tie-breaker: `+(p.rating * 2) + (is_featured ? 3 : 0)`.
- Backfill remaining slots with trending in-stock items not in the bag if needed.

### 6.5 Lightweight View Pruning

In `RecommendationEventServiceImpl.recordView(UUID userId, Integer productId)`:
- Perform atomic PostgreSQL upsert:
  ```sql
  INSERT INTO user_product_views (user_id, product_id, view_count, last_viewed_at)
  VALUES (:userId, :productId, 1, now())
  ON CONFLICT (user_id, product_id)
  DO UPDATE SET
      view_count = user_product_views.view_count + 1,
      last_viewed_at = now();
  ```
- Keep read queries bounded to `ORDER BY last_viewed_at DESC LIMIT 20`. Periodically (or only when `view_count` upsert runs and row count > 100), prune oldest rows beyond 100 per user.

---

## 7. Flutter Architecture & UI Integration (`Ecormmerce_MA`)

### 7.1 New Files

| File | Responsibility |
| :--- | :--- |
| `lib/models/recommendation_models.dart` | `RecommendationSurface`, `RecommendationEventType`, `RecommendedProductItem` (`Product product`, `String reason`, `double score`, `String strategy`), `RecommendationFeed` (`surface`, `strategy`, `items`). Reuses `Product.fromApiJson(...)`. |
| `lib/repositories/recommendation_repository.dart` | Abstract `RecommendationRepository` + `RemoteRecommendationRepository` using existing `ApiClient`. |
| `lib/services/recent_views_store.dart` | Lightweight capped ring buffer (max `10` unique product IDs, most-recent-first) + ephemeral `sessionKey` (`Uuid().v4()`). Provides `clear()` invoked on sign-out and direct account switch. |
| `lib/controllers/recommendation_controller.dart` | `ChangeNotifier` managing `forYou`, `cartCrossSell`, and `similarByProductId` state. Follows hardened PR #42 patterns: `_isDisposed`, `_safeNotify()`, generation counters for out-of-order responses, `_isSessionValid(requestUserId)` in `try` and `catch`, immediate `_resetUserScopedState()` on logout/account switch, and silent error handling. |

### 7.2 Dependency Wiring (`lib/core/di/app_scope.dart`)

Add to `AppDependencies` and `AppDependencies.createDefault(...)`:
- `final RecommendationRepository recommendationRepository;`
- `final RecentViewsStore recentViewsStore;`
- `final RecommendationController recommendationController;`

Listen to `AuthController` (reload `forYou` / clear user-scoped state on logout or user switch) and `CartController` (refresh `cartCrossSell` only when the set of distinct `productId`s in the bag changes — not on quantity ticks).

### 7.3 UI Surface Integration

1. **Home Screen (`lib/screens/home/home_screen.dart`)**
   - Render **`"FOR YOU"`** section using existing `HomeSectionHeader` + `ProductHorizontalList` (subtitle reflects strategy, e.g., `"Picked for your style"` or `"Trending in stock"`).
   - Hide cleanly (`SizedBox.shrink()`) when loading initially fails or `items.isEmpty` — never show an error banner on Home.
   - On product card tap: emit `CLICK` (`HOME_FOR_YOU`, `position`, `strategy`) asynchronously before pushing `ProductDetailScreen`.
2. **Product Detail Screen (`lib/screens/product/product_detail_screen.dart`)**
   - Replace the existing placeholder `deps.catalogRepository.getProducts(const CatalogProductQuery(page: 0, size: 6))` (lines 100–103) with `deps.recommendationRepository.getSimilarProducts(_product.id, limit: 6)` (fail silently to `const []` so the page never breaks).
   - Record view once per screen open (in post-frame / init, guarded by `_didRecordView`):
     - `deps.recentViewsStore.record(_product.id)` (always, guest & logged-in).
     - `if (deps.authController.isLoggedIn) unawaited(deps.recommendationRepository.recordProductView(_product.id))`.
   - Upgrade `lib/screens/product/widgets/product_recommendations.dart` to show `recommendedProducts` in a horizontal scrollable rail (up to 6 items, displaying optional subtle `reason` caption when available) and emit `CLICK` (`PRODUCT_SIMILAR`, `sourceProductId: currentProduct.id`, `position`) on tap.
3. **Shopping Bag Screen (`lib/screens/bag/shopping_bag_screen.dart`)**
   - Below `BagOrderSummary`, when `cart.items.isNotEmpty` and `recommendations.cartCrossSell.isNotEmpty`, show a **`"COMPLETE YOUR LOOK"`** horizontal rail.
   - Tapping a card emits `CLICK` (`BAG_CROSS_SELL`) and opens `ProductDetailScreen`; adding to bag from a recommendation detail view can optionally pass source attribution to emit `ADD_TO_BAG`.

---

## 8. Error Handling, Edge Cases & Risks

### 8.1 Error Handling Rules
- **Read endpoints fail silently on client:** Network timeouts, offline mode, or `5xx` hide the shelf cleanly — never block browsing, product details, or checkout.
- **Write telemetry is fire-and-forget:** `POST /views` and `POST /events` wrap errors in `try/catch` and never show SnackBars. Deduplicate `IMPRESSION` events client-side per `(surface, productId, sourceProductId)` within the active screen session so scroll rebuilds don't spam the backend.

### 8.2 Edge Cases
- **Sign-out & direct User A → User B switch:** Immediately clear `forYou`, `cartCrossSell`, and `recentViewsStore`; discard any in-flight responses whose `requestUserId != currentUserId`.
- **Guest → Sign-in transition:** Pass local `recentProductIds` on the first `for-you` request after login until server-side `user_product_views` exist.
- **Small catalog / all variants out of stock:** Query backfills from eligible in-stock products; if zero eligible items remain, return `items: []` and hide the rail.
- **Deleted or inactive `productId` on `GET /products/{productId}/similar`:** Backend returns `404`; Flutter catches silently and hides `"STYLE WITH"`.
- **Rapid product navigation:** Generation counter in `RecommendationController` discards stale `/similar` responses from previously opened products.
- **Invalid CSV params (`recentProductIds=abc,-1`):** Backend returns `400 Bad Request` via validation or ignores malformed tokens? **Contract:** reject non-positive integers / lists exceeding max size (`10` for `recentProductIds`, `20` for `excludeProductIds` / `seedProductIds`) with `400 Bad Request`.

### 8.3 Risks & Mitigations

| Risk | Mitigation |
| :--- | :--- |
| Slow native SQL join under concurrent Home loads | Keep indexes from `V1_3` / `V1_9` / `V1_10` active + Caffeine cache (`5m` similar/trending, `60s` for-you) + limit candidate pool |
| Feedback loop showing the exact same products forever | Exclude cart items & 30-day purchases on `HOME_FOR_YOU`; enforce subcategory diversity cap (`max 3`) on `PRODUCT_SIMILAR` |
| Unbounded growth of `recommendation_events` | Keep payloads lean (IDs + enums only); optional scheduled cleanup pruning events older than 90 days in a future iteration |
| Event endpoint spam from anonymous callers | Enforce strict payload validation + lightweight per-IP/session rate limiting (reuse existing rate-limiting approach if present in backend) |
| Flutter UI rebuild spam firing duplicate `IMPRESSION` events | Track already-logged impression keys per mounted widget/session in a `Set<String>` |

---

## 9. Testing Strategy

### 9.1 Backend (`ecommerce-MA-backend`)
1. **Flyway & RLS (`FlywayMigrationVerificationTest`):** Verify `V1_10` applies cleanly after `V1_9`, constraints exist, and RLS is enabled on both `user_product_views` and `recommendation_events`.
2. **Scoring Unit Tests:**
   - `PRODUCT_SIMILAR`: excludes self, ranks same subcategory > same category > complementary, boosts brand/price proximity/co-purchase, caps subcategory diversity at 3, excludes out-of-stock products.
   - `HOME_FOR_YOU`: applies weight ordering (`order > cart > wishlist > view`), excludes cart & 30-day purchases, falls back to `TRENDING_FALLBACK` for cold-start guests.
   - `BAG_CROSS_SELL`: returns empty list on empty bag, excludes in-bag items, prioritizes co-purchase & complementary categories.
3. **MockMvc Controller Tests:**
   - `GET /for-you`, `GET /products/{id}/similar`, `GET /cart-cross-sell` return `200` for both guests and authenticated users.
   - `POST /views` returns `401` for guests and `204` for authenticated users.
   - `POST /events` returns `202` for both guests (with `sessionKey`) and authenticated users, and `400` on invalid enum/negative `productId`.
4. **PostgreSQL Integration Test (`@Tag("postgres")`):** Validate native upsert (`ON CONFLICT`) and real scoring queries against PostgreSQL (matching existing `surefire.excludedGroups=postgres` pattern).

### 9.2 Flutter (`Ecormmerce_MA`)
1. **Unit Tests:**
   - `test/models/recommendation_models_test.dart`: JSON parsing of `RecommendationFeed`, unknown enum fallbacks, embedded `ProductResponse` parsing.
   - `test/repositories/recommendation_repository_test.dart`: query params (`limit`, `departmentId`, `recentProductIds`, `seedProductIds`), headers, and `POST /views` & `POST /events` payloads.
   - `test/controllers/recommendation_controller_test.dart`: guest `recentProductIds` forwarding, sign-out wipe, direct User A → User B switch isolation, out-of-order response generation guard, post-dispose safety, silent failure degradation.
2. **Widget & E2E Tests:**
   - Add `FakeRecommendationRepository` to `test/helpers/fake_app_dependencies.dart`.
   - `ProductDetailScreen`: verifies `"STYLE WITH"` uses `getSimilarProducts` (not store-wide newest-6), records view, emits `CLICK` on tap, and hides cleanly on API error.
   - `HomeScreen`: renders `"FOR YOU"` rail when items exist and hides when empty/error.
   - `ShoppingBagScreen`: renders `"COMPLETE YOUR LOOK"` cross-sell rail only when bag has items and refreshes when bag product IDs change.

---

## 10. Implementation Checklist (Separate Agents)

### Phase 1 — Backend Agent (`sengtri457/ecommerce-MA-backend`)
- [ ] **B1:** Add `V1_10__recommendations_and_events.sql` (tables, indexes, check constraints, RLS + role revokes) and update `FlywayMigrationVerificationTest`.
- [ ] **B2:** Add `CurrentUserService.getOptionalUserId()` and update `SecurityConfig` (`permitAll()` for `GET /api/v1/recommendations/**` and `POST /api/v1/recommendations/events`; keep `POST /views` authenticated).
- [ ] **B3:** Create `com.ma.backend.modules.recommendation` entities, enums, DTOs, repositories, and `RecommendationProperties` + Caffeine `RecommendationCacheConfig`.
- [ ] **B4:** Implement `RecommendationQueryRepository` + `RecommendationServiceImpl` (eligibility filter, `PRODUCT_SIMILAR`, `HOME_FOR_YOU`, `BAG_CROSS_SELL`, cold-start fallback, diversity cap).
- [ ] **B5:** Implement `RecommendationEventServiceImpl` (atomic `user_product_views` upsert + bounded pruning, `recommendation_events` insert) and `RecommendationController`.
- [ ] **B6:** Add unit tests, MockMvc controller tests, and `@Tag("postgres")` query/upsert integration tests.
- [ ] **B7:** Run `mvn test` (and Postgres profile tests if available), verify OpenAPI/Scalar docs expose `/api/v1/recommendations/**`, and open PR to `development`.

### Phase 2 — Flutter Agent (`sengtri457/Ecormmerce_MA`)
- [ ] **M1:** Add `lib/models/recommendation_models.dart`, `lib/services/recent_views_store.dart`, and `lib/repositories/recommendation_repository.dart`.
- [ ] **M2:** Add `lib/controllers/recommendation_controller.dart` with full disposal, generation, and session-isolation guards; wire into `AppDependencies` (`lib/core/di/app_scope.dart`).
- [ ] **M3:** Upgrade `ProductDetailScreen` & `ProductRecommendations` widget (replace newest-6 placeholder, record local + server views, emit `CLICK` events).
- [ ] **M4:** Integrate `"FOR YOU"` rail into `HomeScreen` and `"COMPLETE YOUR LOOK"` cross-sell rail into `ShoppingBagScreen` (graceful empty/error hiding + deduplicated `IMPRESSION` events).
- [ ] **M5:** Add `FakeRecommendationRepository` + unit, controller, widget, and offline E2E tests covering guest, signed-in, account switch, and error fallback paths.
- [ ] **M6:** Run `flutter analyze` and `flutter test`, verify against Phase 1 live backend (`--dart-define-from-file=.env`), and open PR to `development`.
