class PasswordEntry {
  final int? id;
  final String ownerUid;
  final String website;
  final String encryptedUsername;
  final String encryptedPassword;
  final String? encryptedNotes;
  final String iconType;
  final String createdAt;

  const PasswordEntry({
    this.id,
    required this.ownerUid,
    required this.website,
    required this.encryptedUsername,
    required this.encryptedPassword,
    this.encryptedNotes,
    this.iconType = 'website',
    required this.createdAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'owner_uid': ownerUid,
      'website': website,
      'encrypted_username': encryptedUsername,
      'encrypted_password': encryptedPassword,
      'encrypted_notes': encryptedNotes,
      'icon_type': iconType,
      'created_at': createdAt,
    };
  }

  factory PasswordEntry.fromMap(Map<String, dynamic> map) {
    return PasswordEntry(
      id: map['id'] as int?,
      ownerUid: (map['owner_uid'] as String?) ?? '',
      website: map['website'] as String,
      encryptedUsername: map['encrypted_username'] as String,
      encryptedPassword: map['encrypted_password'] as String,
      encryptedNotes: map['encrypted_notes'] as String?,
      iconType: (map['icon_type'] as String?) ?? 'website',
      createdAt: map['created_at'] as String,
    );
  }
}