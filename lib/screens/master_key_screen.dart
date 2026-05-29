import 'package:flutter/material.dart';

import '../services/crypto_service.dart';
import '../services/firebase_account_service.dart';
import '../services/remembered_account_service.dart';
import '../theme/app_theme.dart';
import '../widgets/custom_button.dart';
import '../widgets/custom_text_field.dart';
import 'login_screen.dart';
import 'vault_screen.dart';

class MasterKeyScreen extends StatefulWidget {
  final RememberedAccount? selectedAccount;
  final bool fromTrustedWifi;

  const MasterKeyScreen({
    super.key,
    this.selectedAccount,
    this.fromTrustedWifi = false,
  });

  @override
  State<MasterKeyScreen> createState() => _MasterKeyScreenState();
}

class _MasterKeyScreenState extends State<MasterKeyScreen> {
  final TextEditingController _masterKeyController = TextEditingController();

  bool _isLoading = true;
  bool _isSubmitting = false;
  bool _obscureMasterKey = true;
  bool _canUseSelectedAccount = true;

  String _accountLabel = 'Current account';

  @override
  void initState() {
    super.initState();
    _checkSelectedAccount();
  }

  Future<void> _checkSelectedAccount() async {
    final selectedAccount = widget.selectedAccount;

    if (selectedAccount == null) {
      final user = FirebaseAccountService.instance.currentUser;

      setState(() {
        _accountLabel = user?.email ?? 'Current account';
        _canUseSelectedAccount = user != null;
        _isLoading = false;
      });

      return;
    }

    final isCurrentUser = FirebaseAccountService.instance.isCurrentUser(
      selectedAccount.uid,
    );

    setState(() {
      _accountLabel = selectedAccount.username;
      _canUseSelectedAccount = isCurrentUser;
      _isLoading = false;
    });
  }

  Future<void> _unlockVault() async {
    final masterKey = _masterKeyController.text.trim();

    if (!_canUseSelectedAccount) {
      _showMessage(
        'This remembered account is not the active Firebase session. Enter its account password once to switch.',
      );
      return;
    }

    if (masterKey.isEmpty) {
      _showMessage('Enter your master key.');
      return;
    }

    setState(() {
      _isSubmitting = true;
    });

    try {
      final hasMasterKey = await CryptoService.instance.hasMasterKey();

      if (!hasMasterKey) {
        _showMessage('No master key found for this account.');
        return;
      }

      final unlocked = await CryptoService.instance.unlockVault(masterKey);

      if (!unlocked) {
        _showMessage('Wrong master key.');
        return;
      }

      if (!mounted) {
        return;
      }

      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute<void>(
          builder: (_) => const VaultScreen(),
        ),
        (_) => false,
      );
    } catch (error) {
      _showMessage(error.toString());
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }
  }

  void _goBackToPasswordLogin() {
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute<void>(
        builder: (_) => LoginScreen(
          initialUsername: widget.selectedAccount?.username,
          forcePasswordLogin: true,
        ),
      ),
      (_) => false,
    );
  }

  void _showMessage(String message) {
    if (!mounted) {
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  void dispose() {
    _masterKeyController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        body: Center(
          child: CircularProgressIndicator(),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Master Key'),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 430),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Icon(
                    Icons.key,
                    size: 72,
                    color: AppTheme.primary,
                  ),
                  const SizedBox(height: 18),
                  const Text(
                    'Enter Master Key',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.textMain,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Account: $_accountLabel',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: AppTheme.textMuted,
                    ),
                  ),
                  const SizedBox(height: 24),
                  if (!_canUseSelectedAccount) ...[
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppTheme.surface,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: const Text(
                        'This account is remembered on this device, but it is not the active Firebase session. For security, enter the account password once to switch accounts.',
                        style: TextStyle(
                          color: AppTheme.textMuted,
                          height: 1.4,
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    CustomButton(
                      label: 'Login With Password',
                      icon: Icons.login,
                      onPressed: _goBackToPasswordLogin,
                    ),
                  ] else ...[
                    CustomTextField(
                      controller: _masterKeyController,
                      label: 'Master key',
                      hint: 'Enter this account’s master key',
                      obscure: _obscureMasterKey,
                      prefix: const Icon(Icons.key),
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => _unlockVault(),
                      suffix: IconButton(
                        onPressed: () {
                          setState(() {
                            _obscureMasterKey = !_obscureMasterKey;
                          });
                        },
                        icon: Icon(
                          _obscureMasterKey
                              ? Icons.visibility
                              : Icons.visibility_off,
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    CustomButton(
                      label: 'Unlock Vault',
                      icon: Icons.lock_open,
                      isLoading: _isSubmitting,
                      onPressed: _unlockVault,
                    ),
                    const SizedBox(height: 12),
                    TextButton(
                      onPressed: _goBackToPasswordLogin,
                      child: const Text('Use different account'),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}