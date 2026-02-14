import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/app_db.dart';
import 'quiz_models.dart';

import 'quiz_import_screen.dart';
import 'quiz_play_screen.dart';

class QuizDetailScreen extends StatefulWidget {
  final int quizId;

  const QuizDetailScreen({
    super.key,
    required this.quizId,
  });

  @override
  State<QuizDetailScreen> createState() => _QuizDetailScreenState();
}

class _QuizDetailStats {
  final int questionsCount;
  final QuizAttempt? lastAttempt;
  final QuizAttempt? bestAttempt;
  final int attemptsCount;

  const _QuizDetailStats({
    required this.questionsCount,
    required this.lastAttempt,
    required this.bestAttempt,
    required this.attemptsCount,
  });
}

class _QuizDetailScreenState extends State<QuizDetailScreen> {
  late final Stream<_QuizDetailStats> _statsStream;

  int? _cachedQuestionsCount;
  QuizAttempt? _cachedLastAttempt;
  QuizAttempt? _cachedBestAttempt;
  int? _cachedAttemptsCount;

  @override
  void initState() {
    super.initState();
    _statsStream = appDb.getQuestionsByQuiz(widget.quizId).map((questions) {
      return questions.length;
    }).asyncMap((questionsCount) async {
      final last = await appDb.watchLastAttemptForQuiz(widget.quizId).first;
      final best = await appDb.watchBestAttemptForQuiz(widget.quizId).first;
      final count = await appDb.watchAttemptCountForQuiz(widget.quizId).first;
      return _QuizDetailStats(
        questionsCount: questionsCount,
        lastAttempt: last,
        bestAttempt: best,
        attemptsCount: count,
      );
    });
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
              title: const Text('Quiz'),
            ),
            body: StreamBuilder<_QuizDetailStats>(
              stream: _statsStream,
              builder: (context, snapshot) {
                if (snapshot.hasData) {
                  final s = snapshot.data!;
                  _cachedQuestionsCount = s.questionsCount;
                  _cachedLastAttempt = s.lastAttempt;
                  _cachedBestAttempt = s.bestAttempt;
                  _cachedAttemptsCount = s.attemptsCount;
                }

                final hasCache = _cachedQuestionsCount != null && _cachedAttemptsCount != null;
                if (snapshot.connectionState == ConnectionState.waiting && !hasCache) {
                  return const Center(child: CircularProgressIndicator());
                }

                final questionsCount = snapshot.data?.questionsCount ?? (_cachedQuestionsCount ?? 0);
                final last = snapshot.data?.lastAttempt ?? _cachedLastAttempt;
                final best = snapshot.data?.bestAttempt ?? _cachedBestAttempt;
                final attempts = snapshot.data?.attemptsCount ?? (_cachedAttemptsCount ?? 0);

                final lastText = last == null
                    ? 'Last score: Never'
                    : (() {
                        final t = last.totalCount;
                        final c = last.correctCount;
                        final p = t == 0 ? 0 : ((c / t) * 100).round();
                        return 'Last score: $c/$t ($p%)';
                      })();

                final bestText = best == null
                    ? 'Best score: —'
                    : (() {
                        final t = best.totalCount;
                        final c = best.correctCount;
                        final p = t == 0 ? 0 : ((c / t) * 100).round();
                        return 'Best score: $c/$t ($p%)';
                      })();

                final attemptsText = 'Attempts: $attempts';

                return Padding(
                  padding: EdgeInsets.only(
                    top: MediaQuery.of(context).padding.top + kToolbarHeight,
                  ),
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      Container(
                        decoration: BoxDecoration(
                          color: isDark ? const Color(0xFF1A2321) : Theme.of(context).cardColor,
                          borderRadius: BorderRadius.circular(18),
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 14,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              lastText,
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              bestText,
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              attemptsText,
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                            const SizedBox(height: 12),
                            if (questionsCount == 0) ...[
                              Text(
                                'This quiz is empty.',
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                              const SizedBox(height: 12),
                              FilledButton.icon(
                                onPressed: () {
                                  Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) => QuizImportScreen(
                                        targetQuizId: widget.quizId,
                                      ),
                                    ),
                                  );
                                },
                                icon: const Icon(Icons.file_upload_outlined),
                                label: const Text('Import Quiz'),
                              ),
                              const SizedBox(height: 10),
                              OutlinedButton.icon(
                                onPressed: () {
                                  // Intentionally no-op for now.
                                },
                                icon: const Icon(Icons.edit_outlined),
                                label: const Text('Manually create questions'),
                              ),
                            ] else ...[
                              Text(
                                '$questionsCount questions',
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                              const SizedBox(height: 12),
                              FilledButton.icon(
                                onPressed: () {
                                  Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) => QuizPlayScreen(
                                        quizId: widget.quizId,
                                      ),
                                    ),
                                  );
                                },
                                icon: const Icon(Icons.play_arrow_rounded),
                                label: const Text('Start Quiz'),
                              ),
                            ],
                          ],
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
