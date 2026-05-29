import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/password_entry.dart';
import '../services/crypto_service.dart';
import '../services/storage_service.dart';
import '../services/vault_service.dart';
import '../theme/app_theme.dart';
import 'add_password_screen.dart';
import 'settings_screen.dart';
import 'welcome_screen.dart';

class VaultScreen extends StatefulWidget {
  const VaultScreen({super.key});

  @override
  State<VaultScreen> createState() => _VaultScreenState();
}

class _VaultScreenState extends State<VaultScreen> {
  final TextEditingController _searchController = TextEditingController();

  bool _isLoading = true;
  List<PasswordEntry> _entries = [];
  String _searchText = '';

  @override
  void initState() {
    super.initState();
    _loadEntries();
  }

  List<PasswordEntry> get _filteredEntries {
    final query = _searchText.trim().toLowerCase();

    if (query.isEmpty) {
      return _entries;
    }

    return _entries.where((entry) {
      return entry.website.toLowerCase().contains(query);
    }).toList();
  }

  Future<void> _loadEntries() async {
    setState(() {
      _isLoading = true;
    });

    final entries = await VaultService.instance.getAllEncryptedEntries();

    if (!mounted) {
      return;
    }

    setState(() {
      _entries = entries;
      _isLoading = false;
    });
  }

  Future<void> _openAddPasswordScreen() async {
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute<bool>(
        builder: (_) => const AddPasswordScreen(),
      ),
    );

    if (changed == true) {
      await _loadEntries();
    }
  }

  Future<void> _copyWithOptionalClear(String text, String label) async {
    await Clipboard.setData(ClipboardData(text: text));

    _showMessage('$label copied.');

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

      if (currentClipboard?.text == text) {
        await Clipboard.setData(const ClipboardData(text: ''));
      }
    });
  }

  Future<void> _openEntry(PasswordEntry entry) async {
    if (entry.id == null) {
      return;
    }

    try {
      final decrypted = await VaultService.instance.getDecryptedEntryById(
        entry.id!,
      );

      if (!mounted || decrypted == null) {
        return;
      }

      await showDialog<void>(
        context: context,
        builder: (context) {
          return AlertDialog(
            title: Row(
              children: [
                CircleAvatar(
                  backgroundColor: AppTheme.primary,
                  child: Icon(
                    _iconForType(decrypted['iconType'] ?? entry.iconType),
                    color: Colors.white,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(decrypted['website'] ?? entry.website),
                ),
              ],
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _InfoRow(
                  label: 'Username',
                  value: decrypted['username'] ?? '',
                  copyValue: decrypted['username'] ?? '',
                  onCopy: _copyWithOptionalClear,
                ),
                const SizedBox(height: 12),
                _InfoRow(
                  label: 'Password',
                  value: decrypted['password'] ?? '',
                  copyValue: decrypted['password'] ?? '',
                  hideValue: true,
                  onCopy: _copyWithOptionalClear,
                ),
                if ((decrypted['notes'] ?? '').isNotEmpty) ...[
                  const SizedBox(height: 12),
                  _InfoRow(
                    label: 'Notes',
                    value: decrypted['notes'] ?? '',
                    copyValue: decrypted['notes'] ?? '',
                    onCopy: _copyWithOptionalClear,
                  ),
                ],
              ],
            ),
            actions: [
              TextButton(
                onPressed: () async {
                  Navigator.pop(context);

                  final changed = await Navigator.push<bool>(
                    context,
                    MaterialPageRoute<bool>(
                      builder: (_) => AddPasswordScreen(
                        editingEntryId: entry.id,
                        initialWebsite: decrypted['website'] ?? '',
                        initialUsername: decrypted['username'] ?? '',
                        initialPassword: decrypted['password'] ?? '',
                        initialNotes: decrypted['notes'] ?? '',
                        initialIconType:
                            decrypted['iconType'] ?? entry.iconType,
                      ),
                    ),
                  );

                  if (changed == true) {
                    await _loadEntries();
                  }
                },
                child: const Text('Edit'),
              ),
              TextButton(
                onPressed: () async {
                  Navigator.pop(context);
                  await _deleteEntry(entry);
                },
                child: const Text('Delete'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Close'),
              ),
            ],
          );
        },
      );
    } catch (error) {
      _showMessage('Could not decrypt item. The vault may be locked.');
    }
  }

  Future<void> _deleteEntry(PasswordEntry entry) async {
    if (entry.id == null) {
      return;
    }

    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Delete password?'),
          content: Text('Delete ${entry.website}?'),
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

    if (shouldDelete != true) {
      return;
    }

    await VaultService.instance.deletePasswordEntry(entry.id!);
    await _loadEntries();

    _showMessage('Password deleted.');
  }

  void _lockAndReturnHome() {
    CryptoService.instance.lockVault();

    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute<void>(
        builder: (_) => const WelcomeScreen(),
      ),
      (_) => false,
    );
  }

  IconData _iconForType(String iconType) {
    switch (iconType) {
      case 'account':
        return Icons.person;
      case 'other':
        return Icons.folder_outlined;
      case 'website':
      default:
        return Icons.language;
    }
  }

  String _labelForType(String iconType) {
    switch (iconType) {
      case 'account':
        return 'Account';
      case 'other':
        return 'Other';
      case 'website':
      default:
        return 'Website';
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
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final entries = _filteredEntries;

    return Scaffold(
      appBar: AppBar(
        title: const Text('SecureVault'),
        actions: [
          IconButton(
            tooltip: 'Settings',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => const SettingsScreen(),
                ),
              );
            },
            icon: const Icon(Icons.settings),
          ),
          IconButton(
            tooltip: 'Lock',
            onPressed: _lockAndReturnHome,
            icon: const Icon(Icons.lock),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openAddPasswordScreen,
        icon: const Icon(Icons.add),
        label: const Text('Add'),
      ),
      body: RefreshIndicator(
        onRefresh: _loadEntries,
        child: ListView(
          padding: const EdgeInsets.all(18),
          children: [
            TextField(
              controller: _searchController,
              onChanged: (value) {
                setState(() {
                  _searchText = value;
                });
              },
              decoration: const InputDecoration(
                labelText: 'Search saved accounts',
                prefixIcon: Icon(Icons.search),
              ),
            ),
            const SizedBox(height: 18),
            if (_isLoading)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(40),
                  child: CircularProgressIndicator(),
                ),
              )
            else if (entries.isEmpty)
              const _EmptyVault()
            else
              ...entries.map(
                (entry) => Card(
                  color: AppTheme.surface,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: AppTheme.primary,
                      child: Icon(
                        _iconForType(entry.iconType),
                        color: Colors.white,
                      ),
                    ),
                    title: Text(entry.website),
                    subtitle: Text(
                      '${_labelForType(entry.iconType)} • Tap to view encrypted details',
                      style: const TextStyle(color: AppTheme.textFaint),
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => _openEntry(entry),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _InfoRow extends StatefulWidget {
  final String label;
  final String value;
  final String copyValue;
  final bool hideValue;
  final Future<void> Function(String text, String label) onCopy;

  const _InfoRow({
    required this.label,
    required this.value,
    required this.copyValue,
    required this.onCopy,
    this.hideValue = false,
  });

  @override
  State<_InfoRow> createState() => _InfoRowState();
}

class _InfoRowState extends State<_InfoRow> {
  bool _visible = false;

  @override
  Widget build(BuildContext context) {
    final shouldHide = widget.hideValue && !_visible;
    final shownValue = shouldHide ? '••••••••••••' : widget.value;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.surfaceAlt,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Expanded(
            child: RichText(
              text: TextSpan(
                style: const TextStyle(color: AppTheme.textMain),
                children: [
                  TextSpan(
                    text: '${widget.label}\n',
                    style: const TextStyle(
                      color: AppTheme.textMuted,
                      fontSize: 12,
                    ),
                  ),
                  TextSpan(
                    text: shownValue,
                    style: const TextStyle(fontSize: 15),
                  ),
                ],
              ),
            ),
          ),
          if (widget.hideValue)
            IconButton(
              onPressed: () {
                setState(() {
                  _visible = !_visible;
                });
              },
              icon: Icon(
                _visible ? Icons.visibility_off : Icons.visibility,
              ),
            ),
          IconButton(
            onPressed: () => widget.onCopy(
              widget.copyValue,
              widget.label,
            ),
            icon: const Icon(Icons.copy),
          ),
        ],
      ),
    );
  }
}

class _EmptyVault extends StatelessWidget {
  const _EmptyVault();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.only(top: 80),
      child: Column(
        children: [
          Icon(
            Icons.inventory_2_outlined,
            size: 76,
            color: Colors.white38,
          ),
          SizedBox(height: 16),
          Text(
            'No passwords saved yet',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: AppTheme.textMain,
            ),
          ),
          SizedBox(height: 8),
          Text(
            'Tap Add to save your first password.',
            style: TextStyle(color: AppTheme.textMuted),
          ),
        ],
      ),
    );
  }
}