import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'achievements_store.dart';
import 'data/app_db.dart';

class AchievementsScreen extends StatefulWidget {
  const AchievementsScreen({super.key});

  @override
  State<AchievementsScreen> createState() => _AchievementsScreenState();
}

class _AchievementsScreenState extends State<AchievementsScreen> {

  String _formatDate(DateTime dt) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${dt.year}-${two(dt.month)}-${two(dt.day)} ${two(dt.hour)}:${two(dt.minute)}';
  }

  String _formatDateOnly(DateTime dt) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${dt.year}-${two(dt.month)}-${two(dt.day)}';
  }

  String _formatTimeOnly(DateTime dt) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(dt.hour)}:${two(dt.minute)}';
  }

  int _rarityRank(AchievementRarity rarity) {
    switch (rarity) {
      case AchievementRarity.diamond:
        return 4;
      case AchievementRarity.gold:
        return 3;
      case AchievementRarity.silver:
        return 2;
      case AchievementRarity.bronze:
        return 1;
    }
  }

  IconData _trophyIconForRarity(AchievementRarity rarity) {
    switch (rarity) {
      case AchievementRarity.diamond:
        return Icons.workspace_premium;
      case AchievementRarity.gold:
      case AchievementRarity.silver:
      case AchievementRarity.bronze:
        return Icons.emoji_events;
    }
  }

  Color _trophyColorForRarity(AchievementRarity rarity) {
    switch (rarity) {
      case AchievementRarity.bronze:
        return const Color(0xFFCD7F32);
      case AchievementRarity.silver:
        return const Color(0xFFC0C0C0);
      case AchievementRarity.gold:
        return const Color(0xFFFFD700);
      case AchievementRarity.diamond:
        return const Color(0xFF4FC3F7);
    }
  }

  late int _dailyAnswered = 0;

  @override
  void initState() {
    super.initState();
    _loadDaily();
  }

  Future<void> _loadDaily() async {
    _dailyAnswered = await appDb.getTotalAnsweredInDay(DateTime.now());
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final overlayStyle =
        isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark;
    final gradient = isDark
        ? const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xFF121816),
              Color(0xFF0F1413),
            ],
          )
        : LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Colors.blue.shade50,
              Colors.white,
            ],
          );

    final originalContent = Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        title: const Text('Achievements'),
        centerTitle: true,
      ),
      body: AnimatedBuilder(
        animation: AchievementsStore.instance,
        builder: (context, _) {
          final store = AchievementsStore.instance;

          final defs = AchievementsStore.achievementDefs.toList()
            ..sort((a, b) {
              final aUnlocked = store.isUnlocked(a.id);
              final bUnlocked = store.isUnlocked(b.id);
              if (aUnlocked != bUnlocked) return aUnlocked ? 1 : -1; // locked first

              final rarityCmp = _rarityRank(b.rarity).compareTo(_rarityRank(a.rarity));
              if (rarityCmp != 0) return rarityCmp; // diamond -> bronze

              return a.threshold != null && b.threshold != null
                  ? a.threshold!.compareTo(b.threshold!)
                  : 0;
            });

          return ListView(
            padding: const EdgeInsets.all(16),
            children: defs.map((def) {
              final unlocked = store.isUnlocked(def.id);
              final unlockedAt = store.unlockedAt(def.id);

              final statusColor = unlocked
                  ? Colors.green
                  : (Theme.of(context).brightness == Brightness.dark
                      ? Colors.grey.shade400
                      : Colors.grey.shade700);
              final contentOpacity = unlocked ? 1.0 : 0.55;

              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Card(
                  elevation: 2,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  child: Opacity(
                    opacity: contentOpacity,
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(12),
                              color: _trophyColorForRarity(def.rarity).withValues(alpha: 0.18),
                            ),
                            alignment: Alignment.center,
                            child: Icon(
                              _trophyIconForRarity(def.rarity),
                              color: _trophyColorForRarity(def.rarity),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  def.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  def.description,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                if (!unlocked) ...[
                                  if (def.showProgress) ...[
                                    const SizedBox(height: 8),
                                    Builder(
                                      builder: (context) {
                                        final threshold = def.threshold ?? 1;
                                        int currentValue;
                                        if (def.id == 'getting_warm') {
                                          currentValue = store.totalQuizSessions;
                                        } else if (def.id == 'builder') {
                                          currentValue = store.totalQuestionsAdded;
                                        } else if (def.id == 'focused') {
                                          currentValue = _dailyAnswered;
                                        } else {
                                          currentValue = store.totalQuestionsAnswered;
                                        }
                                        final clamped = currentValue > threshold ? threshold : currentValue;
                                        final progress = threshold <= 0 ? 0.0 : (clamped / threshold).clamp(0.0, 1.0);
                                        return Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              'Progress: $clamped / $threshold ${def.unit}',
                                              style: TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w600,
                                                color: Theme.of(context).brightness == Brightness.dark
                                                    ? Colors.grey.shade300
                                                    : Colors.grey.shade700,
                                              ),
                                            ),
                                            const SizedBox(height: 6),
                                            ClipRRect(
                                              borderRadius: BorderRadius.circular(6),
                                              child: LinearProgressIndicator(
                                                value: progress,
                                                minHeight: 6,
                                                backgroundColor: Theme.of(context).brightness == Brightness.dark
                                                    ? Colors.grey.shade700
                                                    : Colors.grey.shade300,
                                                valueColor: AlwaysStoppedAnimation<Color>(
                                                  Theme.of(context).colorScheme.primary,
                                                ),
                                              ),
                                            ),
                                          ],
                                        );
                                      },
                                    ),
                                  ],
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                unlocked ? 'Unlocked' : 'Locked',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: statusColor,
                                ),
                              ),
                              if (unlocked && unlockedAt != null) ...[
                                const SizedBox(height: 6),
                                Text(
                                  _formatDateOnly(unlockedAt),
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: Theme.of(context).brightness == Brightness.dark
                                        ? Colors.grey.shade300
                                        : Colors.grey.shade700,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  _formatTimeOnly(unlockedAt),
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: Theme.of(context).brightness == Brightness.dark
                                        ? Colors.grey.shade300
                                        : Colors.grey.shade700,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          );
        },
      ),
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayStyle,
      child: Stack(
        children: [
          Positioned.fill(
            child: Container(
              decoration: BoxDecoration(
                gradient: gradient,
              ),
            ),
          ),
          originalContent,
        ],
      ),
    );
  }
}
