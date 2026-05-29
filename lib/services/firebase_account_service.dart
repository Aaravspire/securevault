import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'remembered_account_service.dart';
import 'storage_service.dart';

class FirebaseAccountService {
  FirebaseAccountService._privateConstructor();

  static final FirebaseAccountService instance =
      FirebaseAccountService._privateConstructor();

  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  User? get currentUser => _auth.currentUser;

  bool get hasSignedInUser => _auth.currentUser != null;

  bool isCurrentUser(String uid) {
    return _auth.currentUser?.uid == uid;
  }

  String _cleanUsername(String username) {
    return username.trim().toLowerCase();
  }

  bool _isValidUsername(String username) {
    final cleaned = _cleanUsername(username);
    final regex = RegExp(r'^[a-z0-9._-]{3,30}$');
    return regex.hasMatch(cleaned);
  }

  String emailFromUsername(String username) {
    final cleaned = _cleanUsername(username);
    return '$cleaned@securevault.local';
  }

  String? validateAccountPassword(String password) {
    if (password.length < 6) {
      return 'Account password must be at least 6 characters.';
    }

    return null;
  }

  Future<void> register({
    required String username,
    required String accountPassword,
  }) async {
    final displayUsername = username.trim();
    final cleanedUsername = _cleanUsername(username);

    if (!_isValidUsername(cleanedUsername)) {
      throw ArgumentError(
        'Username must be 3-30 characters and only use letters, numbers, dot, dash, or underscore.',
      );
    }

    final passwordError = validateAccountPassword(accountPassword);

    if (passwordError != null) {
      throw ArgumentError(passwordError);
    }

    try {
      final email = emailFromUsername(cleanedUsername);

      final credential = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: accountPassword,
      );

      final user = credential.user;

      if (user == null) {
        throw StateError('Firebase account was not created.');
      }

      await _firestore.collection('users').doc(user.uid).set({
        'uid': user.uid,
        'username': displayUsername,
        'usernameLower': cleanedUsername,
        'emailAlias': email,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });

      await StorageService.setString(
        StorageService.keyUsername,
        displayUsername,
      );

      await RememberedAccountService.instance.rememberAccount(
        uid: user.uid,
        username: displayUsername,
        emailAlias: email,
      );
    } on FirebaseAuthException catch (error) {
      if (error.code == 'email-already-in-use') {
        throw StateError('That username is already taken.');
      }

      if (error.code == 'weak-password') {
        throw StateError('Account password is too weak.');
      }

      throw StateError(error.message ?? 'Could not register account.');
    }
  }

  Future<void> login({
    required String username,
    required String accountPassword,
  }) async {
    final displayUsername = username.trim();
    final cleanedUsername = _cleanUsername(username);

    if (!_isValidUsername(cleanedUsername)) {
      throw ArgumentError('Enter a valid username.');
    }

    if (accountPassword.isEmpty) {
      throw ArgumentError('Enter your account password.');
    }

    try {
      final email = emailFromUsername(cleanedUsername);

      final credential = await _auth.signInWithEmailAndPassword(
        email: email,
        password: accountPassword,
      );

      final user = credential.user;

      if (user == null) {
        throw StateError('Firebase login failed.');
      }

      await StorageService.setString(
        StorageService.keyUsername,
        displayUsername,
      );

      await RememberedAccountService.instance.rememberAccount(
        uid: user.uid,
        username: displayUsername,
        emailAlias: email,
      );
    } on FirebaseAuthException catch (error) {
      if (error.code == 'user-not-found' ||
          error.code == 'wrong-password' ||
          error.code == 'invalid-credential') {
        throw StateError('Wrong username or account password.');
      }

      throw StateError(error.message ?? 'Could not log in.');
    }
  }

  Future<void> reauthenticateWithAccountPassword(String accountPassword) async {
    final user = _auth.currentUser;

    if (user == null) {
      throw StateError('You must be logged in first.');
    }

    if (accountPassword.isEmpty) {
      throw ArgumentError('Enter your account password.');
    }

    try {
      final email = user.email;

      if (email == null || email.isEmpty) {
        throw StateError('Current account email alias not found.');
      }

      final credential = EmailAuthProvider.credential(
        email: email,
        password: accountPassword,
      );

      await user.reauthenticateWithCredential(credential);
    } on FirebaseAuthException catch (error) {
      if (error.code == 'wrong-password' ||
          error.code == 'invalid-credential') {
        throw StateError('Current account password is wrong.');
      }

      throw StateError(error.message ?? 'Could not verify account password.');
    }
  }

  Future<void> changeAccountPassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final user = _auth.currentUser;

    if (user == null) {
      throw StateError('You must be logged in to change your account password.');
    }

    final passwordError = validateAccountPassword(newPassword);

    if (passwordError != null) {
      throw ArgumentError(passwordError);
    }

    try {
      await reauthenticateWithAccountPassword(currentPassword);
      await user.updatePassword(newPassword);

      await _firestore.collection('users').doc(user.uid).update({
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } on FirebaseAuthException catch (error) {
      if (error.code == 'weak-password') {
        throw StateError('New account password is too weak.');
      }

      if (error.code == 'requires-recent-login') {
        throw StateError('Log in again before changing your password.');
      }

      throw StateError(error.message ?? 'Could not change account password.');
    }
  }

  Future<void> deleteCurrentFirebaseAccountOnly() async {
    final user = _auth.currentUser;

    if (user == null) {
      throw StateError('No Firebase account is currently logged in.');
    }

    final uid = user.uid;

    await _firestore
        .collection('users')
        .doc(uid)
        .collection('security')
        .doc('masterKey')
        .delete()
        .catchError((_) {});

    await _firestore.collection('users').doc(uid).delete().catchError((_) {});

    await RememberedAccountService.instance.forgetAccount(uid);
    await StorageService.remove(StorageService.keyUsername);

    try {
      await user.delete();
    } on FirebaseAuthException catch (error) {
      if (error.code == 'requires-recent-login') {
        throw StateError('Log in again before deleting the account.');
      }

      throw StateError(error.message ?? 'Could not delete Firebase account.');
    }
  }

  Future<void> signOut() async {
    await _auth.signOut();
  }
}