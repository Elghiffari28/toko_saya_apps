class Profile {
  final String id;
  final String email;
  final String fullName;
  final String role; // 'owner' | 'staff'
  final bool active;

  const Profile({
    required this.id,
    required this.email,
    required this.fullName,
    required this.role,
    required this.active,
  });

  bool get isOwner => role == 'owner';
  String get displayName => fullName.trim().isEmpty ? email : fullName;

  factory Profile.fromMap(Map<String, dynamic> m) => Profile(
        id: '${m['id']}',
        email: '${m['email'] ?? ''}',
        fullName: '${m['full_name'] ?? ''}',
        role: '${m['role'] ?? 'staff'}',
        active: m['active'] == true,
      );
}
