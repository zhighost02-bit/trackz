import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'quiz_models.dart';
import 'quiz_results_screen.dart';

import '../data/app_db.dart';

class QuizPlayScreen extends StatefulWidget {
  final int quizId;
  final List<QuizQuestion>? overrideQuestions;

  const QuizPlayScreen({
    super.key,
    required this.quizId,
    this.overrideQuestions,
  });

  @override
  State<QuizPlayScreen> createState() => _QuizPlayScreenState();
}

class _QuizPlayScreenState extends State<QuizPlayScreen>
    with TickerProviderStateMixin {
  int _index = 0;
  int? _selectedIndex;
  List<QuizQuestion> _questions = [];
  List<int?> _selectedIndexes = [];
  late final DateTime _startedAt;

  @override
  void initState() {
    super.initState();
    _startedAt = DateTime.now();
    final override = widget.overrideQuestions;
    if (override != null) {
      _questions = override;
      _selectedIndexes = List<int?>.filled(_questions.length, null);
      return;
    }

    appDb.getQuestionsByQuiz(widget.quizId).first.then((q) {
      if (!mounted) return;
      setState(() {
        _questions = q;
        _selectedIndexes = List<int?>.filled(_questions.length, null);
      });
    });
  }

  QuizQuestion get _q => _questions[_index];

  bool get _answered => _selectedIndex != null;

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

    if (_questions.isEmpty) {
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
              body: const Center(
                child: CircularProgressIndicator(),
              ),
            ),
          ],
        ),
      );
    }

    final progressText = '${_index + 1} / ${_questions.length}';
    const title = 'Quiz';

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
            body: Padding(
              padding: EdgeInsets.only(
                top: MediaQuery.of(context).padding.top + kToolbarHeight,
              ),
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          title,
                          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                        ),
                      ),
                      Text(
                        progressText,
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                              color: (isDark ? Colors.white : Colors.black)
                                  .withValues(alpha: 0.7),
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _QuestionCard(
                    question: _q.prompt,
                    isDark: isDark,
                  ),
                  const SizedBox(height: 12),
                  for (int i = 0; i < 4; i++) ...[
                    _OptionCard(
                      label: String.fromCharCode('A'.codeUnitAt(0) + i),
                      text: _q.options[i],
                      isDark: isDark,
                      state: _optionState(i),
                      onTap: () => _onSelect(i),
                    ),
                    if (i != 3) const SizedBox(height: 10),
                  ],
                  const SizedBox(height: 10),
                  AnimatedSize(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOut,
                    child: _answered
                        ? _ExplanationCard(
                            explanation: _q.explanation,
                            isDark: isDark,
                            correct: _selectedIndex == _q.correctIndex,
                          )
                        : const SizedBox.shrink(),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _index == 0 ? null : _prev,
                          icon: const Icon(Icons.chevron_left),
                          label: const Text('Prev'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: _answered ? _next : null,
                          icon: const Icon(Icons.chevron_right),
                          label: Text(
                            _index == _questions.length - 1
                                ? 'Finish'
                                : 'Next',
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  _OptionVisualState _optionState(int i) {
    if (!_answered) return _OptionVisualState.idle;

    if (i == _q.correctIndex) {
      return _OptionVisualState.correct;
    }

    if (i == _selectedIndex && _selectedIndex != _q.correctIndex) {
      return _OptionVisualState.wrong;
    }

    return _OptionVisualState.disabled;
  }

  void _onSelect(int i) {
    if (_answered) return;
    setState(() {
      _selectedIndex = i;
      if (_selectedIndexes.isNotEmpty && _index < _selectedIndexes.length) {
        _selectedIndexes[_index] = i;
      }
    });
  }

  void _prev() {
    if (_index == 0) return;
    setState(() {
      _index--;
      _selectedIndex = null;
    });
  }

  void _next() {
    if (!_answered) return;

    if (_index >= _questions.length - 1) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => QuizResultsScreen(
            quizId: widget.quizId,
            allQuestions: _questions,
            selectedIndexes: _selectedIndexes,
            startedAt: _startedAt,
          ),
        ),
      );
      return;
    }

    setState(() {
      _index++;
      _selectedIndex = null;
    });
  }
}

enum _OptionVisualState {
  idle,
  correct,
  wrong,
  disabled,
}

class _QuestionCard extends StatelessWidget {
  final String question;
  final bool isDark;

  const _QuestionCard({
    required this.question,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1A2321) : Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(18),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      child: Text(
        question,
        style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
      ),
    );
  }
}

class _OptionCard extends StatelessWidget {
  final String label;
  final String text;
  final bool isDark;
  final _OptionVisualState state;
  final VoidCallback onTap;

  const _OptionCard({
    required this.label,
    required this.text,
    required this.isDark,
    required this.state,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final baseBg = isDark ? const Color(0xFF1A2321) : Theme.of(context).cardColor;

    final correctBg = Theme.of(context).colorScheme.primary.withValues(alpha: 0.25);
    final correctBorder = Theme.of(context).colorScheme.primary.withValues(alpha: 0.7);

    final wrongBg = const Color(0xFFB00020).withValues(alpha: 0.18);
    final wrongBorder = const Color(0xFFB00020).withValues(alpha: 0.65);

    Color bg;
    Color border;
    Color textColor;

    switch (state) {
      case _OptionVisualState.correct:
        bg = correctBg;
        border = correctBorder;
        textColor = isDark ? Colors.white : Colors.black;
        break;
      case _OptionVisualState.wrong:
        bg = wrongBg;
        border = wrongBorder;
        textColor = isDark ? Colors.white : Colors.black;
        break;
      case _OptionVisualState.disabled:
        bg = baseBg;
        border = (isDark ? Colors.white : Colors.black).withValues(alpha: 0.06);
        textColor = (isDark ? Colors.white : Colors.black).withValues(alpha: 0.55);
        break;
      case _OptionVisualState.idle:
        bg = baseBg;
        border = (isDark ? Colors.white : Colors.black).withValues(alpha: 0.08);
        textColor = isDark ? Colors.white : Colors.black;
        break;
    }

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: state == _OptionVisualState.idle ? onTap : null,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOut,
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: border, width: 1),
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
                  label,
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: textColor,
                      ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  text,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: textColor,
                      ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ExplanationCard extends StatelessWidget {
  final String explanation;
  final bool isDark;
  final bool correct;

  const _ExplanationCard({
    required this.explanation,
    required this.isDark,
    required this.correct,
  });

  @override
  Widget build(BuildContext context) {
    final accent = correct
        ? Theme.of(context).colorScheme.primary
        : const Color(0xFFB00020);

    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1A2321) : Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: accent.withValues(alpha: 0.35), width: 1),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                correct ? Icons.check_circle_outline : Icons.error_outline,
                size: 18,
                color: accent.withValues(alpha: 0.9),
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
            explanation,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: (isDark ? Colors.white : Colors.black)
                      .withValues(alpha: 0.75),
                  height: 1.25,
                ),
          ),
        ],
      ),
    );
  }
}
