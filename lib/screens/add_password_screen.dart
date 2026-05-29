import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/storage_service.dart';
import '../services/vault_service.dart';
import '../theme/app_theme.dart';
import '../widgets/custom_button.dart';
import '../widgets/custom_text_field.dart';

class AddPasswordScreen extends StatefulWidget {
  final int? editingEntryId;
  final String? initialWebsite;
  final String? initialUsername;
  final String? initialPassword;
  final String? initialNotes;
  final String? initialIconType;

  const AddPasswordScreen({
    super.key,
    this.editingEntryId,
    this.initialWebsite,
    this.initialUsername,
    this.initialPassword,
    this.initialNotes,
    this.initialIconType,
  });

  bool get isEditing => editingEntryId != null;

  @override
  State<AddPasswordScreen> createState() => _AddPasswordScreenState();
}

class _AddPasswordScreenState extends State<AddPasswordScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  final TextEditingController _websiteController = TextEditingController();
  final TextEditingController _usernameController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _notesController = TextEditingController();

  bool _obscurePassword = true;
  bool _isSaving = false;
  bool _generatorEnabled = true;

  String _selectedIconType = 'website';

  @override
  void initState() {
    super.initState();

    _websiteController.text = widget.initialWebsite ?? '';
    _usernameController.text = widget.initialUsername ?? '';
    _passwordController.text = widget.initialPassword ?? '';
    _notesController.text = widget.initialNotes ?? '';
    _selectedIconType = widget.initialIconType ?? 'website';

    _loadGeneratorSetting();
  }

  Future<void> _loadGeneratorSetting() async {
    final generatorEnabled = await StorageService.getBool(
      StorageService.keyGeneratorEnabled,
      def: true,
    );

    if (!mounted) {
      return;
    }

    setState(() {
      _generatorEnabled = generatorEnabled;
    });
  }

  String _generatePassword({int length = 16}) {
    const uppercase = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';
    const lowercase = 'abcdefghijklmnopqrstuvwxyz';
    const numbers = '0123456789';
    const symbols = r'!@#$%^&*()-_=+[]{};:,.<>?';
    const allCharacters = uppercase + lowercase + numbers + symbols;

    final random = Random.secure();

    final passwordCharacters = <String>[
      uppercase[random.nextInt(uppercase.length)],
      lowercase[random.nextInt(lowercase.length)],
      numbers[random.nextInt(numbers.length)],
      symbols[random.nextInt(symbols.length)],
    ];

    while (passwordCharacters.length < length) {
      passwordCharacters.add(
        allCharacters[random.nextInt(allCharacters.length)],
      );
    }

    passwordCharacters.shuffle(random);

    return passwordCharacters.join();
  }

  void _fillGeneratedPassword() {
    final generatedPassword = _generatePassword();

    setState(() {
      _passwordController.text = generatedPassword;
      _obscurePassword = false;
    });

    _showMessage('Strong password generated.');
  }

  Future<void> _copyPassword() async {
    final password = _passwordController.text;

    if (password.isEmpty) {
      _showMessage('No password to copy.');
      return;
    }

    await Clipboard.setData(
      ClipboardData(text: password),
    );

    _showMessage('Password copied.');

    final shouldClear = await StorageService.getBool(
      StorageService.keyClipboardClear,
      def: true,
    );

    if (!shouldClear) {
      return;
    }

    final delay = await StorageService.getInt(
      StorageService.keyClearDelay,
      def: 10,
    );

    Future.delayed(Duration(seconds: delay), () async {
      final currentClipboard = await Clipboard.getData('text/plain');

      if (currentClipboard?.text == password) {
        await Clipboard.setData(const ClipboardData(text: ''));
      }
    });
  }

  Future<void> _savePassword() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      _isSaving = true;
    });

    try {
      if (widget.isEditing) {
        await VaultService.instance.updateSecurePasswordEntry(
          id: widget.editingEntryId!,
          website: _websiteController.text,
          username: _usernameController.text,
          password: _passwordController.text,
          notes: _notesController.text,
          iconType: _selectedIconType,
        );
      } else {
        await VaultService.instance.addSecurePasswordEntry(
          website: _websiteController.text,
          username: _usernameController.text,
          password: _passwordController.text,
          notes: _notesController.text,
          iconType: _selectedIconType,
        );
      }

      if (!mounted) {
        return;
      }

      Navigator.pop(context, true);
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

  String? _requiredValidator(String? value, String fieldName) {
    if (value == null || value.trim().isEmpty) {
      return '$fieldName is required.';
    }

    return null;
  }

  Widget _buildIconPicker() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Choose icon type',
          style: TextStyle(
            color: AppTheme.textMuted,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          width: double.infinity,
          child: SegmentedButton<String>(
            segments: const [
              ButtonSegment<String>(
                value: 'website',
                icon: Icon(Icons.language),
                label: Text('Website'),
              ),
              ButtonSegment<String>(
                value: 'account',
                icon: Icon(Icons.person),
                label: Text('Account'),
              ),
              ButtonSegment<String>(
                value: 'other',
                icon: Icon(Icons.folder_outlined),
                label: Text('Other'),
              ),
            ],
            selected: {_selectedIconType},
            onSelectionChanged: (newSelection) {
              setState(() {
                _selectedIconType = newSelection.first;
              });
            },
          ),
        ),
      ],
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
    _websiteController.dispose();
    _usernameController.dispose();
    _passwordController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.isEditing ? 'Edit Password' : 'Add Password';

    return Scaffold(
      appBar: AppBar(
        title: Text(title),
      ),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          Card(
            color: AppTheme.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Form(
                key: _formKey,
                child: Column(
                  children: [
                    CustomTextField(
                      controller: _websiteController,
                      label: 'Website or app name',
                      hint: 'Example: Gmail',
                      prefix: const Icon(Icons.language),
                      textInputAction: TextInputAction.next,
                      validator: (value) {
                        return _requiredValidator(
                          value,
                          'Website/app name',
                        );
                      },
                    ),
                    const SizedBox(height: 14),

                    _buildIconPicker(),
                    const SizedBox(height: 14),

                    CustomTextField(
                      controller: _usernameController,
                      label: 'Username or email',
                      hint: 'Example: user@email.com',
                      prefix: const Icon(Icons.person_outline),
                      textInputAction: TextInputAction.next,
                      validator: (value) {
                        return _requiredValidator(
                          value,
                          'Username/email',
                        );
                      },
                    ),
                    const SizedBox(height: 14),

                    CustomTextField(
                      controller: _passwordController,
                      label: 'Password',
                      hint: 'Enter or generate password',
                      obscure: _obscurePassword,
                      prefix: const Icon(Icons.password),
                      textInputAction: TextInputAction.next,
                      validator: (value) {
                        return _requiredValidator(value, 'Password');
                      },
                      suffix: IconButton(
                        onPressed: () {
                          setState(() {
                            _obscurePassword = !_obscurePassword;
                          });
                        },
                        icon: Icon(
                          _obscurePassword
                              ? Icons.visibility
                              : Icons.visibility_off,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),

                    Row(
                      children: [
                        if (_generatorEnabled)
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: _fillGeneratedPassword,
                              icon: const Icon(Icons.auto_fix_high),
                              label: const Text('Generate'),
                            ),
                          ),
                        if (_generatorEnabled) const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _copyPassword,
                            icon: const Icon(Icons.copy),
                            label: const Text('Copy'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    CustomTextField(
                      controller: _notesController,
                      label: 'Notes',
                      hint: 'Optional notes',
                      prefix: const Icon(Icons.notes),
                      minLines: 3,
                      maxLines: 5,
                    ),
                    const SizedBox(height: 20),

                    CustomButton(
                      label: widget.isEditing ? 'Update' : 'Save',
                      icon: Icons.save,
                      isLoading: _isSaving,
                      onPressed: _savePassword,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}