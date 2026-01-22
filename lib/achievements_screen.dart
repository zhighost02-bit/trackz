import 'package:flutter/material.dart';

import 'achievements_store.dart';

class AchievementsScreen extends StatelessWidget {
  const AchievementsScreen({super.key});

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

  IconData _iconForAchievementId(String id) {
    if (id == AchievementsStore.achievementIdStudy7Seconds) return Icons.bolt;
    if (id == AchievementsStore.achievementIdStudy10Seconds) return Icons.emoji_events;
    if (id == AchievementsStore.achievementIdStudy15Seconds) return Icons.star;
    if (id == AchievementsStore.achievementIdStudy20Seconds) return Icons.timer;
    return Icons.emoji_events;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Achievements'),
        centerTitle: true,
      ),
      body: AnimatedBuilder(
        animation: AchievementsStore.instance,
        builder: (context, _) {
          final store = AchievementsStore.instance;

          final totalStudied = store.totalStudiedSeconds;

          final defs = AchievementsStore.achievementDefs.toList()
            ..sort((a, b) {
              final aUnlocked = store.isUnlocked(a.id);
              final bUnlocked = store.isUnlocked(b.id);
              if (aUnlocked != bUnlocked) return aUnlocked ? 1 : -1; // locked first
              return a.thresholdSeconds.compareTo(b.thresholdSeconds);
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

              final threshold = def.thresholdSeconds;
              final clamped = totalStudied > threshold ? threshold : totalStudied;
              final progress = threshold <= 0 ? 0.0 : (clamped / threshold).clamp(0.0, 1.0);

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
                              color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.15),
                            ),
                            alignment: Alignment.center,
                            child: Icon(
                              _iconForAchievementId(def.id),
                              color: Theme.of(context).colorScheme.primary,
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
                                  'Accumulate ${def.thresholdSeconds} seconds of study time.',
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                if (!unlocked) ...[
                                  const SizedBox(height: 8),
                                  Text(
                                    'Progress: $clamped / $threshold sec',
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
  }
}
