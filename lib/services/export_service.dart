import 'dart:convert';
import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:study_tracker/data/app_db.dart';
import 'package:study_tracker/quiz_pack.dart';

class ExportResult {
  final bool success;
  final String? fileName;
  final String? error;

  const ExportResult({required this.success, this.fileName, this.error});
}

class ExportService {
  static Future<ExportResult> exportAllSections(AppDb appDb) async {
    try {
      final sections = await appDb.getSections().first;
      final packSections = <QuizPackSection>[];

      for (final section in sections) {
        final quizzes = await appDb.getQuizzesBySectionOnce(section.id);
        final packQuizzes = <QuizPackQuiz>[];

        for (final quiz in quizzes) {
          final questions = await appDb.getQuestionsByQuizOnce(quiz.id);
          packQuizzes.add(
            QuizPackQuiz(
              title: quiz.title,
              questions: questions
                  .map(
                    (q) => QuizPackQuestion(
                      prompt: q.prompt,
                      options: q.options,
                      correctIndex: q.correctIndex,
                      explanation: q.explanation,
                    ),
                  )
                  .toList(),
            ),
          );
        }

        packSections.add(
          QuizPackSection(
            title: section.title,
            quizzes: packQuizzes,
          ),
        );
      }

      final pack = QuizPack(
        schemaVersion: 1,
        exportedAt: DateTime.now(),
        sections: packSections,
      );

      final jsonStr = const JsonEncoder.withIndent('  ').convert(quizPackToJson(pack));
      final bytes = Uint8List.fromList(utf8.encode(jsonStr));

      final timestamp = DateFormat('yyyy-MM-dd_HH-mm-ss').format(DateTime.now());
      final suggestedName = 'quiz_packs_$timestamp.json';

      // Use file_picker's saveFile with XFile.fromData for proper byte handling
      final result = await FilePicker.platform.saveFile(
        dialogTitle: 'Save Quiz Packs',
        fileName: suggestedName,
        type: FileType.custom,
        allowedExtensions: ['json'],
        bytes: bytes,
      );

      if (result == null) {
        return const ExportResult(success: false, error: 'Export cancelled');
      }

      return ExportResult(success: true, fileName: result);
    } catch (e) {
      return ExportResult(success: false, error: e.toString());
    }
  }

  static Future<ExportResult> exportSection(AppDb appDb, int sectionId, String sectionTitle) async {
    try {
      final quizzes = await appDb.getQuizzesBySectionOnce(sectionId);
      final packQuizzes = <QuizPackQuiz>[];

      for (final quiz in quizzes) {
        final questions = await appDb.getQuestionsByQuizOnce(quiz.id);
        packQuizzes.add(
          QuizPackQuiz(
            title: quiz.title,
            questions: questions
                .map(
                  (q) => QuizPackQuestion(
                    prompt: q.prompt,
                    options: q.options,
                    correctIndex: q.correctIndex,
                    explanation: q.explanation,
                  ),
                )
                .toList(),
          ),
        );
      }

      final pack = QuizPack(
        schemaVersion: 1,
        exportedAt: DateTime.now(),
        sections: [
          QuizPackSection(
            title: sectionTitle,
            quizzes: packQuizzes,
          ),
        ],
      );

      final jsonStr = const JsonEncoder.withIndent('  ').convert(quizPackToJson(pack));
      final bytes = Uint8List.fromList(utf8.encode(jsonStr));

      final timestamp = DateFormat('yyyy-MM-dd_HH-mm-ss').format(DateTime.now());
      final sanitizedTitle = sectionTitle.replaceAll(RegExp(r'[^\w\-_\.]'), '_');
      final suggestedName = '${sanitizedTitle}_$timestamp.json';

      // Use file_picker's saveFile with XFile.fromData for proper byte handling
      final result = await FilePicker.platform.saveFile(
        dialogTitle: 'Save Quiz Section',
        fileName: suggestedName,
        type: FileType.custom,
        allowedExtensions: ['json'],
        bytes: bytes,
      );

      if (result == null) {
        return const ExportResult(success: false, error: 'Export cancelled');
      }

      return ExportResult(success: true, fileName: result);
    } catch (e) {
      return ExportResult(success: false, error: e.toString());
    }
  }
}
