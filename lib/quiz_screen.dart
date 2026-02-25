import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'data/app_db.dart';
import 'quiz_models.dart';
import 'quiz_pack.dart';
import 'quiz_section_screen.dart';
import 'quiz_import_screen.dart';
import 'theme_provider.dart';
import 'services/export_service.dart';
import 'services/import_service.dart';
import 'progress_dashboard.dart';

class QuizScreen extends StatefulWidget {
  const QuizScreen({super.key});

  @override
  State<QuizScreen> createState() => _QuizScreenState();
}

class _QuizScreenState extends State<QuizScreen> {
  late final Stream<List<QuizSectionWithCount>> _sectionsStream;
  List<QuizSectionWithCount> _cachedSections = const [];

  @override
  void initState() {
    super.initState();
    _sectionsStream = appDb.getSectionsWithQuizCount();
  }

  Future<void> _exportAllSections(BuildContext context) async {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const AlertDialog(
        content: Row(
          children: [
            CircularProgressIndicator(),
            SizedBox(width: 16),
            Text('Exporting...'),
          ],
        ),
      ),
    );

    try {
      final result = await ExportService.exportAllSections(appDb);
      if (!context.mounted) return;
      Navigator.of(context).pop(); // Close loading dialog

      if (result.success) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Saved as ${result.fileName}')),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(result.error ?? 'Export failed')),
        );
      }
    } catch (e) {
      if (!context.mounted) return;
      Navigator.of(context).pop(); // Close loading dialog
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Export failed: $e')),
      );
    }
  }

  Future<void> _importPack(BuildContext context) async {
    // Ask for conflict strategy first
    final conflictStrategy = await showDialog<ConflictStrategy>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Import Options'),
        content: const Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('If sections with the same title already exist, what should we do?'),
            SizedBox(height: 12),
            Text('• Skip: Keep existing sections', style: TextStyle(fontSize: 12)),
            Text('• Replace: Delete existing and import new', style: TextStyle(fontSize: 12)),
            Text('• Duplicate: Import as new with "(duplicate)" suffix', style: TextStyle(fontSize: 12)),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(ConflictStrategy.skip),
            child: const Text('Skip'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(ConflictStrategy.replace),
            child: const Text('Replace'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(ConflictStrategy.duplicate),
            child: const Text('Duplicate'),
          ),
        ],
      ),
    );

    if (conflictStrategy == null) return;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const AlertDialog(
        content: Row(
          children: [
            CircularProgressIndicator(),
            SizedBox(width: 16),
            Text('Importing...'),
          ],
        ),
      ),
    );

    try {
      final result = await ImportService.importFromFile(appDb, conflictStrategy);
      if (!context.mounted) return;
      Navigator.of(context).pop(); // Close loading dialog

      if (result.success && result.report != null) {
        final report = result.report!;
        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Import Complete'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Sections inserted: ${report.sectionsInserted}'),
                if (report.sectionsUpdated > 0) Text('Sections updated: ${report.sectionsUpdated}'),
                if (report.sectionsSkipped > 0) Text('Sections skipped: ${report.sectionsSkipped}'),
                if (report.sectionsDuplicated > 0) Text('Sections duplicated: ${report.sectionsDuplicated}'),
                const SizedBox(height: 8),
                Text('Quizzes inserted: ${report.quizzesInserted}'),
                Text('Questions inserted: ${report.questionsInserted}'),
                if (report.warnings.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  const Text('Warnings:', style: TextStyle(fontWeight: FontWeight.bold)),
                  ...report.warnings.map((w) => Text('• $w')),
                ],
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('OK'),
              ),
            ],
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(result.error ?? 'Import failed')),
        );
      }
    } catch (e) {
      if (!context.mounted) return;
      Navigator.of(context).pop(); // Close loading dialog
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Import failed: $e')),
      );
    }
  }

  Future<String?> _promptForName(
    BuildContext context, {
    required String title,
    required String label,
    required String initialValue,
  }) {
    final controller = TextEditingController(text: initialValue);
    return showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: controller,
          decoration: InputDecoration(labelText: label),
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(controller.text),
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  Future<bool> _confirmDeleteSection(BuildContext context) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Section'),
        content: const Text(
          'Delete section and all quizzes inside? This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  @override
  Widget build(BuildContext context) {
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
              title: const Text('Quiz'),
              actions: [
                PopupMenuButton<String>(
                  onSelected: (value) {
                    switch (value) {
                      case 'import_pack':
                        _importPack(context);
                        break;
                      case 'export_all':
                        _exportAllSections(context);
                        break;
                    }
                  },
                  itemBuilder: (context) => const [
                    PopupMenuItem<String>(
                      value: 'import_pack',
                      child: Text('Import Pack'),
                    ),
                    PopupMenuItem<String>(
                      value: 'export_all',
                      child: Text('Export All Sections'),
                    ),
                  ],
                  icon: Icon(
                    Icons.more_vert,
                    color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.6),
                  ),
                ),
                IconButton(
                  tooltip: 'New Section',
                  onPressed: () async {
                    final controller = TextEditingController();
                    final name = await showDialog<String>(
                      context: context,
                      builder: (context) => AlertDialog(
                        title: const Text('New Section'),
                        content: TextField(
                          controller: controller,
                          decoration: const InputDecoration(
                            labelText: 'Section name',
                          ),
                          autofocus: true,
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.of(context).pop(),
                            child: const Text('Cancel'),
                          ),
                          FilledButton(
                            onPressed: () => Navigator.of(context).pop(controller.text),
                            child: const Text('Create'),
                          ),
                        ],
                      ),
                    );
                    final trimmed = name?.trim() ?? '';
                    if (trimmed.isEmpty) return;
                    try {
                      await appDb.createSection(trimmed);
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Section created')),
                      );
                    } catch (e) {
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('$e')),
                      );
                    }
                  },
                  icon: const Icon(Icons.add),
                ),
              ],
            ),
            floatingActionButton: FloatingActionButton.extended(
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const QuizImportScreen(),
                  ),
                );
              },
              icon: const Icon(Icons.file_upload_outlined),
              label: const Text('Import Questions'),
            ),
            body: StreamBuilder<List<QuizSectionWithCount>>(
              stream: _sectionsStream,
              builder: (context, snapshot) {
                final hasFresh = snapshot.hasData;
                if (hasFresh) {
                  _cachedSections = snapshot.data ?? const [];
                }

                final shouldUseCache =
                    snapshot.connectionState == ConnectionState.waiting && _cachedSections.isNotEmpty;
                final sections = shouldUseCache ? _cachedSections : (snapshot.data ?? _cachedSections);

                if (!hasFresh && sections.isEmpty) {
                  return const Center(child: CircularProgressIndicator());
                }
                return Padding(
                  padding: EdgeInsets.only(
                    top: MediaQuery.of(context).padding.top + kToolbarHeight,
                  ),
                  child: Column(
                    children: [
                      // Dashboard
                      const Padding(
                        padding: EdgeInsets.fromLTRB(16, 0, 16, 16),
                        child: ProgressDashboard(),
                      ),
                      
                      // Sections Grid
                      Expanded(
                        child: GridView.builder(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            crossAxisSpacing: 14,
                            mainAxisSpacing: 14,
                            childAspectRatio: 1.0,
                          ),
                          itemCount: sections.length,
                          itemBuilder: (context, index) {
                            final section = sections[index];
                      return _SectionCard(
                        section: section,
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => QuizSectionScreen(
                                sectionId: section.id,
                                sectionTitle: section.title,
                              ),
                            ),
                          );
                        },
                        onRename: () async {
                          final name = await _promptForName(
                            context,
                            title: 'Rename Section',
                            label: 'Section name',
                            initialValue: section.title,
                          );
                          final trimmed = name?.trim() ?? '';
                          if (trimmed.isEmpty) return;
                          try {
                            await appDb.renameSection(section.id, trimmed);
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Section renamed')),
                            );
                          } catch (e) {
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('$e')),
                            );
                          }
                        },
                        onDelete: () async {
                          final confirmed = await _confirmDeleteSection(context);
                          if (!confirmed) return;
                          try {
                            await appDb.deleteSectionCascade(section.id);
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Section deleted')),
                            );
                          } catch (e) {
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('$e')),
                            );
                          }
                        },
                        onExport: () async {
                          showDialog(
                            context: context,
                            barrierDismissible: false,
                            builder: (context) => const AlertDialog(
                              content: Row(
                                children: [
                                  CircularProgressIndicator(),
                                  SizedBox(width: 16),
                                  Text('Exporting...'),
                                ],
                              ),
                            ),
                          );

                          try {
                            final result = await ExportService.exportSection(appDb, section.id, section.title);
                            
                            if (!context.mounted) return;
                            Navigator.of(context).pop(); // Close loading dialog
                            
                            if (result.success) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text('Section exported to ${result.fileName}')),
                              );
                            } else {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text(result.error ?? 'Export failed')),
                              );
                            }
                          } catch (e) {
                            if (!context.mounted) return;
                            Navigator.of(context).pop(); // Close loading dialog
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('$e')),
                            );
                          }
                        },
                      );
                    },
                  ),
                ),
                ],
              ),
            );
          },
        ),
      ),
    ],
  ),
);
  }
}

class _SectionCard extends StatelessWidget {
  final QuizSectionWithCount section;
  final VoidCallback onTap;
  final VoidCallback onRename;
  final VoidCallback onDelete;
  final VoidCallback onExport;

  const _SectionCard({
    required this.section,
    required this.onTap,
    required this.onRename,
    required this.onDelete,
    required this.onExport,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    
    return Card(
      elevation: 2,
      shadowColor: Theme.of(context).shadowColor.withValues(alpha: 0.1),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
      ),
      color: Theme.of(context).brightness == Brightness.dark
          ? const Color(0xFF1A2321)
          : Theme.of(context).cardColor,
      child: Stack(
        children: [
          // Main card content
          InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(18),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  // Top row with pills column and menu
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Left side: Column with stacked pills
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Quiz count pill
                              ConstrainedBox(
                                constraints: BoxConstraints(
                                  maxWidth: MediaQuery.of(context).size.width * 0.25,
                                ),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(14),
                                    color: Theme.of(context).brightness == Brightness.dark
                                        ? Colors.teal.withValues(alpha: 0.2)
                                        : Colors.teal.withValues(alpha: 0.1),
                                  ),
                                  child: Text(
                                    '${section.quizCount} quizzes',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: Theme.of(context).brightness == Brightness.dark
                                          ? Colors.teal[300]
                                          : Colors.teal[700],
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                    maxLines: 1,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 10),
                              // Qs pill directly under quizzes pill
                              ConstrainedBox(
                                constraints: BoxConstraints(
                                  maxWidth: MediaQuery.of(context).size.width * 0.25,
                                ),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(14),
                                    color: Theme.of(context).brightness == Brightness.dark
                                        ? Colors.grey.withValues(alpha: 0.2)
                                        : Colors.grey.withValues(alpha: 0.1),
                                  ),
                                  child: Text(
                                    '${section.questionCount} Qs',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: Theme.of(context).brightness == Brightness.dark
                                          ? Colors.grey[300]
                                          : Colors.grey[600],
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                    maxLines: 1,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        // Right side: Menu button
                        PopupMenuButton<String>(
                          onSelected: (value) {
                            switch (value) {
                              case 'rename':
                                onRename();
                                break;
                              case 'delete':
                                onDelete();
                                break;
                              case 'export':
                                onExport();
                                break;
                            }
                          },
                          icon: Icon(
                            Icons.more_vert,
                            size: 18,
                            color: Theme.of(context).brightness == Brightness.dark
                                ? Colors.grey[400]
                                : Colors.grey[600],
                          ),
                          itemBuilder: (context) => [
                            const PopupMenuItem<String>(
                              value: 'rename',
                              child: Text('Rename'),
                            ),
                            const PopupMenuItem<String>(
                              value: 'delete',
                              child: Text('Delete'),
                            ),
                            const PopupMenuItem<String>(
                              value: 'export',
                              child: Text('Export'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  // Spacer to push title to bottom
                  const Spacer(),
                ],
              ),
            ),
          ),
          // Title at bottom-center
          Align(
            alignment: Alignment.bottomCenter,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Text(
                section.title,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: Theme.of(context).brightness == Brightness.dark
                      ? Colors.white
                      : Colors.black87,
                ),
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
