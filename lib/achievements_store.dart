import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum AchievementRarity { bronze, silver, gold, diamond }

class AchievementDef {
  final String id;
  final int thresholdSeconds;
  final String title;
  final String description;
  final AchievementRarity rarity;
  final IconData icon;

  const AchievementDef({
    required this.id,
    required this.thresholdSeconds,
    required this.title,
    required this.description,
    required this.rarity,
    required this.icon,
  });
}

class AchievementsStore extends ChangeNotifier {
  static const String achievementIdStudy7Seconds = 'study_7_seconds';
  static const String achievementIdStudy10Seconds = 'study_10_seconds';
  static const String achievementIdStudy15Seconds = 'study_15_seconds';
  static const String achievementIdStudy20Seconds = 'study_20_seconds';

  static const List<AchievementDef> achievementDefs = [
    AchievementDef(
      id: achievementIdStudy7Seconds,
      thresholdSeconds: 7,
      title: '7 Seconds Studied',
      description: 'Accumulate 7 seconds of study time.',
      rarity: AchievementRarity.bronze,
      icon: Icons.bolt,
    ),
    AchievementDef(
      id: achievementIdStudy10Seconds,
      thresholdSeconds: 10,
      title: '10 Seconds Studied',
      description: 'Accumulate 10 seconds of study time.',
      rarity: AchievementRarity.silver,
      icon: Icons.emoji_events,
    ),
    AchievementDef(
      id: achievementIdStudy15Seconds,
      thresholdSeconds: 15,
      title: '15 Seconds Studied',
      description: 'Accumulate 15 seconds of study time.',
      rarity: AchievementRarity.gold,
      icon: Icons.star,
    ),
    AchievementDef(
      id: achievementIdStudy20Seconds,
      thresholdSeconds: 20,
      title: '20 Seconds Studied',
      description: 'Accumulate 20 seconds of study time.',
      rarity: AchievementRarity.diamond,
      icon: Icons.timer,
    ),
  ];

  static const String _keyTotalStudiedSeconds = 'total_studied_seconds';
  static const String _keyUnlockedPrefix = 'achievement_unlocked_';
  static const String _keyUnlockedAtPrefix = 'achievement_unlocked_at_';

  static final AchievementsStore instance = AchievementsStore._();

  AchievementsStore._() {
    _loadFromPrefs();
  }

  bool _loaded = false;
  int _totalStudiedSeconds = 0;
  final Map<String, bool> _unlocked = {};
  final Map<String, int?> _unlockedAtMillis = {};

  bool get loaded => _loaded;
  int get totalStudiedSeconds => _totalStudiedSeconds;

  bool isUnlocked(String achievementId) => _unlocked[achievementId] ?? false;

  AchievementDef? defForId(String achievementId) {
    for (final d in achievementDefs) {
      if (d.id == achievementId) return d;
    }
    return null;
  }

  DateTime? unlockedAt(String achievementId) {
    final ms = _unlockedAtMillis[achievementId];
    return ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms);
  }

  Future<void> _loadFromPrefs() async {
    final prefs = await SharedPreferences.getInstance();

    _totalStudiedSeconds = prefs.getInt(_keyTotalStudiedSeconds) ?? 0;

    for (final def in achievementDefs) {
      final id = def.id;
      _unlocked[id] = prefs.getBool('$_keyUnlockedPrefix$id') ?? false;
      _unlockedAtMillis[id] = prefs.getInt('$_keyUnlockedAtPrefix$id');
    }

    _loaded = true;

    await _checkAndUnlockAchievements(prefs, emitNewUnlocks: false);
    notifyListeners();
  }

  Future<List<String>> addStudiedSeconds(int seconds) async {
    if (seconds <= 0) return <String>[];

    final prefs = await SharedPreferences.getInstance();
    _totalStudiedSeconds += seconds;
    await prefs.setInt(_keyTotalStudiedSeconds, _totalStudiedSeconds);

    final newlyUnlocked = await _checkAndUnlockAchievements(prefs, emitNewUnlocks: true);
    notifyListeners();
    return newlyUnlocked;
  }

  Future<List<String>> _checkAndUnlockAchievements(
    SharedPreferences prefs, {
    required bool emitNewUnlocks,
  }) async {
    if (_totalStudiedSeconds <= 0) return <String>[];

    final now = DateTime.now().millisecondsSinceEpoch;
    final newlyUnlocked = <String>[];
    for (final def in achievementDefs) {
      final id = def.id;
      final threshold = def.thresholdSeconds;

      if (isUnlocked(id)) continue;
      if (_totalStudiedSeconds < threshold) continue;

      _unlocked[id] = true;
      _unlockedAtMillis[id] = now;

      await prefs.setBool('$_keyUnlockedPrefix$id', true);
      await prefs.setInt('$_keyUnlockedAtPrefix$id', now);

      if (emitNewUnlocks) {
        newlyUnlocked.add(id);
      }
    }

    return newlyUnlocked;
  }
}
