enum UserRole {
  donor('donor', 'Donateur'),
  volunteer('volunteer', 'Bénévole'),
  admin('admin', 'Administrateur');

  const UserRole(this.value, this.label);

  final String value;
  final String label;

  static UserRole? fromValue(String value) {
    for (final role in values) {
      if (role.value == value) return role;
    }
    return null;
  }
}

class UserProfile {
  const UserProfile({
    required this.uid,
    required this.displayName,
    required this.email,
    required this.phoneNumber,
    required this.roles,
    this.photoUrl,
    this.coverPhotoUrl,
  });

  final String uid;
  final String displayName;
  final String email;
  final String phoneNumber;
  final Set<UserRole> roles;
  final String? photoUrl;
  final String? coverPhotoUrl;

  factory UserProfile.fromMap(String uid, Map<String, dynamic> data) {
    final rawRoles = data['roles'];
    if (rawRoles is! List) {
      throw const FormatException(
        'Le profil ne contient pas de rôles valides.',
      );
    }

    final roles = <UserRole>{};
    for (final value in rawRoles) {
      if (value is! String) {
        throw const FormatException('Le profil contient un rôle invalide.');
      }
      final role = UserRole.fromValue(value);
      if (role == null) {
        throw const FormatException('Le profil contient un rôle inconnu.');
      }
      roles.add(role);
    }
    if (roles.isEmpty) {
      throw const FormatException('Le profil doit contenir au moins un rôle.');
    }

    final displayName = data['displayName'];
    final email = data['email'];
    final phoneNumber = data['phoneNumber'];
    if (displayName is! String || email is! String || phoneNumber is! String) {
      throw const FormatException(
        'Les informations du profil sont incomplètes.',
      );
    }

    return UserProfile(
      uid: uid,
      displayName: displayName,
      email: email,
      phoneNumber: phoneNumber,
      roles: roles,
      photoUrl: data['photoUrl'] as String?,
      coverPhotoUrl: data['coverPhotoUrl'] as String?,
    );
  }

  Map<String, Object?> toMap() => {
    'displayName': displayName,
    'email': email,
    'phoneNumber': phoneNumber,
    'roles': roles.map((role) => role.value).toList(),
    if (photoUrl != null) 'photoUrl': photoUrl,
    if (coverPhotoUrl != null) 'coverPhotoUrl': coverPhotoUrl,
  };
}
