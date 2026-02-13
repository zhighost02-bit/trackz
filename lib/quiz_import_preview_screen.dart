import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'quiz_import_parser.dart' as parser;

import '../data/app_db.dart';

class QuizImportPreviewScreen extends StatelessWidget {
  final parser.ParseResult parseResult;

  const QuizImportPreviewScreen({
    super.key,
    required this.parseResult,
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
                      debugPrint('SAVE: pressed');
                      try {
                        debugPrint('SAVE: fetching sections...');
                        final sections = await appDb
                            .getSections()
                            .first
                            .timeout(const Duration(seconds: 2));
                        debugPrint('SAVE: sections loaded: ${sections.length}');
                      } catch (e, st) {
                        debugPrint('SAVE ERROR: $e');
                        debugPrint('$st');
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Save failed: $e')),
                        );
                        return;
                      }
                    },
                    icon: const Icon(Icons.save),
                    label: const Text('Save Quiz'),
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
  final String quizTitle;

  const _SaveQuizDialogResult({
    required this.sectionId,
    required this.quizTitle,
  });
}

class _SaveQuizDialog extends StatefulWidget {
  final List<QuizSection> sections;

  const _SaveQuizDialog({
    required this.sections,
  });

  @override
  State<_SaveQuizDialog> createState() => _SaveQuizDialogState();
}

class _SaveQuizDialogState extends State<_SaveQuizDialog> {
  int? _sectionId;
  final _titleController = TextEditingController(text: 'Imported Quiz');

  @override
  void initState() {
    super.initState();
    _sectionId = widget.sections.first.id;
  }

  @override
  void dispose() {
    _titleController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Save Quiz'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          DropdownButtonFormField<int>(
            value: _sectionId,
            decoration: const InputDecoration(labelText: 'Section'),
            items: widget.sections
                .map(
                  (s) => DropdownMenuItem<int>(
                    value: s.id,
                    child: Text(s.title),
                  ),
                )
                .toList(),
            onChanged: (value) => setState(() => _sectionId = value),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _titleController,
            decoration: const InputDecoration(labelText: 'Quiz title'),
          ),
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
            final title = _titleController.text.trim();
            if (sectionId == null || title.isEmpty) return;
            Navigator.of(context).pop(
              _SaveQuizDialogResult(sectionId: sectionId, quizTitle: title),
            );
          },
          child: const Text('Save'),
        ),
      ],
    );
  }
}
