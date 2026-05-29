import 'package:firebase_auth/firebase_auth.dart';

import '../models/password_entry.dart';
import 'crypto_service.dart';
import 'database_service.dart';

class VaultService {
  VaultService._privateConstructor();

  static final VaultService instance = VaultService._privateConstructor();

  String _currentOwnerUid() {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      throw StateError('You must be logged in before using the vault.');
    }

    return user.uid;
  }

  Future<int> addSecurePasswordEntry({
    required String website,
    required String username,
    required String password,
    String? notes,
    String iconType = 'website',
  }) async {
    final ownerUid = _currentOwnerUid();

    final cleanWebsite = website.trim();
    final cleanUsername = username.trim();
    final cleanPassword = password.trim();
    final cleanNotes = notes?.trim();

    if (cleanWebsite.isEmpty) {
      throw ArgumentError('Website/app name is required.');
    }

    if (cleanUsername.isEmpty) {
      throw ArgumentError('Username/email is required.');
    }

    if (cleanPassword.isEmpty) {
      throw ArgumentError('Password is required.');
    }

    final encryptedUsername =
        await CryptoService.instance.encryptText(cleanUsername);
    final encryptedPassword =
        await CryptoService.instance.encryptText(cleanPassword);

    final encryptedNotes = cleanNotes == null || cleanNotes.isEmpty
        ? null
        : await CryptoService.instance.encryptText(cleanNotes);

    final entry = PasswordEntry(
      ownerUid: ownerUid,
      website: cleanWebsite,
      encryptedUsername: encryptedUsername,
      encryptedPassword: encryptedPassword,
      encryptedNotes: encryptedNotes,
      iconType: iconType,
      createdAt: DateTime.now().toIso8601String(),
    );

    return DatabaseService.instance.addPasswordEntry(entry);
  }

  Future<int> updateSecurePasswordEntry({
    required int id,
    required String website,
    required String username,
    required String password,
    String? notes,
    String iconType = 'website',
  }) async {
    final ownerUid = _currentOwnerUid();

    final cleanWebsite = website.trim();
    final cleanUsername = username.trim();
    final cleanPassword = password.trim();
    final cleanNotes = notes?.trim();

    if (cleanWebsite.isEmpty) {
      throw ArgumentError('Website/app name is required.');
    }

    if (cleanUsername.isEmpty) {
      throw ArgumentError('Username/email is required.');
    }

    if (cleanPassword.isEmpty) {
      throw ArgumentError('Password is required.');
    }

    final existing = await DatabaseService.instance.getPasswordEntryByIdForUser(
      id: id,
      ownerUid: ownerUid,
    );

    if (existing == null) {
      throw StateError('Password entry not found for this account.');
    }

    final encryptedUsername =
        await CryptoService.instance.encryptText(cleanUsername);
    final encryptedPassword =
        await CryptoService.instance.encryptText(cleanPassword);

    final encryptedNotes = cleanNotes == null || cleanNotes.isEmpty
        ? null
        : await CryptoService.instance.encryptText(cleanNotes);

    final updatedEntry = PasswordEntry(
      id: id,
      ownerUid: ownerUid,
      website: cleanWebsite,
      encryptedUsername: encryptedUsername,
      encryptedPassword: encryptedPassword,
      encryptedNotes: encryptedNotes,
      iconType: iconType,
      createdAt: existing.createdAt,
    );

    return DatabaseService.instance.updatePasswordEntry(updatedEntry);
  }

  Future<List<PasswordEntry>> getAllEncryptedEntries() async {
    final ownerUid = _currentOwnerUid();

    return DatabaseService.instance.getAllPasswordEntriesForUser(ownerUid);
  }

  Future<Map<String, String?>?> getDecryptedEntryById(int id) async {
    final ownerUid = _currentOwnerUid();

    final entry = await DatabaseService.instance.getPasswordEntryByIdForUser(
      id: id,
      ownerUid: ownerUid,
    );

    if (entry == null) {
      return null;
    }

    final username =
        await CryptoService.instance.decryptText(entry.encryptedUsername);

    final password =
        await CryptoService.instance.decryptText(entry.encryptedPassword);

    final notes = entry.encryptedNotes == null
        ? null
        : await CryptoService.instance.decryptText(entry.encryptedNotes!);

    return {
      'id': entry.id.toString(),
      'website': entry.website,
      'username': username,
      'password': password,
      'notes': notes,
      'iconType': entry.iconType,
      'createdAt': entry.createdAt,
      'ownerUid': entry.ownerUid,
    };
  }

  Future<int> deletePasswordEntry(int id) async {
    final ownerUid = _currentOwnerUid();

    return DatabaseService.instance.deletePasswordEntryForUser(
      id: id,
      ownerUid: ownerUid,
    );
  }

  Future<int> clearPasswordsForCurrentUser() async {
    final ownerUid = _currentOwnerUid();

    return DatabaseService.instance.clearPasswordsForUser(ownerUid);
  }

  Future<int> clearAllPasswords() async {
    return DatabaseService.instance.clearAllPasswords();
  }

  Future<bool> containsPlainTextInStorage(String value) async {
    final ownerUid = _currentOwnerUid();

    return DatabaseService.instance.containsPlainTextForUser(
      plainText: value,
      ownerUid: ownerUid,
    );
  }

  Future<void> changeMasterKeyForCurrentUser({
    required String currentMasterKey,
    required String newMasterKey,
  }) async {
    final cleanCurrentMasterKey = currentMasterKey.trim();
    final cleanNewMasterKey = newMasterKey.trim();

    if (cleanCurrentMasterKey.isEmpty) {
      throw ArgumentError('Enter your current master key.');
    }

    if (cleanNewMasterKey.isEmpty) {
      throw ArgumentError('Enter your new master key.');
    }

    if (cleanCurrentMasterKey == cleanNewMasterKey) {
      throw ArgumentError('New master key must be different.');
    }

    final newKeyError =
        CryptoService.instance.validateMasterKey(cleanNewMasterKey);

    if (newKeyError != null) {
      throw ArgumentError(newKeyError);
    }

    final ownerUid = _currentOwnerUid();

    final currentKeyWorks = await CryptoService.instance.unlockVault(
      cleanCurrentMasterKey,
    );

    if (!currentKeyWorks) {
      throw StateError('Current master key is wrong.');
    }

    final existingEntries =
        await DatabaseService.instance.getAllPasswordEntriesForUser(ownerUid);

    final decryptedEntries = <Map<String, String?>>[];

    for (final entry in existingEntries) {
      final username =
          await CryptoService.instance.decryptText(entry.encryptedUsername);
      final password =
          await CryptoService.instance.decryptText(entry.encryptedPassword);
      final notes = entry.encryptedNotes == null
          ? null
          : await CryptoService.instance.decryptText(entry.encryptedNotes!);

      decryptedEntries.add({
        'id': entry.id.toString(),
        'website': entry.website,
        'username': username,
        'password': password,
        'notes': notes,
        'iconType': entry.iconType,
        'createdAt': entry.createdAt,
      });
    }

    await CryptoService.instance.setupMasterKey(cleanNewMasterKey);

    for (final decrypted in decryptedEntries) {
      final idText = decrypted['id'];

      if (idText == null) {
        continue;
      }

      final id = int.parse(idText);

      final encryptedUsername = await CryptoService.instance.encryptText(
        decrypted['username'] ?? '',
      );

      final encryptedPassword = await CryptoService.instance.encryptText(
        decrypted['password'] ?? '',
      );

      final notes = decrypted['notes'];
      final encryptedNotes = notes == null || notes.isEmpty
          ? null
          : await CryptoService.instance.encryptText(notes);

      final updatedEntry = PasswordEntry(
        id: id,
        ownerUid: ownerUid,
        website: decrypted['website'] ?? '',
        encryptedUsername: encryptedUsername,
        encryptedPassword: encryptedPassword,
        encryptedNotes: encryptedNotes,
        iconType: decrypted['iconType'] ?? 'website',
        createdAt: decrypted['createdAt'] ?? DateTime.now().toIso8601String(),
      );

      await DatabaseService.instance.updatePasswordEntry(updatedEntry);
    }
  }
}