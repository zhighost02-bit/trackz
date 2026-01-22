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

          final achievements = [
            (
              id: AchievementsStore.achievementIdStudy7Seconds,
              title: '7 Seconds Studied',
              description: 'Accumulate 7 seconds of study time.',
              icon: Icons.bolt,
            ),
            (
              id: AchievementsStore.achievementIdStudy10Seconds,
              title: '10 Seconds Studied',
              description: 'Accumulate 10 seconds of study time.',
              icon: Icons.emoji_events,
            ),
            (
              id: AchievementsStore.achievementIdStudy15Seconds,
              title: '15 Seconds Studied',
              description: 'Accumulate 15 seconds of study time.',
              icon: Icons.star,
            ),
            (
              id: AchievementsStore.achievementIdStudy20Seconds,
              title: '20 Seconds Studied',
              description: 'Accumulate 20 seconds of study time.',
              icon: Icons.timer,
            ),
          ];

          return ListView(
            padding: const EdgeInsets.all(16),
            children: achievements.map((a) {
              final unlocked = store.isUnlocked(a.id);
              final unlockedAt = store.unlockedAt(a.id);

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
                              color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.15),
                            ),
                            alignment: Alignment.center,
                            child: Icon(
                              a.icon,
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
                                  a.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  a.description,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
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
