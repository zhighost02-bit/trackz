import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/app_db.dart';

import 'quiz_play_screen.dart';

class QuizSectionScreen extends StatelessWidget {
  final int sectionId;
  final String sectionTitle;

  const QuizSectionScreen({
    super.key,
    required this.sectionId,
    required this.sectionTitle,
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
              title: Text(sectionTitle),
            ),
            body: StreamBuilder<List<Quizze>>(
              stream: appDb.getQuizzesBySection(sectionId),
              builder: (context, snapshot) {
                final quizzes = snapshot.data ?? [];
                return Padding(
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
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            vertical: 4,
                            horizontal: 7,
                          ),
                          child: Column(
                            children: quizzes.map((quiz) => _QuizRow(
                              quiz: quiz,
                              onTap: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => QuizPlayScreen(
                                      quizId: quiz.id,
                                    ),
                                  ),
                                );
                              },
                            )).toList(),
                          ),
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

class _QuizRow extends StatelessWidget {
  final Quizze quiz;
  final VoidCallback onTap;

  const _QuizRow({
    required this.quiz,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final titleStyle = Theme.of(context).textTheme.titleMedium?.copyWith(
          fontWeight: FontWeight.w700,
        );
    final subtitleStyle = Theme.of(context).textTheme.bodySmall?.copyWith(
          color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.65),
        );

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(quiz.title, style: titleStyle),
                    const SizedBox(height: 2),
                    const SizedBox.shrink(),
                  ],
                ),
              ),
              Icon(
                Icons.play_arrow_rounded,
                color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.6),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
