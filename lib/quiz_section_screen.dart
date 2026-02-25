import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../data/app_db.dart';
import '../quiz_pack.dart';

import 'quiz_play_screen.dart';
import 'quiz_import_screen.dart';

class QuizSectionScreen extends StatefulWidget {
  final int sectionId;
  final String sectionTitle;

  const QuizSectionScreen({
    super.key,
    required this.sectionId,
    required this.sectionTitle,
  });

  @override
  State<QuizSectionScreen> createState() => _QuizSectionScreenState();
}

class _QuizSectionScreenState extends State<QuizSectionScreen> {
  late final Stream<List<Quizze>> _quizzesStream;
  late final Future<Map<int, int>> _questionCountsFuture;

  @override
  void initState() {
    super.initState();
    _quizzesStream = appDb.getQuizzesBySection(widget.sectionId);
    _questionCountsFuture = _loadQuestionCounts();
  }

  Future<Map<int, int>> _loadQuestionCounts() async {
    try {
      debugPrint('Loading question counts for section: ${widget.sectionId}');
      final quizzes = await appDb.getQuizzesBySectionOnce(widget.sectionId);
      final Map<int, int> questionCounts = {};
      
      for (final quiz in quizzes) {
        try {
          final questions = await appDb.getQuestionsByQuizOnce(quiz.id);
          questionCounts[quiz.id] = questions.length;
          debugPrint('Quiz ${quiz.id} has ${questions.length} questions');
        } catch (e) {
          debugPrint('Error loading questions for quiz ${quiz.id}: $e');
          questionCounts[quiz.id] = 0;
        }
      }
      
      debugPrint('Loaded question counts for ${quizzes.length} quizzes');
      return questionCounts;
    } catch (e, stackTrace) {
      debugPrint('Error loading question counts: $e');
      debugPrint('Stack trace: $stackTrace');
      return {};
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
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  Future<bool> _confirmDeleteQuiz(BuildContext context) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Quiz Pack'),
        content: const Text(
          'Delete this Quiz Pack and all questions inside? This cannot be undone.',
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

  Future<void> _showMoveDialog(BuildContext context, int quizId) async {
    final sections = await appDb.getSections().first;
    final currentSectionId = widget.sectionId;
    
    final targetSectionId = await showDialog<int>(
      context: context,
      builder: (context) => SafeArea(
        child: AlertDialog(
          title: const Text('Move Quiz Pack'),
          content: SizedBox(
            width: double.maxFinite,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(context).size.height * 0.5,
              ),
              child: Scrollbar(
                thumbVisibility: true,
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: sections.where((section) => section.id != currentSectionId).length,
                  itemBuilder: (context, index) {
                    final filteredSections = sections.where((section) => section.id != currentSectionId).toList();
                    final section = filteredSections[index];
                    return ListTile(
                      title: Text(section.title),
                      onTap: () => Navigator.of(context).pop(section.id),
                    );
                  },
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancel'),
            ),
          ],
        ),
      ),
    );

    if (targetSectionId != null) {
      try {
        await appDb.moveQuizToSection(quizId, targetSectionId);
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Quiz Pack moved')),
        );
      } catch (e) {
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final overlayStyle =
        isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark;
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
              title: Text(widget.sectionTitle),
            ),
            body: StreamBuilder<List<Quizze>>(
              stream: _quizzesStream,
              builder: (context, quizSnapshot) {
                return FutureBuilder<Map<int, int>>(
                  future: _questionCountsFuture,
                  builder: (context, countSnapshot) {
                    final quizzes = quizSnapshot.data ?? [];
                    final questionCounts = countSnapshot.data ?? {};
                    
                    // Show loading state
                    if (quizSnapshot.connectionState == ConnectionState.waiting ||
                        countSnapshot.connectionState == ConnectionState.waiting) {
                      return Padding(
                        padding: EdgeInsets.only(
                          top: MediaQuery.of(context).padding.top + kToolbarHeight,
                        ),
                        child: const Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              CircularProgressIndicator(),
                              SizedBox(height: 16),
                              Text('Loading quiz packs...'),
                            ],
                          ),
                        ),
                      );
                    }
                    
                    // Show error state
                    if (quizSnapshot.hasError || countSnapshot.hasError) {
                      return Padding(
                        padding: EdgeInsets.only(
                          top: MediaQuery.of(context).padding.top + kToolbarHeight,
                        ),
                        child: Center(
                          child: Padding(
                            padding: const EdgeInsets.all(32),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.error_outline,
                                  size: 64,
                                  color: Theme.of(context).colorScheme.error,
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  'Failed to load quiz packs',
                                  style: Theme.of(context).textTheme.headlineSmall,
                                  textAlign: TextAlign.center,
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  '${quizSnapshot.error ?? countSnapshot.error}',
                                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                    color: Theme.of(context).colorScheme.error,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                                const SizedBox(height: 24),
                                ElevatedButton(
                                  onPressed: () {
                                    Navigator.of(context).pop();
                                  },
                                  child: const Text('Go Back'),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }
                    
                    return Padding(
                      padding: EdgeInsets.only(
                        top: MediaQuery.of(context).padding.top + kToolbarHeight,
                      ),
                      child: ListView(
                        padding: const EdgeInsets.all(16),
                        children: [
                          if (quizzes.isEmpty)
                            FolderActionTiles(
                              folderId: widget.sectionId,
                              isEmpty: true,
                            )
                          else ...[
                            FolderActionTiles(
                              folderId: widget.sectionId,
                              isEmpty: false,
                            ),
                            Container(
                              decoration: BoxDecoration(
                                color: isDark
                                    ? const Color(0xFF1A2321)
                                    : Theme.of(context).cardColor,
                                borderRadius: BorderRadius.circular(18),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 4,
                                  horizontal: 7,
                                ),
                                child: Column(
                                  children: quizzes.map((quiz) => _QuizRow(
                                  quiz: quiz,
                                  questionCount: questionCounts[quiz.id] ?? 0,
                                  onTap: () {
                                    Navigator.of(context).push(
                                      MaterialPageRoute(
                                        builder: (_) => QuizPlayScreen(
                                          quizId: quiz.id,
                                        ),
                                      ),
                                    );
                                  },
                                  onRename: () async {
                                    final name = await _promptForName(
                                      context,
                                      title: 'Rename Quiz Pack',
                                      label: 'Quiz Pack name',
                                      initialValue: quiz.title,
                                    );
                                    final trimmed = name?.trim() ?? '';
                                    if (trimmed.isEmpty) return;
                                    try {
                                      await appDb.renameQuiz(quiz.id, trimmed);
                                      if (!context.mounted) return;
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        const SnackBar(content: Text('Quiz Pack renamed')),
                                      );
                                    } catch (e) {
                                      if (!context.mounted) return;
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(content: Text('$e')),
                                      );
                                    }
                                  },
                                  onDelete: () async {
                                    final confirmed = await _confirmDeleteQuiz(context);
                                    if (!confirmed) return;
                                    try {
                                      await appDb.deleteQuizCascade(quiz.id);
                                      if (!context.mounted) return;
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        const SnackBar(content: Text('Quiz Pack deleted')),
                                      );
                                    } catch (e) {
                                      if (!context.mounted) return;
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(content: Text('$e')),
                                      );
                                    }
                                  },
                                  onMove: () async {
                                    await _showMoveDialog(context, quiz.id);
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
                                      final questions = await appDb.getQuestionsByQuizOnce(quiz.id);
                                      final packQuizzes = [
                                        QuizPackQuiz(
                                          title: quiz.title,
                                          questions: questions
                                              .map(
                                                (q) => QuizPackQuestion(
                                                  prompt: q.prompt,
                                                  options: q.options,
                                                  correctIndex: q.correctIndex,
                                                  explanation: q.explanation,
                                                ),
                                              )
                                              .toList(),
                                        ),
                                      ];

                                      final pack = QuizPack(
                                        schemaVersion: 1,
                                        exportedAt: DateTime.now(),
                                        sections: [
                                          QuizPackSection(
                                            title: widget.sectionTitle,
                                            quizzes: packQuizzes,
                                          ),
                                        ],
                                      );

                                      final jsonStr = const JsonEncoder.withIndent('  ').convert(quizPackToJson(pack));
                                      final bytes = Uint8List.fromList(utf8.encode(jsonStr));

                                      final timestamp = DateFormat('yyyy-MM-dd_HH-mm-ss').format(DateTime.now());
                                      final sanitizedTitle = quiz.title.replaceAll(RegExp(r'[^\w\-_\.]'), '_');
                                      final suggestedName = '${sanitizedTitle}_$timestamp.json';

                                      final result = await FilePicker.platform.saveFile(
                                        dialogTitle: 'Save Quiz',
                                        fileName: suggestedName,
                                        type: FileType.custom,
                                        allowedExtensions: ['json'],
                                        bytes: bytes,
                                      );

                                      if (!context.mounted) return;
                                      Navigator.of(context).pop(); // Close loading dialog

                                      if (result == null) {
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          const SnackBar(content: Text('Export cancelled')),
                                        );
                                      } else {
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          SnackBar(content: Text('Quiz exported to $result')),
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
                                )).toList(),
                              ),
                            ),
                          ),
                          ],
                        ],
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _QuizRow extends StatelessWidget {
  final Quizze quiz;
  final int questionCount;
  final VoidCallback onTap;
  final VoidCallback onRename;
  final VoidCallback onDelete;
  final VoidCallback onMove;
  final VoidCallback onExport;

  const _QuizRow({
    required this.quiz,
    required this.questionCount,
    required this.onTap,
    required this.onRename,
    required this.onDelete,
    required this.onMove,
    required this.onExport,
  });

  @override
  Widget build(BuildContext context) {
    print('DEBUG: _QuizRow.build - quizId: ${quiz.id}, bestStreak: ${quiz.bestStreak}');
    
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
      child: Card(
        elevation: 2,
        shadowColor: Theme.of(context).shadowColor.withValues(alpha: 0.1),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
        ),
        color: Theme.of(context).brightness == Brightness.dark
            ? const Color(0xFF1A2321)
            : Theme.of(context).cardColor,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                // Left side: Question count badge
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    color: Theme.of(context).brightness == Brightness.dark
                        ? Colors.grey.withValues(alpha: 0.2)
                        : Colors.grey.withValues(alpha: 0.1),
                  ),
                  child: Text(
                    '$questionCount Qs',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: Theme.of(context).brightness == Brightness.dark
                          ? Colors.grey[300]
                          : Colors.grey[600],
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                
                // Center: Pack title
                Expanded(
                  child: Text(
                    quiz.title,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: Theme.of(context).brightness == Brightness.dark
                          ? Colors.white
                          : Colors.black87,
                    ),
                  ),
                ),
                
                // Right side: Best streak badge
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    color: quiz.bestStreak > 0 
                        ? Colors.amber.withValues(alpha: 0.2)
                        : Colors.grey.withValues(alpha: 0.1),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.local_fire_department,
                        size: 14,
                        color: quiz.bestStreak > 0 
                            ? Colors.amber[700]
                            : Colors.grey[400],
                      ),
                      const SizedBox(width: 4),
                      Text(
                        quiz.bestStreak > 0 ? '${quiz.bestStreak}' : '0',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: quiz.bestStreak > 0 
                              ? Colors.amber[700]
                              : Colors.grey[400],
                        ),
                      ),
                    ],
                  ),
                ),
                
                // Menu button
                PopupMenuButton<String>(
                  icon: Icon(
                    Icons.more_vert,
                    size: 20,
                    color: Theme.of(context).brightness == Brightness.dark
                        ? Colors.grey[400]
                        : Colors.grey[600],
                  ),
                  onSelected: (value) {
                    switch (value) {
                      case 'rename':
                        onRename();
                        break;
                      case 'move':
                        onMove();
                        break;
                      case 'delete':
                        onDelete();
                        break;
                      case 'export':
                        onExport();
                        break;
                    }
                  },
                  itemBuilder: (context) => [
                    const PopupMenuItem<String>(
                      value: 'rename',
                      child: Text('Rename'),
                    ),
                    const PopupMenuItem<String>(
                      value: 'move',
                      child: Text('Move'),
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
        ),
      ),
    );
  }
}

class FolderActionTiles extends StatelessWidget {
  final int folderId;
  final bool isEmpty;

  const FolderActionTiles({
    super.key,
    required this.folderId,
    required this.isEmpty,
  });

  Future<void> _handleImportQuiz(BuildContext context) async {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => QuizImportScreen(
          targetSectionId: folderId,
        ),
      ),
    );
  }

  void _handleCreateManually(BuildContext context) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Create manually: Coming soon!'),
        backgroundColor: Colors.orange,
      ),
    );
  }

  Widget _buildActionCard({
    required BuildContext context,
    required IconData icon,
    required String title,
    required VoidCallback onTap,
    bool isEnabled = true,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    
    return Container(
      height: 72, // Fixed height for consistency
      child: Card(
        elevation: isEnabled ? 6 : 2,
        shadowColor: Theme.of(context).shadowColor.withValues(alpha: 0.2),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        color: isEnabled 
            ? Theme.of(context).colorScheme.primary
            : (isDark ? Colors.grey.withValues(alpha: 0.3) : Colors.grey.withValues(alpha: 0.2)),
        child: InkWell(
          onTap: isEnabled ? onTap : null,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: 24,
                  color: isEnabled
                      ? Theme.of(context).colorScheme.onPrimary
                      : (isDark ? Colors.grey[500] : Colors.grey[400]),
                ),
                const SizedBox(width: 12),
                Flexible(
                  child: Text(
                    title,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: isEnabled
                          ? Theme.of(context).colorScheme.onPrimary
                          : (isDark ? Colors.grey[500] : Colors.grey[400]),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Side-by-side layout for both empty and non-empty states
    return LayoutBuilder(
      builder: (context, constraints) {
        final useRow = constraints.maxWidth >= 600;
        
        if (useRow) {
          // Side by side for larger screens
          return Padding(
            padding: isEmpty 
                ? const EdgeInsets.all(16)
                : const EdgeInsets.only(bottom: 16),
            child: Row(
              children: [
                Expanded(
                  child: _buildActionCard(
                    context: context,
                    icon: Icons.file_upload_outlined,
                    title: 'Import Questions',
                    onTap: () => _handleImportQuiz(context),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: _buildActionCard(
                    context: context,
                    icon: Icons.add_circle_outline,
                    title: 'Create Manually',
                    onTap: () => _handleCreateManually(context),
                    isEnabled: false,
                  ),
                ),
              ],
            ),
          );
        } else {
          // Wrap for smaller screens
          return Padding(
            padding: isEmpty 
                ? const EdgeInsets.all(16)
                : const EdgeInsets.only(bottom: 16),
            child: Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                SizedBox(
                  width: (constraints.maxWidth - 12) / 2, // Equal width
                  child: _buildActionCard(
                    context: context,
                    icon: Icons.file_upload_outlined,
                    title: 'Import Questions',
                    onTap: () => _handleImportQuiz(context),
                  ),
                ),
                SizedBox(
                  width: (constraints.maxWidth - 12) / 2, // Equal width
                  child: _buildActionCard(
                    context: context,
                    icon: Icons.add_circle_outline,
                    title: 'Create Manually',
                    onTap: () => _handleCreateManually(context),
                    isEnabled: false,
                  ),
                ),
              ],
            ),
          );
        }
      },
    );
  }
}
