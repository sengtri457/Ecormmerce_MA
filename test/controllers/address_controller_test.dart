import 'dart:async';
import 'package:ecormmerce_ma/controllers/address_controller.dart';
import 'package:ecormmerce_ma/controllers/auth_controller.dart';
import 'package:ecormmerce_ma/core/network/api_envelope.dart';
import 'package:ecormmerce_ma/models/user_profile.dart';
import 'package:ecormmerce_ma/repositories/address_repository.dart';
import 'package:ecormmerce_ma/repositories/auth_repository.dart';
import 'package:ecormmerce_ma/repositories/user_repository.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeAuthRepo implements AuthRepository {
  AuthSessionUser? _user;
  final _ctrl = StreamController<AuthSessionUser?>.broadcast();

  @override
  String? get currentAccessToken => _user == null ? null : 'fake-jwt';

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

class _FakeAddressRepo implements AddressRepository {
  final List<UserAddress> store = [];
  bool failSetDefault = false;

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
    if (updated.isDefault) {
      for (var i = 0; i < store.length; i++) {
        store[i] = store[i].copyWith(isDefault: false);
      }
    }
    store[idx] = updated;
    return updated;
  }

  @override
  Future<void> setDefaultAddress(String addressId) async {
    if (failSetDefault) {
      failSetDefault = false;
      throw const ApiException(
        statusCode: 500,
        errorCode: 'INTERNAL_ERROR',
        message: 'Set default failed',
      );
    }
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
  final office = UserAddress(
    id: 'addr-office',
    label: 'Office',
    recipientName: 'Sok Dara',
    phone: '+85598765432',
    street: 'Monivong Blvd',
    city: 'Phnom Penh',
    country: 'Cambodia',
    isDefault: false,
  );
  final home = UserAddress(
    id: 'addr-home',
    label: 'Home',
    recipientName: 'Sok Dara',
    phone: '+85512345678',
    street: 'Street 271',
    city: 'Phnom Penh',
    country: 'Cambodia',
    isDefault: true,
  );

  group('AddressController', () {
    test('loads default-first on sign-in and clears on sign-out', () async {
      final auth = AuthController(
        authRepository: _FakeAuthRepo(),
        userRepository: _FakeUserRepo(),
      );
      final repo = _FakeAddressRepo()..store.addAll([office, home]);
      final controller = AddressController(
        addressRepository: repo,
        authController: auth,
      );

      await auth.signIn(email: 'dara@example.com', password: 'password123');
      await pumpEventQueue();

      expect(controller.addresses, hasLength(2));
      expect(controller.addresses.first.id, 'addr-home');
      expect(controller.defaultAddress?.id, 'addr-home');

      await auth.signOut();
      expect(controller.addresses, isEmpty);
      expect(controller.defaultAddress, isNull);
    });

    test('CRUD, setDefault rollback, and 409 delete conflict handling', () async {
      final auth = AuthController(
        authRepository: _FakeAuthRepo(),
        userRepository: _FakeUserRepo(),
      );
      final repo = _FakeAddressRepo()..store.addAll([home, office]);
      final controller = AddressController(
        addressRepository: repo,
        authController: auth,
        autoLoadOnAuth: false,
      );

      await auth.signIn(email: 'dara@example.com', password: 'password123');
      await controller.loadAddresses(refresh: true);

      // Deleting default address fails with 409 and preserves list
      final deletedDefault = await controller.deleteAddress('addr-home');
      expect(deletedDefault, isFalse);
      expect(controller.isConflictError, isTrue);
      expect(
        controller.errorMessage,
        'Please set another address as default before deleting this address.',
      );
      expect(controller.addresses, hasLength(2));

      // setDefault rollback on failure
      repo.failSetDefault = true;
      final failedSetDefault = await controller.setDefaultAddress('addr-office');
      expect(failedSetDefault, isFalse);
      expect(controller.defaultAddress?.id, 'addr-home');

      // setDefault succeeds and promotes office
      expect(await controller.setDefaultAddress('addr-office'), isTrue);
      expect(controller.defaultAddress?.id, 'addr-office');
      expect(controller.addresses.first.id, 'addr-office');

      // Former default can now be deleted
      expect(await controller.deleteAddress('addr-home'), isTrue);
      expect(controller.addresses, hasLength(1));

      // Create new default address
      final created = await controller.createAddress(
        UserAddress(
          id: '',
          label: 'Studio',
          recipientName: 'Sok Dara',
          phone: '+85511223344',
          street: 'Street 308',
          city: 'Phnom Penh',
          country: 'Cambodia',
          isDefault: true,
        ),
      );
      expect(created, isNotNull);
      expect(controller.defaultAddress?.label, 'Studio');

      // Update address
      final updated = await controller.updateAddress(
        created!.id,
        created.copyWith(label: 'Flagship Studio'),
      );
      expect(updated?.label, 'Flagship Studio');
    });
  });
}
