# [MOB-008] Build Saved Addresses CRUD and checkout address selection

- **GitHub Issue:** [#21](https://github.com/sengtri457/Ecormmerce_MA/issues/21)
- **Priority:** P1
- **Area:** Profile
- **Milestone:** M4 — Addresses, Checkout & KHQR Payment
- **Dependencies:** MOB-002
- **Target integration branch:** `development`
- **Backend reference:** `UserAddressController.java` (`/api/v1/address/**`), `AddressRequest.java`, `AddressResponse.java`

## Objective

Build `SavedAddressesScreen` and `AddressController` for full CRUD management of customer shipping addresses and selection during checkout.

## Current behavior

`UserProfileScreen` has a stubbed `'Saved Addresses'` row (`onTap: () {}`). `UserAddress` lacks `recipientName`, `phone`, `postalCode`, `latitude`, `longitude`, and `toJson()`.

## Expected behavior

Customers can view, create, edit, set default, and delete saved addresses in `SavedAddressesScreen`, and select or add an address directly from `CheckoutScreen`.

## Scope

- Create `lib/repositories/address_repository.dart`:
  - `GET /api/v1/address`
  - `GET /api/v1/address/{addressId}`
  - `POST /api/v1/address`
  - `PUT /api/v1/address/{addressId}`
  - `DELETE /api/v1/address/{addressId}`
  - `PATCH /api/v1/address/{addressId}/default`
- Create `lib/controllers/address_controller.dart` (`ChangeNotifier`) tracking addresses, default address getter, loading/error state.
- Create `lib/screens/profile/saved_addresses_screen.dart` + Add/Edit Address bottom sheet/form:
  - Validate required non-blank `label`, `recipientName`, `phone`, `street`, `city`, `country`, plus optional `postalCode` and `isDefault`.
  - Support `selectionMode: true` returning the chosen `UserAddress` to `CheckoutScreen`.
  - Handle `409 Conflict` gracefully when attempting to delete the default address.

## Technical notes (Verified Backend Constraints)

- **CRITICAL Jackson Key Asymmetry:** `AddressResponse.java` uses primitive `boolean isDefault`, so Jackson serializes **`"default"`** in JSON responses, whereas `AddressRequest.java` uses boxed `Boolean isDefault` and expects **`"isDefault"`** in requests. `UserAddress.fromJson` must read `json['isDefault'] ?? json['default'] ?? false`, and `toJson` must send `'isDefault'`.
- `recipientName` and `phone` are `@NotBlank` on `AddressRequest` and are snapshotted into orders at checkout.

## Acceptance criteria

- [ ] Users can list, add, edit, set default, and delete addresses.
- [ ] Form validates all required backend fields (`label`, `recipientName`, `phone`, `street`, `city`, `country`).
- [ ] Attempting to delete the default address surfaces the server `409 Conflict` message cleanly.
- [ ] `SavedAddressesScreen` works both from Profile and as a picker from `CheckoutScreen`.

## Test plan

- [ ] Unit tests for `UserAddress` parsing `"default"` vs `"isDefault"` and `toJson()` serialization.
- [ ] Unit tests for `AddressController` CRUD, setDefault, and `409` delete handling.
- [ ] Widget tests for `SavedAddressesScreen` and address form validation.

## Definition of Done

- [ ] Implemented and reviewed.
- [ ] Tests pass with commands recorded.
- [ ] PR targets `development` (never `main`).
