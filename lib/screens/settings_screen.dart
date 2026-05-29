import 'package:flutter/material.dart';

import 'change_master_key_screen.dart';
import 'delete_account_screen.dart';
import '../services/crypto_service.dart';
import '../services/firebase_account_service.dart';
import '../services/storage_service.dart';
import '../services/vault_service.dart';
import '../services/wifi_service.dart';
import '../theme/app_theme.dart';
import '../widgets/custom_button.dart';
import '../widgets/custom_text_field.dart';
import 'welcome_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  static const String generatorEnabledKey = StorageService.keyGeneratorEnabled;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final TextEditingController _trustedWifiController = TextEditingController();

  bool _isLoading = true;
  bool _generatorEnabled = true;
  bool _clipboardClear = true;
  int _clearDelay = 10;

  String? _currentWifi;
  String? _trustedWifi;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    final trustedWifi = await WifiService.instance.getTrustedWifi();
    final currentWifi = await WifiService.instance.getCurrentWifiName();

    final generatorEnabled = await StorageService.getBool(
      StorageService.keyGeneratorEnabled,
      def: true,
    );

    final clipboardClear = await StorageService.getBool(
      StorageService.keyClipboardClear,
      def: true,
    );

    final clearDelay = await StorageService.getInt(
      StorageService.keyClearDelay,
      def: 10,
    );

    if (!mounted) {
      return;
    }

    setState(() {
      _trustedWifi = trustedWifi;
      _currentWifi = currentWifi;
      _trustedWifiController.text = trustedWifi ?? '';
      _generatorEnabled = generatorEnabled;
      _clipboardClear = clipboardClear;
      _clearDelay = clearDelay;
      _isLoading = false;
    });
  }

  Future<void> _saveTrustedWifi() async {
    final wifiName = _trustedWifiController.text.trim();

    if (wifiName.isEmpty) {
      _showMessage('Enter a Wi-Fi name.');
      return;
    }

    await WifiService.instance.setTrustedWifi(wifiName);
    await _loadSettings();

    _showMessage('Trusted Wi-Fi saved.');
  }

  Future<void> _useCurrentWifi() async {
    try {
      await WifiService.instance.setCurrentWifiAsTrusted();
      await _loadSettings();
      _showMessage('Current Wi-Fi saved as trusted.');
    } catch (error) {
      _showMessage(error.toString());
    }
  }

  Future<void> _clearTrustedWifi() async {
    await WifiService.instance.clearTrustedWifi();
    await _loadSettings();

    _showMessage('Trusted Wi-Fi cleared.');
  }

  Future<void> _setGeneratorEnabled(bool value) async {
    await StorageService.setBool(
      StorageService.keyGeneratorEnabled,
      value,
    );

    if (!mounted) {
      return;
    }

    setState(() {
      _generatorEnabled = value;
    });
  }

  Future<void> _setClipboardClear(bool value) async {
    await StorageService.setBool(
      StorageService.keyClipboardClear,
      value,
    );

    if (!mounted) {
      return;
    }

    setState(() {
      _clipboardClear = value;
    });
  }

  Future<void> _setClearDelay(double value) async {
    final seconds = value.round();

    await StorageService.setInt(
      StorageService.keyClearDelay,
      seconds,
    );

    if (!mounted) {
      return;
    }

    setState(() {
      _clearDelay = seconds;
    });
  }

  Future<void> _changeAccountPassword() async {
    final currentPasswordController = TextEditingController();
    final newPasswordController = TextEditingController();
    final confirmPasswordController = TextEditingController();

    var obscureCurrent = true;
    var obscureNew = true;
    var isSaving = false;

    final changed = await showDialog<bool>(
      context: context,
      barrierDismissible: !isSaving,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            Future<void> submit() async {
              final currentPassword = currentPasswordController.text;
              final newPassword = newPasswordController.text;
              final confirmPassword = confirmPasswordController.text;

              if (newPassword != confirmPassword) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('New passwords do not match.'),
                  ),
                );
                return;
              }

              setDialogState(() {
                isSaving = true;
              });

              try {
                await FirebaseAccountService.instance.changeAccountPassword(
                  currentPassword: currentPassword,
                  newPassword: newPassword,
                );

                if (context.mounted) {
                  Navigator.pop(context, true);
                }
              } catch (error) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(error.toString())),
                  );
                }
              } finally {
                if (context.mounted) {
                  setDialogState(() {
                    isSaving = false;
                  });
                }
              }
            }

            return AlertDialog(
              title: const Text('Change Account Password'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CustomTextField(
                      controller: currentPasswordController,
                      label: 'Current password',
                      hint: 'Enter current account password',
                      obscure: obscureCurrent,
                      prefix: const Icon(Icons.lock_outline),
                      suffix: IconButton(
                        onPressed: () {
                          setDialogState(() {
                            obscureCurrent = !obscureCurrent;
                          });
                        },
                        icon: Icon(
                          obscureCurrent
                              ? Icons.visibility
                              : Icons.visibility_off,
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    CustomTextField(
                      controller: newPasswordController,
                      label: 'New password',
                      hint: 'Minimum 6 characters',
                      obscure: obscureNew,
                      prefix: const Icon(Icons.lock_reset),
                      suffix: IconButton(
                        onPressed: () {
                          setDialogState(() {
                            obscureNew = !obscureNew;
                          });
                        },
                        icon: Icon(
                          obscureNew
                              ? Icons.visibility
                              : Icons.visibility_off,
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    CustomTextField(
                      controller: confirmPasswordController,
                      label: 'Confirm new password',
                      hint: 'Re-enter new password',
                      obscure: obscureNew,
                      prefix: const Icon(Icons.verified_user_outlined),
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => submit(),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: isSaving ? null : () => Navigator.pop(context),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: isSaving ? null : submit,
                  child: isSaving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Save'),
                ),
              ],
            );
          },
        );
      },
    );

    currentPasswordController.dispose();
    newPasswordController.dispose();
    confirmPasswordController.dispose();

    if (changed == true) {
      _showMessage('Account password changed.');
    }
  }

  Future<void> _resetVaultForDemo() async {
    final shouldReset = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Reset vault?'),
          content: const Text(
            'This deletes this account’s saved passwords and removes the master key. '
            'Use this only for testing or demo reset.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Reset'),
            ),
          ],
        );
      },
    );

    if (shouldReset != true) {
      return;
    }

    try {
      await VaultService.instance.clearPasswordsForCurrentUser();
    } catch (_) {
      await VaultService.instance.clearAllPasswords();
    }

    await CryptoService.instance.resetMasterKeyForDemo();
    await StorageService.remove(StorageService.keyUsername);
    await FirebaseAccountService.instance.signOut();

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
  }

  void _openChangeMasterKeyScreen() {
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => const ChangeMasterKeyScreen(),
      ),
    );
  }

  void _openDeleteAccountScreen() {
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => const DeleteAccountScreen(),
      ),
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
    _trustedWifiController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        appBar: _SettingsAppBar(),
        body: Center(
          child: CircularProgressIndicator(),
        ),
      );
    }

    return Scaffold(
      appBar: const _SettingsAppBar(),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          _SettingsCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Trusted Wi-Fi',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.textMain,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Current Wi-Fi: ${_currentWifi ?? "Not detected"}',
                  style: const TextStyle(color: AppTheme.textMuted),
                ),
                const SizedBox(height: 8),
                Text(
                  'Trusted Wi-Fi: ${_trustedWifi ?? "None set"}',
                  style: const TextStyle(color: AppTheme.textMuted),
                ),
                const SizedBox(height: 16),
                CustomTextField(
                  controller: _trustedWifiController,
                  label: 'Trusted Wi-Fi name',
                  hint: 'Example: Home Wi-Fi',
                  prefix: const Icon(Icons.wifi),
                ),
                const SizedBox(height: 12),
                CustomButton(
                  label: 'Save Trusted Wi-Fi',
                  icon: Icons.save,
                  onPressed: _saveTrustedWifi,
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _useCurrentWifi,
                        icon: const Icon(Icons.my_location),
                        label: const Text('Use current'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _clearTrustedWifi,
                        icon: const Icon(Icons.clear),
                        label: const Text('Clear'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _SettingsCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Account Security',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.textMain,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Manage your Account password and vault master key.',
                  style: TextStyle(color: AppTheme.textMuted),
                ),
                const SizedBox(height: 14),
                CustomButton(
                  label: 'Change Account Password',
                  icon: Icons.lock_reset,
                  onPressed: _changeAccountPassword,
                ),
                const SizedBox(height: 10),
                CustomButton(
                  label: 'Change Master Key',
                  icon: Icons.key,
                  onPressed: _openChangeMasterKeyScreen,
                ),
                const SizedBox(height: 10),
                CustomButton(
                  label: 'Delete Account',
                  icon: Icons.delete_forever,
                  color: AppTheme.error,
                  onPressed: _openDeleteAccountScreen,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _SettingsCard(
            child: Column(
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _generatorEnabled,
                  onChanged: _setGeneratorEnabled,
                  title: const Text('Password generator'),
                  subtitle: const Text(
                    'Show the generate password button.',
                  ),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _clipboardClear,
                  onChanged: _setClipboardClear,
                  title: const Text('Clear clipboard after copy'),
                  subtitle: Text(
                    'Clear copied password after $_clearDelay seconds.',
                  ),
                ),
                if (_clipboardClear)
                  Slider(
                    min: 5,
                    max: 60,
                    divisions: 11,
                    value: _clearDelay.toDouble(),
                    label: '$_clearDelay sec',
                    onChanged: _setClearDelay,
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _SettingsCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Security notes',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.textMain,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'The account password is handled by Firebase Authentication. '
                  'The master key is not stored directly and is used to unlock encrypted vault data.',
                  style: TextStyle(color: AppTheme.textMuted),
                ),
                const SizedBox(height: 16),
                CustomButton(
                  label: 'Reset Vault For Demo',
                  icon: Icons.delete_forever,
                  color: AppTheme.error,
                  onPressed: _resetVaultForDemo,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SettingsAppBar extends StatelessWidget implements PreferredSizeWidget {
  const _SettingsAppBar();

  @override
  Widget build(BuildContext context) {
    return AppBar(
      title: const Text('Settings'),
    );
  }

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);
}

class _SettingsCard extends StatelessWidget {
  final Widget child;

  const _SettingsCard({
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      color: AppTheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: child,
      ),
    );
  }
}