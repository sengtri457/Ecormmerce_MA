import 'dart:async';
import 'package:ecormmerce_ma/core/config/app_config.dart';
import 'package:ecormmerce_ma/core/di/app_scope.dart';
import 'package:ecormmerce_ma/core/network/api_envelope.dart';
import 'package:ecormmerce_ma/models/cart_item.dart';
import 'package:ecormmerce_ma/models/user_profile.dart';
import 'package:ecormmerce_ma/repositories/address_repository.dart';
import 'package:ecormmerce_ma/repositories/auth_repository.dart';
import 'package:ecormmerce_ma/repositories/cart_repository.dart';
import 'package:ecormmerce_ma/repositories/user_repository.dart';
import 'package:ecormmerce_ma/screens/auth/sign_in_screen.dart';
import 'package:ecormmerce_ma/screens/checkout/checkout_screen.dart';
import 'package:ecormmerce_ma/screens/profile/saved_addresses_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _TestAuthRepo implements AuthRepository {
  AuthSessionUser? _user;
  final _ctrl = StreamController<AuthSessionUser?>.broadcast();

  _TestAuthRepo({bool signedIn = false})
    : _user = signedIn
          ? const AuthSessionUser(id: 'uid-1', email: 'dara@example.com')
          : null;

  @override
  String? get currentAccessToken => _user == null ? null : 'jwt-token';

  @override
  AuthSessionUser? get currentUser => _user;

  @override
  Stream<AuthSessionUser?> get authStateChanges => _ctrl.stream;

  @override
  Future<bool> refreshSession() async => _user != null;

  @override
  Future<AuthSessionUser> signInWithPassword({
    required String email,
    required String password,
  }) async {
    _user = AuthSessionUser(id: 'uid-1', email: email);
    _ctrl.add(_user);
    return _user!;
  }

  @override
  Future<AuthSignUpResult> signUp({
    required String fullName,
    required String email,
    required String password,
  }) async => AuthSignUpResult(user: _user, requiresEmailConfirmation: false);

  @override
  Future<void> resetPasswordForEmail(String email) async {}

  @override
  Future<AuthSessionUser?> signInWithGoogle() async => null;

  @override
  Future<void> updatePassword(String password) async {}

  @override
  Future<void> signOut() async {
    _user = null;
    _ctrl.add(null);
  }
}

class _FakeUserRepo implements UserRepository {
  @override
  Future<void> deleteCurrentUser() async {}

  @override
  Future<UserProfile> getCurrentUserProfile() async => UserProfile(
    id: 'uid-1',
    fullName: 'Dara',
    email: 'dara@example.com',
    avatarUrl: '',
    tier: 'Member',
    ordersCount: 0,
    wishlistCount: 0,
  );

  @override
  Future<UserProfile> updateCurrentUserProfile({
    String? fullName,
    String? phoneNumber,
    String? avatarUrl,
  }) => getCurrentUserProfile();
}

class _FakeCartRepo implements CartRepository {
  @override
  Future<CartModel> addItem({
    required String variantId,
    required int quantity,
  }) async => const CartModel.empty();

  @override
  Future<void> clearCart() async {}

  @override
  Future<CartModel> getCurrentCart() async => const CartModel.empty();

  @override
  Future<CartModel> moveItemToWishlist(String cartItemId) async =>
      const CartModel.empty();

  @override
  Future<CartModel> removeItem(String cartItemId) async =>
      const CartModel.empty();

  @override
  Future<CartModel> selectAll(bool selected) async => const CartModel.empty();

  @override
  Future<CartModel> updateItem(
    String cartItemId, {
    int? quantity,
    bool? selected,
  }) async => const CartModel.empty();
}

class _FakeAddressRepo implements AddressRepository {
  final List<UserAddress> store;

  _FakeAddressRepo(this.store);

  @override
  Future<List<UserAddress>> getAddresses() async => List.from(store);

  @override
  Future<UserAddress> getAddressById(String addressId) async =>
      store.firstWhere((a) => a.id == addressId);

  @override
  Future<UserAddress> createAddress(UserAddress address) async {
    final created = address.copyWith(id: 'addr-${store.length + 1}');
    if (created.isDefault) {
      for (var i = 0; i < store.length; i++) {
        store[i] = store[i].copyWith(isDefault: false);
      }
    }
    store.add(created);
    return created;
  }

  @override
  Future<UserAddress> updateAddress(
    String addressId,
    UserAddress address,
  ) async {
    final idx = store.indexWhere((a) => a.id == addressId);
    final updated = address.copyWith(id: addressId);
    store[idx] = updated;
    return updated;
  }

  @override
  Future<void> setDefaultAddress(String addressId) async {
    for (var i = 0; i < store.length; i++) {
      store[i] = store[i].copyWith(isDefault: store[i].id == addressId);
    }
  }

  @override
  Future<void> deleteAddress(String addressId) async {
    final target = store.firstWhere((a) => a.id == addressId);
    if (target.isDefault) {
      throw const ApiException(
        statusCode: 409,
        errorCode: 'CONFLICT',
        message:
            'Please set another address as default before deleting this address.',
      );
    }
    store.removeWhere((a) => a.id == addressId);
  }
}

void main() {
  UserAddress buildHome() => UserAddress(
    id: 'addr-home',
    label: 'Home',
    recipientName: 'Sok Dara',
    phone: '+85512345678',
    street: 'Street 271',
    city: 'Phnom Penh',
    country: 'Cambodia',
    postalCode: '12000',
    isDefault: true,
  );

  UserAddress buildOffice() => UserAddress(
    id: 'addr-office',
    label: 'Office',
    recipientName: 'Sok Dara',
    phone: '+85598765432',
    street: 'Monivong Blvd',
    city: 'Phnom Penh',
    country: 'Cambodia',
    isDefault: false,
  );

  testWidgets('SavedAddressesScreen shows guest prompt and navigates to SignInScreen', (
    tester,
  ) async {
    final deps = AppDependencies.createDefault(
      config: AppConfig.resolve(isAndroid: false),
      authRepository: _TestAuthRepo(signedIn: false),
      userRepository: _FakeUserRepo(),
      cartRepository: _FakeCartRepo(),
      addressRepository: _FakeAddressRepo([buildHome()]),
    );

    await tester.pumpWidget(
      AppScope(
        dependencies: deps,
        child: const MaterialApp(home: SavedAddressesScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Sign in to manage addresses'), findsOneWidget);
    await tester.tap(find.text('Sign in').last);
    await tester.pumpAndSettle();
    expect(find.byType(SignInScreen), findsOneWidget);
  });

  testWidgets('SavedAddressesScreen validates form, creates address, and surfaces 409 on deleting default', (
    tester,
  ) async {
    final deps = AppDependencies.createDefault(
      config: AppConfig.resolve(isAndroid: false),
      authRepository: _TestAuthRepo(signedIn: true),
      userRepository: _FakeUserRepo(),
      cartRepository: _FakeCartRepo(),
      addressRepository: _FakeAddressRepo([buildHome(), buildOffice()]),
    );

    await tester.pumpWidget(
      AppScope(
        dependencies: deps,
        child: const MaterialApp(home: SavedAddressesScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Default'), findsOneWidget);
    expect(find.text('Office'), findsOneWidget);

    // The backend refuses to delete the default address, so nothing is sent.
    await tester.tap(find.text('Delete').first);
    await tester.pumpAndSettle();
    expect(
      find.text(
        'This is your default address. Set another one as default first.',
      ),
      findsOneWidget,
    );
    expect(find.text('Home'), findsOneWidget);

    // Clear the error snackbar before tapping the bottom Add New Address button
    ScaffoldMessenger.of(
      tester.element(find.byType(SavedAddressesScreen)),
    ).hideCurrentSnackBar();
    await tester.pumpAndSettle();

    // Open Add New Address form and trigger validation errors
    await tester.tap(find.text('Add new address'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Save address'));
    await tester.tap(find.text('Save address'));
    await tester.pumpAndSettle();

    expect(find.text('Label is required'), findsOneWidget);
    expect(find.text('Recipient name is required'), findsOneWidget);
    expect(find.text('Phone number is required'), findsOneWidget);
    expect(find.text('Street address is required'), findsOneWidget);
    expect(find.text('City is required'), findsOneWidget);
    expect(find.text('Country is required'), findsOneWidget);

    // Fill valid address and save
    await tester.enterText(find.byType(TextFormField).at(0), 'Studio');
    await tester.enterText(find.byType(TextFormField).at(1), 'Bopha');
    await tester.enterText(find.byType(TextFormField).at(2), '+85511223344');
    await tester.enterText(find.byType(TextFormField).at(3), 'Street 308');
    await tester.enterText(find.byType(TextFormField).at(4), 'Phnom Penh');
    await tester.enterText(find.byType(TextFormField).at(5), 'Cambodia');
    await tester.ensureVisible(find.text('Save address'));
    await tester.tap(find.text('Save address'));
    await tester.pumpAndSettle();

    expect(find.text('Studio'), findsOneWidget);
  });

  testWidgets('CheckoutScreen displays default address and picks another via SavedAddressesScreen', (
    tester,
  ) async {
    final deps = AppDependencies.createDefault(
      config: AppConfig.resolve(isAndroid: false),
      authRepository: _TestAuthRepo(signedIn: true),
      userRepository: _FakeUserRepo(),
      cartRepository: _FakeCartRepo(),
      addressRepository: _FakeAddressRepo([buildHome(), buildOffice()]),
    );

    await tester.pumpWidget(
      AppScope(
        dependencies: deps,
        child: const MaterialApp(home: CheckoutScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Street 271, Phnom Penh, 12000, Cambodia'), findsOneWidget);

    await tester.tap(find.text('Change'));
    await tester.pumpAndSettle();
    expect(find.text('Select address'), findsOneWidget);

    await tester.tap(find.text('Office'));
    await tester.pumpAndSettle();

    expect(find.text('Office'), findsOneWidget);
    expect(find.text('Monivong Blvd, Phnom Penh, Cambodia'), findsOneWidget);
  });
}
