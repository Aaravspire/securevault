import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

class RememberedAccount {
  final String uid;
  final String username;
  final String emailAlias;
  final String lastLoginAt;

  const RememberedAccount({
    required this.uid,
    required this.username,
    required this.emailAlias,
    required this.lastLoginAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'uid': uid,
      'username': username,
      'emailAlias': emailAlias,
      'lastLoginAt': lastLoginAt,
    };
  }

  factory RememberedAccount.fromMap(Map<String, dynamic> map) {
    return RememberedAccount(
      uid: map['uid'] as String,
      username: map['username'] as String,
      emailAlias: map['emailAlias'] as String,
      lastLoginAt: map['lastLoginAt'] as String,
    );
  }
}

class RememberedAccountService {
  RememberedAccountService._privateConstructor();

  static final RememberedAccountService instance =
      RememberedAccountService._privateConstructor();

  static const String _accountsKey = 'remembered_accounts';

  Future<List<RememberedAccount>> getRememberedAccounts() async {
    final prefs = await SharedPreferences.getInstance();
    final rawList = prefs.getStringList(_accountsKey) ?? [];

    final accounts = <RememberedAccount>[];

    for (final raw in rawList) {
      try {
        final decoded = jsonDecode(raw) as Map<String, dynamic>;
        accounts.add(RememberedAccount.fromMap(decoded));
      } catch (_) {
        // Ignore broken saved records.
      }
    }

    accounts.sort((a, b) {
      return b.lastLoginAt.compareTo(a.lastLoginAt);
    });

    return accounts;
  }

  Future<void> rememberAccount({
    required String uid,
    required String username,
    required String emailAlias,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final accounts = await getRememberedAccounts();

    final displayUsername = username.trim();

    final updatedAccounts = accounts.where((account) {
      return account.uid != uid;
    }).toList();

    updatedAccounts.insert(
      0,
      RememberedAccount(
        uid: uid,
        username: displayUsername,
        emailAlias: emailAlias,
        lastLoginAt: DateTime.now().toIso8601String(),
      ),
    );

    final rawList = updatedAccounts.map((account) {
      return jsonEncode(account.toMap());
    }).toList();

    await prefs.setStringList(_accountsKey, rawList);
  }

  Future<void> forgetAccount(String uid) async {
    final prefs = await SharedPreferences.getInstance();
    final accounts = await getRememberedAccounts();

    final updatedAccounts = accounts.where((account) {
      return account.uid != uid;
    }).toList();

    final rawList = updatedAccounts.map((account) {
      return jsonEncode(account.toMap());
    }).toList();

    await prefs.setStringList(_accountsKey, rawList);
  }

  Future<void> clearRememberedAccounts() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_accountsKey);
  }
}