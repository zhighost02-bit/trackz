import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'custom_timer_screen.dart';
import 'timer_manager.dart';
import 'todo_list_screen.dart';
import 'achievements_store.dart';
import 'folder_templates.dart';

/// ------------------------------
/// DATA MODEL
/// ------------------------------
class FolderNode {
  final String id;
  String name;
  String? parentId;

  bool isDone;
  int studiedSeconds; // direct time recorded on THIS folder (children handled by subtree sum)

  int order; // ordering among siblings
  bool isExpanded;

  FolderNode({
    required this.id,
    required this.name,
    this.parentId,
    this.isDone = false,
    this.studiedSeconds = 0,
    this.order = 0,
    this.isExpanded = true,
  });
}

/// ------------------------------
/// CONTROLLER / STATE
/// ------------------------------
class FolderTreeController extends ChangeNotifier {
  final Map<String, FolderNode> _nodes = {}; // id -> node
  int _idCounter = 0;

  /// Root nodes have parentId == null
  List<FolderNode> get roots => _childrenOf(null);

  int get totalFolderCount => _nodes.length;

  int get completedFolderCount => _nodes.values.where((n) => n.isDone).length;

  int get overallCompletionPercent {
    final total = totalFolderCount;
    if (total == 0) return 0;
    return ((completedFolderCount / total) * 100).round();
  }

  FolderNode? getById(String id) => _nodes[id];

  /// Create a main folder
  FolderNode createRoot(String name) {
    final node = FolderNode(
      id: _nextId(),
      name: name.trim().isEmpty ? 'New Folder' : name.trim(),
      parentId: null,
      order: roots.length,
    );
    _nodes[node.id] = node;
    notifyListeners();
    return node;
  }

  /// Create a subfolder under any node
  FolderNode createChild(String parentId, String name) {
    final siblings = _childrenOf(parentId);
    final node = FolderNode(
      id: _nextId(),
      name: name.trim().isEmpty ? 'New Folder' : name.trim(),
      parentId: parentId,
      order: siblings.length,
    );
    _nodes[node.id] = node;
    notifyListeners();
    return node;
  }

  void rename(String id, String newName) {
    final n = _nodes[id];
    if (n == null) return;
    final t = newName.trim();
    if (t.isEmpty) return;
    n.name = t;
    notifyListeners();
  }

  void toggleExpanded(String id) {
    final n = _nodes[id];
    if (n == null) return;
    n.isExpanded = !n.isExpanded;
    notifyListeners();
  }

  void toggleDone(String id) {
    final n = _nodes[id];
    if (n == null) return;

    // Only allow checking folders that have no children (leaf nodes)
    final children = _childrenOf(id);
    if (children.isNotEmpty) return; // Don't allow checking parent folders

    final newDoneState = !n.isDone;
    n.isDone = newDoneState;

    // When a leaf node changes, update all ancestors' completion status
    if (n.parentId != null) {
      _updateAncestorCompletion(n.parentId!);
    }

    notifyListeners();
  }

  void _updateAncestorCompletion(String parentId) {
    final parent = _nodes[parentId];
    if (parent == null) return;

    // Calculate if parent should be completed based on children's progress
    final children = _childrenOf(parentId);
    if (children.isEmpty) return;

    // Check if all children are 100% done
    bool allChildrenDone = true;
    for (final child in children) {
      if (!child.isDone) {
        allChildrenDone = false;
        break;
      }
    }

    // Update parent completion status
    bool parentWasDone = parent.isDone;
    parent.isDone = allChildrenDone;

    // If parent's completion status changed, update its ancestors too
    if (parent.isDone != parentWasDone && parent.parentId != null) {
      _updateAncestorCompletion(parent.parentId!);
    }
  }

  void _uncheckAllAncestors(String parentId) {
    final parent = _nodes[parentId];
    if (parent == null) return;

    parent.isDone = false; // Uncheck parent

    // Recursively uncheck all ancestors
    if (parent.parentId != null) {
      _uncheckAllAncestors(parent.parentId!);
    }
  }

  void _checkParentCompletion(String parentId) {
    final parent = _nodes[parentId];
    if (parent == null) return;

    // Check if all siblings (including this one) are done
    final siblings = _childrenOf(parentId);
    final allSiblingsDone = siblings.every((sibling) => sibling.isDone);

    if (allSiblingsDone && !parent.isDone) {
      parent.isDone = true;
      // Recursively check parent's parent if needed
      if (parent.parentId != null) {
        _checkParentCompletion(parent.parentId!);
      }
    }
  }

  void _setAllDescendantsDone(String parentId, bool done) {
    final children = _childrenOf(parentId);
    for (final child in children) {
      child.isDone = done;
      // Recursively set all descendants
      _setAllDescendantsDone(child.id, done);
    }
  }

  /// Move node to a different parent (or null for root).
  /// Also prevents cycles (cannot move into its own descendant).
  bool moveNode({required String id, required String? newParentId}) {
    final node = _nodes[id];
    if (node == null) return false;

    if (newParentId == id) return false;
    if (newParentId != null && _isDescendant(descendantId: newParentId, ancestorId: id)) {
      return false; // would create a cycle
    }

    final oldParentId = node.parentId;
    node.parentId = newParentId;

    // Re-pack orders in old parent
    _repackOrders(oldParentId);
    // Put at end of new parent
    node.order = _childrenOf(newParentId).length - 1;
    _repackOrders(newParentId);

    notifyListeners();
    return true;
  }

  /// Delete node and all descendants
  void deleteSubtree(String id) {
    final toDelete = <String>[];
    _collectSubtreeIds(id, toDelete);
    final parentId = _nodes[id]?.parentId;

    for (final did in toDelete) {
      _nodes.remove(did);
    }
    _repackOrders(parentId);
    notifyListeners();
  }

  /// Reorder within the same parent using visible flattened indices.
  /// This is used only for sibling-level reorder.
  void reorderSiblings({
    required String parentIdOrRootKey, // "ROOT" for root
    required int oldIndex,
    required int newIndex,
  }) {
    final parentId = parentIdOrRootKey == 'ROOT' ? null : parentIdOrRootKey;
    final siblings = _childrenOf(parentId);

    if (oldIndex < 0 || oldIndex >= siblings.length) return;
    if (newIndex < 0 || newIndex > siblings.length) return;

    if (newIndex > oldIndex) newIndex -= 1;

    final moved = siblings.removeAt(oldIndex);
    siblings.insert(newIndex, moved);

    for (int i = 0; i < siblings.length; i++) {
      siblings[i].order = i;
    }

    notifyListeners();
  }

  /// Add study time (seconds) to a folder.
  /// Parents automatically reflect it via subtree sum.
  void addStudySeconds(String id, int seconds) {
    final n = _nodes[id];
    if (n == null) return;
    if (seconds <= 0) return;
    n.studiedSeconds += seconds;
    notifyListeners();
  }

  /// ------------------------------
  /// COMPUTED: PROGRESS + TIME
  /// ------------------------------

  /// Progress is based on "done" checkboxes in the subtree:
  /// percent = doneCount / totalCount.
  /// - totalCount includes this node and all descendants
  /// - doneCount counts checked nodes only
  double progressOf(String id) {
    final counts = _doneCounts(id);
    final total = counts.total;
    if (total <= 0) return 0.0;
    // For weighted progress, convert back from done/total format
    return counts.done / total.toDouble();
  }

  /// Returns subtree sum of studied seconds
  int subtreeStudySeconds(String id) {
    final n = _nodes[id];
    if (n == null) return 0;
    int sum = n.studiedSeconds;
    for (final c in _childrenOf(id)) {
      sum += subtreeStudySeconds(c.id);
    }
    return sum;
  }

  /// Flatten visible nodes for rendering (respects expanded state)
  List<_VisibleRow> visibleRows() {
    final rows = <_VisibleRow>[];
    final rootList = roots;
    for (final r in rootList) {
      _appendVisible(rows, r, depth: 0);
    }
    return rows;
  }

  /// For the move dialog: list all nodes except the one being moved and its descendants.
  List<FolderNode> candidatesForMove(String movingId) {
    final forbidden = <String>[];
    _collectSubtreeIds(movingId, forbidden);
    final all = _nodes.values.toList()
      ..sort((a, b) {
        final ap = a.parentId ?? '';
        final bp = b.parentId ?? '';
        final pc = ap.compareTo(bp);
        if (pc != 0) return pc;
        return a.order.compareTo(b.order);
      });
    return all.where((n) => !forbidden.contains(n.id)).toList();
  }

  /// ------------------------------
  /// INTERNAL HELPERS
  /// ------------------------------
  String _nextId() => 'f_${_idCounter++}_${DateTime.now().microsecondsSinceEpoch}';

  List<FolderNode> _childrenOf(String? parentId) {
    final list = _nodes.values.where((n) => n.parentId == parentId).toList();
    list.sort((a, b) => a.order.compareTo(b.order));
    return list;
  }

  void _appendVisible(List<_VisibleRow> out, FolderNode node, {required int depth}) {
    out.add(_VisibleRow(nodeId: node.id, depth: depth));
    if (!node.isExpanded) return;
    for (final c in _childrenOf(node.id)) {
      _appendVisible(out, c, depth: depth + 1);
    }
  }

  void _collectSubtreeIds(String id, List<String> out) {
    out.add(id);
    for (final c in _childrenOf(id)) {
      _collectSubtreeIds(c.id, out);
    }
  }

  bool _isDescendant({required String descendantId, required String ancestorId}) {
    String? cur = _nodes[descendantId]?.parentId;
    while (cur != null) {
      if (cur == ancestorId) return true;
      cur = _nodes[cur]?.parentId;
    }
    return false;
  }

  void _repackOrders(String? parentId) {
    final siblings = _childrenOf(parentId);
    for (int i = 0; i < siblings.length; i++) {
      siblings[i].order = i;
    }
  }

  _DoneCounts _doneCounts(String id) {
    final n = _nodes[id];
    if (n == null) return const _DoneCounts(done: 0, total: 0);

    // For progress calculation, calculate weighted average of direct children
    final children = _childrenOf(id);

    if (children.isEmpty) {
      // Leaf node - return its own done state
      return _DoneCounts(done: n.isDone ? 1 : 0, total: 1);
    }

    // Parent node - average progress of all direct children
    double totalProgress = 0.0;
    int validChildren = 0;

    for (final c in children) {
      final childProgress = progressOf(c.id); // Get child's progress (0.0 to 1.0)
      totalProgress += childProgress;
      validChildren++;
    }

    if (validChildren == 0) {
      return const _DoneCounts(done: 0, total: 1);
    }

    // Convert average progress to done/total format for compatibility
    double avgProgress = totalProgress / validChildren;
    int doneEquivalent = (avgProgress * 100).round(); // Scale to 0-100
    int totalEquivalent = 100;

    return _DoneCounts(done: doneEquivalent, total: totalEquivalent);
  }
}

class _VisibleRow {
  final String nodeId;
  final int depth;
  _VisibleRow({required this.nodeId, required this.depth});
}

class _DoneCounts {
  final int done;
  final int total;
  const _DoneCounts({required this.done, required this.total});
}

class _StreakInfo {
  final int streakDays;
  final int todaySeconds;
  final int thresholdSeconds;

  const _StreakInfo({
    required this.streakDays,
    required this.todaySeconds,
    required this.thresholdSeconds,
  });
}

/// ------------------------------
/// UI: FOLDERS SCREEN
/// ------------------------------
class FoldersScreen extends StatefulWidget {
  final VoidCallback? onGoToAchievements;

  const FoldersScreen({
    super.key,
    this.onGoToAchievements,
  });

  @override
  State<FoldersScreen> createState() => _FoldersScreenState();
}

class _FoldersScreenState extends State<FoldersScreen> with TickerProviderStateMixin {
  late final FolderTreeController tree;

  // Optional: you can use this if you want periodic refresh for external changes.
  Timer? _ticker;

  final ScrollController _treeScrollController = ScrollController();

  final List<String> _achievementToastQueue = <String>[];
  bool _isAchievementToastShowing = false;
  static const int _maxQueuedAchievementToasts = 6;

  final ValueNotifier<int> _streakTick = ValueNotifier<int>(0);
  static const int _streakThresholdSeconds = 600;

  @override
  void initState() {
    super.initState();
    tree = FolderTreeController();

    // Set up callback to update folder time when timer completes
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final timerManager = context.read<TimerManager>();
      timerManager.onFolderTimeUpdate = (folderId, seconds) {
        if (seconds > 0) {
          AchievementsStore.instance.addStudiedSeconds(seconds).then((newlyUnlocked) {
            if (!mounted) return;
            _enqueueAchievementToast(newlyUnlocked);
          });
          tree.addStudySeconds(folderId, seconds);

          // Refresh AppBar badge/icon and any open streak dialog.
          _streakTick.value = _streakTick.value + 1;
        }
      };
    });

    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      // Not strictly necessary here, but kept safe if your timer updates come from elsewhere.
      if (!mounted) return;
      setState(() {});
    });
  }

  Future<void> _showImportFoldersDialog() async {
    final result = await showDialog<String>(
      context: context,
      builder: (context) {
        String selectedTemplateId = '';
        bool importing = false;

        return StatefulBuilder(
          builder: (context, setLocalState) {
            return Dialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              elevation: 12,
              child: Container(
                padding: const EdgeInsets.all(24),
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Choose a folder template',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 20),
                    // Template cards
                    ...FolderTemplates.all.map((template) {
                      final isSelected = selectedTemplateId == template.id;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Material(
                          color: Colors.transparent,
                          child: InkWell(
                            onTap: importing
                                ? null
                                : () {
                                    setLocalState(() => selectedTemplateId = template.id);
                                  },
                            borderRadius: BorderRadius.circular(16),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(16),
                                color: isSelected
                                    ? Theme.of(context).brightness == Brightness.dark
                                        ? const Color(0xFF1F2A27)
                                        : Colors.blue.withValues(alpha: 0.1)
                                    : Theme.of(context).brightness == Brightness.dark
                                        ? const Color(0xFF2A3431)
                                        : Colors.grey[50],
                                border: isSelected
                                    ? Border.all(
                                        color: Theme.of(context).colorScheme.primary,
                                        width: 2,
                                      )
                                    : null,
                                boxShadow: [
                                  BoxShadow(
                                    color: Theme.of(context).brightness == Brightness.dark
                                        ? Colors.black.withValues(alpha: 0.3)
                                        : Colors.black.withValues(alpha: 0.1),
                                    blurRadius: isSelected ? 8 : 4,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                              ),
                              child: Stack(
                                children: [
                                  Row(
                                    children: [
                                      // Leading icon in rounded square
                                      Container(
                                        padding: const EdgeInsets.all(10),
                                        decoration: BoxDecoration(
                                          borderRadius: BorderRadius.circular(10),
                                          gradient: LinearGradient(
                                            colors: [
                                              Theme.of(context).colorScheme.primary,
                                              Theme.of(context).colorScheme.primary.withValues(alpha: 0.8),
                                            ],
                                            begin: Alignment.topLeft,
                                            end: Alignment.bottomRight,
                                          ),
                                        ),
                                        child: Icon(
                                          _getTemplateIcon(template.id),
                                          color: Colors.white,
                                          size: 24,
                                        ),
                                      ),
                                      const SizedBox(width: 16),
                                      // Title and subtitle
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              template.title,
                                              style: TextStyle(
                                                fontSize: 16,
                                                fontWeight: FontWeight.w600,
                                                color: Theme.of(context).brightness == Brightness.dark
                                                    ? Colors.white
                                                    : Colors.black87,
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              template.description,
                                              style: TextStyle(
                                                fontSize: 14,
                                                color: Theme.of(context).brightness == Brightness.dark
                                                    ? Colors.grey[400]
                                                    : Colors.grey[600],
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                  // Check icon for selected state
                                  if (isSelected)
                                    Positioned(
                                      top: 8,
                                      right: 8,
                                      child: Container(
                                        padding: const EdgeInsets.all(4),
                                        decoration: BoxDecoration(
                                          color: Theme.of(context).colorScheme.primary,
                                          shape: BoxShape.circle,
                                        ),
                                        child: const Icon(
                                          Icons.check,
                                          color: Colors.white,
                                          size: 16,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                    const SizedBox(height: 24),
                    // Action buttons
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton(
                          onPressed: importing ? null : () => Navigator.of(context).pop(null),
                          child: const Text('Cancel'),
                        ),
                        const SizedBox(width: 12),
                        ElevatedButton(
                          onPressed: importing || selectedTemplateId.isEmpty
                              ? null
                              : () async {
                                  setLocalState(() => importing = true);
                                  await Future<void>.delayed(const Duration(milliseconds: 250));
                                  Navigator.of(context).pop(selectedTemplateId);
                                },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Theme.of(context).colorScheme.primary,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: importing
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                                  ),
                                )
                              : const Text('Import'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    if (!mounted) return;
    if (result == null) return;

    final template = FolderTemplates.all.firstWhere(
      (t) => t.id == result,
      orElse: () => FolderTemplates.medicalStudent,
    );

    await _importTemplate(template);
  }

  IconData _getTemplateIcon(String templateId) {
    switch (templateId) {
      case 'medical_student':
        return Icons.school;
      case 'computer_science':
        return Icons.computer;
      default:
        return Icons.folder;
    }
  }

  Future<void> _importTemplate(FolderTemplate template) async {
    for (final root in template.roots) {
      final createdRoot = tree.createRoot(root.name);
      // Ensure imported root starts collapsed
      createdRoot.isExpanded = false;
      _importTemplateChildren(parentId: createdRoot.id, children: root.children);
    }

    if (mounted) {
      setState(() {});

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${template.title} folders imported')),
      );
    }
  }

  void _importTemplateChildren({
    required String parentId,
    required List<FolderTemplateNode> children,
  }) {
    for (final child in children) {
      final created = tree.createChild(parentId, child.name);
      // Ensure imported child starts collapsed
      created.isExpanded = false;
      if (child.children.isNotEmpty) {
        _importTemplateChildren(parentId: created.id, children: child.children);
      }
    }
  }

  void _enqueueAchievementToast(List<String> newlyUnlockedIds) {
    if (newlyUnlockedIds.isEmpty) return;

    for (final id in newlyUnlockedIds) {
      if (_achievementToastQueue.contains(id)) continue;
      _achievementToastQueue.add(id);
    }

    while (_achievementToastQueue.length > _maxQueuedAchievementToasts) {
      _achievementToastQueue.removeAt(0);
    }

    _drainAchievementToastQueue();
  }

  Future<void> _drainAchievementToastQueue() async {
    if (_isAchievementToastShowing) return;
    if (_achievementToastQueue.isEmpty) return;

    _isAchievementToastShowing = true;
    try {
      while (_achievementToastQueue.isNotEmpty && mounted) {
        final achievementId = _achievementToastQueue.removeAt(0);
        await _showAchievementToast(achievementId);
      }
    } finally {
      _isAchievementToastShowing = false;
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

  Future<void> _showAchievementToast(String achievementId) async {
    final overlay = Overlay.of(context);
    if (overlay == null) return;

    final def = AchievementsStore.instance.defForId(achievementId);
    final title = def?.title ?? achievementId;
    final rarity = def?.rarity ?? AchievementRarity.bronze;

    final controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 260),
      reverseDuration: const Duration(milliseconds: 260),
    );

    final slide = Tween<Offset>(begin: const Offset(1, 0), end: Offset.zero).animate(
      CurvedAnimation(parent: controller, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic),
    );
    final fade = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(parent: controller, curve: Curves.easeOut, reverseCurve: Curves.easeIn),
    );

    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (context) {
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
                      onTap: widget.onGoToAchievements,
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
      },
    );

    overlay.insert(entry);
    await controller.forward();
    await Future<void>.delayed(const Duration(seconds: 5));
    if (mounted) {
      await controller.reverse();
    }
    entry.remove();
    controller.dispose();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _treeScrollController.dispose();
    tree.dispose();
    _streakTick.dispose();

    super.dispose();
  }

  String _dayKey(DateTime d) {
    final yyyy = d.year.toString().padLeft(4, '0');
    final mm = d.month.toString().padLeft(2, '0');
    final dd = d.day.toString().padLeft(2, '0');
    return 'daily_study_${yyyy}-${mm}-${dd}';
  }

  Future<_StreakInfo> _loadStreakInfo() async {
    final prefs = await SharedPreferences.getInstance();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    int todaySeconds = prefs.getInt(_dayKey(today)) ?? 0;

    int streak = 0;
    DateTime cursor = today;
    if ((prefs.getInt(_dayKey(cursor)) ?? 0) < _streakThresholdSeconds) {
      cursor = cursor.subtract(const Duration(days: 1));
    }

    while ((prefs.getInt(_dayKey(cursor)) ?? 0) >= _streakThresholdSeconds) {
      streak++;
      cursor = cursor.subtract(const Duration(days: 1));
    }

    return _StreakInfo(
      streakDays: streak,
      todaySeconds: todaySeconds,
      thresholdSeconds: _streakThresholdSeconds,
    );
  }

  void _showStreakDialog() {
    showDialog<void>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Streak'),
          content: ValueListenableBuilder<int>(
            valueListenable: _streakTick,
            builder: (context, _, __) {
              return FutureBuilder<_StreakInfo>(
                future: _loadStreakInfo(),
                builder: (context, snapshot) {
                  final info = snapshot.data;
                  if (info == null) {
                    return const SizedBox(
                      height: 64,
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }

                  final minutes = (info.todaySeconds / 60).floor();
                  final seconds = info.todaySeconds % 60;
                  final progress =
                      (info.todaySeconds / info.thresholdSeconds).clamp(0.0, 1.0).toDouble();

                  final metToday = info.todaySeconds >= info.thresholdSeconds;

                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${info.streakDays} day${info.streakDays == 1 ? '' : 's'}',
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          if (metToday)
                            Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: Icon(
                                Icons.check_circle,
                                color: Colors.green,
                                size: 20,
                              ),
                            ),
                          Text(
                            metToday
                                ? 'Today: 10m/10m'
                                : 'Today: ${minutes}m ${seconds}s / 10m',
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                  color: metToday ? Colors.green : null,
                                ),
                          ),
                        ],
                      ),
                      if (!metToday) ...[
                        const SizedBox(height: 10),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(999),
                          child: LinearProgressIndicator(
                            value: progress,
                            minHeight: 10,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'A day counts when you study at least 10 minutes total (multiple sessions add up).',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ],
                  );
                },
              );
            },
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Close'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    // This ensures the list won’t overflow with many items.
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final overlayStyle = isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark;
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
          Scaffold(
            backgroundColor: Colors.transparent,
            extendBodyBehindAppBar: true,
            appBar: AppBar(
              backgroundColor: Colors.transparent,
              elevation: 0,
              scrolledUnderElevation: 0,
              surfaceTintColor: Colors.transparent,
              title: Row(
                children: [
                  InkWell(
                    onTap: _showImportFoldersDialog,
                    borderRadius: BorderRadius.circular(12),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.download_rounded, size: 20),
                          const SizedBox(width: 10),
                          Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Import folders',
                                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                'Start with a template',
                                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                  color: isDark
                                      ? Colors.grey.shade300
                                      : Colors.grey.shade700,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              actions: [
                ValueListenableBuilder<int>(
                  valueListenable: _streakTick,
                  builder: (context, _, __) {
                    return FutureBuilder<_StreakInfo>(
                      future: _loadStreakInfo(),
                      builder: (context, snapshot) {
                        final info = snapshot.data;
                        final reachedToday =
                            info != null && info.todaySeconds >= info.thresholdSeconds;

                        final iconColor = reachedToday
                            ? const Color(0xFFFF7A00)
                            : Theme.of(context).iconTheme.color;

                        return Stack(
                          clipBehavior: Clip.none,
                          children: [
                            IconButton(
                              tooltip: 'Streak',
                              onPressed: _showStreakDialog,
                              icon: Icon(
                                Icons.local_fire_department_outlined,
                                color: iconColor,
                              ),
                            ),
                            if (info != null && info.streakDays > 0)
                              Positioned(
                                right: 4,
                                top: 4,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 5,
                                    vertical: 1,
                                  ),
                                  decoration: BoxDecoration(
                                    color: reachedToday
                                        ? const Color(0xFFFF7A00)
                                        : Theme.of(context).colorScheme.primary,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    '${info.streakDays}',
                                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                          color: Colors.white,
                                          fontWeight: FontWeight.w700,
                                          fontSize: 10,
                                        ),
                                  ),
                                ),
                              ),
                          ],
                        );
                      },
                    );
                  },
                ),
              ],
            ),
            floatingActionButton: FloatingActionButton.extended(
              onPressed: () => _createRootFolder(context),
              icon: const Icon(Icons.add),
              label: const Text('New Folder'),
            ),
            body: Padding(
              padding: EdgeInsets.only(
                top: MediaQuery.of(context).padding.top + kToolbarHeight,
              ),
              child: AnimatedBuilder(
                animation: tree,
                builder: (context, _) {
                  final roots = tree.roots;

                  // Calculate total study time across all folders
                  final totalSeconds = roots.fold(
                      0, (sum, root) => sum + tree.subtreeStudySeconds(root.id));
                  final completionPercent = tree.overallCompletionPercent;

                  return Column(
                    children: [
                      // Summary cards row (Total + Achievements)
                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: SizedBox(
                          height: 92,
                          child: Row(
                            children: [
                              Expanded(
                                flex: 2,
                                child: _SummaryCard(
                                  icon: Icons.timer_outlined,
                                  title: 'Total',
                                  titleSuffix: '• $completionPercent%',
                                  value: _formatSeconds(totalSeconds),
                                ),
                              ),
                              const SizedBox(width: 12),
                              SizedBox(
                                width: 92,
                                height: 92,
                                child: _SummaryCard(
                                  icon: Icons.emoji_events_outlined,
                                  title: '',
                                  value: '',
                                  iconOnly: true,
                                  onTap: widget.onGoToAchievements,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (roots.isEmpty)
                        Expanded(
                          child: Center(
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(maxWidth: 420),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.folder_open, size: 48),
                                    const SizedBox(height: 12),
                                    const Text(
                                      'No folders yet.',
                                      style: TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w600),
                                    ),
                                    const SizedBox(height: 8),
                                    const Text(
                                      'Create a main folder, then long-press it to add subfolders.',
                                      textAlign: TextAlign.center,
                                    ),
                                    const SizedBox(height: 12),
                                    ElevatedButton.icon(
                                      onPressed: () => _createRootFolder(context),
                                      icon: const Icon(Icons.add),
                                      label: const Text('Create Folder'),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        )
                      else
                        // Folder list
                        Expanded(child: _buildTreeList(context)),
                    ],
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
  Widget _buildTreeList(BuildContext context) {
    final roots = tree.roots;

    return ListView.builder(
      controller: _treeScrollController,
      padding: const EdgeInsets.only(bottom: 88),
      itemCount: roots.length,
      itemBuilder: (context, index) {
        final root = roots[index];
        return _buildRootFolderCard(context, root, index);
      },
    );
  }

  Widget _buildRootFolderCard(BuildContext context, FolderNode root, int rootIndex) {
    final subtreeRows = tree.visibleRows()
        .where((row) => _isInSubtree(row.nodeId, root.id))
        .toList();

    return Container(
      margin: EdgeInsets.only(
        left: 8,
        right: 8,
        top: rootIndex == 0 ? 3 : 1,
        bottom: 1,
      ),
      child: Card(
        elevation: 2,
        shadowColor: Theme.of(context).shadowColor.withValues(alpha: 0.1),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
        ),
        color: Theme.of(context).brightness == Brightness.dark
            ? const Color(0xFF1A2321)
            : Theme.of(context).cardColor,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 7),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: subtreeRows.map((row) {
              final node = tree.getById(row.nodeId)!;
              final depth = row.depth;

              final progress = tree.progressOf(node.id);
              final subtreeSeconds = tree.subtreeStudySeconds(node.id);

              return _FolderRow(
                key: ValueKey(node.id),
                name: node.name,
                depth: depth,
                isExpanded: node.isExpanded,
                hasChildren: tree._childrenOf(node.id).isNotEmpty,
                progress: progress,
                isDone: node.isDone,
                subtreeSeconds: subtreeSeconds,
                contentOpacity: node.isDone ? 0.55 : 1.0,
                onTap: () => tree.toggleExpanded(node.id),
                onToggleDone: () {
                  // Optional sound hook (if you have it)
                  // Sfx.tap(); // uncomment if your Sfx has such method
                  tree.toggleDone(node.id);
                },
                onTimer: () => _openTimerForFolder(context, node.id),
                onTodo: () => _openTodoListForFolder(context, node.id, node.name),
                onLongPress: () => _showFolderMenu(context, node.id),
              );
            }).toList(),
          ),
        ),
      ),
    );
  }

  bool _isInSubtree(String nodeId, String rootId) {
    if (nodeId == rootId) return true;

    final node = tree.getById(nodeId);
    if (node == null) return false;

    String? current = node.parentId;
    while (current != null) {
      if (current == rootId) return true;
      final parent = tree.getById(current);
      if (parent == null) break;
      current = parent.parentId;
    }

    return false;
  }

  Future<void> _createRootFolder(BuildContext context) async {
    final name = await _askText(
      context,
      title: 'Create Folder',
      hint: 'Folder name',
      initial: '',
      action: 'Create',
    );
    if (name == null) return;
    tree.createRoot(name);
  }

  Future<void> _openTodoListForFolder(BuildContext context, String folderId, String folderName) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => TodoListScreen(
          folderName: folderName,
          folderId: folderId,
        ),
      ),
    );
  }
  

  Future<void> _openTimerForFolder(BuildContext context, String folderId) async {
    final node = tree.getById(folderId);
    if (node == null) return;

    final result = await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => CustomTimerScreen(
          folderName: node.name,
          folderId: folderId,
        ),
      ),
    );

    if (result == FocusExitResult.goToTimers) {
      return;
    }

    int seconds = 0;

    if (result is int) {
      seconds = result;
    } else if (result is Duration) {
      seconds = result.inSeconds;
    } else if (result is Map && result['seconds'] is int) {
      seconds = result['seconds'] as int;
    }

    if (seconds > 0) {
      final newlyUnlocked = await AchievementsStore.instance.addStudiedSeconds(seconds);
      if (mounted) {
        _enqueueAchievementToast(newlyUnlocked);
      }
      tree.addStudySeconds(folderId, seconds);

      // Optional: persist to DB (only if your AppDb supports it).
      // await AppDb.instance.addStudySeconds(folderId, seconds);
    }
  }

  Future<void> _showFolderMenu(BuildContext context, String folderId) async {
    final node = tree.getById(folderId);
    if (node == null) return;

    final choice = await showModalBottomSheet<_MenuAction>(
      context: context,
      showDragHandle: true,
      builder: (ctx) {
      final isRoot = node.parentId == null;

        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.drive_file_rename_outline),
                title: const Text('Rename'),
                onTap: () => Navigator.pop(ctx, _MenuAction.rename),
              ),
              ListTile(
                leading: const Icon(Icons.create_new_folder_outlined),
                title: const Text('Add subfolder'),
                onTap: () => Navigator.pop(ctx, _MenuAction.addSubfolder),
              ),
              ListTile(
                leading: const Icon(Icons.swap_horiz),
                title: const Text('Move to…'),
                subtitle: Text(isRoot ? 'Currently: Root' : 'Currently: Nested'),
                onTap: () => Navigator.pop(ctx, _MenuAction.move),
              ),
              ListTile(
                leading: const Icon(Icons.reorder),
                title: const Text('Reorder siblings'),
                subtitle: Text('Siblings: ${_siblingsCountText(node)}'),
                onTap: () => Navigator.pop(ctx, _MenuAction.reorder),
              ),
              ListTile(
                leading: const Icon(Icons.expand_less),
                title: const Text('Toggle expand'),
                onTap: () => Navigator.pop(ctx, _MenuAction.toggleExpand),
              ),
              ListTile(
                leading: const Icon(Icons.delete_outline),
                title: const Text('Delete'),
                onTap: () => Navigator.pop(ctx, _MenuAction.delete),
          ),
        ],
      ),
    );
      },
    );

    if (choice == null) return;

    switch (choice) {
      case _MenuAction.rename:
        final newName = await _askText(context, title: 'Rename', hint: 'Folder name', initial: node.name, action: 'Save');
        if (newName != null && newName.trim().isNotEmpty) {
          tree.rename(node.id, newName);
        }
        break;
      case _MenuAction.addSubfolder:
        final childName = await _askText(context, title: 'Add subfolder', hint: 'Subfolder name', initial: '', action: 'Create');
        if (childName != null && childName.trim().isNotEmpty) {
          tree.createChild(node.id, childName);
        }
        break;
      case _MenuAction.move:
        await _moveDialog(context, folderId);
        break;
      case _MenuAction.reorder:
        await _reorderWithinParentDialog(context, folderId);
        break;
      case _MenuAction.toggleExpand:
        tree.toggleExpanded(folderId);
        break;
      case _MenuAction.delete:
        final ok = await _confirm(
          context,
          title: 'Delete folder?',
          message: 'This will delete the folder and all subfolders.',
          confirmText: 'Delete',
        );
        if (ok) tree.deleteSubtree(folderId);
        break;
    }
  }

  String _siblingsCountText(FolderNode node) {
    final parentId = node.parentId;
    final siblings = tree._childrenOf(parentId);
    return '${siblings.length}';
  }

  Future<void> _moveDialog(BuildContext context, String folderId) async {
    final node = tree.getById(folderId);
    if (node == null) return;

    final candidates = tree.candidatesForMove(folderId);

    String? selectedParentId = node.parentId; // can be null (root)
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: const Text('Move folder'),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Choose a new parent folder (or Root).'),
                const SizedBox(height: 12),
                DropdownButtonFormField<String?>(
                  value: selectedParentId,
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('Root (main folders)'),
                    ),
                    ...candidates.map((c) {
                      return DropdownMenuItem<String?>(
                        value: c.id,
                        child: Text(c.name, overflow: TextOverflow.ellipsis),
                      );
                    }),
                  ],
                  onChanged: (v) => selectedParentId = v,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Move')),
          ],
        );
      },
    );

    if (ok != true) return;

    final success = tree.moveNode(id: folderId, newParentId: selectedParentId);
    if (!success && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Invalid move (would create a loop).')),
      );
    }
  }

  Future<void> _reorderWithinParentDialog(BuildContext context, String folderId) async {
    final node = tree.getById(folderId);
    if (node == null) return;
    final parentId = node.parentId;
    final parentKey = parentId == null ? 'ROOT' : parentId;
    final siblings = tree._childrenOf(parentId);

    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) {
        return SafeArea(
          child: SizedBox(
            height: MediaQuery.of(ctx).size.height * 0.65,
          child: Column(
            children: [
                const Padding(
                  padding: EdgeInsets.all(12),
                  child: Text('Reorder siblings', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                ),
                Expanded(
                  child: ReorderableListView.builder(
                    itemCount: siblings.length,
                    onReorder: (oldIndex, newIndex) {
                      tree.reorderSiblings(
                        parentIdOrRootKey: parentKey,
                        oldIndex: oldIndex,
                        newIndex: newIndex,
                      );
                    },
                    itemBuilder: (ctx2, idx) {
                      final s = siblings[idx];
                      return ListTile(
                        key: ValueKey(s.id),
                        title: Text(s.name),
                        trailing: const Icon(Icons.drag_handle),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// ------------------------------
  /// GENERIC UI HELPERS
  /// ------------------------------
  Future<String?> _askText(
    BuildContext context, {
    required String title,
    required String hint,
    required String initial,
    required String action,
  }) async {
    final controller = TextEditingController(text: initial);
    return showDialog<String?>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: Text(title),
          content: TextField(
            controller: controller,
            autofocus: true,
            decoration: InputDecoration(hintText: hint),
            maxLines: 1,
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, null), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, controller.text),
              child: Text(action),
            ),
          ],
        );
      },
    );
  }

  Future<bool> _confirm(
    BuildContext context, {
    required String title,
    required String message,
    required String confirmText,
  }) async {
    final res = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: Text(title),
          content: Text(message),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: ElevatedButton.styleFrom(
                backgroundColor: Theme.of(context).colorScheme.error,
                foregroundColor: Theme.of(context).colorScheme.onError,
              ),
              child: Text(confirmText),
            ),
          ],
        );
      },
    );
    return res == true;
  }
}

class _SummaryCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? titleSuffix;
  final String value;
  final bool iconOnly;
  final VoidCallback? onTap;

  const _SummaryCard({
    required this.icon,
    required this.title,
    this.titleSuffix,
    required this.value,
    this.iconOnly = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final decoration = BoxDecoration(
      borderRadius: BorderRadius.circular(16),
      color: Theme.of(context).brightness == Brightness.dark
          ? const Color(0xFF1F2A27)
          : Colors.white.withValues(alpha: 0.9),
      boxShadow: [
        BoxShadow(
          color: Theme.of(context).brightness == Brightness.dark
              ? Colors.black.withValues(alpha: 0.3)
              : Colors.black.withValues(alpha: 0.1),
          blurRadius: 8,
          offset: const Offset(0, 2),
        ),
      ],
      border: Theme.of(context).brightness == Brightness.dark
          ? null
          : Border.all(
              color: Colors.grey.shade200,
              width: 1,
            ),
    );

    final iconContainer = Container(
      padding: const EdgeInsets.all(12),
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
        boxShadow: [
          BoxShadow(
            color: Theme.of(context).brightness == Brightness.dark
                ? Colors.black.withValues(alpha: 0.4)
                : Colors.black.withValues(alpha: 0.15),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Icon(
        icon,
        color: Colors.white,
        size: 32,
      ),
    );

    final contents = Padding(
      padding: const EdgeInsets.all(16),
      child: iconOnly
          ? Center(
              child: title.isEmpty
                  ? iconContainer
                  : Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        iconContainer,
                        const SizedBox(height: 19),
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          softWrap: false,
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            fontSize: 11,
                            color: Theme.of(context).brightness == Brightness.dark
                                ? Colors.grey.shade300.withValues(alpha: 0.85)
                                : Colors.grey.shade600.withValues(alpha: 0.85),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
            )
          : Row(
              children: [
                iconContainer,
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                color: Theme.of(context).brightness == Brightness.dark
                                    ? Colors.grey.shade300
                                    : Colors.grey.shade600,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                          if (titleSuffix != null) ...[
                            const SizedBox(width: 6),
                            Text(
                              titleSuffix!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                color: Theme.of(context).brightness == Brightness.dark
                                    ? Colors.grey.shade400
                                    : Colors.grey.shade500,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        value,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.bold,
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
    );

    if (onTap == null) {
      return Container(
        decoration: decoration,
        child: contents,
      );
    }

    return Container(
      decoration: decoration,
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: _PressScaleInkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: contents,
        ),
      ),
    );
  }
}

class _PressScaleInkWell extends StatefulWidget {
  final VoidCallback? onTap;
  final BorderRadius borderRadius;
  final Widget child;

  const _PressScaleInkWell({
    required this.onTap,
    required this.borderRadius,
    required this.child,
  });

  @override
  State<_PressScaleInkWell> createState() => _PressScaleInkWellState();
}

class _PressScaleInkWellState extends State<_PressScaleInkWell> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: widget.onTap,
      borderRadius: widget.borderRadius,
      onHighlightChanged: (v) {
        if (!mounted) return;
        setState(() => _pressed = v);
      },
      child: AnimatedScale(
        scale: _pressed ? 0.97 : 1.0,
        duration: const Duration(milliseconds: 90),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}

/// Bottom sheet actions
enum _MenuAction { rename, addSubfolder, move, reorder, toggleExpand, delete }

/// ------------------------------
/// UI ROW WIDGET (NO OVERFLOW)
/// ------------------------------
class _FolderRow extends StatelessWidget {
  final String name;
  final int depth;

  final bool isExpanded;
  final bool hasChildren;

  final double progress; // 0..1
  final bool isDone;
  final int subtreeSeconds;

  final double contentOpacity;

  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final VoidCallback onToggleDone;
  final VoidCallback onTimer;
  final VoidCallback onTodo;

  const _FolderRow({
    super.key,
    required this.name,
    required this.depth,
    required this.isExpanded,
    required this.hasChildren,
    required this.progress,
    required this.isDone,
    required this.subtreeSeconds,
    required this.contentOpacity,
    required this.onTap,
    required this.onLongPress,
    required this.onToggleDone,
    required this.onTimer,
    required this.onTodo,
  });

  @override
  Widget build(BuildContext context) {
    final indent = 12.0 * depth;

    return CustomPaint(
      painter: _TreeLinePainter(depth: depth, hasChildren: hasChildren, isLastChild: false),
      child: Padding(
        padding: EdgeInsets.only(
          left: 6,
          right: 2,
          top: depth == 0 ? 2 : 1,
          bottom: depth == 0 ? 2 : 1,
        ),
        child: Row(
          children: [
            SizedBox(width: indent),

            // Folder content with exact bounds for tap feedback
            Expanded(
              child: Material(
                color: Colors.transparent,
                borderRadius: BorderRadius.circular(18),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: onTap,
                  onLongPress: onLongPress,
                  borderRadius: BorderRadius.circular(18),
                  child: Opacity(
                    opacity: contentOpacity,
                    child: Padding(
                      padding: EdgeInsets.only(
                        left: 14,
                        right: 4,
                        top: depth == 0 ? 6 : 4,
                        bottom: depth == 0 ? 6 : 4,
                      ),
                      child: Row(
                        children: [
                        // Expand/collapse chevron (only if children exist)
                        SizedBox(
                          width: 20, // Further reduced from 24 to 20
                          child: hasChildren
                              ? Icon(isExpanded ? Icons.expand_more : Icons.chevron_right)
                              : const SizedBox.shrink(),
                        ),

                        // Progress ring with percent text inside
                        _ProgressRing(
                          value: progress,
                          size: depth == 0 ? 32 : 26, // Further reduced from 36/30
                        ),

                        const SizedBox(width: 6), // Further reduced from 8

                        // Folder name + time (takes remaining space)
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                name,
                                maxLines: 2, // Allow 2 lines for better readability
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: depth == 0 ? 17 : 14, // Slightly reduced
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                _formatSeconds(subtreeSeconds),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(width: 4), // Further reduced from 6

                        // Fixed-width trailing actions container
                        SizedBox(
                          width: 88, // Increased from 80 to fix overflow
                          child: Row(
                            mainAxisSize: MainAxisSize.max,
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              // Done circular checkbox (only for leaf nodes)
                              if (!hasChildren)
                                SizedBox(
                                  width: 20, // Reduced from 24
                                  height: 20,
                                  child: InkWell(
                                    onTap: onToggleDone,
                                    borderRadius: BorderRadius.circular(10),
                                    child: Container(
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        border: Theme.of(context).brightness == Brightness.dark
                                            ? Border.all(width: 1.5, color: Colors.white) // Reduced border
                                            : Border.all(width: 1.5),
                                      ),
                                      child: isDone
                                          ? Icon(
                                              Icons.check,
                                              size: 12, // Reduced from 14
                                              color: Theme.of(context).brightness == Brightness.dark
                                                  ? Colors.grey.shade200
                                                  : null,
                                            )
                                          : const SizedBox.shrink(),
                                    ),
                                  ),
                                )
                              else
                                const SizedBox(width: 20, height: 20), // Reduced from 24

                              const SizedBox(width: 2), // Further reduced from 4

                              // Timer button
                              SizedBox(
                                width: 20, // Reduced from 24
                                height: 20,
                                child: IconButton(
                                  tooltip: 'Go to timer',
                                  onPressed: onTimer,
                                  icon: const Icon(Icons.play_arrow_rounded),
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints.tightFor(width: 20, height: 20), // Reduced
                                  visualDensity: VisualDensity.compact,
                                ),
                              ),

                              const SizedBox(width: 2), // Further reduced from 4

                              // To-do button
                              SizedBox(
                                width: 20, // Reduced from 24
                                height: 20,
                                child: IconButton(
                                  tooltip: 'To-do list',
                                  onPressed: onTodo,
                                  icon: const Icon(Icons.checklist),
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints.tightFor(width: 20, height: 20), // Reduced
                                  visualDensity: VisualDensity.compact,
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
          ],
        ),
      ),
    );
  }
}

class _TreeLinePainter extends CustomPainter {
  final int depth;
  final bool hasChildren;
  final bool isLastChild;

  _TreeLinePainter({
    required this.depth,
    required this.hasChildren,
    this.isLastChild = false,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (depth == 0) return; // Root nodes have no lines

    final paint = Paint()
      ..color = Colors.grey.withValues(alpha: 0.6)
      ..strokeWidth = 2.0
      ..style = PaintingStyle.stroke;

    // Draw vertical lines for all ancestor levels (showing hierarchical lineage)
    // Draw strictly within this row's bounds to avoid overlapping neighboring rows.
    for (int level = 1; level <= depth; level++) {
      final lineX = level * 12.0 + 10.0;

      // Draw vertical line constrained to this row's box
      canvas.drawLine(
        Offset(lineX, 0),                   // Start at top of this row
        Offset(lineX, size.height),          // End at bottom of this row
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_TreeLinePainter oldDelegate) {
    return oldDelegate.depth != depth ||
           oldDelegate.hasChildren != hasChildren ||
           oldDelegate.isLastChild != isLastChild;
  }
}

class _ProgressRing extends StatelessWidget {
  final double value; // 0..1
  final double size;

  const _ProgressRing({required this.value, required this.size});

  @override
  Widget build(BuildContext context) {
    final pct = (value * 100).clamp(0, 100).toInt();

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CircularProgressIndicator(
            value: value.isNaN ? 0 : value.clamp(0, 1),
            strokeWidth: 3,
            backgroundColor: Theme.of(context).brightness == Brightness.dark
                ? Colors.grey.shade700
                : Colors.grey.shade300,
            valueColor: AlwaysStoppedAnimation<Color>(
              Theme.of(context).colorScheme.primary,
            ),
          ),
          Text(
            '$pct%',
            style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

/// Format seconds as h m / m s (compact, avoids overflow)
String _formatSeconds(int seconds) {
  if (seconds <= 0) return '0m';
  final d = Duration(seconds: seconds);
  final h = d.inHours;
  final m = d.inMinutes.remainder(60);
  final s = d.inSeconds.remainder(60);

  if (h > 0) return '${h}h ${m}m';
  if (m > 0) return '${m}m ${s}s';
  return '${s}s';
}
