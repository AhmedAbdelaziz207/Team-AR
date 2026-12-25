import 'package:team_ar/features/auth/register/model/register_admin_request.dart';
import 'package:team_ar/features/plans_screen/model/user_plan.dart';

/// Holds validated customer registration details in memory until payment is
/// confirmed, preventing unpaid free accounts from being created on the server.
class PendingRegistrationData {
  final String userName;
  final String displayName;
  final String email;
  final String password;
  final UserPlan plan;
  final DateTime startPackage;
  final DateTime endPackage;

  const PendingRegistrationData({
    required this.userName,
    required this.displayName,
    required this.email,
    required this.password,
    required this.plan,
    required this.startPackage,
    required this.endPackage,
  });

  RegisterAdminRequest toRegisterAdminRequest() => RegisterAdminRequest(
        userName: userName,
        email: email,
        password: password,
        startPackage: startPackage,
        endPackage: endPackage,
        packageId: plan.id ?? 1,
      );
}
