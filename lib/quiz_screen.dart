import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'quiz_import_screen.dart';
import 'quiz_section_screen.dart';

import '../data/app_db.dart';

class QuizScreen extends StatelessWidget {
  const QuizScreen({super.key});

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
              label: const Text('Import Quiz'),
            ),
            body: StreamBuilder<List<QuizSectionWithCount>>(
              stream: appDb.getSectionsWithQuizCount(),
              builder: (context, snapshot) {
                final sections = snapshot.data ?? [];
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
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 7),
                          child: Column(
                            children: sections.map((section) => _SectionRow(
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

class _SectionRow extends StatelessWidget {
  final QuizSectionWithCount section;
  final VoidCallback onTap;

  const _SectionRow({
    required this.section,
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
                    Text(section.title, style: titleStyle),
                    const SizedBox(height: 2),
                    Text('${section.quizCount} quizzes', style: subtitleStyle),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right,
                color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.6),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
