import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'achievements_store.dart';
import 'data/app_db.dart';
import 'quiz_import_parser.dart' as parser;

enum _SaveMode { newQuiz, existingQuiz }

class QuizImportPreviewScreen extends StatelessWidget {
  final parser.ParseResult parseResult;
  final int? targetQuizId;
  final int? targetSectionId;

  const QuizImportPreviewScreen({
    super.key,
    required this.parseResult,
    this.targetQuizId,
    this.targetSectionId,
  });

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
              title: const Text('Import Quiz Preview'),
            ),
            body: Padding(
              padding: EdgeInsets.only(
                top: MediaQuery.of(context).padding.top + kToolbarHeight,
              ),
              child: parseResult.errors.isNotEmpty
                  ? ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: parseResult.errors.length,
                      itemBuilder: (context, index) {
                        final error = parseResult.errors[index];
                        return Container(
                          decoration: BoxDecoration(
                            color: isDark ? const Color(0xFF1A2321) : Theme.of(context).cardColor,
                            borderRadius: BorderRadius.circular(18),
                          ),
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          margin: const EdgeInsets.only(bottom: 8),
                          child: Row(
                            children: [
                              const Icon(Icons.error, color: Colors.red),
                              const SizedBox(width: 8),
                              Expanded(child: Text(error, style: const TextStyle(color: Colors.red))),
                            ],
                          ),
                        );
                      },
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: parseResult.questions.length,
                      itemBuilder: (context, index) {
                        final question = parseResult.questions[index];
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              decoration: BoxDecoration(
                                color: isDark ? const Color(0xFF1A2321) : Theme.of(context).cardColor,
                                borderRadius: BorderRadius.circular(18),
                              ),
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                              child: Text(
                                question.prompt,
                                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            for (int i = 0; i < 4; i++) ...[
                              Container(
                                decoration: BoxDecoration(
                                  color: i == question.correctIndex
                                      ? Theme.of(context).colorScheme.primary.withValues(alpha: 0.25)
                                      : isDark ? const Color(0xFF1A2321) : Theme.of(context).cardColor,
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: i == question.correctIndex
                                        ? Theme.of(context).colorScheme.primary.withValues(alpha: 0.7)
                                        : (isDark ? Colors.white : Colors.black).withValues(alpha: 0.08),
                                    width: 1,
                                  ),
                                ),
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Container(
                                      width: 26,
                                      height: 26,
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.08),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        String.fromCharCode('A'.codeUnitAt(0) + i),
                                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                                          fontWeight: FontWeight.w800,
                                          color: isDark ? Colors.white : Colors.black,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        question.options[i],
                                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                                          fontWeight: FontWeight.w600,
                                          color: isDark ? Colors.white : Colors.black,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (i < 3) const SizedBox(height: 8),
                            ],
                            const SizedBox(height: 12),
                            Container(
                              decoration: BoxDecoration(
                                color: isDark ? const Color(0xFF1A2321) : Theme.of(context).cardColor,
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.35), width: 1),
                              ),
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Icon(
                                        Icons.check_circle_outline,
                                        size: 18,
                                        color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.9),
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        'Explanation',
                                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    question.explanation,
                                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                      color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.75),
                                      height: 1.25,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (index < parseResult.questions.length - 1) const SizedBox(height: 16),
                          ],
                        );
                      },
                    ),
            ),
            floatingActionButton: parseResult.errors.isEmpty
                ? FloatingActionButton.extended(
                    onPressed: () async {
                      try {
                        final existingQuizId = targetQuizId;
                        if (existingQuizId != null) {
                          if (!context.mounted) return;
                          showDialog<void>(
                            context: context,
                            barrierDismissible: false,
                            builder: (context) => const Center(
                              child: CircularProgressIndicator(),
                            ),
                          );

                          await appDb.insertQuestions(existingQuizId, parseResult.questions);

                          if (!context.mounted) return;
                          Navigator.of(context).pop();
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Questions added')),
                          );
                          Navigator.of(context).pop();
                          Navigator.of(context).pop();
                          return;
                        }

                        var sections = await appDb.getSections().first;
                        if (sections.isEmpty) {
                          await appDb.createSection('General');
                          sections = await appDb.getSections().first;
                        }

                        if (!context.mounted) return;

                        final result = await showDialog<_SaveQuizDialogResult>(
                          context: context,
                          builder: (context) => _SaveQuizDialog(
                            sections: sections,
                            targetSectionId: targetSectionId,
                          ),
                        );

                        if (result == null) return;

                        if (!context.mounted) return;
                        showDialog<void>(
                          context: context,
                          barrierDismissible: false,
                          builder: (context) => const Center(
                            child: CircularProgressIndicator(),
                          ),
                        );

                        await appDb.transaction(() async {
                          final quizId = result.quizId ?? await appDb.createQuiz(result.sectionId, result.quizTitle!);
                          await appDb.insertQuestions(quizId, parseResult.questions);
                        });

                        await AchievementsStore.instance.addQuestionsAdded(appDb, parseResult.questions.length);

                        if (!context.mounted) return;
                        Navigator.of(context).pop();
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(result.quizId != null 
                                ? 'Questions added to existing Quiz Pack' 
                                : 'Quiz Pack saved'),
                          ),
                        );
                        Navigator.of(context).pop();
                        Navigator.of(context).pop();
                      } catch (e) {
                        if (!context.mounted) return;
                        Navigator.of(context, rootNavigator: true).pop();
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('$e')),
                        );
                      }
                    },
                    icon: const Icon(Icons.save),
                    label: const Text('Save Question(s)'),
                  )
                : null,
          ),
        ],
      ),
    );
  }
}

class _SaveQuizDialogResult {
  final int sectionId;
  final String? quizTitle; // For new quizzes
  final int? quizId; // For existing quizzes

  const _SaveQuizDialogResult({
    required this.sectionId,
    this.quizTitle,
    this.quizId,
  });
}

class _SaveQuizDialog extends StatefulWidget {
  final List<QuizSection> sections;
  final int? targetSectionId;

  const _SaveQuizDialog({
    required this.sections,
    this.targetSectionId,
  });

  @override
  State<_SaveQuizDialog> createState() => _SaveQuizDialogState();
}

class _SaveQuizDialogState extends State<_SaveQuizDialog> {
  static const int _createNewSectionId = -1;

  int? _sectionId;
  final _titleController = TextEditingController(text: 'Imported Quiz');
  _SaveMode _saveMode = _SaveMode.newQuiz;
  List<Quizze> _existingQuizzes = [];
  int? _selectedQuizId;
  bool _isLoadingQuizzes = false;

  @override
  void initState() {
    super.initState();
    if (widget.targetSectionId != null) {
      _sectionId = widget.targetSectionId;
    } else {
      _sectionId = widget.sections.isNotEmpty ? widget.sections.first.id : _createNewSectionId;
    }
    _loadExistingQuizzes();
  }

  Future<void> _loadExistingQuizzes() async {
    if (_sectionId == null || _sectionId == _createNewSectionId) {
      setState(() {
        _existingQuizzes = [];
        _selectedQuizId = null;
      });
      return;
    }

    setState(() => _isLoadingQuizzes = true);
    try {
      final appDb = AppDb();
      final quizzes = await appDb.getQuizzesBySectionOnce(_sectionId!);
      setState(() {
        _existingQuizzes = quizzes;
        _selectedQuizId = quizzes.isNotEmpty ? quizzes.first.id : null;
        _isLoadingQuizzes = false;
      });
    } catch (e) {
      setState(() {
        _existingQuizzes = [];
        _selectedQuizId = null;
        _isLoadingQuizzes = false;
      });
    }
  }

  Future<void> _createNewSection() async {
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
    if (trimmed.isEmpty) {
      setState(() => _sectionId = _createNewSectionId);
      return;
    }

    try {
      final id = await appDb.createSection(trimmed);
      if (!mounted) return;
      final updated = await appDb.getSections().first;
      if (!mounted) return;

      setState(() {
        widget.sections
          ..clear()
          ..addAll(updated);
        _sectionId = id;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Section created')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$e')),
      );
      setState(() => _sectionId = _createNewSectionId);
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Save Question(s)'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          DropdownButtonFormField<int>(
            value: _sectionId,
            decoration: const InputDecoration(labelText: 'Section'),
            items: [
              ...widget.sections.map(
                (s) => DropdownMenuItem<int>(
                  value: s.id,
                  child: Text(s.title),
                ),
              ),
              const DropdownMenuItem<int>(
                value: _createNewSectionId,
                child: Text('+ Create new section'),
              ),
            ],
            onChanged: (value) async {
              if (value == _createNewSectionId) {
                setState(() => _sectionId = _createNewSectionId);
                await _createNewSection();
                return;
              }
              setState(() => _sectionId = value);
              _loadExistingQuizzes();
            },
          ),
          const SizedBox(height: 16),
          
          // Mode selector
          Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: Theme.of(context).colorScheme.outline.withOpacity(0.3),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() => _saveMode = _SaveMode.newQuiz),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      decoration: BoxDecoration(
                        color: _saveMode == _SaveMode.newQuiz
                            ? Theme.of(context).colorScheme.primaryContainer
                            : Colors.transparent,
                        borderRadius: const BorderRadius.only(
                          topLeft: Radius.circular(7),
                          bottomLeft: Radius.circular(7),
                        ),
                      ),
                      child: Text(
                        'New',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: _saveMode == _SaveMode.newQuiz
                              ? Theme.of(context).colorScheme.onPrimaryContainer
                              : Theme.of(context).colorScheme.onSurface,
                          fontWeight: _saveMode == _SaveMode.newQuiz
                              ? FontWeight.w600
                              : FontWeight.normal,
                        ),
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() => _saveMode = _SaveMode.existingQuiz),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      decoration: BoxDecoration(
                        color: _saveMode == _SaveMode.existingQuiz
                            ? Theme.of(context).colorScheme.primaryContainer
                            : Colors.transparent,
                        borderRadius: const BorderRadius.only(
                          topRight: Radius.circular(7),
                          bottomRight: Radius.circular(7),
                        ),
                      ),
                      child: Text(
                        'Existing',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: _saveMode == _SaveMode.existingQuiz
                              ? Theme.of(context).colorScheme.onPrimaryContainer
                              : Theme.of(context).colorScheme.onSurface,
                          fontWeight: _saveMode == _SaveMode.existingQuiz
                              ? FontWeight.w600
                              : FontWeight.normal,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          
          // Conditional UI based on mode
          if (_saveMode == _SaveMode.newQuiz) ...[
            TextField(
              controller: _titleController,
              decoration: const InputDecoration(labelText: 'Quiz Pack title'),
            ),
          ] else ...[
            if (_isLoadingQuizzes)
              const Center(child: CircularProgressIndicator())
            else if (_existingQuizzes.isEmpty)
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.errorContainer,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.info_outline,
                      color: Theme.of(context).colorScheme.onErrorContainer,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'No existing Quiz Packs in this section',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onErrorContainer,
                        ),
                      ),
                    ),
                  ],
                ),
              )
            else
              DropdownButtonFormField<int>(
                value: _selectedQuizId,
                decoration: const InputDecoration(labelText: 'Select existing Quiz Pack'),
                items: _existingQuizzes.map(
                  (quiz) => DropdownMenuItem<int>(
                    value: quiz.id,
                    child: Text(quiz.title),
                  ),
                ).toList(),
                onChanged: (value) {
                  setState(() => _selectedQuizId = value);
                },
              ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            final sectionId = _sectionId;
            if (sectionId == null || sectionId == _createNewSectionId) return;
            
            if (_saveMode == _SaveMode.newQuiz) {
              final title = _titleController.text.trim();
              if (title.isEmpty) return;
              Navigator.of(context).pop(
                _SaveQuizDialogResult(sectionId: sectionId, quizTitle: title),
              );
            } else {
              if (_selectedQuizId == null) return;
              Navigator.of(context).pop(
                _SaveQuizDialogResult(sectionId: sectionId, quizId: _selectedQuizId),
              );
            }
          },
          child: Text(_saveMode == _SaveMode.newQuiz ? 'Save' : 'Add'),
        ),
      ],
    );
  }
}
