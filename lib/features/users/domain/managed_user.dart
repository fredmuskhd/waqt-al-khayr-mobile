import '../../auth/domain/user_profile.dart';

class ManagedUser {
  const ManagedUser({
    required this.id,
    required this.displayName,
    required this.email,
    required this.phoneNumber,
    required this.roles,
    this.photoUrl,
  });

  final String id;
  final String displayName;
  final String email;
  final String phoneNumber;
  final Set<UserRole> roles;
  final String? photoUrl;

  factory ManagedUser.fromMap(String id, Map<String, dynamic> data) {
    final profile = UserProfile.fromMap(id, data);
    return ManagedUser(
      id: id,
      displayName: profile.displayName,
      email: profile.email,
      phoneNumber: profile.phoneNumber,
      roles: profile.roles,
      photoUrl: profile.photoUrl,
    );
  }
}
