import 'package:flutter_test/flutter_test.dart';
import 'package:pajak_toraja/data/models/user_model.dart';

void main() {
  group('UserModel.fromJson', () {
    test('membaca payload profil dari backend', () {
      final user = UserModel.fromJson({
        'id': 7,
        'email': 'admin@pajaktoraja.local',
        'name': 'Admin Pajak Toraja',
        'phone': '08123456789',
        'role': 'ADMIN',
        'status': 'ACTIVE',
        'avatarUrl': null,
        'isVerified': true,
        'notificationUpdates': false,
        'notificationOrders': true,
        'createdAt': '2026-12-04T08:00:00.000Z',
        'totalSpent': '150000.00',
      });

      expect(user.id, 7);
      expect(user.role, 'ADMIN');
      expect(user.isAdmin, isTrue);
      expect(user.displayName, 'Admin Pajak Toraja');
      expect(user.notificationUpdates, isFalse);
      expect(user.totalSpent, 150000);
      expect(user.createdAt, isNotNull);
    });

    test('memakai email sebagai nama jika name kosong', () {
      final user = UserModel.fromJson({
        'id': 1,
        'email': 'user@pajaktoraja.local',
        'name': null,
      });

      expect(user.displayName, 'user');
      expect(user.isAdmin, isFalse);
      expect(user.role, 'USER');
      expect(user.isUser, isTrue);
      // Role lama tetap dibaca sebagai USER.
      expect(
        UserModel.fromJson({'id': 2, 'role': 'CUSTOMER'}).role,
        'USER',
      );
      expect(
        UserModel.fromJson({'id': 3, 'role': 'PEMILIK_PESTA'}).role,
        'USER',
      );
    });
  });
}
