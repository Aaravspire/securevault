import 'package:flutter/material.dart';

import '../services/vault_service.dart';
import '../theme/app_theme.dart';
import '../widgets/custom_button.dart';
import '../widgets/custom_text_field.dart';

class ChangeMasterKeyScreen extends StatefulWidget {
  const ChangeMasterKeyScreen({super.key});

  @override
  State<ChangeMasterKeyScreen> createState() => _ChangeMasterKeyScreenState();
}

class _ChangeMasterKeyScreenState extends State<ChangeMasterKeyScreen> {
  final TextEditingController _currentMasterKeyController =
      TextEditingController();
  final TextEditingController _newMasterKeyController = TextEditingController();
  final TextEditingController _confirmMasterKeyController =
      TextEditingController();

  bool _obscureCurrent = true;
  bool _obscureNew = true;
  bool _isSaving = false;

  Future<void> _changeMasterKey() async {
    final currentMasterKey = _currentMasterKeyController.text.trim();
    final newMasterKey = _newMasterKeyController.text.trim();
    final confirmMasterKey = _confirmMasterKeyController.text.trim();

    if (newMasterKey != confirmMasterKey) {
      _showMessage('New master keys do not match.');
      return;
    }

    setState(() {
      _isSaving = true;
    });

    try {
      await VaultService.instance.changeMasterKeyForCurrentUser(
        currentMasterKey: currentMasterKey,
        newMasterKey: newMasterKey,
      );

      if (!mounted) {
        return;
      }

      _showMessage('Master key changed successfully.');
      Navigator.pop(context);
    } catch (error) {
      _showMessage(error.toString());
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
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
    _currentMasterKeyController.dispose();
    _newMasterKeyController.dispose();
    _confirmMasterKeyController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Change Master Key'),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const Icon(
              Icons.key,
              size: 72,
              color: AppTheme.primary,
            ),
            const SizedBox(height: 18),
            const Text(
              'Change Master Key',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppTheme.textMain,
                fontSize: 28,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Your current master key is required. Existing vault entries will be re-encrypted with the new master key.',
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
                'New master key rules:\n'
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
              controller: _currentMasterKeyController,
              label: 'Current master key',
              hint: 'Enter current master key',
              obscure: _obscureCurrent,
              prefix: const Icon(Icons.lock_outline),
              textInputAction: TextInputAction.next,
              suffix: IconButton(
                onPressed: () {
                  setState(() {
                    _obscureCurrent = !_obscureCurrent;
                  });
                },
                icon: Icon(
                  _obscureCurrent ? Icons.visibility : Icons.visibility_off,
                ),
              ),
            ),
            const SizedBox(height: 14),
            CustomTextField(
              controller: _newMasterKeyController,
              label: 'New master key',
              hint: 'Example: Vault@123',
              obscure: _obscureNew,
              prefix: const Icon(Icons.key),
              textInputAction: TextInputAction.next,
              suffix: IconButton(
                onPressed: () {
                  setState(() {
                    _obscureNew = !_obscureNew;
                  });
                },
                icon: Icon(
                  _obscureNew ? Icons.visibility : Icons.visibility_off,
                ),
              ),
            ),
            const SizedBox(height: 14),
            CustomTextField(
              controller: _confirmMasterKeyController,
              label: 'Confirm new master key',
              hint: 'Re-enter new master key',
              obscure: _obscureNew,
              prefix: const Icon(Icons.verified_user_outlined),
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _changeMasterKey(),
            ),
            const SizedBox(height: 24),
            CustomButton(
              label: 'Change Master Key',
              icon: Icons.save,
              isLoading: _isSaving,
              onPressed: _changeMasterKey,
            ),
          ],
        ),
      ),
    );
  }
}