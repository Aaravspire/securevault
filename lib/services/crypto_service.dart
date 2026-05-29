import 'dart:convert';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cryptography/cryptography.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'session_service.dart';

class CryptoService {
  CryptoService._privateConstructor();

  static final CryptoService instance = CryptoService._privateConstructor();

  static const String _securityCollection = 'security';
  static const String _masterKeyDoc = 'masterKey';

  static const String _masterVerifierSaltField = 'masterVerifierSalt';
  static const String _masterVerifierHashField = 'masterVerifierHash';
  static const String _vaultKeySaltField = 'vaultKeySalt';
  static const String _createdAtField = 'createdAt';
  static const String _updatedAtField = 'updatedAt';

  static const int _saltLength = 16;
  static const int _nonceLength = 12;
  static const int _pbkdf2Iterations = 100000;
  static const int _keyBits = 256;

  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  final Pbkdf2 _pbkdf2 = Pbkdf2(
    macAlgorithm: Hmac.sha256(),
    iterations: _pbkdf2Iterations,
    bits: _keyBits,
  );

  final AesGcm _aesGcm = AesGcm.with256bits();

  User _requireUser() {
    final user = _auth.currentUser;

    if (user == null) {
      throw StateError('You must be logged in before using the master key.');
    }

    return user;
  }

  DocumentReference<Map<String, dynamic>> _masterKeyDocRef() {
    final user = _requireUser();

    return _firestore
        .collection('users')
        .doc(user.uid)
        .collection(_securityCollection)
        .doc(_masterKeyDoc);
  }

  String? validateMasterKey(String masterKey) {
    final cleanMasterKey = masterKey.trim();

    if (cleanMasterKey.length < 8) {
      return 'Master key must be at least 8 characters.';
    }

    if (!RegExp(r'[0-9]').hasMatch(cleanMasterKey)) {
      return 'Master key must include at least one number.';
    }

    if (!RegExp(r'[!@#$%^&*(),.?":{}|<>_\-+=\[\]\\;/`~]')
        .hasMatch(cleanMasterKey)) {
      return 'Master key must include at least one special character.';
    }

    return null;
  }

  Future<bool> hasMasterKey() async {
    final user = _auth.currentUser;

    if (user == null) {
      return false;
    }

    final doc = await _firestore
        .collection('users')
        .doc(user.uid)
        .collection(_securityCollection)
        .doc(_masterKeyDoc)
        .get();

    if (!doc.exists) {
      return false;
    }

    final data = doc.data();

    if (data == null) {
      return false;
    }

    return data[_masterVerifierSaltField] != null &&
        data[_masterVerifierHashField] != null &&
        data[_vaultKeySaltField] != null;
  }

  Future<void> setupMasterKey(String masterKey) async {
    final cleanMasterKey = masterKey.trim();
    final validationError = validateMasterKey(cleanMasterKey);

    if (validationError != null) {
      throw ArgumentError(validationError);
    }

    final user = _requireUser();

    final verifierSalt = _randomBytes(_saltLength);
    final vaultSalt = _randomBytes(_saltLength);

    final verifierHashBytes = await _deriveKeyBytes(
      password: cleanMasterKey,
      salt: verifierSalt,
    );

    final vaultKeyBytes = await _deriveKeyBytes(
      password: cleanMasterKey,
      salt: vaultSalt,
    );

    final docRef = _firestore
        .collection('users')
        .doc(user.uid)
        .collection(_securityCollection)
        .doc(_masterKeyDoc);

    await docRef.set({
      _masterVerifierSaltField: base64Encode(verifierSalt),
      _masterVerifierHashField: base64Encode(verifierHashBytes),
      _vaultKeySaltField: base64Encode(vaultSalt),
      _createdAtField: FieldValue.serverTimestamp(),
      _updatedAtField: FieldValue.serverTimestamp(),
    });

    SessionService.instance.unlockVault(base64Encode(vaultKeyBytes));
  }

  Future<bool> unlockVault(String masterKey) async {
    final cleanMasterKey = masterKey.trim();

    final doc = await _masterKeyDocRef().get();

    if (!doc.exists) {
      return false;
    }

    final data = doc.data();

    if (data == null) {
      return false;
    }

    final verifierSaltBase64 = data[_masterVerifierSaltField] as String?;
    final storedVerifierHashBase64 = data[_masterVerifierHashField] as String?;
    final vaultSaltBase64 = data[_vaultKeySaltField] as String?;

    if (verifierSaltBase64 == null ||
        storedVerifierHashBase64 == null ||
        vaultSaltBase64 == null) {
      return false;
    }

    final verifierSalt = base64Decode(verifierSaltBase64);
    final storedVerifierHash = base64Decode(storedVerifierHashBase64);

    final newVerifierHash = await _deriveKeyBytes(
      password: cleanMasterKey,
      salt: verifierSalt,
    );

    final isCorrect = _constantTimeEquals(
      storedVerifierHash,
      newVerifierHash,
    );

    if (!isCorrect) {
      return false;
    }

    final vaultSalt = base64Decode(vaultSaltBase64);

    final vaultKeyBytes = await _deriveKeyBytes(
      password: cleanMasterKey,
      salt: vaultSalt,
    );

    SessionService.instance.unlockVault(base64Encode(vaultKeyBytes));

    return true;
  }

  void lockVault() {
    SessionService.instance.lockVault();
  }

  Future<void> resetMasterKeyForDemo() async {
    lockVault();

    final user = _auth.currentUser;

    if (user == null) {
      return;
    }

    await _firestore
        .collection('users')
        .doc(user.uid)
        .collection(_securityCollection)
        .doc(_masterKeyDoc)
        .delete();
  }

  Future<String> encryptText(String plainText) async {
    final sessionKeyBase64 = SessionService.instance.getSessionKey();

    if (!SessionService.instance.hasActiveSessionKey() ||
        sessionKeyBase64 == null) {
      throw StateError('Vault is locked.');
    }

    final keyBytes = base64Decode(sessionKeyBase64);
    final nonce = _randomBytes(_nonceLength);

    final secretBox = await _aesGcm.encrypt(
      utf8.encode(plainText),
      secretKey: SecretKey(keyBytes),
      nonce: nonce,
    );

    final encryptedPackage = {
      'nonce': base64Encode(secretBox.nonce),
      'cipherText': base64Encode(secretBox.cipherText),
      'mac': base64Encode(secretBox.mac.bytes),
    };

    final jsonPackage = jsonEncode(encryptedPackage);

    return base64Encode(utf8.encode(jsonPackage));
  }

  Future<String> decryptText(String encryptedText) async {
    final sessionKeyBase64 = SessionService.instance.getSessionKey();

    if (!SessionService.instance.hasActiveSessionKey() ||
        sessionKeyBase64 == null) {
      throw StateError('Vault is locked.');
    }

    final keyBytes = base64Decode(sessionKeyBase64);

    final jsonPackage = utf8.decode(base64Decode(encryptedText));
    final decodedPackage = jsonDecode(jsonPackage) as Map<String, dynamic>;

    final nonce = base64Decode(decodedPackage['nonce'] as String);
    final cipherText = base64Decode(decodedPackage['cipherText'] as String);
    final macBytes = base64Decode(decodedPackage['mac'] as String);

    final secretBox = SecretBox(
      cipherText,
      nonce: nonce,
      mac: Mac(macBytes),
    );

    final decryptedBytes = await _aesGcm.decrypt(
      secretBox,
      secretKey: SecretKey(keyBytes),
    );

    return utf8.decode(decryptedBytes);
  }

  Future<List<int>> _deriveKeyBytes({
    required String password,
    required List<int> salt,
  }) async {
    final secretKey = await _pbkdf2.deriveKey(
      secretKey: SecretKey(utf8.encode(password)),
      nonce: salt,
    );

    return secretKey.extractBytes();
  }

  List<int> _randomBytes(int length) {
    final random = Random.secure();

    return List<int>.generate(
      length,
      (_) => random.nextInt(256),
    );
  }

  bool _constantTimeEquals(List<int> first, List<int> second) {
    if (first.length != second.length) {
      return false;
    }

    var difference = 0;

    for (var i = 0; i < first.length; i++) {
      difference |= first[i] ^ second[i];
    }

    return difference == 0;
  }
}