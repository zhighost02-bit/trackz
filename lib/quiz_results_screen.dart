import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'quiz_models.dart';
import 'quiz_play_screen.dart';

import '../data/app_db.dart';
import 'achievements_store.dart';

class QuizResultsScreen extends StatelessWidget {
  final int quizId;
  final List<QuizQuestion> allQuestions;
  final List<int?> selectedIndexes;
  final DateTime startedAt;
  final int bestStreak;

  const QuizResultsScreen({
    super.key,
    required this.quizId,
    required this.allQuestions,
    required this.selectedIndexes,
    required this.startedAt,
    this.bestStreak = 0,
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
    final wrongQuestions = <Map<String, dynamic>>[];
    final wrongOnly = <QuizQuestion>[];

    for (var i = 0; i < allQuestions.length; i++) {
      final selected = selectedIndexes.length > i ? selectedIndexes[i] : null;
      final isCorrect = selected != null && selected == allQuestions[i].correctIndex;
      if (isCorrect) {
        correct++;
      } else {
        wrongOnly.add(allQuestions[i]);
        if (selected != null) {
          wrongQuestions.add({
            'question': allQuestions[i],
            'selectedIndex': selected,
            'questionIndex': i,
          });
        }
      }
    }

    final percent = total == 0 ? 0 : ((correct / total) * 100).round();
    final endedAt = DateTime.now();
    final totalDuration = endedAt.difference(startedAt);
    final avgTimePerQuestion = total > 0 ? totalDuration.inSeconds / total : 0;

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        await appDb.insertQuizAttempt(
          quizId: quizId,
          startedAt: startedAt,
          endedAt: endedAt,
          correctCount: correct,
          totalCount: total,
        );
        
        // Track achievements for questions answered
        await AchievementsStore.instance.addQuestionsAnswered(appDb, total);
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
                  // Score and Time Stats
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
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Score
                        _buildAccuracyPill(context, correct, total, percent),
                        const SizedBox(height: 4),
                        Text(
                          '$percent%',
                          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                        ),
                        const SizedBox(height: 16),
                        
                        // Time Stats
                        Row(
                          children: [
                            Expanded(
                              child: _buildStatItem(
                                context,
                                'Total Time',
                                '${totalDuration.inMinutes.toString().padLeft(2, '0')}:${(totalDuration.inSeconds % 60).toString().padLeft(2, '0')}',
                                Icons.access_time,
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: _buildStatItem(
                                context,
                                'Avg per Question',
                                '${avgTimePerQuestion.round()}s',
                                Icons.timer,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        
                        // Best Streak (all-time for this pack)
                        FutureBuilder<int>(
                          future: _getPackBestStreak(),
                          builder: (context, snapshot) {
                            final bestStreak = snapshot.data ?? 0;
                            return _buildStatItem(
                              context,
                              'Best Streak',
                              '$bestStreak correct',
                              Icons.local_fire_department,
                              color: Colors.orange,
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                  
                  // Wrong Questions Review
                  if (wrongQuestions.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    Text(
                      'Review Mistakes',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      decoration: BoxDecoration(
                        color: isDark
                            ? const Color(0xFF1A2321)
                            : Theme.of(context).cardColor,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: Theme.of(context)
                              .colorScheme
                              .error
                              .withValues(alpha: 0.3),
                          width: 1,
                        ),
                      ),
                      child: Column(
                        children: [
                          for (int index = 0; index < wrongQuestions.length; index++) ...[
                            if (index > 0)
                              Divider(
                                height: 1,
                                color: Theme.of(context).dividerColor,
                              ),
                            _buildWrongQuestionTile(
                              context,
                              wrongQuestions[index],
                              index,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                  
                  // Action Buttons
                  const SizedBox(height: 20),
                  FilledButton.icon(
                    onPressed: () {
                      Navigator.of(context).pushReplacement(
                        MaterialPageRoute(
                          builder: (_) => QuizPlayScreen(quizId: quizId),
                        ),
                      );
                    },
                    icon: const Icon(Icons.refresh),
                    label: const Text('Retry Quiz'),
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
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
                    label: const Text('Retry Wrong Questions'),
                    style: FilledButton.styleFrom(
                      backgroundColor: wrongOnly.isEmpty 
                          ? Theme.of(context).disabledColor
                          : Theme.of(context).colorScheme.secondary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: () {
                      Navigator.of(context).pop();
                    },
                    icon: const Icon(Icons.arrow_back),
                    label: const Text('Back to Quiz Packs'),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.info_outline,
                          size: 16,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Note: Adding new questions to a pack resets its streak.',
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: Theme.of(context).colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20), // Extra padding at bottom
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<int> _getPackBestStreak() async {
    final quiz = await (appDb.select(appDb.quizzes)..where((q) => q.id.equals(quizId))).getSingle();
    return quiz.bestStreak;
  }

  Widget _buildAccuracyPill(BuildContext context, int correct, int total, int percent) {
    final accuracy = total == 0 ? 0.0 : correct / total;
    final colorScheme = Theme.of(context).colorScheme;
    
    Color bgColor;
    Color fgColor;
    
    if (accuracy < 0.50) {
      // Red for poor performance
      bgColor = colorScheme.errorContainer;
      fgColor = colorScheme.onErrorContainer;
    } else if (accuracy <= 0.85) {
      // Yellow/amber for moderate performance
      bgColor = Colors.amber.shade100.withValues(alpha: 0.8);
      fgColor = Colors.amber.shade900;
    } else {
      // Green for excellent performance
      bgColor = Colors.green.shade100.withValues(alpha: 0.8);
      fgColor = Colors.green.shade900;
    }
    
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        '$correct / $total correct',
        style: Theme.of(context).textTheme.titleLarge?.copyWith(
          fontWeight: FontWeight.w800,
          color: fgColor,
        ),
      ),
    );
  }

  Widget _buildWrongQuestionTile(
    BuildContext context,
    Map<String, dynamic> wrongData,
    int index,
  ) {
    final question = wrongData['question'] as QuizQuestion;
    final selectedIndex = wrongData['selectedIndex'] as int;
    final questionIndex = wrongData['questionIndex'] as int;
    
    return Theme(
      data: Theme.of(context).copyWith(
        dividerColor: Colors.transparent,
      ),
      child: ExpansionTile(
        title: Text(
          'Question ${questionIndex + 1}',
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        subtitle: Text(
          'Tap to see correct answer',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: Theme.of(context).colorScheme.error,
          ),
        ),
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Question
                Text(
                  question.prompt,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 12),
                
                // User's wrong answer
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.errorContainer,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.close,
                        color: Theme.of(context).colorScheme.error,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Your answer: ${question.options[selectedIndex]}',
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.onErrorContainer,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                
                // Correct answer
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.check,
                        color: Theme.of(context).colorScheme.primary,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Correct answer: ${question.options[question.correctIndex]}',
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.onPrimaryContainer,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                
                // Explanation if available
                if (question.explanation.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.lightbulb_outline,
                              size: 16,
                              color: Theme.of(context).colorScheme.onSurfaceVariant,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              'Explanation:',
                              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                fontWeight: FontWeight.w600,
                                color: Theme.of(context).colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          question.explanation,
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatItem(
    BuildContext context,
    String label,
    String value,
    IconData icon, {
    Color? color,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: (color ?? Theme.of(context).colorScheme.primary).withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                icon,
                size: 16,
                color: color ?? Theme.of(context).colorScheme.primary,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: color ?? Theme.of(context).colorScheme.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
              color: color ?? Theme.of(context).colorScheme.primary,
            ),
          ),
        ],
      ),
    );
  }
}
