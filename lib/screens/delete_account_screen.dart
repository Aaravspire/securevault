import 'package:flutter/material.dart';

import '../services/crypto_service.dart';
import '../services/firebase_account_service.dart';
import '../services/vault_service.dart';
import '../theme/app_theme.dart';
import '../widgets/custom_button.dart';
import '../widgets/custom_text_field.dart';
import 'welcome_screen.dart';

class DeleteAccountScreen extends StatefulWidget {
  const DeleteAccountScreen({super.key});

  @override
  State<DeleteAccountScreen> createState() => _DeleteAccountScreenState();
}

class _DeleteAccountScreenState extends State<DeleteAccountScreen> {
  final TextEditingController _accountPasswordController =
      TextEditingController();
  final TextEditingController _masterKeyController = TextEditingController();
  final TextEditingController _confirmDeleteController = TextEditingController();

  bool _obscureAccountPassword = true;
  bool _obscureMasterKey = true;
  bool _isDeleting = false;

  Future<void> _deleteAccount() async {
    final accountPassword = _accountPasswordController.text;
    final masterKey = _masterKeyController.text.trim();
    final confirmDelete = _confirmDeleteController.text.trim();

    if (accountPassword.isEmpty) {
      _showMessage('Enter your account password.');
      return;
    }

    if (masterKey.isEmpty) {
      _showMessage('Enter your current master key.');
      return;
    }

    if (confirmDelete != 'DELETE') {
      _showMessage('Type DELETE to confirm.');
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Delete account permanently?'),
          content: const Text(
            'This deletes the Firebase account, Firestore user data, and this account’s local vault entries. This cannot be undone.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );

    if (confirmed != true) {
      return;
    }

    setState(() {
      _isDeleting = true;
    });

    try {
      final masterKeyCorrect = await CryptoService.instance.unlockVault(
        masterKey,
      );

      if (!masterKeyCorrect) {
        _showMessage('Current master key is wrong.');
        return;
      }

      await FirebaseAccountService.instance.reauthenticateWithAccountPassword(
        accountPassword,
      );

      await VaultService.instance.clearPasswordsForCurrentUser();

      CryptoService.instance.lockVault();

      await FirebaseAccountService.instance.deleteCurrentFirebaseAccountOnly();

      if (!mounted) {
        return;
      }

      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute<void>(
          builder: (_) => const WelcomeScreen(),
        ),
        (_) => false,
      );
    } catch (error) {
      _showMessage(error.toString());
    } finally {
      if (mounted) {
        setState(() {
          _isDeleting = false;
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
    _accountPasswordController.dispose();
    _masterKeyController.dispose();
    _confirmDeleteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Delete Account'),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const Icon(
              Icons.warning_amber_rounded,
              size: 72,
              color: AppTheme.error,
            ),
            const SizedBox(height: 18),
            const Text(
              'Delete Account',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppTheme.textMain,
                fontSize: 28,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'This permanently deletes the current Firebase account and this account’s local vault entries.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppTheme.textMuted,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 24),
            CustomTextField(
              controller: _accountPasswordController,
              label: 'Account password',
              hint: 'Enter Firebase account password',
              obscure: _obscureAccountPassword,
              prefix: const Icon(Icons.lock_outline),
              textInputAction: TextInputAction.next,
              suffix: IconButton(
                onPressed: () {
                  setState(() {
                    _obscureAccountPassword = !_obscureAccountPassword;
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
              label: 'Current master key',
              hint: 'Enter current master key',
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
                  _obscureMasterKey ? Icons.visibility : Icons.visibility_off,
                ),
              ),
            ),
            const SizedBox(height: 14),
            CustomTextField(
              controller: _confirmDeleteController,
              label: 'Type DELETE',
              hint: 'DELETE',
              prefix: const Icon(Icons.delete_forever),
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _deleteAccount(),
            ),
            const SizedBox(height: 24),
            CustomButton(
              label: 'Delete Account Permanently',
              icon: Icons.delete_forever,
              color: AppTheme.error,
              isLoading: _isDeleting,
              onPressed: _deleteAccount,
            ),
          ],
        ),
      ),
    );
  }
}