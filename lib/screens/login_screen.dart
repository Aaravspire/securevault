import 'package:flutter/material.dart';

import '../services/firebase_account_service.dart';
import '../services/remembered_account_service.dart';
import '../services/wifi_service.dart';
import '../theme/app_theme.dart';
import '../widgets/custom_button.dart';
import '../widgets/custom_text_field.dart';
import 'master_key_screen.dart';
import 'register_screen.dart';

class LoginScreen extends StatefulWidget {
  final String? initialUsername;
  final bool forcePasswordLogin;

  const LoginScreen({
    super.key,
    this.initialUsername,
    this.forcePasswordLogin = false,
  });

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final TextEditingController _usernameController = TextEditingController();
  final TextEditingController _accountPasswordController =
      TextEditingController();

  bool _isLoading = true;
  bool _isSubmitting = false;
  bool _isOnTrustedWifi = false;
  bool _obscureAccountPassword = true;
  bool _usePasswordLogin = true;

  String _wifiMessage = 'Checking Wi-Fi...';

  List<RememberedAccount> _rememberedAccounts = [];
  RememberedAccount? _selectedAccount;

  @override
  void initState() {
    super.initState();

    if (widget.initialUsername != null) {
      _usernameController.text = widget.initialUsername!;
    }

    _loadStartupState();
  }

  Future<void> _loadStartupState() async {
    final wifiResult = await WifiService.instance.checkTrustedWifi();
    final rememberedAccounts =
        await RememberedAccountService.instance.getRememberedAccounts();

    RememberedAccount? selected;

    if (rememberedAccounts.isNotEmpty) {
      selected = rememberedAccounts.first;
    }

    if (!mounted) {
      return;
    }

    setState(() {
      _isOnTrustedWifi = wifiResult.isOnTrustedWifi;
      _wifiMessage = wifiResult.message;
      _rememberedAccounts = rememberedAccounts;
      _selectedAccount = selected;

      _usePasswordLogin = widget.forcePasswordLogin ||
          !wifiResult.isOnTrustedWifi ||
          rememberedAccounts.isEmpty;

      _isLoading = false;
    });
  }

  Future<void> _continueWithRememberedAccount() async {
    final selectedAccount = _selectedAccount;

    if (selectedAccount == null) {
      _showMessage('No remembered account selected.');
      return;
    }

    final isCurrentFirebaseUser = FirebaseAccountService.instance.isCurrentUser(
      selectedAccount.uid,
    );

    if (!isCurrentFirebaseUser) {
      setState(() {
        _usePasswordLogin = true;
        _usernameController.text = selectedAccount.username;
      });

      _showMessage(
        'Enter this account password once to switch Firebase accounts.',
      );

      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => MasterKeyScreen(
          selectedAccount: selectedAccount,
          fromTrustedWifi: true,
        ),
      ),
    );
  }

  Future<void> _loginWithPassword() async {
    final username = _usernameController.text.trim();
    final accountPassword = _accountPasswordController.text;

    if (username.isEmpty) {
      _showMessage('Enter your username.');
      return;
    }

    if (accountPassword.isEmpty) {
      _showMessage('Enter your account password.');
      return;
    }

    setState(() {
      _isSubmitting = true;
    });

    try {
      await FirebaseAccountService.instance.login(
        username: username,
        accountPassword: accountPassword,
      );

      if (!mounted) {
        return;
      }

      Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => const MasterKeyScreen(),
        ),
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

  void _goToRegister() {
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => const RegisterScreen(),
      ),
    ).then((_) {
      _loadStartupState();
    });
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
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final showRememberedDropdown = _isOnTrustedWifi &&
        !_usePasswordLogin &&
        _rememberedAccounts.isNotEmpty;

    return Scaffold(
      appBar: AppBar(
        title: const Text('SecureVault Login'),
      ),
      body: SafeArea(
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 430),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Icon(
                          Icons.security,
                          size: 72,
                          color: AppTheme.primary,
                        ),
                        const SizedBox(height: 18),
                        const Text(
                          'SecureVault Login',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.textMain,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          showRememberedDropdown
                              ? 'Trusted Wi-Fi detected. Choose a remembered account.'
                              : 'Enter your username and account password.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: AppTheme.textMuted,
                          ),
                        ),
                        const SizedBox(height: 24),
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: AppTheme.surface,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                _isOnTrustedWifi
                                    ? Icons.verified
                                    : Icons.wifi,
                                color: _isOnTrustedWifi
                                    ? Colors.greenAccent
                                    : AppTheme.primary,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  _wifiMessage,
                                  style: const TextStyle(
                                    color: AppTheme.textMuted,
                                  ),
                                ),
                              ),
                              IconButton(
                                onPressed: _loadStartupState,
                                icon: const Icon(Icons.refresh),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 22),

                        if (showRememberedDropdown) ...[
                          DropdownButtonFormField<RememberedAccount>(
                            value: _selectedAccount,
                            decoration: const InputDecoration(
                              labelText: 'Remembered account',
                              prefixIcon: Icon(Icons.person),
                            ),
                            items: _rememberedAccounts.map((account) {
                              final isCurrent =
                                  FirebaseAccountService.instance.isCurrentUser(
                                account.uid,
                              );

                              return DropdownMenuItem<RememberedAccount>(
                                value: account,
                                child: Text(
                                  isCurrent
                                      ? '${account.username}  (active)'
                                      : account.username,
                                ),
                              );
                            }).toList(),
                            onChanged: (account) {
                              setState(() {
                                _selectedAccount = account;
                              });
                            },
                          ),
                          const SizedBox(height: 20),
                          CustomButton(
                            label: 'Continue To Master Key',
                            icon: Icons.key,
                            onPressed: _continueWithRememberedAccount,
                          ),
                          const SizedBox(height: 12),
                          TextButton(
                            onPressed: () {
                              setState(() {
                                _usePasswordLogin = true;
                              });
                            },
                            child: const Text('Use username and password'),
                          ),
                        ] else ...[
                          CustomTextField(
                            controller: _usernameController,
                            label: 'Username',
                            hint: 'Enter username',
                            prefix: const Icon(Icons.person_outline),
                            textInputAction: TextInputAction.next,
                          ),
                          const SizedBox(height: 14),
                          CustomTextField(
                            controller: _accountPasswordController,
                            label: 'Account password',
                            hint: 'Enter account password',
                            obscure: _obscureAccountPassword,
                            prefix: const Icon(Icons.lock_outline),
                            textInputAction: TextInputAction.done,
                            onSubmitted: (_) => _loginWithPassword(),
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
                          const SizedBox(height: 24),
                          CustomButton(
                            label: 'Continue',
                            icon: Icons.login,
                            isLoading: _isSubmitting,
                            onPressed: _loginWithPassword,
                          ),
                          if (_isOnTrustedWifi &&
                              _rememberedAccounts.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            TextButton(
                              onPressed: () {
                                setState(() {
                                  _usePasswordLogin = false;
                                });
                              },
                              child: const Text('Use remembered accounts'),
                            ),
                          ],
                        ],

                        const SizedBox(height: 12),
                        TextButton(
                          onPressed: _goToRegister,
                          child: const Text('Register new account'),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Master key is entered after account login. Trusted Wi-Fi can skip account login only for the active Firebase session.',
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