import 'package:flutter/material.dart';

import '../services/crypto_service.dart';
import '../services/firebase_account_service.dart';
import '../theme/app_theme.dart';
import '../widgets/custom_button.dart';
import '../widgets/custom_text_field.dart';
import 'vault_screen.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final TextEditingController _usernameController = TextEditingController();
  final TextEditingController _accountPasswordController =
      TextEditingController();
  final TextEditingController _masterKeyController = TextEditingController();
  final TextEditingController _confirmMasterKeyController =
      TextEditingController();

  bool _obscureAccountPassword = true;
  bool _obscureMasterKey = true;
  bool _isSubmitting = false;

  Future<void> _register() async {
    final username = _usernameController.text.trim();
    final accountPassword = _accountPasswordController.text;
    final masterKey = _masterKeyController.text.trim();
    final confirmMasterKey = _confirmMasterKeyController.text.trim();

    if (username.isEmpty) {
      _showMessage('Enter a username.');
      return;
    }

    final accountPasswordError =
        FirebaseAccountService.instance.validateAccountPassword(
      accountPassword,
    );

    if (accountPasswordError != null) {
      _showMessage(accountPasswordError);
      return;
    }

    final masterKeyError = CryptoService.instance.validateMasterKey(masterKey);

    if (masterKeyError != null) {
      _showMessage(masterKeyError);
      return;
    }

    if (masterKey != confirmMasterKey) {
      _showMessage('Master keys do not match.');
      return;
    }

    setState(() {
      _isSubmitting = true;
    });

    try {
      await FirebaseAccountService.instance.register(
        username: username,
        accountPassword: accountPassword,
      );

      await CryptoService.instance.setupMasterKey(masterKey);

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
    _usernameController.dispose();
    _accountPasswordController.dispose();
    _masterKeyController.dispose();
    _confirmMasterKeyController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Register Account'),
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
                    Icons.person_add_alt_1,
                    size: 72,
                    color: AppTheme.primary,
                  ),
                  const SizedBox(height: 18),
                  const Text(
                    'Create SecureVault Account',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 27,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.textMain,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Your username and account password are used for Firebase login. Your master key unlocks the encrypted vault.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppTheme.textMuted,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppTheme.surface,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: const Text(
                      'Master key rules:\n'
                      '• Minimum 8 characters\n'
                      '• Must include at least 1 number\n'
                      '• Must include at least 1 special character',
                      style: TextStyle(
                        color: AppTheme.textMuted,
                        height: 1.45,
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  CustomTextField(
                    controller: _usernameController,
                    label: 'Username',
                    hint: 'Example: CoolGuy123',
                    prefix: const Icon(Icons.person_outline),
                    textInputAction: TextInputAction.next,
                  ),
                  const SizedBox(height: 14),
                  CustomTextField(
                    controller: _accountPasswordController,
                    label: 'Account password',
                    hint: 'Firebase login password',
                    obscure: _obscureAccountPassword,
                    prefix: const Icon(Icons.lock_outline),
                    textInputAction: TextInputAction.next,
                    suffix: IconButton(
                      onPressed: () {
                        setState(() {
                          _obscureAccountPassword =
                              !_obscureAccountPassword;
                        });
                      },
                      icon: Icon(
                        _obscureAccountPassword
                            ? Icons.visibility
                            : Icons.visibility_off,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  CustomTextField(
                    controller: _masterKeyController,
                    label: 'Master key',
                    hint: 'Example: Vault@123',
                    obscure: _obscureMasterKey,
                    prefix: const Icon(Icons.key),
                    textInputAction: TextInputAction.next,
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
                  const SizedBox(height: 14),
                  CustomTextField(
                    controller: _confirmMasterKeyController,
                    label: 'Confirm master key',
                    hint: 'Re-enter vault unlock key',
                    obscure: _obscureMasterKey,
                    prefix: const Icon(Icons.verified_user_outlined),
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _register(),
                  ),
                  const SizedBox(height: 24),
                  CustomButton(
                    label: 'Register',
                    icon: Icons.person_add,
                    isLoading: _isSubmitting,
                    onPressed: _register,
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Do not forget the master key. It is not stored on Firebase.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppTheme.textFaint,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}