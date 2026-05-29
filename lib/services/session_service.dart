class SessionService {
  SessionService._privateConstructor();

  static final SessionService instance = SessionService._privateConstructor();

  bool _isVaultUnlocked = false;
  String? _sessionKey;

  void unlockVault(String sessionKey) {
    _sessionKey = sessionKey;
    _isVaultUnlocked = true;
  }

  void lockVault() {
    _sessionKey = null;
    _isVaultUnlocked = false;
  }

  bool isVaultUnlocked() {
    return _isVaultUnlocked;
  }

  String? getSessionKey() {
    return _sessionKey;
  }

  bool hasActiveSessionKey() {
    return _isVaultUnlocked && _sessionKey != null && _sessionKey!.isNotEmpty;
  }
}