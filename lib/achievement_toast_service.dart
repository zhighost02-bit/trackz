import 'package:flutter/material.dart';
import 'achievements_store.dart';

class AchievementToastService {
  static GlobalKey<NavigatorState>? navKey;

  static void init(GlobalKey<NavigatorState> key) => navKey = key;

  static void show(AchievementDef def) {
    final overlay = AchievementToastService.navKey?.currentState?.overlay;
    if (overlay == null) return;

    // Create a standalone widget for the toast
    OverlayEntry? entry;
    entry = OverlayEntry(
      builder: (context) => _AchievementToastWidget(def: def, entry: entry!),
    );

    overlay.insert(entry);
  }
}

class _AchievementToastWidget extends StatefulWidget {
  final AchievementDef def;
  final OverlayEntry entry;

  const _AchievementToastWidget({required this.def, required this.entry});

  @override
  State<_AchievementToastWidget> createState() => _AchievementToastWidgetState();
}

class _AchievementToastWidgetState extends State<_AchievementToastWidget>
    with SingleTickerProviderStateMixin {
  late final AnimationController controller;

  @override
  void initState() {
    super.initState();
    controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 260),
      reverseDuration: const Duration(milliseconds: 260),
    );

    // Start animation and auto-dismiss
    controller.forward().then((_) {
      Future.delayed(const Duration(seconds: 5), () {
        if (mounted) {
          controller.reverse().then((_) {
            if (mounted) {
              widget.entry.remove();
            }
          });
        }
      });
    });
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  Color _trophyColorForRarity(AchievementRarity rarity) {
    switch (rarity) {
      case AchievementRarity.bronze:
        return const Color(0xFFCD7F32);
      case AchievementRarity.silver:
        return const Color(0xFFC0C0C0);
      case AchievementRarity.gold:
        return const Color(0xFFD4AF37);
      case AchievementRarity.diamond:
        return const Color(0xFFB9F2FF);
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

  @override
  Widget build(BuildContext context) {
    final title = widget.def.title;
    final rarity = widget.def.rarity;

    final slide = Tween<Offset>(begin: const Offset(1, 0), end: Offset.zero).animate(
      CurvedAnimation(parent: controller, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic),
    );
    final fade = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(parent: controller, curve: Curves.easeOut, reverseCurve: Curves.easeIn),
    );

    final decoration = BoxDecoration(
      borderRadius: BorderRadius.circular(16),
      color: Theme.of(context).brightness == Brightness.dark
          ? Colors.grey.shade800.withValues(alpha: 0.95)
          : Colors.white.withValues(alpha: 0.95),
      boxShadow: [
        BoxShadow(
          color: Theme.of(context).brightness == Brightness.dark
              ? Colors.black.withValues(alpha: 0.35)
              : Colors.black.withValues(alpha: 0.18),
          blurRadius: 10,
          offset: const Offset(0, 4),
        ),
      ],
      border: Border.all(
        color: Theme.of(context).brightness == Brightness.dark
            ? Colors.grey.shade700
            : Colors.grey.shade200,
        width: 1,
      ),
    );

    return Positioned(
      top: 16,
      right: 16,
      child: SafeArea(
        child: SlideTransition(
          position: slide,
          child: FadeTransition(
            opacity: fade,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 360, minWidth: 280),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () {
                    // Navigate to achievements screen
                    AchievementToastService.navKey?.currentState?.pushNamed('/achievements');
                  },
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    decoration: decoration,
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                            gradient: LinearGradient(
                              colors: [
                                Theme.of(context).colorScheme.primary,
                                Theme.of(context).colorScheme.primary.withValues(alpha: 0.8),
                              ],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                          ),
                          alignment: Alignment.center,
                          child: Stack(
                            clipBehavior: Clip.none,
                            children: [
                              const Positioned.fill(
                                child: Align(
                                  alignment: Alignment.center,
                                  child: Icon(Icons.emoji_events, color: Colors.white, size: 22),
                                ),
                              ),
                              Positioned(
                                right: -6,
                                top: -6,
                                child: Container(
                                  width: 18,
                                  height: 18,
                                  decoration: BoxDecoration(
                                    color: _trophyColorForRarity(rarity),
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: Theme.of(context).brightness == Brightness.dark
                                          ? Colors.grey.shade900.withValues(alpha: 0.6)
                                          : Colors.white.withValues(alpha: 0.9),
                                      width: 1,
                                    ),
                                  ),
                                  alignment: Alignment.center,
                                  child: Icon(
                                    _trophyIconForRarity(rarity),
                                    size: 12,
                                    color: Colors.black.withValues(alpha: 0.75),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Achievement Unlocked',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                  color: Theme.of(context).brightness == Brightness.dark
                                      ? Colors.grey.shade300
                                      : Colors.grey.shade700,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.2,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  color: Theme.of(context).brightness == Brightness.dark
                                      ? Colors.white
                                      : Colors.black87,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
