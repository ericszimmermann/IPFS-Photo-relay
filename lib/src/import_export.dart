import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';

typedef BackupExportCallback =
    Future<Uint8List> Function({
      required String encryptionPassword,
      required bool includeProviderConfiguration,
      required bool includeHistory,
    });

typedef BackupImportCallback =
    Future<void> Function({
      required Uint8List archiveBytes,
      required String encryptionPassword,
      required bool includeProviderConfiguration,
      required bool includeHistory,
    });

class ImportExportPage extends StatefulWidget {
  const ImportExportPage({
    super.key,
    required this.onExport,
    required this.onImport,
  });

  final BackupExportCallback onExport;
  final BackupImportCallback onImport;

  @override
  State<ImportExportPage> createState() => _ImportExportPageState();
}

class _ImportExportPageState extends State<ImportExportPage> {
  final TextEditingController _encryptionController = TextEditingController();
  bool _includeProviderConfiguration = false;
  bool _includeHistory = true;
  bool _isBusy = false;

  @override
  void dispose() {
    _encryptionController.dispose();
    super.dispose();
  }

  void _showMessage(String message) {
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _exportBackup() async {
    setState(() => _isBusy = true);
    try {
      final bytes = await widget.onExport(
        encryptionPassword: _encryptionController.text,
        includeProviderConfiguration: _includeProviderConfiguration,
        includeHistory: _includeHistory,
      );
      final path = await FilePicker.saveFile(
        dialogTitle: 'Export IPFS Photo Relay backup',
        fileName: 'ipfs-photo-relay-backup.json',
        bytes: bytes,
      );
      if (path != null) {
        _showMessage('Backup exported.');
      }
    } catch (error) {
      _showMessage('Export failed: $error');
    } finally {
      if (mounted) {
        setState(() => _isBusy = false);
      }
    }
  }

  Future<void> _importBackup() async {
    setState(() => _isBusy = true);
    try {
      final result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['json'],
        allowMultiple: false,
        withData: true,
      );
      if (result == null) {
        return;
      }

      final bytes = result.files.single.bytes;
      if (bytes == null || bytes.isEmpty) {
        throw const FormatException('The selected backup file is empty.');
      }
      await widget.onImport(
        archiveBytes: bytes,
        encryptionPassword: _encryptionController.text,
        includeProviderConfiguration: _includeProviderConfiguration,
        includeHistory: _includeHistory,
      );
      _showMessage('Backup imported.');
    } catch (error) {
      _showMessage('Import failed: $error');
    } finally {
      if (mounted) {
        setState(() => _isBusy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDarkTheme = theme.brightness == Brightness.dark;
    return Scaffold(
      appBar: AppBar(title: const Text('Import / Export')),
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: isDarkTheme
                ? const [Color(0xFF172428), Color(0xFF10191C)]
                : const [Color(0xFFFFF7E2), Color(0xFFE8F1F2)],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 700),
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'Backup contents',
                            style: theme.textTheme.titleLarge,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Choose what to include when exporting or restore '
                            'when importing. Sections not selected for import '
                            'are left unchanged.',
                            style: theme.textTheme.bodyMedium,
                          ),
                          const SizedBox(height: 12),
                          CheckboxListTile(
                            contentPadding: EdgeInsets.zero,
                            value: _includeProviderConfiguration,
                            onChanged: _isBusy
                                ? null
                                : (value) => setState(
                                    () => _includeProviderConfiguration =
                                        value ?? false,
                                  ),
                            title: const Text(
                              'Provider configuration (sensitive)',
                            ),
                            subtitle: const Text(
                              'Includes custom providers, endpoints, and API '
                              'tokens.',
                            ),
                          ),
                          CheckboxListTile(
                            contentPadding: EdgeInsets.zero,
                            value: _includeHistory,
                            onChanged: _isBusy
                                ? null
                                : (value) => setState(
                                    () => _includeHistory = value ?? false,
                                  ),
                            title: const Text('History'),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _encryptionController,
                            enabled: !_isBusy,
                            obscureText: true,
                            autocorrect: false,
                            enableSuggestions: false,
                            onChanged: (_) => setState(() {}),
                            decoration: const InputDecoration(
                              labelText: 'Encryption password (optional)',
                              helperText:
                                  'Leave empty for an unencrypted backup.',
                              border: OutlineInputBorder(),
                            ),
                          ),
                          if (_includeProviderConfiguration &&
                              _encryptionController.text.isEmpty) ...[
                            const SizedBox(height: 8),
                            Text(
                              'Provider settings include API tokens. Set a '
                              'password above to encrypt this backup.',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.error,
                              ),
                            ),
                          ],
                          const SizedBox(height: 20),
                          OutlinedButton.icon(
                            onPressed: _isBusy ? null : _importBackup,
                            icon: const Icon(Icons.file_upload_outlined),
                            label: const Text('Import'),
                          ),
                          const SizedBox(height: 8),
                          FilledButton.icon(
                            onPressed: _isBusy ? null : _exportBackup,
                            icon: _isBusy
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.file_download_outlined),
                            label: const Text('Export'),
                          ),
                        ],
                      ),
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
