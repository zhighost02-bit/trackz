import 'dart:convert';
import 'dart:developer' as developer;

import 'package:drift/drift.dart';
import 'package:study_tracker/data/app_db.dart';
import 'package:package_info_plus/package_info_plus.dart';

class BackupSnapshotService {
  static const String _backupVersion = '1.0';
  static const List<String> _requiredKeys = [
    'backupVersion',
    'schemaVersion',
    'appVersion',
    'exportedAt',
    'folders',
    'studySessions',
    'quizSections',
    'quizzes',
    'questions',
    'quizAttempts',
    'achievements',
  ];

  /// Export all database data to a snapshot map
  static Future<Map<String, dynamic>> exportAll(AppDb db) async {
    final now = DateTime.now();
    String appVersion = '1.0.0'; // fallback
    
    try {
      final packageInfo = await PackageInfo.fromPlatform();
      appVersion = packageInfo.version;
    } catch (e) {
      // Package info not available, use fallback
    }

    // Export all tables
    final folders = await (db.select(db.folders)..orderBy([(t) => OrderingTerm.asc(t.id)])).get();
    final studySessions = await (db.select(db.studySessions)..orderBy([(t) => OrderingTerm.asc(t.id)])).get();
    final quizSections = await (db.select(db.quizSections)..orderBy([(t) => OrderingTerm.asc(t.id)])).get();
    final quizzes = await (db.select(db.quizzes)..orderBy([(t) => OrderingTerm.asc(t.id)])).get();
    final questions = await (db.select(db.questions)..orderBy([(t) => OrderingTerm.asc(t.id)])).get();
    final quizAttempts = await (db.select(db.quizAttempts)..orderBy([(t) => OrderingTerm.asc(t.id)])).get();
    final achievements = await (db.select(db.achievements)..orderBy([(t) => OrderingTerm.asc(t.id)])).get();

    // Export all tables with explicit achievements serialization
    final snapshot = {
      'backupVersion': _backupVersion,
      'schemaVersion': db.schemaVersion,
      'appVersion': appVersion,
      'exportedAt': now.millisecondsSinceEpoch,
      'folders': folders.map((f) => {
        'id': f.id,
        'name': f.name,
        'parentId': f.parentId,
        'sortIndex': f.sortIndex,
        'createdAt': f.createdAt.millisecondsSinceEpoch,
      }).toList(),
      'studySessions': studySessions.map((s) => {
        'id': s.id,
        'folderId': s.folderId,
        'startAt': s.startAt.millisecondsSinceEpoch,
        'endAt': s.endAt.millisecondsSinceEpoch,
        'durationSeconds': s.durationSeconds,
      }).toList(),
      'quizSections': quizSections.map((qs) => {
        'id': qs.id,
        'title': qs.title,
        'createdAt': qs.createdAt.millisecondsSinceEpoch,
      }).toList(),
      'quizzes': quizzes.map((q) => {
        'id': q.id,
        'sectionId': q.sectionId,
        'title': q.title,
        'createdAt': q.createdAt.millisecondsSinceEpoch,
        'currentStreak': q.currentStreak,
        'bestStreak': q.bestStreak,
        'contentVersion': q.contentVersion,
      }).toList(),
      'questions': questions.map((q) => {
        'id': q.id,
        'quizId': q.quizId,
        'prompt': q.prompt,
        'optionsJson': q.optionsJson,
        'correctIndex': q.correctIndex,
        'explanation': q.explanation,
        'createdAt': q.createdAt.millisecondsSinceEpoch,
      }).toList(),
      'quizAttempts': quizAttempts.map((qa) => {
        'id': qa.id,
        'quizId': qa.quizId,
        'startedAt': qa.startedAt.millisecondsSinceEpoch,
        'endedAt': qa.endedAt.millisecondsSinceEpoch,
        'correctCount': qa.correctCount,
        'totalCount': qa.totalCount,
      }).toList(),
      'achievements': achievements.map((a) => {
        'id': a.id,
        'unlocked': a.unlocked,
        'unlockedAt': a.unlockedAt?.millisecondsSinceEpoch,
        'totalStudiedSeconds': a.totalStudiedSeconds,
        'totalQuestionsAnswered': a.totalQuestionsAnswered,
        'totalQuizSessions': a.totalQuizSessions,
        'totalQuestionsAdded': a.totalQuestionsAdded,
      }).toList(),
    };

    developer.log("Exported achievements count: ${(snapshot['achievements'] as List?)?.length ?? 0}");

    return snapshot;
  }

  /// Import all data from a snapshot map (transactional)
  static Future<void> importAll(AppDb db, Map<String, dynamic> snapshot) async {
    // Validate required keys
    for (final key in _requiredKeys) {
      if (!snapshot.containsKey(key)) {
        throw Exception('Invalid backup: missing required key: $key');
      }
    }

    // Validate backup version compatibility
    final backupVersion = snapshot['backupVersion'] as String;
    if (backupVersion != _backupVersion) {
      throw Exception('Incompatible backup version: $backupVersion (expected: $_backupVersion)');
    }

    await db.transaction(() async {
      // Clear existing data in correct order (children -> parents, respecting foreign keys)
      await db.delete(db.quizAttempts).go();
      await db.delete(db.questions).go();
      await db.delete(db.quizzes).go();
      await db.delete(db.quizSections).go();
      await db.delete(db.studySessions).go();
      await db.delete(db.folders).go();
      await db.delete(db.achievements).go();

      // Import folders first (needed for foreign keys)
      final foldersData = snapshot['folders'] as List;
      for (final folderData in foldersData) {
        await db.into(db.folders).insert(FoldersCompanion.insert(
          name: folderData['name'] as String,
          parentId: folderData['parentId'] == null ? const Value.absent() : Value(folderData['parentId'] as int),
          sortIndex: Value(folderData['sortIndex'] as int),
          createdAt: Value(DateTime.fromMillisecondsSinceEpoch(folderData['createdAt'] as int)),
        ));
      }

      // Import other tables
      final studySessionsData = snapshot['studySessions'] as List;
      for (final sessionData in studySessionsData) {
        await db.into(db.studySessions).insert(StudySessionsCompanion.insert(
          folderId: sessionData['folderId'] as int,
          startAt: DateTime.fromMillisecondsSinceEpoch(sessionData['startAt'] as int),
          endAt: DateTime.fromMillisecondsSinceEpoch(sessionData['endAt'] as int),
          durationSeconds: sessionData['durationSeconds'] as int,
        ));
      }

      final quizSectionsData = snapshot['quizSections'] as List;
      for (final sectionData in quizSectionsData) {
        await db.into(db.quizSections).insert(QuizSectionsCompanion.insert(
          title: sectionData['title'] as String,
          createdAt: Value(DateTime.fromMillisecondsSinceEpoch(sectionData['createdAt'] as int)),
        ));
      }

      final quizzesData = snapshot['quizzes'] as List;
      for (final quizData in quizzesData) {
        await db.into(db.quizzes).insert(QuizzesCompanion.insert(
          sectionId: quizData['sectionId'] as int,
          title: quizData['title'] as String,
          createdAt: Value(DateTime.fromMillisecondsSinceEpoch(quizData['createdAt'] as int)),
          currentStreak: Value(quizData['currentStreak'] as int),
          bestStreak: Value(quizData['bestStreak'] as int),
          contentVersion: Value(quizData['contentVersion'] as int),
        ));
      }

      final questionsData = snapshot['questions'] as List;
      for (final questionData in questionsData) {
        await db.into(db.questions).insert(QuestionsCompanion.insert(
          quizId: questionData['quizId'] as int,
          prompt: questionData['prompt'] as String,
          optionsJson: questionData['optionsJson'] as String,
          correctIndex: questionData['correctIndex'] as int,
          explanation: questionData['explanation'] as String,
          createdAt: Value(DateTime.fromMillisecondsSinceEpoch(questionData['createdAt'] as int)),
        ));
      }

      final quizAttemptsData = snapshot['quizAttempts'] as List;
      for (final attemptData in quizAttemptsData) {
        await db.into(db.quizAttempts).insert(QuizAttemptsCompanion.insert(
          quizId: attemptData['quizId'] as int,
          startedAt: DateTime.fromMillisecondsSinceEpoch(attemptData['startedAt'] as int),
          endedAt: DateTime.fromMillisecondsSinceEpoch(attemptData['endedAt'] as int),
          correctCount: attemptData['correctCount'] as int,
          totalCount: attemptData['totalCount'] as int,
        ));
      }

      final achievementsData = snapshot['achievements'] as List;
      for (final achievementData in achievementsData) {
        await db.into(db.achievements).insertOnConflictUpdate(
          AchievementsCompanion.insert(
            id: achievementData['id'] as String,
            unlocked: Value(achievementData['unlocked'] as bool),
            unlockedAt: achievementData['unlockedAt'] == null ? const Value.absent() : Value(DateTime.fromMillisecondsSinceEpoch(achievementData['unlockedAt'] as int)),
            totalStudiedSeconds: achievementData['totalStudiedSeconds'] == null ? const Value.absent() : Value(achievementData['totalStudiedSeconds'] as int),
            totalQuestionsAnswered: achievementData['totalQuestionsAnswered'] == null ? const Value.absent() : Value(achievementData['totalQuestionsAnswered'] as int),
            totalQuizSessions: achievementData['totalQuizSessions'] == null ? const Value.absent() : Value(achievementData['totalQuizSessions'] as int),
            totalQuestionsAdded: achievementData['totalQuestionsAdded'] == null ? const Value.absent() : Value(achievementData['totalQuestionsAdded'] as int),
          ),
        );
      }
    });
  }

  /// Validate backup by doing export -> jsonEncode -> jsonDecode -> import validation
  static Future<bool> validateBackup(AppDb db) async {
    try {
      // Export
      final snapshot = await exportAll(db);
      
      // Simulate JSON round-trip
      final jsonString = jsonEncode(snapshot);
      final decodedSnapshot = jsonDecode(jsonString) as Map<String, dynamic>;
      
      // Validate required keys
      for (final key in _requiredKeys) {
        if (!decodedSnapshot.containsKey(key)) {
          return false;
        }
      }
      
      return true;
    } catch (e) {
      return false;
    }
  }

  // Helper methods to convert entities to JSON
  static Map<String, dynamic> _folderToJson(Folder folder) {
    return {
      'id': folder.id,
      'name': folder.name,
      'parentId': folder.parentId,
      'sortIndex': folder.sortIndex,
      'createdAt': folder.createdAt.toIso8601String(),
    };
  }

  static Map<String, dynamic> _studySessionToJson(StudySession session) {
    return {
      'id': session.id,
      'folderId': session.folderId,
      'startAt': session.startAt.toIso8601String(),
      'endAt': session.endAt.toIso8601String(),
      'durationSeconds': session.durationSeconds,
    };
  }

  static Map<String, dynamic> _quizSectionToJson(QuizSection section) {
    return {
      'id': section.id,
      'title': section.title,
      'createdAt': section.createdAt.toIso8601String(),
    };
  }

  static Map<String, dynamic> _quizToJson(Quizze quiz) {
    return {
      'id': quiz.id,
      'sectionId': quiz.sectionId,
      'title': quiz.title,
      'createdAt': quiz.createdAt.toIso8601String(),
      'currentStreak': quiz.currentStreak,
      'bestStreak': quiz.bestStreak,
      'contentVersion': quiz.contentVersion,
    };
  }

  static Map<String, dynamic> _questionToJson(Question question) {
    return {
      'id': question.id,
      'quizId': question.quizId,
      'prompt': question.prompt,
      'optionsJson': question.optionsJson,
      'correctIndex': question.correctIndex,
      'explanation': question.explanation,
      'createdAt': question.createdAt.toIso8601String(),
    };
  }

  static Map<String, dynamic> _quizAttemptToJson(QuizAttempt attempt) {
    return {
      'id': attempt.id,
      'quizId': attempt.quizId,
      'startedAt': attempt.startedAt.toIso8601String(),
      'endedAt': attempt.endedAt.toIso8601String(),
      'correctCount': attempt.correctCount,
      'totalCount': attempt.totalCount,
    };
  }

  static Map<String, dynamic> _achievementToJson(Achievement achievement) {
    return {
      'id': achievement.id,
      'unlocked': achievement.unlocked,
      'unlockedAt': achievement.unlockedAt?.toIso8601String(),
      'totalStudiedSeconds': achievement.totalStudiedSeconds,
      'totalQuestionsAnswered': achievement.totalQuestionsAnswered,
      'totalQuizSessions': achievement.totalQuizSessions,
      'totalQuestionsAdded': achievement.totalQuestionsAdded,
    };
  }
}
