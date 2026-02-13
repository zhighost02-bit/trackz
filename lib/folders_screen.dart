import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'custom_timer_screen.dart';
import 'data/app_db.dart';
import 'timer_manager.dart';
import 'todo_list_screen.dart';
import 'achievements_store.dart';
import 'folder_templates.dart';

/// ------------------------------
/// DATA MODEL
/// ------------------------------
class FolderNode {
  final int id;
  String name;
  int? parentId;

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
    this.isExpanded = false,
  });
}

/// ------------------------------
/// CONTROLLER / STATE
/// ------------------------------
class FolderTreeController extends ChangeNotifier {
  final Map<int, FolderNode> _nodes = {}; // id -> node

  bool _childrenCacheDirty = true;
  final Map<int?, List<FolderNode>> _childrenCache = {};

  bool _metricsCacheDirty = true;
  final Map<int, int> _subtreeSecondsCache = {};
  final Map<int, double> _progressCache = {};

  /// Root nodes have parentId == null
  List<FolderNode> get roots => _childrenOf(null);

  int get totalFolderCount => _nodes.length;

  int get completedFolderCount => _nodes.values.where((n) => n.isDone).length;

  int get overallCompletionPercent {
    final total = totalFolderCount;
    if (total == 0) return 0;
    return ((completedFolderCount / total) * 100).round();
  }

  FolderNode? getById(int id) => _nodes[id];

  void setFromDb(List<Folder> folders) {
    final previous = Map<int, FolderNode>.from(_nodes);
    _nodes.clear();

    for (final f in folders) {
      final prev = previous[f.id];
      _nodes[f.id] = FolderNode(
        id: f.id,
        name: f.name,
        parentId: f.parentId,
        studiedSeconds: prev?.studiedSeconds ?? 0,
        isDone: prev?.isDone ?? false,
        isExpanded: prev?.isExpanded ?? false,
        order: f.sortIndex,
      );
    }

    _childrenCacheDirty = true;
    _metricsCacheDirty = true;

    notifyListeners();
  }

  void rename(int id, String newName) {
    final n = _nodes[id];
    if (n == null) return;
    final t = newName.trim();
    if (t.isEmpty) return;
    n.name = t;
    notifyListeners();
  }

  void toggleExpanded(int id) {
    final n = _nodes[id];
    if (n == null) return;
    n.isExpanded = !n.isExpanded;
    notifyListeners();
  }

  void toggleDone(int id) {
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

    _metricsCacheDirty = true;

    notifyListeners();
  }

  void _updateAncestorCompletion(int parentId) {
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

  void _uncheckAllAncestors(int parentId) {
    final parent = _nodes[parentId];
    if (parent == null) return;

    parent.isDone = false; // Uncheck parent

    // Recursively uncheck all ancestors
    if (parent.parentId != null) {
      _uncheckAllAncestors(parent.parentId!);
    }
  }

  void _checkParentCompletion(int parentId) {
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

  void _setAllDescendantsDone(int parentId, bool done) {
    final children = _childrenOf(parentId);
    for (final child in children) {
      child.isDone = done;
      // Recursively set all descendants
      _setAllDescendantsDone(child.id, done);
    }
  }

  /// Move node to a different parent (or null for root).
  /// Also prevents cycles (cannot move into its own descendant).
  bool moveNode({required int id, required int? newParentId}) {
    final node = _nodes[id];
    if (node == null) return false;

    if (newParentId == id) return false;
    if (newParentId != null && _isDescendant(descendantId: newParentId, ancestorId: id)) {
      return false; // would create a cycle
    }

    final oldParentId = node.parentId;
    node.parentId = newParentId;

    _childrenCacheDirty = true;
    _metricsCacheDirty = true;

    // Re-pack orders in old parent
    _repackOrders(oldParentId);
    // Put at end of new parent
    node.order = _childrenOf(newParentId).length - 1;
    _repackOrders(newParentId);

    notifyListeners();
    return true;
  }

  /// Delete node and all descendants
  void deleteSubtree(int id) {
    final toDelete = <int>[];
    _collectSubtreeIds(id, toDelete);
    final parentId = _nodes[id]?.parentId;

    for (final did in toDelete) {
      _nodes.remove(did);
    }
    _childrenCacheDirty = true;
    _metricsCacheDirty = true;
    _repackOrders(parentId);
    notifyListeners();
  }

  /// Reorder within the same parent using visible flattened indices.
  /// This is used only for sibling-level reorder.
  void reorderSiblings({
    required int? parentId, // null for root
    required int oldIndex,
    required int newIndex,
  }) {
    final siblings = _childrenOf(parentId);

    if (oldIndex < 0 || oldIndex >= siblings.length) return;
    if (newIndex < 0 || newIndex > siblings.length) return;

    if (newIndex > oldIndex) newIndex -= 1;

    final moved = siblings.removeAt(oldIndex);
    siblings.insert(newIndex, moved);

    for (int i = 0; i < siblings.length; i++) {
      siblings[i].order = i;
    }

    _childrenCacheDirty = true;
    _metricsCacheDirty = true;
    notifyListeners();
  }

  /// Add study time (seconds) to a folder.
  /// Parents automatically reflect it via subtree sum.
  void addStudySeconds(int id, int seconds) {
    final n = _nodes[id];
    if (n == null) return;
    if (seconds <= 0) return;
    n.studiedSeconds += seconds;

    _metricsCacheDirty = true;

    notifyListeners();
  }

  /// ------------------------------
  /// COMPUTED: PROGRESS + TIME
  /// ------------------------------

  /// Progress is based on "done" checkboxes in the subtree:
  /// percent = doneCount / totalCount.
  /// - totalCount includes this node and all descendants
  /// - doneCount counts checked nodes only
  double progressOf(int id) {
    if (_metricsCacheDirty) {
      _subtreeSecondsCache.clear();
      _progressCache.clear();
      _metricsCacheDirty = false;
    }

    final cached = _progressCache[id];
    if (cached != null) return cached;

    final n = _nodes[id];
    if (n == null) return 0.0;

    final children = _childrenOf(id);
    if (children.isEmpty) {
      final v = n.isDone ? 1.0 : 0.0;
      _progressCache[id] = v;
      return v;
    }

    double total = 0.0;
    for (final c in children) {
      total += progressOf(c.id);
    }

    final v = children.isEmpty ? 0.0 : (total / children.length);
    _progressCache[id] = v;
    return v;
  }

  /// Returns subtree sum of studied seconds
  int subtreeStudySeconds(int id) {
    if (_metricsCacheDirty) {
      _subtreeSecondsCache.clear();
      _progressCache.clear();
      _metricsCacheDirty = false;
    }

    final cached = _subtreeSecondsCache[id];
    if (cached != null) return cached;

    final n = _nodes[id];
    if (n == null) return 0;

    int sum = n.studiedSeconds;
    for (final c in _childrenOf(id)) {
      sum += subtreeStudySeconds(c.id);
    }

    _subtreeSecondsCache[id] = sum;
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
  List<FolderNode> candidatesForMove(int movingId) {
    final forbidden = <int>[];
    _collectSubtreeIds(movingId, forbidden);
    final all = _nodes.values.toList()
      ..sort((a, b) {
        final ap = a.parentId ?? -1;
        final bp = b.parentId ?? -1;
        final pc = ap.compareTo(bp);
        if (pc != 0) return pc;
        return a.order.compareTo(b.order);
      });
    return all.where((n) => !forbidden.contains(n.id)).toList();
  }

  /// ------------------------------
  /// INTERNAL HELPERS
  /// ------------------------------
  List<FolderNode> _childrenOf(int? parentId) {
    if (_childrenCacheDirty) {
      _childrenCache
        ..clear();

      for (final n in _nodes.values) {
        final key = n.parentId;
        final list = _childrenCache.putIfAbsent(key, () => <FolderNode>[]);
        list.add(n);
      }

      for (final entry in _childrenCache.entries) {
        entry.value.sort((a, b) => a.order.compareTo(b.order));
      }

      _childrenCacheDirty = false;
    }

    return _childrenCache[parentId] ?? const <FolderNode>[];
  }

  void _appendVisible(List<_VisibleRow> out, FolderNode node, {required int depth}) {
    out.add(_VisibleRow(nodeId: node.id, depth: depth));
    if (!node.isExpanded) return;
    for (final c in _childrenOf(node.id)) {
      _appendVisible(out, c, depth: depth + 1);
    }
  }

  void _collectSubtreeIds(int id, List<int> out) {
    out.add(id);
    for (final c in _childrenOf(id)) {
      _collectSubtreeIds(c.id, out);
    }
  }

  bool _isDescendant({required int descendantId, required int ancestorId}) {
    int? cur = _nodes[descendantId]?.parentId;
    while (cur != null) {
      if (cur == ancestorId) return true;
      cur = _nodes[cur]?.parentId;
    }
    return false;
  }

  void _repackOrders(int? parentId) {
    final siblings = _childrenOf(parentId);
    for (int i = 0; i < siblings.length; i++) {
      siblings[i].order = i;
    }
  }

  _DoneCounts _doneCounts(int id) {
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
  final int nodeId;
  final int depth;
  const _VisibleRow({required this.nodeId, required this.depth});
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

  int _foldersFingerprint = 0;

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
  }

  int _fingerprintFolders(List<Folder> folders) {
    var h = 17;
    for (final f in folders) {
      h = 37 * h + f.id.hashCode;
      h = 37 * h + f.sortIndex.hashCode;
      h = 37 * h + (f.parentId ?? -1).hashCode;
      h = 37 * h + f.name.hashCode;
    }
    return h;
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
      final rootId = await appDb.addFolder(root.name);
      await _importTemplateChildren(parentId: rootId, children: root.children);
    }
  }

  Future<void> _importTemplateChildren({
    required int parentId,
    required List<FolderTemplateNode> children,
  }) async {
    for (final child in children) {
      final childId = await appDb.addFolder(child.name, parentId: parentId);
      if (child.children.isNotEmpty) {
        await _importTemplateChildren(parentId: childId, children: child.children);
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
    _treeScrollController.dispose();
    _streakTick.dispose();
    super.dispose();
  }

  Future<_StreakInfo> _loadStreakInfo() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    final from = today.subtract(const Duration(days: 400));
    final to = today.add(const Duration(days: 1));
    final sessions = await appDb.getSessionsInRange(from, to);

    final totals = <DateTime, int>{};

    for (final s in sessions) {
      final start = s.startAt;
      final end = s.endAt;
      if (end.isBefore(start)) continue;

      var segmentStart = start;
      while (segmentStart.isBefore(end)) {
        final nextDay = DateTime(segmentStart.year, segmentStart.month, segmentStart.day)
            .add(const Duration(days: 1));
        final segmentEnd = end.isBefore(nextDay) ? end : nextDay;
        final dateKey = DateTime(segmentStart.year, segmentStart.month, segmentStart.day);
        final seconds = segmentEnd.difference(segmentStart).inSeconds;
        totals[dateKey] = (totals[dateKey] ?? 0) + seconds;
        segmentStart = segmentEnd;
      }
    }

    final todaySeconds = totals[today] ?? 0;

    int streak = 0;
    DateTime cursor = today;

    if ((totals[cursor] ?? 0) < _streakThresholdSeconds) {
      cursor = cursor.subtract(const Duration(days: 1));
    }

    while ((totals[cursor] ?? 0) >= _streakThresholdSeconds) {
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
              child: StreamBuilder<List<Folder>>(
                stream: appDb.watchFolders(),
                builder: (context, snapshot) {
                  final folders = snapshot.data ?? const <Folder>[];

                  final nextFp = _fingerprintFolders(folders);
                  if (nextFp != _foldersFingerprint) {
                    _foldersFingerprint = nextFp;
                    tree.setFromDb(folders);
                  }

                  return AnimatedBuilder(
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
    final allVisible = tree.visibleRows();

    int rootIdOf(int nodeId) {
      int cur = nodeId;
      while (true) {
        final n = tree.getById(cur);
        final p = n?.parentId;
        if (p == null) return cur;
        cur = p;
      }
    }

    bool isFirstInRootGroup(int index) {
      if (index == 0) return true;
      final prevRoot = rootIdOf(allVisible[index - 1].nodeId);
      final curRoot = rootIdOf(allVisible[index].nodeId);
      return prevRoot != curRoot;
    }

    bool isLastInRootGroup(int index) {
      if (index == allVisible.length - 1) return true;
      final nextRoot = rootIdOf(allVisible[index + 1].nodeId);
      final curRoot = rootIdOf(allVisible[index].nodeId);
      return nextRoot != curRoot;
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final groupColor = isDark ? const Color(0xFF1A2321) : Theme.of(context).cardColor;

    return ListView.builder(
      controller: _treeScrollController,
      padding: const EdgeInsets.only(bottom: 88),
      itemCount: allVisible.length,
      itemBuilder: (context, index) {
        final row = allVisible[index];
        final node = tree.getById(row.nodeId);
        if (node == null) return const SizedBox.shrink();

        final first = isFirstInRootGroup(index);
        final last = isLastInRootGroup(index);

        final borderRadius = BorderRadius.only(
          topLeft: first ? const Radius.circular(18) : Radius.zero,
          topRight: first ? const Radius.circular(18) : Radius.zero,
          bottomLeft: last ? const Radius.circular(18) : Radius.zero,
          bottomRight: last ? const Radius.circular(18) : Radius.zero,
        );

        return RepaintBoundary(
          child: Container(
            margin: EdgeInsets.only(
              left: 8,
              right: 8,
              top: first ? 3 : 0,
              bottom: last ? 3 : 0,
            ),
            decoration: BoxDecoration(
              color: groupColor,
              borderRadius: borderRadius,
            ),
            child: (first || last)
                ? ClipRRect(
                    borderRadius: borderRadius,
                    child: _FolderRow(
                      key: ValueKey(node.id),
                      name: node.name,
                      depth: row.depth,
                      isExpanded: node.isExpanded,
                      hasChildren: tree._childrenOf(node.id).isNotEmpty,
                      progress: tree.progressOf(node.id),
                      isDone: node.isDone,
                      subtreeSeconds: tree.subtreeStudySeconds(node.id),
                      contentOpacity: node.isDone ? 0.55 : 1.0,
                      onTap: () => tree.toggleExpanded(node.id),
                      onToggleDone: () => tree.toggleDone(node.id),
                      onTimer: () => _openTimerForFolder(context, node.id),
                      onTodo: () => _openTodoListForFolder(context, node.id, node.name),
                      onLongPress: () => _showFolderMenu(context, node.id),
                    ),
                  )
                : _FolderRow(
                    key: ValueKey(node.id),
                    name: node.name,
                    depth: row.depth,
                    isExpanded: node.isExpanded,
                    hasChildren: tree._childrenOf(node.id).isNotEmpty,
                    progress: tree.progressOf(node.id),
                    isDone: node.isDone,
                    subtreeSeconds: tree.subtreeStudySeconds(node.id),
                    contentOpacity: node.isDone ? 0.55 : 1.0,
                    onTap: () => tree.toggleExpanded(node.id),
                    onToggleDone: () => tree.toggleDone(node.id),
                    onTimer: () => _openTimerForFolder(context, node.id),
                    onTodo: () => _openTodoListForFolder(context, node.id, node.name),
                    onLongPress: () => _showFolderMenu(context, node.id),
                  ),
          ),
        );
      },
    );
  }

  Widget _buildRootFolderCard(
    BuildContext context,
    FolderNode root,
    int rootIndex,
    List<_VisibleRow> subtreeRows,
  ) {
    return RepaintBoundary(
      child: Container(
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

                return RepaintBoundary(
                  child: _FolderRow(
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
                  ),
                );
              }).toList(),
            ),
          ),
        ),
      ),
    );
  }

  bool _isInSubtree(int nodeId, int rootId) {
    if (nodeId == rootId) return true;

    final node = tree.getById(nodeId);
    if (node == null) return false;

    int? current = node.parentId;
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
    await appDb.addFolder(name);
  }

  Future<void> _openTodoListForFolder(BuildContext context, int folderId, String folderName) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => TodoListScreen(
          folderName: folderName,
          folderId: folderId,
        ),
      ),
    );
  }
  

  Future<void> _openTimerForFolder(BuildContext context, int folderId) async {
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

  Future<void> _showFolderMenu(BuildContext context, int folderId) async {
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
          await appDb.updateFolderName(node.id, newName);
        }
        break;
      case _MenuAction.addSubfolder:
        final childName = await _askText(context, title: 'Add subfolder', hint: 'Subfolder name', initial: '', action: 'Create');
        if (childName != null && childName.trim().isNotEmpty) {
          await appDb.addFolder(childName, parentId: node.id);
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
        if (ok) await appDb.deleteFolder(folderId);
        break;
    }
  }

  String _siblingsCountText(FolderNode node) {
    final parentId = node.parentId;
    final siblings = tree._childrenOf(parentId);
    return '${siblings.length}';
  }

  Future<void> _moveDialog(BuildContext context, int folderId) async {
    final node = tree.getById(folderId);
    if (node == null) return;

    final candidates = tree.candidatesForMove(folderId);

    int? selectedParentId = node.parentId; // can be null (root)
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
                DropdownButtonFormField<int?>(
                  value: selectedParentId,
                  items: [
                    const DropdownMenuItem<int?>(
                      value: null,
                      child: Text('Root (main folders)'),
                    ),
                    ...candidates.map((c) {
                      return DropdownMenuItem<int?>(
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
    if (!success) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Invalid move (would create a loop).')),
        );
      }
      return;
    }

    await appDb.moveFolder(folderId, selectedParentId);
  }

  Future<void> _reorderWithinParentDialog(BuildContext context, int folderId) async {
    final node = tree.getById(folderId);
    if (node == null) return;
    final parentId = node.parentId;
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
                        parentId: parentId,
                        oldIndex: oldIndex,
                        newIndex: newIndex,
                      );

                      final reordered = tree._childrenOf(parentId);
                      for (final s in reordered) {
                        appDb.updateFolderSortIndex(s.id, s.order);
                      }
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
    final v = (value.isNaN ? 0.0 : value).clamp(0.0, 1.0);
    final pct = (v * 100).clamp(0, 100).toInt();

    final backgroundColor = Theme.of(context).brightness == Brightness.dark
        ? Colors.grey.shade700
        : Colors.grey.shade300;
    final foregroundColor = Theme.of(context).colorScheme.primary;

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(
            size: Size.square(size),
            painter: _ProgressRingPainter(
              value: v,
              backgroundColor: backgroundColor,
              foregroundColor: foregroundColor,
              strokeWidth: 3,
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

class _ProgressRingPainter extends CustomPainter {
  final double value; // 0..1
  final Color backgroundColor;
  final Color foregroundColor;
  final double strokeWidth;

  const _ProgressRingPainter({
    required this.value,
    required this.backgroundColor,
    required this.foregroundColor,
    required this.strokeWidth,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.shortestSide - strokeWidth) / 2;

    final bgPaint = Paint()
      ..color = backgroundColor
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final fgPaint = Paint()
      ..color = foregroundColor
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(center, radius, bgPaint);

    if (value <= 0) return;

    final rect = Rect.fromCircle(center: center, radius: radius);
    final startAngle = -3.141592653589793 / 2;
    final sweepAngle = (2 * 3.141592653589793) * value;
    canvas.drawArc(rect, startAngle, sweepAngle, false, fgPaint);
  }

  @override
  bool shouldRepaint(_ProgressRingPainter oldDelegate) {
    return oldDelegate.value != value ||
        oldDelegate.backgroundColor != backgroundColor ||
        oldDelegate.foregroundColor != foregroundColor ||
        oldDelegate.strokeWidth != strokeWidth;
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
