import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'quiz_models.dart';
import 'quiz_play_screen.dart';

import '../data/app_db.dart';

class QuizResultsScreen extends StatelessWidget {
  final int quizId;
  final List<QuizQuestion> allQuestions;
  final List<int?> selectedIndexes;
  final DateTime startedAt;

  const QuizResultsScreen({
    super.key,
    required this.quizId,
    required this.allQuestions,
    required this.selectedIndexes,
    required this.startedAt,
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

    final total = allQuestions.length;
    var correct = 0;
    final wrongOnly = <QuizQuestion>[];

    for (var i = 0; i < allQuestions.length; i++) {
      final selected = selectedIndexes.length > i ? selectedIndexes[i] : null;
      final isCorrect = selected != null && selected == allQuestions[i].correctIndex;
      if (isCorrect) {
        correct++;
      } else {
        wrongOnly.add(allQuestions[i]);
      }
    }

    final percent = total == 0 ? 0 : ((correct / total) * 100).round();
    final endedAt = DateTime.now();

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        await appDb.insertQuizAttempt(
          quizId: quizId,
          startedAt: startedAt,
          endedAt: endedAt,
          correctCount: correct,
          totalCount: total,
        );
      } catch (e) {
        // ignore: avoid_print
        print('Failed to insert quiz attempt: $e');
      }
    });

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
              title: const Text('Results'),
            ),
            body: Padding(
              padding: EdgeInsets.only(
                top: MediaQuery.of(context).padding.top + kToolbarHeight,
              ),
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Container(
                    decoration: BoxDecoration(
                      color: isDark
                          ? const Color(0xFF1A2321)
                          : Theme.of(context).cardColor,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: Theme.of(context)
                            .colorScheme
                            .primary
                            .withValues(alpha: 0.22),
                        width: 1,
                      ),
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 14,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          '$correct / $total correct',
                          style:
                              Theme.of(context).textTheme.titleLarge?.copyWith(
                                    fontWeight: FontWeight.w800,
                                  ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '$percent%',
                          style:
                              Theme.of(context).textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                    color:
                                        Theme.of(context).colorScheme.primary,
                                  ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: () {
                      Navigator.of(context).pushReplacement(
                        MaterialPageRoute(
                          builder: (_) => QuizPlayScreen(quizId: quizId),
                        ),
                      );
                    },
                    icon: const Icon(Icons.refresh),
                    label: const Text('Retry quiz'),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: wrongOnly.isEmpty
                        ? null
                        : () {
                            Navigator.of(context).pushReplacement(
                              MaterialPageRoute(
                                builder: (_) => QuizPlayScreen(
                                  quizId: quizId,
                                  overrideQuestions: wrongOnly,
                                ),
                              ),
                            );
                          },
                    icon: const Icon(Icons.rule_folder_outlined),
                    label: const Text('Review wrong answers'),
                  ),
                  const SizedBox(height: 10),
                  TextButton.icon(
                    onPressed: () {
                      Navigator.of(context).pop();
                    },
                    icon: const Icon(Icons.arrow_back),
                    label: const Text('Back to quizzes'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
