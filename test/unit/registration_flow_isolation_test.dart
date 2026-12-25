import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:team_ar/features/confirm_subscription/logic/confirm_subscription_cubit.dart';

String _buildJwtWithExpiry(DateTime exp) {
  final header = base64Url.encode(utf8.encode('{"alg":"HS256","typ":"JWT"}'));
  final payload = base64Url.encode(
    utf8.encode(
      jsonEncode({
        'nameid': 'admin_1',
        'role': 'Admin',
        'exp': exp.millisecondsSinceEpoch ~/ 1000,
      }),
    ),
  );
  return '$header.$payload.sig';
}

void main() {
  group('ConfirmSubscriptionCubit.evaluateAdminCreationAllowed', () {
    final validToken = _buildJwtWithExpiry(
      DateTime.now().add(const Duration(hours: 2)),
    );
    final expiredToken = _buildJwtWithExpiry(
      DateTime.now().subtract(const Duration(hours: 2)),
    );

    test('denies admin flow when entered from guest/trainee signup (isAdminFlow=false) even with stale Admin prefs', () {
      final allowed = ConfirmSubscriptionCubit.evaluateAdminCreationAllowed(
        isAdminFlow: false,
        token: validToken,
        role: 'Admin',
        isRealAdmin: true,
      );
      expect(allowed, isFalse);
    });

    test('denies admin flow when token is missing or expired', () {
      expect(
        ConfirmSubscriptionCubit.evaluateAdminCreationAllowed(
          isAdminFlow: true,
          token: null,
          role: 'Admin',
          isRealAdmin: true,
        ),
        isFalse,
      );
      expect(
        ConfirmSubscriptionCubit.evaluateAdminCreationAllowed(
          isAdminFlow: true,
          token: expiredToken,
          role: 'Admin',
          isRealAdmin: true,
        ),
        isFalse,
      );
    });

    test('denies admin flow when active user is a Trainee', () {
      final allowed = ConfirmSubscriptionCubit.evaluateAdminCreationAllowed(
        isAdminFlow: true,
        token: validToken,
        role: 'Trainee',
        isRealAdmin: false,
      );
      expect(allowed, isFalse);
    });

    test('allows admin creation ONLY when isAdminFlow=true AND active non-expired Admin token is present', () {
      final allowed = ConfirmSubscriptionCubit.evaluateAdminCreationAllowed(
        isAdminFlow: true,
        token: validToken,
        role: 'Admin',
        isRealAdmin: true,
      );
      expect(allowed, isTrue);
    });
  });
}
