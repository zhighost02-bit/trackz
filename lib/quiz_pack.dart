import 'dart:convert';

class QuizPackQuestion {
  final String prompt;
  final List<String> options;
  final int correctIndex;
  final String explanation;

  const QuizPackQuestion({
    required this.prompt,
    required this.options,
    required this.correctIndex,
    required this.explanation,
  });
}

class QuizPackQuiz {
  final String title;
  final List<QuizPackQuestion> questions;

  const QuizPackQuiz({
    required this.title,
    required this.questions,
  });
}

class QuizPackSection {
  final String title;
  final List<QuizPackQuiz> quizzes;

  const QuizPackSection({
    required this.title,
    required this.quizzes,
  });
}

class QuizPack {
  final int schemaVersion;
  final DateTime exportedAt;
  final List<QuizPackSection> sections;

  const QuizPack({
    required this.schemaVersion,
    required this.exportedAt,
    required this.sections,
  });
}

class QuizPackParseResult {
  final QuizPack? pack;
  final List<String> errors;

  const QuizPackParseResult({
    required this.pack,
    required this.errors,
  });
}

QuizPackParseResult parseQuizPackJson(String raw) {
  final errors = <String>[];

  dynamic decoded;
  try {
    decoded = jsonDecode(raw);
  } catch (_) {
    return const QuizPackParseResult(pack: null, errors: ['Invalid JSON']);
  }

  if (decoded is! Map) {
    return const QuizPackParseResult(pack: null, errors: ['Root must be a JSON object']);
  }

  final root = Map<String, dynamic>.from(decoded as Map);

  final schemaVersion = root['schemaVersion'];
  if (schemaVersion is! int) {
    errors.add('schemaVersion must be an int');
  } else if (schemaVersion != 1) {
    errors.add('Unsupported schemaVersion: $schemaVersion');
  }

  final exportedAtRaw = root['exportedAt'];
  DateTime? exportedAt;
  if (exportedAtRaw is! String) {
    errors.add('exportedAt must be an ISO date string');
  } else {
    try {
      exportedAt = DateTime.parse(exportedAtRaw);
    } catch (_) {
      errors.add('exportedAt is not a valid ISO date');
    }
  }

  final sections = <QuizPackSection>[];
  final sectionAny = root['section'];
  if (sectionAny is Map) {
    // Backward compatibility: if "section" is present, treat as single section
    final sectionRaw = Map<String, dynamic>.from(sectionAny as Map);
    final section = _parseSection(sectionRaw, errors, 'section');
    if (section != null) {
      sections.add(section);
    }
  } else {
    final sectionsAny = root['sections'];
    if (sectionsAny is! List) {
      errors.add('sections must be a list');
    } else {
      for (int si = 0; si < sectionsAny.length; si++) {
        final sectionAny = sectionsAny[si];
        if (sectionAny is! Map) {
          errors.add('sections[$si] must be an object');
          continue;
        }

        final sectionRaw = Map<String, dynamic>.from(sectionAny as Map);
        final section = _parseSection(sectionRaw, errors, 'sections[$si]');
        if (section != null) {
          sections.add(section);
        }
      }
    }
  }

  if (errors.isNotEmpty) {
    return QuizPackParseResult(pack: null, errors: errors);
  }

  final pack = QuizPack(
    schemaVersion: schemaVersion as int,
    exportedAt: exportedAt!,
    sections: sections,
  );
  return QuizPackParseResult(pack: pack, errors: const []);
}

QuizPackSection? _parseSection(Map<String, dynamic> sectionRaw, List<String> errors, String path) {
  final sectionTitleRaw = sectionRaw['title'];
  final quizzesRaw = sectionRaw['quizzes'];

  if (sectionTitleRaw is! String || sectionTitleRaw.trim().isEmpty) {
    errors.add('$path.title must be a non-empty string');
    return null;
  }
  if (quizzesRaw is! List) {
    errors.add('$path.quizzes must be a list');
    return null;
  }

  final quizzes = <QuizPackQuiz>[];
  for (int qi = 0; qi < quizzesRaw.length; qi++) {
    final quizRaw = quizzesRaw[qi];
    if (quizRaw is! Map) {
      errors.add('$path.quizzes[$qi] must be an object');
      continue;
    }

    final quizMap = Map<String, dynamic>.from(quizRaw as Map);
    final quizTitleRaw = quizMap['title'];
    final questionsRaw = quizMap['questions'];
    if (quizTitleRaw is! String || quizTitleRaw.trim().isEmpty) {
      errors.add('$path.quizzes[$qi].title must be a non-empty string');
      continue;
    }
    if (questionsRaw is! List) {
      errors.add('$path.quizzes[$qi].questions must be a list');
      continue;
    }

    final questions = <QuizPackQuestion>[];
    for (int qj = 0; qj < questionsRaw.length; qj++) {
      final questionRaw = questionsRaw[qj];
      if (questionRaw is! Map) {
        errors.add('$path.quizzes[$qi].questions[$qj] must be an object');
        continue;
      }

      final questionMap = Map<String, dynamic>.from(questionRaw as Map);

      final promptRaw = questionMap['prompt'];
      final optionsRaw = questionMap['options'];
      final correctIndexRaw = questionMap['correctIndex'];
      final explanationRaw = questionMap['explanation'];

      if (promptRaw is! String || promptRaw.trim().isEmpty) {
        errors.add('$path.quizzes[$qi].questions[$qj].prompt must be a non-empty string');
        continue;
      }

      final options = <String>[];
      if (optionsRaw is! List) {
        errors.add('$path.quizzes[$qi].questions[$qj].options must be a list of 4 strings');
        continue;
      } else {
        for (int oi = 0; oi < optionsRaw.length; oi++) {
          final opt = optionsRaw[oi];
          if (opt is! String) {
            errors.add('$path.quizzes[$qi].questions[$qj].options[$oi] must be a string');
          } else {
            options.add(opt);
          }
        }
        if (optionsRaw.length != 4) {
          errors.add('$path.quizzes[$qi].questions[$qj].options must have exactly 4 items');
        }
      }

      if (correctIndexRaw is! int) {
        errors.add('$path.quizzes[$qi].questions[$qj].correctIndex must be an int');
        continue;
      } else if (correctIndexRaw < 0 || correctIndexRaw > 3) {
        errors.add('$path.quizzes[$qi].questions[$qj].correctIndex must be 0..3');
        continue;
      }

      if (explanationRaw is! String) {
        errors.add('$path.quizzes[$qi].questions[$qj].explanation must be a string');
        continue;
      }

      if (options.length == 4) {
        questions.add(
          QuizPackQuestion(
            prompt: promptRaw,
            options: options,
            correctIndex: correctIndexRaw,
            explanation: explanationRaw,
          ),
        );
      }
    }

    quizzes.add(QuizPackQuiz(title: quizTitleRaw, questions: questions));
  }

  return QuizPackSection(title: sectionTitleRaw, quizzes: quizzes);
}

Map<String, dynamic> quizPackToJson(QuizPack pack) {
  return {
    'schemaVersion': pack.schemaVersion,
    'exportedAt': pack.exportedAt.toUtc().toIso8601String(),
    'sections': [
      for (final section in pack.sections)
        {
          'title': section.title,
          'quizzes': [
            for (final quiz in section.quizzes)
              {
                'title': quiz.title,
                'questions': [
                  for (final q in quiz.questions)
                    {
                      'prompt': q.prompt,
                      'options': q.options,
                      'correctIndex': q.correctIndex,
                      'explanation': q.explanation,
                    }
                ],
              }
          ],
        }
    ],
  };
}

QuizPack quizPackFromJson(Map<String, dynamic> json) {
  final sections = <QuizPackSection>[];
  
  if (json['sections'] is List) {
    for (final sectionData in json['sections']) {
      if (sectionData is Map<String, dynamic>) {
        final quizzes = <QuizPackQuiz>[];
        
        if (sectionData['quizzes'] is List) {
          for (final quizData in sectionData['quizzes']) {
            if (quizData is Map<String, dynamic>) {
              final questions = <QuizPackQuestion>[];
              
              if (quizData['questions'] is List) {
                for (final questionData in quizData['questions']) {
                  if (questionData is Map<String, dynamic>) {
                    final options = <String>[];
                    if (questionData['options'] is List) {
                      for (final option in questionData['options']) {
                        if (option is String) {
                          options.add(option);
                        }
                      }
                    }
                    
                    questions.add(QuizPackQuestion(
                      prompt: questionData['prompt']?.toString() ?? '',
                      options: options,
                      correctIndex: questionData['correctIndex']?.toInt() ?? 0,
                      explanation: questionData['explanation']?.toString() ?? '',
                    ));
                  }
                }
              }
              
              quizzes.add(QuizPackQuiz(
                title: quizData['title']?.toString() ?? '',
                questions: questions,
              ));
            }
          }
        }
        
        sections.add(QuizPackSection(
          title: sectionData['title']?.toString() ?? '',
          quizzes: quizzes,
        ));
      }
    }
  }
  
  return QuizPack(
    schemaVersion: json['schemaVersion']?.toInt() ?? 1,
    exportedAt: json['exportedAt'] != null 
        ? DateTime.parse(json['exportedAt']) 
        : DateTime.now(),
    sections: sections,
  );
}
