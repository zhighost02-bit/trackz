import 'package:flutter_test/flutter_test.dart';

import 'package:drift/drift.dart';

import 'package:drift/native.dart';

import '../lib/achievements_store.dart';

import '../lib/data/app_db.dart';

void main() {
  late AppDb testDb;
  late AchievementsStore achievementsStore;

  setUp(() async {
    testDb = AppDb(NativeDatabase.memory());
    achievementsStore = AchievementsStore.instance;
    await achievementsStore.init(testDb);
  });

  tearDown(() async {
    await testDb.close();
  });

  group('Achievement counters', () {
    test('addStudiedSeconds increments counter', () async {
      await achievementsStore.addStudiedSeconds(testDb, 100);
      final achievement = await testDb.getAchievementById('getting_warm');
      expect(achievement?.totalStudiedSeconds, 100);
    });

    test('addQuestionsAnswered increments counter', () async {
      await achievementsStore.addQuestionsAnswered(testDb, 50);
      final achievement = await testDb.getAchievementById('getting_warm');
      expect(achievement?.totalQuestionsAnswered, 50);
    });

    test('addQuestionsAdded increments counter', () async {
      await achievementsStore.addQuestionsAdded(testDb, 10);
      final achievement = await testDb.getAchievementById('builder');
      expect(achievement?.totalQuestionsAdded, 10);
    });
  });

  group('Achievement unlocks', () {
    test('Comeback unlocks on >20pp improvement', () async {
      // Create quiz and attempts
      final sectionId = await testDb.createSection('Test Section');
      final quizId = await testDb.createQuiz(sectionId, 'Test Quiz');

      // First attempt: 50% (5/10)
      await testDb.insertQuizAttempt(
        quizId: quizId,
        startedAt: DateTime.now().subtract(const Duration(hours: 1)),
        endedAt: DateTime.now().subtract(const Duration(minutes: 30)),
        correctCount: 5,
        totalCount: 10,
      );

      // Second attempt: 75% (15/20)
      await testDb.insertQuizAttempt(
        quizId: quizId,
        startedAt: DateTime.now(),
        endedAt: DateTime.now().add(const Duration(minutes: 10)),
        correctCount: 15,
        totalCount: 20,
      );

      await achievementsStore.addQuestionsAnswered(testDb, 20);

      final comeback = await testDb.getAchievementById('comeback');
      expect(comeback?.unlocked, true);
    });

    test('Clean Run unlocks on perfect attempt', () async {
      final sectionId = await testDb.createSection('Test Section');
      final quizId = await testDb.createQuiz(sectionId, 'Test Quiz');

      await testDb.insertQuizAttempt(
        quizId: quizId,
        startedAt: DateTime.now(),
        endedAt: DateTime.now().add(const Duration(minutes: 10)),
        correctCount: 10,
        totalCount: 10,
      );

      await achievementsStore.addQuestionsAnswered(testDb, 10);

      final cleanRun = await testDb.getAchievementById('clean_run');
      expect(cleanRun?.unlocked, true);
    });
  });
}
