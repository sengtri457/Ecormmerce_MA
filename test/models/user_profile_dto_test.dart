import 'package:ecormmerce_ma/models/user_profile.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('UserProfile & UserAddress DTOs', () {
    test('parses Jackson "default" key and "isDefault" defensively', () {
      final fromBackend = UserAddress.fromJson({
        'id': 'addr-1',
        'label': 'Home',
        'recipientName': 'Sok Dara',
        'phone': '+85512345678',
        'street': 'Street 271',
        'city': 'Phnom Penh',
        'country': 'Cambodia',
        'postalCode': '12000',
        'default': true,
      });

      expect(fromBackend.isDefault, isTrue);
      expect(fromBackend.recipientName, 'Sok Dara');
      expect(fromBackend.phone, '+85512345678');

      final req = fromBackend.toRequestJson();
      expect(req['isDefault'], isTrue);
      expect(req.containsKey('default'), isFalse);
      expect(req['recipientName'], 'Sok Dara');
      expect(req['phone'], '+85512345678');

      final alias = fromBackend.toJson();
      expect(alias, req);
      expect(
        fromBackend.formattedAddress,
        'Street 271, Phnom Penh, 12000, Cambodia',
      );

      final nonDefault = UserAddress.fromJson({
        'id': 'addr-2',
        'label': 'Office',
        'recipientName': 'Sok Dara',
        'phone': '+85598765432',
        'street': 'Monivong Blvd',
        'city': 'Phnom Penh',
        'country': 'Cambodia',
        'default': false,
        'latitude': 11.5564,
        'longitude': 104.9282,
      });
      expect(nonDefault.isDefault, isFalse);
      expect(nonDefault.latitude, 11.5564);
      expect(nonDefault.longitude, 104.9282);
      expect(nonDefault.formattedAddress, 'Monivong Blvd, Phnom Penh, Cambodia');
      expect(nonDefault.toJson()['isDefault'], isFalse);
    });

    test('parses backend UserResponse with addressesCount and phoneNumber', () {
      final profile = UserProfile.fromJson({
        'id': '11111111-1111-1111-1111-111111111111',
        'email': 'dara@example.com',
        'fullName': 'Dara Sok',
        'phoneNumber': '+85512345678',
        'avatarUrl': 'https://cdn.example.com/avatar.png',
        'tier': 'Member',
        'role': 'ROLE_CUSTOMER',
        'active': true,
        'ordersCount': 2,
        'wishlistCount': 3,
        'addressesCount': 4,
      });

      expect(profile.phoneNumber, '+85512345678');
      expect(profile.role, 'ROLE_CUSTOMER');
      expect(profile.ordersCount, 2);
      expect(profile.wishlistCount, 3);
      expect(profile.addressesCount, 4);
      expect(profile.authProvider, 'EMAIL');
      expect(profile.linkedProviders, ['EMAIL']);
      expect(profile.hasPasswordLogin, isTrue);
      expect(profile.isGoogleLinked, isFalse);
    });

    test('parses Google-only and linked auth providers accurately', () {
      final googleOnly = UserProfile.fromJson({
        'id': 'u-google',
        'email': 'g@example.com',
        'fullName': 'Google Shopper',
        'authProvider': 'google',
        'linkedProviders': ['google'],
      });
      expect(googleOnly.authProvider, 'GOOGLE');
      expect(googleOnly.linkedProviders, ['GOOGLE']);
      expect(googleOnly.hasPasswordLogin, isFalse);
      expect(googleOnly.isGoogleLinked, isTrue);

      final linked = UserProfile.fromJson({
        'id': 'u-linked',
        'email': 'linked@example.com',
        'fullName': 'Linked Shopper',
        'authProvider': 'EMAIL',
        'linkedProviders': ['EMAIL', 'GOOGLE', 'email'],
      });
      expect(linked.authProvider, 'EMAIL');
      expect(linked.linkedProviders, ['EMAIL', 'GOOGLE']);
      expect(linked.hasPasswordLogin, isTrue);
      expect(linked.isGoogleLinked, isTrue);

      final googleOmittedList = UserProfile.fromJson({
        'id': 'u-google-2',
        'email': 'g2@example.com',
        'authProvider': 'GOOGLE',
      });
      expect(googleOmittedList.authProvider, 'GOOGLE');
      expect(googleOmittedList.linkedProviders, ['GOOGLE']);
      expect(googleOmittedList.hasPasswordLogin, isFalse);

      final csvLinked = UserProfile.fromJson({
        'id': 'u-csv',
        'email': 'csv@example.com',
        'authProvider': 'EMAIL',
        'linkedProviders': 'EMAIL, GOOGLE',
      });
      expect(csvLinked.linkedProviders, ['EMAIL', 'GOOGLE']);
      expect(csvLinked.hasPasswordLogin, isTrue);
      expect(csvLinked.isGoogleLinked, isTrue);

      final copied = googleOnly.copyWith(
        authProvider: 'EMAIL',
        linkedProviders: const ['EMAIL', 'GOOGLE'],
      );
      expect(copied.authProvider, 'EMAIL');
      expect(copied.hasPasswordLogin, isTrue);
      expect(copied.isGoogleLinked, isTrue);
      expect(copied.copyWith(fullName: 'Updated').linkedProviders, [
        'EMAIL',
        'GOOGLE',
      ]);
    });
  });
}
