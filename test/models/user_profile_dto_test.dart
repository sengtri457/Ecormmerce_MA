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
    });
  });
}
