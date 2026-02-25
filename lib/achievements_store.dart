import 'package:flutter/material.dart';
import 'package:drift/drift.dart';

import 'achievement_toast_service.dart';
import 'data/app_db.dart';

enum AchievementRarity { bronze, silver, gold, diamond }

class AchievementDef {
  final String id;
  final int? thresholdSeconds;
  final int? thresholdQuestions;
  final String title;
  final String description;
  final AchievementRarity rarity;
  final IconData icon;
  final int? threshold;
  final String unit;
  final bool showProgress;

  const AchievementDef({
    required this.id,
    this.thresholdSeconds,
    this.thresholdQuestions,
    required this.title,
    required this.description,
    required this.rarity,
    required this.icon,
    this.threshold,
    this.unit = '',
    this.showProgress = false,
  });
}

class AchievementsStore extends ChangeNotifier {
  static const String achievementIdGettingWarm = 'getting_warm';
  static const String achievementIdBuilder = 'builder';

  static const String achievementIdFocused = 'focused';
  static const String achievementIdCleanRun = 'clean_run';
  static const String achievementIdComeback = 'comeback';

  static const String achievementIdConsistent = 'consistent';
  static const String achievementIdPrecision = 'precision';

  static const String achievementIdMaster = 'master';
  static const String achievementIdWorkhorse = 'workhorse';

  static const List<AchievementDef> achievementDefs = [
    AchievementDef(
      id: achievementIdGettingWarm,
      title: 'Getting Warm',
      description: 'Complete 3 quiz sessions.',
      rarity: AchievementRarity.bronze,
      icon: Icons.local_fire_department,
      threshold: 3,
      unit: 'sessions',
      showProgress: true,
    ),
    AchievementDef(
      id: achievementIdBuilder,
      title: 'Builder',
      description: 'Add 20 questions to the app.',
      rarity: AchievementRarity.bronze,
      icon: Icons.construction,
      threshold: 20,
      unit: 'added',
      showProgress: true,
    ),
    AchievementDef(
      id: achievementIdFocused,
      title: 'Focused',
      description: 'Answer 50 questions in a single day.',
      rarity: AchievementRarity.silver,
      icon: Icons.center_focus_strong,
      threshold: 50,
      unit: 'in a day',
      showProgress: true,
    ),
    AchievementDef(
      id: achievementIdCleanRun,
      title: 'Clean Run',
      description: 'Complete one full pack with 100% correct.',
      rarity: AchievementRarity.silver,
      icon: Icons.verified,
    ),
    AchievementDef(
      id: achievementIdComeback,
      title: 'Comeback',
      description: 'Improve a pack score by +20% compared to previous attempt.',
      rarity: AchievementRarity.silver,
      icon: Icons.trending_up,
    ),
    AchievementDef(
      id: achievementIdConsistent,
      title: 'Consistent',
      description: 'Study 7 consecutive days.',
      rarity: AchievementRarity.gold,
      icon: Icons.calendar_month,
    ),
    AchievementDef(
      id: achievementIdPrecision,
      title: 'Precision',
      description: 'Maintain ≥85% accuracy across 5 consecutive sessions.',
      rarity: AchievementRarity.gold,
      icon: Icons.gps_fixed,
    ),
    AchievementDef(
      id: achievementIdMaster,
      title: 'Master',
      description: 'Reach Best Streak ≥ 20 in any pack.',
      rarity: AchievementRarity.diamond,
      icon: Icons.workspace_premium,
    ),
    AchievementDef(
      id: achievementIdWorkhorse,
      title: 'Workhorse',
      description: 'Answer 1,000 total questions (lifetime).',
      rarity: AchievementRarity.diamond,
      icon: Icons.fitness_center,
      threshold: 1000,
      unit: 'answered',
      showProgress: true,
    ),
  ];

  static final AchievementsStore instance = AchievementsStore._();

  AchievementsStore._();

  bool _loaded = false;
  int _totalStudiedSeconds = 0;
  int _totalQuestionsAnswered = 0;
  int _totalQuizSessions = 0;
  int _totalQuestionsAdded = 0;
  final Map<String, bool> _unlocked = {};
  final Map<String, DateTime?> _unlockedAt = {};

  bool get loaded => _loaded;
  int get totalStudiedSeconds => _totalStudiedSeconds;
  int get totalQuestionsAnswered => _totalQuestionsAnswered;
  int get totalQuizSessions => _totalQuizSessions;
  int get totalQuestionsAdded => _totalQuestionsAdded;

  bool isUnlocked(String achievementId) => _unlocked[achievementId] ?? false;

  AchievementDef? defForId(String achievementId) {
    for (final d in achievementDefs) {
      if (d.id == achievementId) return d;
    }
    return null;
  }

  DateTime? unlockedAt(String achievementId) => _unlockedAt[achievementId];

  Future<void> init(AppDb appDb) async {
    await _loadFromDb(appDb);
  }

  Future<void> _loadFromDb(AppDb appDb) async {
    for (final def in achievementDefs) {
      await appDb.ensureAchievementRow(def.id);
    }

    // Use one row (getting_warm) as the canonical counter holder.
    final countersRow = await appDb.getAchievementById(achievementIdGettingWarm);
    _totalStudiedSeconds = countersRow?.totalStudiedSeconds ?? 0;
    _totalQuestionsAnswered = countersRow?.totalQuestionsAnswered ?? 0;
    _totalQuizSessions = countersRow?.totalQuizSessions ?? 0;
    _totalQuestionsAdded = countersRow?.totalQuestionsAdded ?? 0;

    for (final def in achievementDefs) {
      final row = await appDb.getAchievementById(def.id);
      _unlocked[def.id] = row?.unlocked ?? false;
      _unlockedAt[def.id] = row?.unlockedAt;
    }

    _loaded = true;
    await checkAndUnlockAll(appDb, emitNewUnlocks: false);
    notifyListeners();
  }

  Future<List<String>> addStudiedSeconds(AppDb appDb, int seconds) async {
    if (seconds <= 0) return <String>[];
    await appDb.incrementAchievementCounters(id: achievementIdGettingWarm, studiedSeconds: seconds);
    _totalStudiedSeconds += seconds;
    final newlyUnlocked = await checkAndUnlockAll(appDb, emitNewUnlocks: true);
    notifyListeners();
    return newlyUnlocked;
  }

  Future<List<String>> addQuestionsAnswered(AppDb appDb, int questions) async {
    if (questions <= 0) return <String>[];
    await appDb.incrementAchievementCounters(id: achievementIdGettingWarm, questionsAnswered: questions, quizSessions: 1);
    _totalQuestionsAnswered += questions;
    _totalQuizSessions += 1;
    final newlyUnlocked = await checkAndUnlockAll(appDb, emitNewUnlocks: true);
    notifyListeners();
    return newlyUnlocked;
  }

  Future<List<String>> addQuestionsAdded(AppDb appDb, int questions) async {
    if (questions <= 0) return <String>[];
    await appDb.incrementAchievementCounters(id: achievementIdGettingWarm, questionsAdded: questions);
    _totalQuestionsAdded += questions;
    final newlyUnlocked = await checkAndUnlockAll(appDb, emitNewUnlocks: true);
    notifyListeners();
    return newlyUnlocked;
  }

  Future<List<String>> checkAndUnlockAll(AppDb appDb, {required bool emitNewUnlocks}) async {
    final now = DateTime.now();
    final newlyUnlocked = <String>[];

    Future<void> unlock(String id) async {
      final def = defForId(id);
      if (def == null) return;
      await appDb.unlockAchievement(id, now);
      _unlocked[id] = true;
      _unlockedAt[id] = now;
      if (emitNewUnlocks) {
        newlyUnlocked.add(id);
        AchievementToastService.show(def);
      }
    }

    if (!isUnlocked(achievementIdGettingWarm) && _totalQuizSessions >= 3) {
      await unlock(achievementIdGettingWarm);
    }

    if (!isUnlocked(achievementIdBuilder) && _totalQuestionsAdded >= 20) {
      await unlock(achievementIdBuilder);
    }

    if (!isUnlocked(achievementIdWorkhorse) && _totalQuestionsAnswered >= 1000) {
      await unlock(achievementIdWorkhorse);
    }

    if (!isUnlocked(achievementIdFocused)) {
      final answeredToday = await appDb.getTotalAnsweredInDay(DateTime.now());
      if (answeredToday >= 50) {
        await unlock(achievementIdFocused);
      }
    }

    if (!isUnlocked(achievementIdCleanRun)) {
      // If any pack has a perfect attempt (100% correct).
      // This is a coarse check: iterate quizzes quickly by scanning attempts.
      final anyPerfect = await (appDb.select(appDb.quizAttempts)
            ..where((a) => a.correctCount.equalsExp(a.totalCount))
            ..limit(1))
          .get();
      if (anyPerfect.isNotEmpty) {
        await unlock(achievementIdCleanRun);
      }
    }

    if (!isUnlocked(achievementIdComeback)) {
      // If latest attempt improved over previous by >= 20 percentage points for any quiz.
      final quizzes = await appDb.getSections().first;
      for (final section in quizzes) {
        final packs = await appDb.getQuizzesBySectionOnce(section.id);
        for (final q in packs) {
          final last = await appDb.getLastAttemptAccuracyPercent(q.id);
          final prev = await appDb.getPrevAttemptAccuracyPercent(q.id);
          if (last != null && prev != null && (last - prev) >= 20) {
            await unlock(achievementIdComeback);
            break;
          }
        }
        if (isUnlocked(achievementIdComeback)) break;
      }
    }

    if (!isUnlocked(achievementIdMaster)) {
      final best = await appDb.getBestStreakForAnyPack();
      if (best >= 20) {
        await unlock(achievementIdMaster);
      }
    }

    // The following two require more context than currently stored in DB:
    // - Consistent: 7 consecutive days (needs day-level study activity)
    // - Precision: >=85% across 5 consecutive sessions (needs ordering of attempts)
    // These are evaluated via quizAttempts timestamps.

    if (!isUnlocked(achievementIdPrecision)) {
      final attempts = await (appDb.select(appDb.quizAttempts)
            ..orderBy([
              (a) => OrderingTerm.desc(a.endedAt),
              (a) => OrderingTerm.desc(a.id),
            ])
            ..limit(50))
          .get();

      int consec = 0;
      for (final a in attempts) {
        if (a.totalCount <= 0) {
          consec = 0;
          continue;
        }
        final pct = (a.correctCount / a.totalCount) * 100;
        if (pct >= 85) {
          consec++;
          if (consec >= 5) {
            await unlock(achievementIdPrecision);
            break;
          }
        } else {
          consec = 0;
        }
      }
    }

    if (!isUnlocked(achievementIdConsistent)) {
      final nowDay = DateTime.now();
      final sessions = await appDb.getSessionsInRange(
        DateTime(nowDay.year, nowDay.month, nowDay.day).subtract(const Duration(days: 30)),
        DateTime(nowDay.year, nowDay.month, nowDay.day).add(const Duration(days: 1)),
      );
      final daysWithStudy = <DateTime>{};
      for (final s in sessions) {
        daysWithStudy.add(DateTime(s.startAt.year, s.startAt.month, s.startAt.day));
      }
      int streak = 0;
      for (int i = 0; i < 30; i++) {
        final d = DateTime(nowDay.year, nowDay.month, nowDay.day).subtract(Duration(days: i));
        final day = DateTime(d.year, d.month, d.day);
        if (daysWithStudy.contains(day)) {
          streak++;
          if (streak >= 7) {
            await unlock(achievementIdConsistent);
            break;
          }
        } else {
          break;
        }
      }
    }

    return newlyUnlocked;
  }
}
