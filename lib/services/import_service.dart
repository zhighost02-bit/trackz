import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:study_tracker/data/app_db.dart';
import 'package:study_tracker/achievements_store.dart';
import 'package:study_tracker/quiz_pack.dart';
import 'package:study_tracker/quiz_models.dart';

enum ConflictStrategy { skip, replace, duplicate }

class ImportReport {
  final int sectionsInserted;
  final int sectionsSkipped;
  final int sectionsUpdated;
  final int sectionsDuplicated;
  final int quizzesInserted;
  final int questionsInserted;
  final List<String> errors;
  final List<String> warnings;

  const ImportReport({
    required this.sectionsInserted,
    required this.sectionsSkipped,
    required this.sectionsUpdated,
    required this.sectionsDuplicated,
    required this.quizzesInserted,
    required this.questionsInserted,
    required this.errors,
    required this.warnings,
  });
}

class ImportResult {
  final bool success;
  final ImportReport? report;
  final String? error;

  const ImportResult({required this.success, this.report, this.error});
}

class ImportService {
  static Future<String> generateDuplicateName(AppDb appDb, String baseTitle) async {
    // Check if base name itself exists
    final existing = await (appDb.select(appDb.quizSections)
          ..where((tbl) => tbl.title.equals(baseTitle)))
        .get();
    
    if (existing.isEmpty) {
      // If no conflict and we're duplicating, we still add (duplicate) suffix
      return '${baseTitle} (duplicate)';
    }
    
    // Check for existing duplicates
    int n = 1;
    while (true) {
      final duplicateName = n == 1 ? '${baseTitle} (duplicate)' : '${baseTitle} (duplicate$n)';
      final duplicateExists = await (appDb.select(appDb.quizSections)
            ..where((tbl) => tbl.title.equals(duplicateName)))
          .get();
      if (duplicateExists.isEmpty) {
        return duplicateName;
      }
      n++;
    }
  }

  static Future<ImportResult> importFromFile(AppDb appDb, ConflictStrategy conflictStrategy) async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['json'],
        dialogTitle: 'Import Quiz Pack',
      );

      if (result == null || result.files.isEmpty) {
        return const ImportResult(success: false, error: 'Import cancelled');
      }

      final file = result.files.first;
      if (file.path == null) {
        return const ImportResult(success: false, error: 'Invalid file selection');
      }

      final content = await File(file.path!).readAsString();
      return await _importFromJson(appDb, content, conflictStrategy);
    } catch (e) {
      return ImportResult(success: false, error: e.toString());
    }
  }

  static Future<ImportResult> _importFromJson(AppDb appDb, String raw, ConflictStrategy conflictStrategy) async {
    final errors = <String>[];
    final warnings = <String>[];
    var sectionsInserted = 0;
    var sectionsSkipped = 0;
    var sectionsUpdated = 0;
    var sectionsDuplicated = 0;
    var quizzesInserted = 0;
    var questionsInserted = 0;

    try {
      dynamic decoded;
      try {
        decoded = jsonDecode(raw);
      } catch (_) {
        return const ImportResult(success: false, error: 'Invalid JSON');
      }

      if (decoded is! Map) {
        return const ImportResult(success: false, error: 'Root must be a JSON object');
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
        warnings.add('exportedAt must be an ISO date string');
      } else {
        try {
          exportedAt = DateTime.parse(exportedAtRaw);
        } catch (_) {
          warnings.add('exportedAt is not a valid ISO date');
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
        return ImportResult(success: false, error: errors.first);
      }

      // Perform import in a transaction
      await appDb.transaction(() async {
        for (final packSection in sections) {
          final existingSections = await (appDb.select(appDb.quizSections)
                ..where((tbl) => tbl.title.equals(packSection.title)))
              .get();

          if (existingSections.isNotEmpty) {
            if (conflictStrategy == ConflictStrategy.skip) {
              sectionsSkipped++;
              warnings.add('Section "${packSection.title}" already exists, skipped');
              continue;
            } else if (conflictStrategy == ConflictStrategy.duplicate) {
              // Create with duplicate name
              final duplicateTitle = await generateDuplicateName(appDb, packSection.title);
              final sectionId = await appDb.createSection(duplicateTitle);
              sectionsDuplicated++;
              warnings.add('Section "${packSection.title}" duplicated as "${duplicateTitle}"');
              
              // Import quizzes and questions
              for (final quiz in packSection.quizzes) {
                final quizId = await appDb.createQuiz(sectionId, quiz.title);
                quizzesInserted++;

                final questions = quiz.questions
                    .map(
                      (q) => QuizQuestion(
                        prompt: q.prompt,
                        options: q.options,
                        correctIndex: q.correctIndex,
                        explanation: q.explanation,
                      ),
                    )
                    .toList();
                await appDb.insertQuestions(quizId, questions);
                questionsInserted += questions.length;
                await AchievementsStore.instance.addQuestionsAdded(appDb, questions.length);
              }
              continue;
            } else {
              // Replace: delete existing and recreate
              final existingSection = existingSections.first;
              await appDb.deleteSectionCascade(existingSection.id);
              sectionsUpdated++;
              warnings.add('Section "${packSection.title}" replaced');
            }
          }

          final uniqueTitle = await appDb.getUniqueSectionTitle(packSection.title);
          final sectionId = await appDb.createSection(uniqueTitle);
          sectionsInserted++;

          for (final quiz in packSection.quizzes) {
            final quizId = await appDb.createQuiz(sectionId, quiz.title);
            quizzesInserted++;

            final questions = quiz.questions
                .map(
                  (q) => QuizQuestion(
                    prompt: q.prompt,
                    options: q.options,
                    correctIndex: q.correctIndex,
                    explanation: q.explanation,
                  ),
                )
                .toList();
            await appDb.insertQuestions(quizId, questions);
            questionsInserted += questions.length;
            await AchievementsStore.instance.addQuestionsAdded(appDb, questions.length);
          }
        }
      });

      final report = ImportReport(
        sectionsInserted: sectionsInserted,
        sectionsSkipped: sectionsSkipped,
        sectionsUpdated: sectionsUpdated,
        sectionsDuplicated: sectionsDuplicated,
        quizzesInserted: quizzesInserted,
        questionsInserted: questionsInserted,
        errors: errors,
        warnings: warnings,
      );

      return ImportResult(success: true, report: report);
    } catch (e) {
      return ImportResult(success: false, error: e.toString());
    }
  }

  static QuizPackSection? _parseSection(Map<String, dynamic> sectionRaw, List<String> errors, String path) {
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

  static Future<ImportResult> importQuizPackIntoFolder(
    AppDb appDb, 
    QuizPack quizPack, 
    int folderId,
  ) async {
    try {
      final errors = <String>[];
      final warnings = <String>[];
      var quizzesInserted = 0;
      var questionsInserted = 0;

      for (final section in quizPack.sections) {
        for (final quiz in section.quizzes) {
          try {
            // Create quiz in the specified folder
            final quizId = await appDb.createQuiz(folderId, quiz.title);
            quizzesInserted++;

            // Insert questions
            final quizQuestions = quiz.questions.map((q) => QuizQuestion(
              prompt: q.prompt,
              options: q.options,
              correctIndex: q.correctIndex,
              explanation: q.explanation,
            )).toList();
            await appDb.insertQuestions(quizId, quizQuestions);
            questionsInserted += quizQuestions.length;
          } catch (e) {
            errors.add('Failed to import quiz "${quiz.title}": $e');
          }
        }
      }

      return ImportResult(
        success: errors.isEmpty,
        report: ImportReport(
          sectionsInserted: 0,
          sectionsSkipped: 0,
          sectionsUpdated: 0,
          sectionsDuplicated: 0,
          quizzesInserted: quizzesInserted,
          questionsInserted: questionsInserted,
          errors: errors,
          warnings: warnings,
        ),
        error: errors.isNotEmpty ? errors.first : null,
      );
    } catch (e) {
      return ImportResult(success: false, error: e.toString());
    }
  }
}
