import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../config/feature_flags.dart';
import '../data/app_db.dart';
import '../services/backup_snapshot_service.dart';

class BackupRestoreScreen extends StatefulWidget {
  const BackupRestoreScreen({super.key});

  @override
  State<BackupRestoreScreen> createState() => _BackupRestoreScreenState();
}

class _BackupRestoreScreenState extends State<BackupRestoreScreen> {
  bool _isExporting = false;
  bool _isImporting = false;
  String? _lastError;

  @override
  Widget build(BuildContext context) {
    if (!enableCloudBackup) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Backup & Restore'),
        ),
        body: const Center(
          child: Text('Cloud backup is currently disabled'),
        ),
      );
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final overlayStyle = isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark;
    final gradient = isDark
        ? const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xFF121816),
              Color(0xFF0F1413),
            ],
          )
        : LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Colors.blue.shade50,
              Colors.white,
            ],
          );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayStyle,
      child: Stack(
        children: [
          Positioned.fill(
            child: Container(
              decoration: BoxDecoration(
                gradient: gradient,
              ),
            ),
          ),
          Scaffold(
            backgroundColor: Colors.transparent,
            extendBodyBehindAppBar: true,
            appBar: AppBar(
              backgroundColor: Colors.transparent,
              elevation: 0,
              scrolledUnderElevation: 0,
              surfaceTintColor: Colors.transparent,
              title: const Text('Backup & Restore'),
              centerTitle: true,
            ),
            body: ListView(
              padding: EdgeInsets.zero,
              children: [
                SizedBox(height: kToolbarHeight + MediaQuery.of(context).padding.top),
                // Header
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  child: Text(
                    'Backup & Restore',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: Theme.of(context).brightness == Brightness.dark
                          ? Colors.white
                          : Colors.black87,
                    ),
                  ),
                ),
                // Local backup section
                _buildSection(
                  title: 'Backup & Restore',
                  children: [
                    _buildActionCard(
                      icon: Icons.upload_file,
                      title: 'Export Data',
                      subtitle: 'Save all data to a local file',
                      onTap: _exportSnapshot,
                      isLoading: _isExporting,
                    ),
                    _buildActionCard(
                      icon: Icons.download,
                      title: 'Import Data',
                      subtitle: 'Load data from a local file',
                      onTap: _importSnapshot,
                      isLoading: _isImporting,
                      isDestructive: true,
                    ),
                  ],
                ),
                // Error display
                if (_lastError != null)
                  Container(
                    margin: const EdgeInsets.all(16),
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.red.shade50,
                      border: Border.all(color: Colors.red.shade200),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.error, color: Colors.red.shade600),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            _lastError!,
                            style: TextStyle(color: Colors.red.shade800),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () => setState(() => _lastError = null),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 32),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSection({required String title, required List<Widget> children}) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              title,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: Theme.of(context).brightness == Brightness.dark
                    ? Colors.white
                    : Colors.black87,
              ),
            ),
          ),
          ...children,
        ],
      ),
    );
  }

  Widget _buildActionCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    required bool isLoading,
    bool isDestructive = false,
  }) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        color: Theme.of(context).brightness == Brightness.dark
            ? const Color(0xFF2A3431)
            : Colors.grey[50],
        border: Border.all(
          color: Theme.of(context).brightness == Brightness.dark
              ? Colors.grey.withValues(alpha: 0.2)
              : Colors.grey.withValues(alpha: 0.3),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Theme.of(context).brightness == Brightness.dark
                ? Colors.black.withValues(alpha: 0.3)
                : Colors.black.withValues(alpha: 0.1),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: ListTile(
        leading: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            gradient: LinearGradient(
              colors: isDestructive
                  ? [Colors.red.shade400, Colors.red.shade600]
                  : [
                      Theme.of(context).colorScheme.primary,
                      Theme.of(context).colorScheme.primary.withValues(alpha: 0.8),
                    ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: const Icon(
            Icons.cloud_upload_outlined,
            color: Colors.white,
            size: 20,
          ),
        ),
        title: Text(
          title,
          style: TextStyle(
            fontWeight: FontWeight.w600,
            color: Theme.of(context).brightness == Brightness.dark
                ? Colors.white
                : Colors.black87,
          ),
        ),
        subtitle: Text(
          subtitle,
          style: TextStyle(
            color: Theme.of(context).brightness == Brightness.dark
                ? Colors.grey[400]
                : Colors.grey[600],
          ),
        ),
        trailing: isLoading
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.chevron_right),
        onTap: isLoading ? null : onTap,
      ),
    );
  }

  Future<void> _exportSnapshot() async {
    setState(() {
      _isExporting = true;
      _lastError = null;
    });

    try {
      final snapshot = await BackupSnapshotService.exportAll(appDb);
      final jsonString = const JsonEncoder.withIndent('  ').convert(snapshot);
      
      // Convert JSON string to bytes for Android/iOS compatibility
      final Uint8List bytes = Uint8List.fromList(utf8.encode(jsonString));
      
      final fileName = 'study_tracker_backup_${DateTime.now().year}${DateTime.now().month.toString().padLeft(2, '0')}${DateTime.now().day.toString().padLeft(2, '0')}_${DateTime.now().hour.toString().padLeft(2, '0')}${DateTime.now().minute.toString().padLeft(2, '0')}${DateTime.now().second.toString().padLeft(2, '0')}.json';
      
      final result = await FilePicker.platform.saveFile(
        dialogTitle: 'Save Backup Snapshot',
        fileName: fileName,
        type: FileType.custom,
        allowedExtensions: ['json'],
        bytes: bytes, // Pass bytes directly for Android/iOS
      );

      if (result != null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Backup exported successfully'),
              backgroundColor: Colors.green,
            ),
          );
        }
      }
    } catch (e) {
      setState(() {
        _lastError = 'Export failed: ${e.toString()}';
      });
    } finally {
      setState(() {
        _isExporting = false;
      });
    }
  }

  Future<void> _importSnapshot() async {
    // Show confirmation dialog
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Confirm Restore'),
        content: const Text(
          'This will replace ALL local data with the imported backup. This action cannot be undone. Are you sure?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Replace Data'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    setState(() {
      _isImporting = true;
      _lastError = null;
    });

    try {
      final result = await FilePicker.platform.pickFiles(
        dialogTitle: 'Select Backup File',
        type: FileType.any, // Allow any file type
        withData: true, // Get bytes directly
      );

      if (result != null && result.files.single.bytes != null) {
        final bytes = result.files.single.bytes!;
        final fileName = result.files.single.name;
        
        // Validate file format manually with detailed logging
        Map<String, dynamic> snapshot;
        
        // Log file details for debugging
        print('Selected file: $fileName');
        print('File size: ${bytes.length} bytes');
        
        // Check if file is empty
        if (bytes.isEmpty) {
          throw Exception('File is empty');
        }
        
        // Check for gzip header (0x1F 0x8B)
        List<int> decodedBytes = bytes;
        if (bytes.length >= 2 && bytes[0] == 0x1F && bytes[1] == 0x8B) {
          throw Exception('Compressed files (.gz) are not supported in this version');
        }
        
        // Try to decode as UTF-8 and JSON
        String jsonString;
        try {
          jsonString = utf8.decode(decodedBytes);
          final preview = jsonString.length > 100 ? jsonString.substring(0, 100).trim() : jsonString.trim();
          print('File preview: $preview...');
        } catch (e) {
          throw Exception('File is not valid UTF-8 text');
        }
        
        try {
          snapshot = jsonDecode(jsonString) as Map<String, dynamic>;
          print('Top-level JSON keys: ${snapshot.keys.toList()}');
        } catch (e) {
          throw Exception('File is not valid JSON: ${e.toString()}');
        }
        
        // Determine root structure (nested vs top-level)
        final Map<String, dynamic> root;
        if (snapshot.containsKey("data") && snapshot["data"] is Map && (snapshot["data"] as Map).isNotEmpty) {
          root = snapshot["data"] as Map<String, dynamic>;
          print('Using nested data structure');
        } else {
          root = snapshot;
          print('Using top-level data structure');
        }
        
        // Validate required keys exist in root
        final requiredKeys = ['achievements', 'questions', 'quizzes', 'quizSections', 'folders'];
        final missingKeys = <String>[];
        for (final key in requiredKeys) {
          if (!root.containsKey(key)) {
            missingKeys.add(key);
          }
        }
        
        if (missingKeys.isNotEmpty) {
          throw Exception('Missing required keys: ${missingKeys.join(', ')}');
        }
        
        print('Validation passed, proceeding with import');
        
        // Validate imported snapshot (using the determined root structure)
        _validateSnapshot(snapshot, root);
        
        // Determine the data structure format and extract table data
        Map<String, dynamic> importSnapshot;
        if (snapshot.containsKey("data") && snapshot["data"] is Map && (snapshot["data"] as Map).isNotEmpty) {
          // New format: extract metadata and combine with nested data
          final data = snapshot["data"] as Map<String, dynamic>;
          importSnapshot = {
            'backupVersion': snapshot['backupVersion'] ?? '1.0',
            'schemaVersion': snapshot['schemaVersion'],
            'appVersion': snapshot['appVersion'] ?? '',
            'exportedAt': snapshot['exportedAt'] ?? DateTime.now().toIso8601String(),
            ...data, // Spread all table data
          };
        } else {
          // Current format: use as-is
          importSnapshot = snapshot;
        }
        
        await BackupSnapshotService.importAll(appDb, importSnapshot);
        
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Backup imported successfully'),
              backgroundColor: Colors.green,
            ),
          );
          
          // Refresh app state by triggering a rebuild of providers
          // This ensures UI updates immediately after restore
          if (context.mounted) {
            // Force refresh of any providers that might be listening
            await Future.delayed(const Duration(milliseconds: 100));
            if (mounted) {
              setState(() {}); // Trigger UI refresh
            }
          }
        }
      }
    } catch (e) {
      setState(() {
        _lastError = 'Import failed: ${e.toString()}';
      });
    } finally {
      setState(() {
        _isImporting = false;
      });
    }
  }

  void _validateSnapshot(Map<String, dynamic> snapshot, [Map<String, dynamic>? root]) {
    // Check required top-level keys
    if (!snapshot.containsKey('schemaVersion')) {
      throw FormatException('Invalid backup file: missing schemaVersion');
    }
    
    // Validate data types
    if (snapshot['schemaVersion'] is! int) {
      throw FormatException('Invalid backup file: schemaVersion must be an integer');
    }
    
    // Check schema version compatibility
    final schemaVersion = snapshot['schemaVersion'] as int;
    if (schemaVersion > 10) { // Current schema version is 10
      throw FormatException('Backup file schema version ($schemaVersion) is newer than app version (10). Please update the app.');
    }
    
    print('Validation completed successfully for schema version $schemaVersion');
  }
}
