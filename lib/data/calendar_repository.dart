import 'app_db.dart';

class CalendarRepository {
  final AppDb _db;

  CalendarRepository(this._db);

  Stream<Map<int, int>> watchTotalsByDayInMonth(int year, int month) {
    final start = DateTime(year, month, 1);
    final end = DateTime(year, month + 1, 1);

    return _db.watchSessionsInRange(start, end).map((sessions) {
      final totalsByDate = _totalsPerDay(sessions: sessions, rangeStart: start, rangeEnd: end);
      final out = <int, int>{};
      for (final entry in totalsByDate.entries) {
        out[entry.key.day] = entry.value;
      }
      return out;
    });
  }

  Stream<Map<DateTime, int>> watchTotalsPerDay({
    required DateTime start,
    required DateTime end,
  }) {
    return _db.watchSessionsInRange(start, end).map((sessions) {
      return _totalsPerDay(sessions: sessions, rangeStart: start, rangeEnd: end);
    });
  }

  Stream<int> watchTotalSecondsForDate(DateTime date) {
    final start = DateTime(date.year, date.month, date.day);
    final end = start.add(const Duration(days: 1));

    return watchTotalsPerDay(start: start, end: end).map((m) {
      return m[start] ?? 0;
    });
  }

  Stream<List<StudySession>> watchSessionsForDay(DateTime date) {
    final start = DateTime(date.year, date.month, date.day);
    final end = start.add(const Duration(days: 1));
    return _db.watchSessionsInRange(start, end);
  }

  Map<DateTime, int> _totalsPerDay({
    required List<StudySession> sessions,
    required DateTime rangeStart,
    required DateTime rangeEnd,
  }) {
    final totals = <DateTime, int>{};

    for (final s in sessions) {
      final startAt = s.startAt;
      final endAt = s.endAt;

      final clampedStart = startAt.isBefore(rangeStart) ? rangeStart : startAt;
      final clampedEnd = endAt.isAfter(rangeEnd) ? rangeEnd : endAt;

      if (!clampedEnd.isAfter(clampedStart)) {
        continue;
      }

      var cursor = clampedStart;
      while (cursor.isBefore(clampedEnd)) {
        final dayStart = DateTime(cursor.year, cursor.month, cursor.day);
        final nextDayStart = dayStart.add(const Duration(days: 1));

        final chunkEnd = clampedEnd.isBefore(nextDayStart) ? clampedEnd : nextDayStart;
        final seconds = chunkEnd.difference(cursor).inSeconds;

        if (seconds > 0) {
          totals[dayStart] = (totals[dayStart] ?? 0) + seconds;
        }

        cursor = chunkEnd;
      }
    }

    return totals;
  }
}
