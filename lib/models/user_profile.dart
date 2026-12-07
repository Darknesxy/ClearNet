class UserProfile {
  final String id;
  final String email;
  final String displayName;
  final bool emailVerified;
  final String planId;
  final bool isPremium;

  const UserProfile({
    required this.id,
    required this.email,
    required this.displayName,
    required this.emailVerified,
    this.planId = 'free',
    this.isPremium = false,
  });

  factory UserProfile.fromJson(
    Map<String, dynamic> userJson, {
    Map<String, dynamic>? entitlementJson,
  }) {
    return UserProfile(
      id: userJson['id'] as String? ?? '',
      email: userJson['email'] as String? ?? '',
      displayName: userJson['display_name'] as String? ?? '',
      emailVerified: userJson['email_verified'] as bool? ?? false,
      planId: entitlementJson?['plan_id'] as String? ?? 'free',
      isPremium: entitlementJson?['is_premium'] as bool? ?? false,
    );
  }
}
