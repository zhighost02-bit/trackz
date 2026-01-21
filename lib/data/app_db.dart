import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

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

@DriftDatabase(tables: [Folders, StudySessions, ActiveTimer])
class AppDb extends _$AppDb {
  AppDb() : super(LazyDatabase(() async {
        final dbFolder = await getApplicationDocumentsDirectory();
        final file = File(p.join(dbFolder.path, 'study_tracker.sqlite'));
        return NativeDatabase(file);
      }));

  @override
  int get schemaVersion => 3;

  @override
  MigrationStrategy get migration {
    return MigrationStrategy(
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
          ..where((s) => s.startAt.isBetweenValues(start, end))
          ..orderBy([(t) => OrderingTerm.asc(t.startAt)]))
        .watch();
  }
}

class ActiveTimerWithFolder {
  final ActiveTimerData activeTimer;
  final String folderName;

  ActiveTimerWithFolder({
    required this.activeTimer,
    required this.folderName,
  });
}

final appDb = AppDb();
    