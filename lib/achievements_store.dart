import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AchievementsStore extends ChangeNotifier {
  static const String achievementIdStudy7Seconds = 'study_7_seconds';
  static const String achievementIdStudy10Seconds = 'study_10_seconds';
  static const String achievementIdStudy15Seconds = 'study_15_seconds';
  static const String achievementIdStudy20Seconds = 'study_20_seconds';

  static const List<Map<String, Object>> achievementDefs = [
    {
      'id': achievementIdStudy7Seconds,
      'thresholdSeconds': 7,
    },
    {
      'id': achievementIdStudy10Seconds,
      'thresholdSeconds': 10,
    },
    {
      'id': achievementIdStudy15Seconds,
      'thresholdSeconds': 15,
    },
    {
      'id': achievementIdStudy20Seconds,
      'thresholdSeconds': 20,
    },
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

  DateTime? unlockedAt(String achievementId) {
    final ms = _unlockedAtMillis[achievementId];
    return ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms);
  }

  Future<void> _loadFromPrefs() async {
    final prefs = await SharedPreferences.getInstance();

    _totalStudiedSeconds = prefs.getInt(_keyTotalStudiedSeconds) ?? 0;

    for (final def in achievementDefs) {
      final id = def['id'] as String;
      _unlocked[id] = prefs.getBool('$_keyUnlockedPrefix$id') ?? false;
      _unlockedAtMillis[id] = prefs.getInt('$_keyUnlockedAtPrefix$id');
    }

    _loaded = true;

    await _checkAndUnlockAchievements(prefs);
    notifyListeners();
  }

  Future<void> addStudiedSeconds(int seconds) async {
    if (seconds <= 0) return;

    final prefs = await SharedPreferences.getInstance();
    _totalStudiedSeconds += seconds;
    await prefs.setInt(_keyTotalStudiedSeconds, _totalStudiedSeconds);

    await _checkAndUnlockAchievements(prefs);
    notifyListeners();
  }

  Future<void> _checkAndUnlockAchievements(SharedPreferences prefs) async {
    if (_totalStudiedSeconds <= 0) return;

    final now = DateTime.now().millisecondsSinceEpoch;
    for (final def in achievementDefs) {
      final id = def['id'] as String;
      final threshold = def['thresholdSeconds'] as int;

      if (isUnlocked(id)) continue;
      if (_totalStudiedSeconds < threshold) continue;

      _unlocked[id] = true;
      _unlockedAtMillis[id] = now;

      await prefs.setBool('$_keyUnlockedPrefix$id', true);
      await prefs.setInt('$_keyUnlockedAtPrefix$id', now);
    }
  }
}
