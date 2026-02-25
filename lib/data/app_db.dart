import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../quiz_models.dart';

part 'app_db.g.dart';

class Folders extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text()();
  IntColumn get parentId => integer().nullable().references(Folders, #id, onDelete: KeyAction.cascade)();
  IntColumn get sortIndex => integer().withDefault(const Constant(0))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

class StudySessions extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get folderId => integer().references(Folders, #id)();
  DateTimeColumn get startAt => dateTime()();
  DateTimeColumn get endAt => dateTime()();
  IntColumn get durationSeconds => integer()();
}

class ActiveTimer extends Table {
  // single-row table (id=0)
  IntColumn get id => integer()();
  IntColumn get folderId => integer().references(Folders, #id)();
  DateTimeColumn get startedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

class QuizSections extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get title => text()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

class Quizzes extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get sectionId => integer().references(QuizSections, #id, onDelete: KeyAction.cascade)();
  TextColumn get title => text()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  
  // Streak tracking columns
  IntColumn get currentStreak => integer().withDefault(const Constant(0))();
  IntColumn get bestStreak => integer().withDefault(const Constant(0))();
  IntColumn get contentVersion => integer().withDefault(const Constant(0))();
}

class Questions extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get quizId => integer().references(Quizzes, #id, onDelete: KeyAction.cascade)();
  TextColumn get prompt => text()();
  TextColumn get optionsJson => text()(); // JSON list of strings
  IntColumn get correctIndex => integer()();
  TextColumn get explanation => text()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

class QuizAttempts extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get quizId => integer().references(Quizzes, #id, onDelete: KeyAction.cascade)();
  DateTimeColumn get startedAt => dateTime()();
  DateTimeColumn get endedAt => dateTime()();
  IntColumn get correctCount => integer()();
  IntColumn get totalCount => integer()();
}

class Achievements extends Table {
  TextColumn get id => text()();
  BoolColumn get unlocked => boolean().withDefault(const Constant(false))();
  DateTimeColumn get unlockedAt => dateTime().nullable()();
  IntColumn get totalStudiedSeconds => integer().withDefault(const Constant(0))();
  IntColumn get totalQuestionsAnswered => integer().withDefault(const Constant(0))();
  IntColumn get totalQuizSessions => integer().withDefault(const Constant(0))();
  IntColumn get totalQuestionsAdded => integer().withDefault(const Constant(0))();

  @override
  Set<Column> get primaryKey => {id};
}

@DriftDatabase(tables: [Folders, StudySessions, ActiveTimer, QuizSections, Quizzes, Questions, QuizAttempts, Achievements])
class AppDb extends _$AppDb {
  AppDb([QueryExecutor? executor])
      : super(executor ??
            LazyDatabase(() async {
              final dbFolder = await getApplicationDocumentsDirectory();
              final file = File(p.join(dbFolder.path, 'db.sqlite'));
              return NativeDatabase(file);
            }));

  @override
  int get schemaVersion => 10;

  @override
  MigrationStrategy get migration {
    return MigrationStrategy(
      onCreate: (m) async {
        await m.createAll();
      },
      onUpgrade: (m, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          // Add parentId column to folders table for subfolder support
          await m.addColumn(folders, folders.parentId);
        }
        if (oldVersion < 3) {
          // Add sortIndex column for manual ordering
          await m.issueCustomQuery(
            'ALTER TABLE folders ADD COLUMN sort_index INTEGER NOT NULL DEFAULT 0',
          );
        }
        if (oldVersion < 4) {
          await m.createTable(quizSections);
          await m.createTable(quizzes);
          await m.createTable(questions);
        }
        if (oldVersion < 6) {
          await m.createTable(quizSections);
          await m.createTable(quizzes);
          await m.createTable(questions);
        }
        if (oldVersion < 7) {
          await m.createTable(quizAttempts);
        }
        if (oldVersion < 8) {
          await m.addColumn(quizzes, quizzes.currentStreak);
          await m.addColumn(quizzes, quizzes.bestStreak);
          await m.addColumn(quizzes, quizzes.contentVersion);
        }
        if (oldVersion < 9) {
          await m.issueCustomQuery(
            'ALTER TABLE questions ADD COLUMN created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP',
          );
        }
        if (oldVersion < 10) {
          await m.createTable(achievements);
        }
      },
    );
  }

  // --- Folders ---
  Future<int> addFolder(String name, {int? parentId}) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError('Folder name cannot be empty');
    }
    if (parentId != null) {
      return into(folders).insert(FoldersCompanion(
        id: const Value.absent(),
        name: Value(trimmed),
        parentId: Value(parentId),
        createdAt: Value(DateTime.now()),
      ));
    } else {
      return into(folders).insert(FoldersCompanion.insert(name: trimmed));
    }
  }

  // Watch all root folders (folders with no parent) - ordered by sortIndex then createdAt
  Stream<List<Folder>> watchRootFolders() {
    return (select(folders)
          ..where((f) => f.parentId.isNull())
          ..orderBy([
            (t) => OrderingTerm.asc(t.sortIndex),
            (t) => OrderingTerm.asc(t.createdAt)
          ]))
        .watch();
  }

  // Watch all child folders of a specific parent - ordered by sortIndex then createdAt
  Stream<List<Folder>> watchChildFolders(int parentId) {
    return (select(folders)
          ..where((f) => f.parentId.equals(parentId))
          ..orderBy([
            (t) => OrderingTerm.asc(t.sortIndex),
            (t) => OrderingTerm.asc(t.createdAt)
          ]))
        .watch();
  }

  // Watch all folders (original method, kept for compatibility)
  Stream<List<Folder>> watchFolders() {
    return (select(folders)..orderBy([(t) => OrderingTerm.asc(t.createdAt)])).watch();
  }

  // Get folder by ID
  Future<Folder?> getFolderById(int id) {
    return (select(folders)..where((f) => f.id.equals(id))).getSingleOrNull();
  }

  // Update folder name
  Future<void> updateFolderName(int folderId, String newName) {
    final trimmed = newName.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError('Folder name cannot be empty');
    }
    return (update(folders)..where((f) => f.id.equals(folderId))).write(
      FoldersCompanion(name: Value(trimmed)),
    );
  }

  // Delete folder (cascade will handle subfolders due to foreign key constraint)
  Future<void> deleteFolder(int folderId) {
    return (delete(folders)..where((f) => f.id.equals(folderId))).go();
  }

  // Update folder sort index for reordering
  Future<void> updateFolderSortIndex(int folderId, int sortIndex) {
    return (update(folders)..where((f) => f.id.equals(folderId))).write(
      FoldersCompanion(sortIndex: Value(sortIndex)),
    );
  }

  // Move folder to different parent (for converting subfolder to main folder or vice versa)
  Future<void> moveFolder(int folderId, int? newParentId) {
    return (update(folders)..where((f) => f.id.equals(folderId))).write(
      FoldersCompanion(parentId: Value(newParentId)),
    );
  }

  // Compute total study time for a folder (direct sessions + all descendants)
  // This is a recursive computation: no stored parent totals, all derived from data
  Future<int> computeFolderTotalSeconds(int folderId) async {
    // Get direct sessions for this folder
    final directSessions = await (select(studySessions)
          ..where((s) => s.folderId.equals(folderId)))
        .get();
    int total = directSessions.fold(0, (sum, s) => sum + s.durationSeconds);

    // Get all child folders recursively
    final children = await (select(folders)
          ..where((f) => f.parentId.equals(folderId)))
        .get();

    // Sum up their totals recursively
    for (final child in children) {
      total += await computeFolderTotalSeconds(child.id);
    }

    return total;
  }

  // --- Sessions (immutable) ---
  Future<int> addSession({
    required int folderId,
    required DateTime startAt,
    required DateTime endAt,
  }) {
    final seconds = endAt.difference(startAt).inSeconds;
    if (seconds <= 0) {
      throw ArgumentError('Session duration must be positive.');
    }
    return into(studySessions).insert(
      StudySessionsCompanion.insert(
        folderId: folderId,
        startAt: startAt,
        endAt: endAt,
        durationSeconds: seconds,
      ),
    );
  }

  Stream<Map<int, int>> watchTotalSecondsByFolder() {
    final sumDuration = studySessions.durationSeconds.sum();

    final q = selectOnly(studySessions)
      ..addColumns([studySessions.folderId, sumDuration])
      ..groupBy([studySessions.folderId]);

    return q.watch().map((rows) {
      final map = <int, int>{};
      for (final row in rows) {
        final folderId = row.read(studySessions.folderId)!;
        final total = row.read(sumDuration) ?? 0;
        map[folderId] = total;
      }
      return map;
    });
  }

  // ---- Active timer (persisted running state) ----
  Stream<ActiveTimerData?> watchActiveTimer() {
    return (select(activeTimer)..where((t) => t.id.equals(0))).watchSingleOrNull();
  }

  Future<void> setActiveTimer({
    required int folderId,
    required DateTime startedAt,
  }) async {
    await into(activeTimer).insertOnConflictUpdate(
      ActiveTimerCompanion.insert(
        id: const Value(0), // IMPORTANT: Value(...)
        folderId: folderId,
        startedAt: startedAt,
      ),
    );
  }

  Future<void> clearActiveTimer() async {
    await (delete(activeTimer)..where((t) => t.id.equals(0))).go();
  }

  Future<ActiveTimerWithFolder?> getActiveTimer() async {
    final query = select(activeTimer).join([
      leftOuterJoin(folders, folders.id.equalsExp(activeTimer.folderId)),
    ])..where(activeTimer.id.equals(0));

    final result = await query.getSingleOrNull();
    if (result == null) return null;

    final timerRow = result.readTable(activeTimer);
    final folderRow = result.readTableOrNull(folders);

    return ActiveTimerWithFolder(
      activeTimer: timerRow,
      folderName: folderRow?.name ?? 'Unknown Folder',
    );
  }

  // Get total study seconds for a specific date
  Stream<int> watchStudyTimeForDate(DateTime date) {
    final startOfDay = DateTime(date.year, date.month, date.day);
    final endOfDay = startOfDay.add(const Duration(days: 1));

    final sumDuration = studySessions.durationSeconds.sum();

    final q = selectOnly(studySessions)
      ..addColumns([sumDuration])
      ..where(studySessions.startAt.isBetweenValues(startOfDay, endOfDay));

    return q.watch().map((rows) {
      if (rows.isEmpty) return 0;
      return rows.first.read(sumDuration) ?? 0;
    });
  }

  // Get total study seconds for each day in a given month
  Stream<Map<int, int>> watchStudyTimeByDayInMonth(int year, int month) {
    final startOfMonth = DateTime(year, month, 1);
    final endOfMonth = DateTime(year, month + 1, 1);

    final sumDuration = studySessions.durationSeconds.sum();
    final dayOfMonth = studySessions.startAt.day;

    final q = selectOnly(studySessions)
      ..addColumns([dayOfMonth, sumDuration])
      ..where(studySessions.startAt.isBetweenValues(startOfMonth, endOfMonth))
      ..groupBy([dayOfMonth]);

    return q.watch().map((rows) {
      final map = <int, int>{};
      for (final row in rows) {
        final day = row.read(dayOfMonth)!;
        final total = row.read(sumDuration) ?? 0;
        map[day] = total;
      }
      return map;
    });
  }

  // Get all sessions for a date range (for week view)
  Stream<List<StudySession>> watchSessionsInRange(DateTime start, DateTime end) {
    return (select(studySessions)
          ..where((s) => s.startAt.isSmallerThanValue(end) & s.endAt.isBiggerThanValue(start))
          ..orderBy([(t) => OrderingTerm.asc(t.startAt)]))
        .watch();
  }

  Future<List<StudySession>> getSessionsInRange(DateTime start, DateTime end) {
    return (select(studySessions)
          ..where((s) => s.startAt.isSmallerThanValue(end) & s.endAt.isBiggerThanValue(start))
          ..orderBy([(t) => OrderingTerm.asc(t.startAt)]))
        .get();
  }

  // --- Quiz Sections ---
  Future<int> createSection(String title) {
    final trimmed = title.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError('Section title cannot be empty');
    }
    return into(quizSections).insert(QuizSectionsCompanion.insert(title: trimmed));
  }

  Future<void> renameSection(int sectionId, String newTitle) {
    final trimmed = newTitle.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError('Section title cannot be empty');
    }
    return (update(quizSections)..where((s) => s.id.equals(sectionId))).write(
      QuizSectionsCompanion(title: Value(trimmed)),
    );
  }

  Future<void> deleteSectionCascade(int sectionId) async {
    await transaction(() async {
      final quizIds = await (select(quizzes)
            ..where((q) => q.sectionId.equals(sectionId)))
          .map((q) => q.id)
          .get();

      if (quizIds.isNotEmpty) {
        await (delete(questions)..where((qt) => qt.quizId.isIn(quizIds))).go();
        await (delete(quizzes)..where((q) => q.id.isIn(quizIds))).go();
      }

      await (delete(quizSections)..where((s) => s.id.equals(sectionId))).go();
    });
  }
  Stream<List<QuizSection>> getSections() {
    return (select(quizSections)..orderBy([(t) => OrderingTerm.asc(t.createdAt)])).watch();
  }

  Stream<List<QuizSectionWithCount>> getSectionsWithQuizCount() {
    final quizCount = quizzes.id.count(distinct: true);
    final questionCount = questions.id.count(distinct: true);
    final q = selectOnly(quizSections).join([
      leftOuterJoin(quizzes, quizzes.sectionId.equalsExp(quizSections.id)),
      leftOuterJoin(questions, questions.quizId.equalsExp(quizzes.id)),
    ])
      ..addColumns([quizSections.id, quizSections.title, quizCount, questionCount])
      ..groupBy([quizSections.id]);
    return q.watch().map((rows) => rows.map((row) => QuizSectionWithCount(
          id: row.read(quizSections.id)!,
          title: row.read(quizSections.title)!,
          quizCount: row.read(quizCount) ?? 0,
          questionCount: row.read(questionCount) ?? 0,
        )).toList());
  }

  // --- Quizzes ---
  Future<int> createQuiz(int sectionId, String title) {
    final trimmed = title.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError('Quiz title cannot be empty');
    }
    return into(quizzes).insert(QuizzesCompanion.insert(
      sectionId: sectionId,
      title: trimmed,
    ));
  }

  Future<void> renameQuiz(int quizId, String newTitle) {
    final trimmed = newTitle.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError('Quiz title cannot be empty');
    }
    return (update(quizzes)..where((q) => q.id.equals(quizId))).write(
      QuizzesCompanion(title: Value(trimmed)),
    );
  }

  Future<void> moveQuizToSection(int quizId, int sectionId) {
    return (update(quizzes)..where((q) => q.id.equals(quizId))).write(
      QuizzesCompanion(sectionId: Value(sectionId)),
    );
  }

  Future<void> deleteQuizCascade(int quizId) async {
    await transaction(() async {
      await (delete(questions)..where((q) => q.quizId.equals(quizId))).go();
      await (delete(quizzes)..where((q) => q.id.equals(quizId))).go();
    });
  }

  Stream<List<Quizze>> getQuizzesBySection(int sectionId) {
    return (select(quizzes)
          ..where((q) => q.sectionId.equals(sectionId))
          ..orderBy([(t) => OrderingTerm.asc(t.createdAt)]))
        .watch();
  }

  Future<List<Quizze>> getQuizzesBySectionOnce(int sectionId) {
    return (select(quizzes)
          ..where((q) => q.sectionId.equals(sectionId))
          ..orderBy([(t) => OrderingTerm.asc(t.createdAt)]))
        .get();
  }

  // --- Streak Management ---
  Future<void> updatePackBestStreak(int quizId, int sessionBestStreak) async {
    final quiz = await (select(quizzes)..where((q) => q.id.equals(quizId))).getSingle();
    print('DEBUG: updatePackBestStreak - quizId: $quizId, sessionBestStreak: $sessionBestStreak, current bestStreak: ${quiz.bestStreak}');
    
    if (sessionBestStreak > quiz.bestStreak) {
      await (update(quizzes)..where((q) => q.id.equals(quizId))).write(
        QuizzesCompanion(
          bestStreak: Value(sessionBestStreak),
        ),
      );
      print('DEBUG: Updated bestStreak to: $sessionBestStreak');
    } else {
      print('DEBUG: No update needed - sessionBestStreak ($sessionBestStreak) <= current bestStreak (${quiz.bestStreak})');
    }
  }

  Future<void> incrementContentVersion(int quizId) async {
    final quiz = await (select(quizzes)..where((q) => q.id.equals(quizId))).getSingle();
    
    await (update(quizzes)..where((q) => q.id.equals(quizId))).write(
      QuizzesCompanion(
        contentVersion: Value(quiz.contentVersion + 1),
      ),
    );
  }

  // --- Questions ---
  Future<void> insertQuestions(int quizId, List<QuizQuestion> questions) async {
    await transaction(() async {
      for (final q in questions) {
        await into(this.questions).insert(QuestionsCompanion.insert(
          quizId: quizId,
          prompt: q.prompt,
          optionsJson: jsonEncode(q.options),
          correctIndex: q.correctIndex,
          explanation: q.explanation,
        ));
      }
      // Increment content version and reset streak when questions are added
      await incrementContentVersion(quizId);
    });
  }

  Stream<List<QuizQuestion>> getQuestionsByQuiz(int quizId) {
    return (select(questions)
          ..where((q) => q.quizId.equals(quizId))
          ..orderBy([(t) => OrderingTerm.asc(t.id)]))
        .watch()
        .map((rows) => rows
            .map((row) => QuizQuestion(
                  prompt: row.prompt,
                  options: List<String>.from(jsonDecode(row.optionsJson) as List),
                  correctIndex: row.correctIndex,
                  explanation: row.explanation,
                ))
            .toList());
  }

  Future<List<QuizQuestion>> getQuestionsByQuizOnce(int quizId) async {
    final rows = await (select(questions)
          ..where((q) => q.quizId.equals(quizId))
          ..orderBy([(t) => OrderingTerm.asc(t.id)]))
        .get();
    return rows
        .map((row) => QuizQuestion(
              prompt: row.prompt,
              options: List<String>.from(jsonDecode(row.optionsJson) as List),
              correctIndex: row.correctIndex,
              explanation: row.explanation,
            ))
        .toList();
  }

  Future<String> getUniqueSectionTitle(String desiredTitle) async {
    final trimmed = desiredTitle.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError('Section title cannot be empty');
    }

    final existing = await (select(quizSections)..addColumns([quizSections.title])).get();
    final existingTitles = existing.map((s) => s.title).toSet();
    if (!existingTitles.contains(trimmed)) return trimmed;

    var i = 1;
    while (true) {
      final candidate = i == 1 ? '$trimmed (Imported)' : '$trimmed (Imported $i)';
      if (!existingTitles.contains(candidate)) return candidate;
      i++;
    }
  }

  // --- Quiz Attempts ---
  Future<int> insertQuizAttempt({
    required int quizId,
    required DateTime startedAt,
    required DateTime endedAt,
    required int correctCount,
    required int totalCount,
  }) {
    return into(quizAttempts).insert(
      QuizAttemptsCompanion.insert(
        quizId: quizId,
        startedAt: startedAt,
        endedAt: endedAt,
        correctCount: correctCount,
        totalCount: totalCount,
      ),
    );
  }

  // --- Achievements (DB-backed, syncable) ---
  Future<void> ensureAchievementRow(String id) async {
    await into(achievements).insertOnConflictUpdate(
      AchievementsCompanion.insert(
        id: id,
        unlocked: const Value(false),
        totalStudiedSeconds: const Value(0),
        totalQuestionsAnswered: const Value(0),
        totalQuizSessions: const Value(0),
        totalQuestionsAdded: const Value(0),
      ),
    );
  }

  Future<Achievement?> getAchievementById(String id) {
    return (select(achievements)..where((a) => a.id.equals(id))).getSingleOrNull();
  }

  Future<void> unlockAchievement(String id, DateTime unlockedAt) async {
    await ensureAchievementRow(id);
    await (update(achievements)..where((a) => a.id.equals(id))).write(
      AchievementsCompanion(
        unlocked: const Value(true),
        unlockedAt: Value(unlockedAt),
      ),
    );
  }

  Future<void> incrementAchievementCounters({
    required String id,
    int studiedSeconds = 0,
    int questionsAnswered = 0,
    int quizSessions = 0,
    int questionsAdded = 0,
  }) async {
    await transaction(() async {
      await ensureAchievementRow(id);
      final row = await (select(achievements)..where((a) => a.id.equals(id))).getSingle();
      await (update(achievements)..where((a) => a.id.equals(id))).write(
        AchievementsCompanion(
          totalStudiedSeconds: Value(row.totalStudiedSeconds + studiedSeconds),
          totalQuestionsAnswered: Value(row.totalQuestionsAnswered + questionsAnswered),
          totalQuizSessions: Value(row.totalQuizSessions + quizSessions),
          totalQuestionsAdded: Value(row.totalQuestionsAdded + questionsAdded),
        ),
      );
    });
  }

  Future<int> getTotalAnsweredInDay(DateTime day) async {
    final startOfDay = DateTime(day.year, day.month, day.day);
    final endOfDay = startOfDay.add(const Duration(days: 1));
    final sumExp = quizAttempts.totalCount.sum();

    final q = selectOnly(quizAttempts)
      ..addColumns([sumExp])
      ..where(quizAttempts.endedAt.isBetweenValues(startOfDay, endOfDay));

    final rows = await q.get();
    if (rows.isEmpty) return 0;
    return rows.first.read(sumExp) ?? 0;
  }

  Future<int?> getLastAttemptAccuracyPercent(int quizId) async {
    final last = await (select(quizAttempts)
          ..where((a) => a.quizId.equals(quizId))
          ..orderBy([
            (a) => OrderingTerm.desc(a.endedAt),
            (a) => OrderingTerm.desc(a.id),
          ])
          ..limit(1))
        .getSingleOrNull();
    if (last == null) return null;
    if (last.totalCount <= 0) return 0;
    return ((last.correctCount / last.totalCount) * 100).round();
  }

  Future<int?> getPrevAttemptAccuracyPercent(int quizId) async {
    final rows = await (select(quizAttempts)
          ..where((a) => a.quizId.equals(quizId))
          ..orderBy([
            (a) => OrderingTerm.desc(a.endedAt),
            (a) => OrderingTerm.desc(a.id),
          ])
          ..limit(2))
        .get();
    if (rows.length < 2) return null;
    final prev = rows[1];
    if (prev.totalCount <= 0) return 0;
    return ((prev.correctCount / prev.totalCount) * 100).round();
  }

  Future<int> getBestStreakForAnyPack() async {
    final bestExp = quizzes.bestStreak.max();
    final q = selectOnly(quizzes)..addColumns([bestExp]);
    final rows = await q.get();
    if (rows.isEmpty) return 0;
    return rows.first.read(bestExp) ?? 0;
  }

  Stream<QuizAttempt?> watchLastAttemptForQuiz(int quizId) {
    return (select(quizAttempts)
          ..where((a) => a.quizId.equals(quizId))
          ..orderBy([
            (a) => OrderingTerm.desc(a.endedAt),
            (a) => OrderingTerm.desc(a.id),
          ])
          ..limit(1))
        .watchSingleOrNull();
  }

  Stream<int> watchAttemptCountForQuiz(int quizId) {
    final countExp = quizAttempts.id.count();
    final q = selectOnly(quizAttempts)
      ..addColumns([countExp])
      ..where(quizAttempts.quizId.equals(quizId));
    return q.watch().map((rows) => rows.first.read(countExp) ?? 0);
  }

  Stream<QuizAttempt?> watchBestAttemptForQuiz(int quizId) {
    return (select(quizAttempts)
          ..where((a) => a.quizId.equals(quizId))
          ..orderBy([
            (a) => OrderingTerm.desc(a.correctCount),
            (a) => OrderingTerm.asc(a.totalCount),
            (a) => OrderingTerm.desc(a.endedAt),
          ])
          ..limit(1))
        .watchSingleOrNull();
  }

  Stream<Map<int, QuizAttempt?>> watchLastAttemptsBySection(int sectionId) {
    final q = selectOnly(quizzes).join([
      leftOuterJoin(
        quizAttempts,
        quizAttempts.quizId.equalsExp(quizzes.id),
      ),
    ])
      ..addColumns([
        quizzes.id,
        quizAttempts.id,
        quizAttempts.quizId,
        quizAttempts.startedAt,
        quizAttempts.endedAt,
        quizAttempts.correctCount,
        quizAttempts.totalCount,
      ])
      ..where(quizzes.sectionId.equals(sectionId))
      ..orderBy([
        OrderingTerm.asc(quizzes.id),
        OrderingTerm.desc(quizAttempts.endedAt),
        OrderingTerm.desc(quizAttempts.id),
      ]);

    return q.watch().map((rows) {
      final map = <int, QuizAttempt?>{};
      for (final row in rows) {
        final quizIdValue = row.read(quizzes.id)!;
        if (map.containsKey(quizIdValue)) continue;

        final attemptId = row.read(quizAttempts.id);
        if (attemptId == null) {
          map[quizIdValue] = null;
          continue;
        }

        map[quizIdValue] = QuizAttempt(
          id: attemptId,
          quizId: row.read(quizAttempts.quizId)!,
          startedAt: row.read(quizAttempts.startedAt)!,
          endedAt: row.read(quizAttempts.endedAt)!,
          correctCount: row.read(quizAttempts.correctCount)!,
          totalCount: row.read(quizAttempts.totalCount)!,
        );
      }
      return map;
    });
  }

  // --- Progress Dashboard Data ---
  Stream<ProgressStats> watchProgressStats(int lastNDays) {
    final startDate = DateTime.now().subtract(Duration(days: lastNDays - 1));
    final startOfDay = DateTime(startDate.year, startDate.month, startDate.day);
    
    return (select(quizAttempts)
          ..where((a) => a.endedAt.isBiggerThanValue(startOfDay)))
        .watch()
        .map((attempts) {
          int totalQuestionsAnswered = 0;
          int totalWrongAnswers = 0;
          int totalStudyTimeMs = 0;
          
          for (final attempt in attempts) {
            totalQuestionsAnswered += attempt.totalCount;
            totalWrongAnswers += (attempt.totalCount - attempt.correctCount);
            totalStudyTimeMs += attempt.endedAt.difference(attempt.startedAt).inMilliseconds;
          }
          
          return ProgressStats(
            totalStudyTimeMs: totalStudyTimeMs,
            totalQuestionsAnswered: totalQuestionsAnswered,
            totalWrongAnswers: totalWrongAnswers,
          );
        });
  }

  Stream<int> watchQuestionsAddedCount(int lastNDays) {
    final startDate = DateTime.now().subtract(Duration(days: lastNDays - 1));
    final startOfDay = DateTime(startDate.year, startDate.month, startDate.day);
    
    final countExp = questions.id.count();
    final query = selectOnly(questions)
      ..addColumns([countExp])
      ..where(questions.createdAt.isBiggerThanValue(startOfDay));
    
    return query.watch().map((rows) {
      if (rows.isEmpty) return 0;
      return rows.first.read(countExp) ?? 0;
    });
  }

  Stream<List<DailyProgressData>> watchWeeklyProgressData() {
    final now = DateTime.now();
    final startOfWeek = DateTime(now.year, now.month, now.day - 6); // Last 7 days including today
    final startOfDay = DateTime(startOfWeek.year, startOfWeek.month, startOfWeek.day);
    
    // Get all attempts in the last 7 days
    return (select(quizAttempts)
          ..where((a) => a.endedAt.isBiggerThanValue(startOfDay)))
        .watch()
        .map((attempts) {
          // Group by date
          final Map<DateTime, int> dailyData = {};
          
          // Initialize all 7 days with 0
          for (int i = 0; i < 7; i++) {
            final date = DateTime(startOfWeek.year, startOfWeek.month, startOfWeek.day + i);
            dailyData[date] = 0;
          }
          
          // Sum questions answered per day
          for (final attempt in attempts) {
            final date = DateTime(
              attempt.endedAt.year,
              attempt.endedAt.month,
              attempt.endedAt.day,
            );
            if (dailyData.containsKey(date)) {
              dailyData[date] = (dailyData[date] ?? 0) + attempt.totalCount;
            }
          }
          
          // Convert to sorted list
          final sortedData = dailyData.entries.toList()
            ..sort((a, b) => a.key.compareTo(b.key));
          
          return sortedData.map((entry) => DailyProgressData(
            date: entry.key,
            questionsAnswered: entry.value,
          )).toList();
        });
  }

  Stream<List<DailyProgressData>> watchMonthlyProgressData() {
    final now = DateTime.now();
    final startOfMonth = DateTime(now.year, now.month, now.day - 29); // Last 30 days including today
    final startOfDay = DateTime(startOfMonth.year, startOfMonth.month, startOfMonth.day);
    
    // Get all attempts in the last 30 days
    return (select(quizAttempts)
          ..where((a) => a.endedAt.isBiggerThanValue(startOfDay)))
        .watch()
        .map((attempts) {
          // Group by date
          final Map<DateTime, int> dailyData = {};
          
          // Initialize all 30 days with 0
          for (int i = 0; i < 30; i++) {
            final date = DateTime(startOfDay.year, startOfDay.month, startOfDay.day + i);
            dailyData[date] = 0;
          }
          
          // Sum questions answered per day
          for (final attempt in attempts) {
            final date = DateTime(
              attempt.endedAt.year,
              attempt.endedAt.month,
              attempt.endedAt.day,
            );
            if (dailyData.containsKey(date)) {
              dailyData[date] = (dailyData[date] ?? 0) + attempt.totalCount;
            }
          }
          
          // Convert to sorted list
          final sortedData = dailyData.entries.toList()
            ..sort((a, b) => a.key.compareTo(b.key));
          
          return sortedData.map((entry) => DailyProgressData(
            date: entry.key,
            questionsAnswered: entry.value,
            day: entry.key.day,
          )).toList();
        });
  }

}

class ProgressStats {
  final int totalStudyTimeMs;
  final int totalQuestionsAnswered;
  final int totalWrongAnswers;

  const ProgressStats({
    required this.totalStudyTimeMs,
    required this.totalQuestionsAnswered,
    required this.totalWrongAnswers,
  });
}

class DailyProgressData {
  final DateTime date;
  final int questionsAnswered;
  final int? day;

  const DailyProgressData({
    required this.date,
    required this.questionsAnswered,
    this.day,
  });
}

class DailyStats {
  final int totalCorrect;
  final int totalQuestions;
  final int totalSessions;
  final int accuracy;
  final int avgTimePerQuestion;

  const DailyStats({
    required this.totalCorrect,
    required this.totalQuestions,
    required this.totalSessions,
    required this.accuracy,
    required this.avgTimePerQuestion,
  });
}

class WeakestPack {
  final int quizId;
  final String title;
  final int accuracy;
  final int sessions;

  const WeakestPack({
    required this.quizId,
    required this.title,
    required this.accuracy,
    required this.sessions,
  });
}

class ActiveTimerWithFolder {
  final ActiveTimerData activeTimer;
  final String folderName;

  ActiveTimerWithFolder({
    required this.activeTimer,
    required this.folderName,
  });
}

class QuizSectionWithCount {
  final int id;
  final String title;
  final int quizCount;
  final int questionCount;

  const QuizSectionWithCount({
    required this.id,
    required this.title,
    required this.quizCount,
    required this.questionCount,
  });
}

late AppDb appDb;