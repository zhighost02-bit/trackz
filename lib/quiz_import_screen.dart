import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'quiz_import_parser.dart';
import 'quiz_import_preview_screen.dart';

class QuizImportScreen extends StatefulWidget {
  final int? targetQuizId;
  final int? targetSectionId;

  const QuizImportScreen({
    super.key,
    this.targetQuizId,
    this.targetSectionId,
  });

  @override
  State<QuizImportScreen> createState() => _QuizImportScreenState();
}

class _QuizImportScreenState extends State<QuizImportScreen> {
  final TextEditingController _controller = TextEditingController();

  static const String _promptTemplate = '''
Questions start with #number

Q:

A) B) C) D)

ANS:

EXP:
No extra text.
''';

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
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
              title: const Text('Import Quiz'),
            ),
            body: Padding(
              padding: EdgeInsets.only(
                top: MediaQuery.of(context).padding.top + kToolbarHeight,
              ),
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  // Guide card
                  Container(
                    decoration: BoxDecoration(
                      color: isDark
                          ? const Color(0xFF1A2321)
                          : Theme.of(context).cardColor,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    child: Text(
                      'Copy prompt template → paste into AI → paste output here.',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  // Copy button
                  FilledButton.icon(
                    onPressed: () async {
                      await Clipboard.setData(ClipboardData(text: _promptTemplate));
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Prompt template copied to clipboard')),
                        );
                      }
                    },
                    icon: const Icon(Icons.copy),
                    label: const Text('Copy Prompt Template'),
                  ),
                  const SizedBox(height: 12),
                  // Input card
                  Container(
                    decoration: BoxDecoration(
                      color: isDark
                          ? const Color(0xFF1A2321)
                          : Theme.of(context).cardColor,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    child: TextField(
                      controller: _controller,
                      maxLines: null,
                      minLines: 10,
                      decoration: InputDecoration(
                        hintText: 'Paste AI output here...',
                        border: InputBorder.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  // Validate button
                  FilledButton(
                    onPressed: () {
                      if (_controller.text.trim().isEmpty) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Paste content first')),
                        );
                      } else {
                        final result = parseQuizText(_controller.text);
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => QuizImportPreviewScreen(
                              parseResult: result,
                              targetQuizId: widget.targetQuizId,
                              targetSectionId: widget.targetSectionId,
                            ),
                          ),
                        );
                      }
                    },
                    child: const Text('Validate & Preview'),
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
