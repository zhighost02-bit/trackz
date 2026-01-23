import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'timer_manager.dart';
import 'package:study_tracker/sound/sfx.dart';

enum FocusExitResult {
  none,
  goToTimers,
}

class CustomTimerScreen extends StatefulWidget {
  final String folderName;
  final String folderId;

  const CustomTimerScreen({
    super.key,
    required this.folderName,
    required this.folderId,
  });

  @override
  State<CustomTimerScreen> createState() => _CustomTimerScreenState();
}

class _CustomTimerScreenState extends State<CustomTimerScreen>
    with TickerProviderStateMixin {
  late AudioPlayer _audioPlayer;
  late AnimationController _startAnimationController;
  late Animation<double> _scaleAnimation;
  late Animation<double> _opacityAnimation;
  late final AnimationController _breathController;
  // User-defined quick select durations (in minutes)
  List<int> _userQuickDurations = [];

  @override
  void initState() {
    super.initState();
    _audioPlayer = AudioPlayer();
    _audioPlayer.setReleaseMode(ReleaseMode.stop);
    _audioPlayer.setVolume(1.0);

    _startAnimationController = AnimationController(
      duration: const Duration(milliseconds: 1000),
      vsync: this,
    );

    _scaleAnimation = Tween<double>(
      begin: 1.0,
      end: 1.2,
    ).animate(CurvedAnimation(
      parent: _startAnimationController,
      curve: Curves.elasticOut,
    ));

    _opacityAnimation = Tween<double>(
      begin: 1.0,
      end: 0.0,
    ).animate(CurvedAnimation(
      parent: _startAnimationController,
      curve: const Interval(0.0, 0.3, curve: Curves.easeIn),
    ));

    _breathController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 4200),
    );

    // Ensure a TimerSession exists for this folder after the first frame
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final timerManager = context.read<TimerManager>();
      final existing = timerManager.getSessionForFolder(widget.folderId);
      if (existing == null) {
        timerManager.startNewSession(
          folderId: widget.folderId,
          folderName: widget.folderName,
          minutes: 20,
        );
      }
      // Load any persisted user quick durations
      _loadUserQuickDurations();
    });
  }

  @override
  void dispose() {
    _audioPlayer.dispose();
    _startAnimationController.dispose();
    _breathController.dispose();
    super.dispose();
  }

  String _formatDuration(Duration duration) {
    final hours = duration.inHours;
    final minutes = duration.inMinutes.remainder(60);
    final seconds = duration.inSeconds.remainder(60);
    
    if (hours > 0) {
      return '${hours}h ${minutes}m ${seconds}s';
    } else if (minutes > 0) {
      return '${minutes}m ${seconds}s';
    } else {
      return '${seconds}s';
    }
  }

  Future<void> _startTimerWithAnimation(TimerManager timerManager) async {
    // Check if there's a timer running in another folder
    final currentActiveSession = timerManager.currentSession;
    if (currentActiveSession != null &&
        currentActiveSession.isRunning &&
        currentActiveSession.folderId != widget.folderId) {

      // Check if user has opted out of confirmation dialogs
      final prefs = await _getPrefs();
      final dontShowAgain = prefs.getBool('dont_show_timer_confirmation') ?? false;

      if (!dontShowAgain) {
        // Show confirmation dialog
        final result = await showDialog<_ConfirmationResult>(
          context: context,
          builder: (context) => _TimerConfirmationDialog(),
        );

        if (result == null || !result.confirmed) return;

        // Save preference if user opted out
        if (result.dontShowAgain) {
          await prefs.setBool('dont_show_timer_confirmation', true);
        }
      }

      // Stop the current timer
      await timerManager.completeSession();
    }

    // Start the animation
    await _startAnimationController.forward();

    // Start the timer for this folder
    timerManager.startSessionForFolder(widget.folderId);

    // Reset animation for next time
    _startAnimationController.reset();
  }

  Future<SharedPreferences> _getPrefs() async {
    return await SharedPreferences.getInstance();
  }

  Future<void> _loadUserQuickDurations() async {
    final prefs = await _getPrefs();
    final list = prefs.getStringList('user_quick_durations') ?? [];
    setState(() {
      _userQuickDurations = list.map((s) => int.tryParse(s) ?? 0).where((v) => v > 0).toList();
    });
  }

  Future<void> _saveUserQuickDurations() async {
    final prefs = await _getPrefs();
    final list = _userQuickDurations.map((m) => m.toString()).toList();
    await prefs.setStringList('user_quick_durations', list);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Timer - ${widget.folderName}'),
        centerTitle: true,
        leading: Navigator.of(context).canPop() ? null : const SizedBox(),
      ),
      body: Consumer<TimerManager>(
        builder: (context, timerManager, _) {
          // Get session for this folder (session is created after first frame)
          TimerSession? session = timerManager.getSessionForFolder(widget.folderId);

          // If this folder's session is running, make it the active session
          if (session != null && session.isRunning && timerManager.currentSession?.folderId != widget.folderId) {
            timerManager.startSessionForFolder(widget.folderId);
          }

          if (session == null) {
            return const Center(child: CircularProgressIndicator());
          }

          final progress =
              (session.totalSeconds - session.remainingSeconds) /
                  session.totalSeconds;
          final isFinished = session.remainingSeconds <= 0;

          if (session.isRunning) {
            if (!_breathController.isAnimating) {
              _breathController.repeat(reverse: true);
            }
          } else {
            if (_breathController.isAnimating) {
              _breathController.stop();
              _breathController.value = 0;
            }
          }

          return SingleChildScrollView(
            child: Column(
              children: [
                // Custom time picker slider section
                _buildCustomTimePicker(context),
                // Main circular progress timer with fullscreen button
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 20),
                  child: Column(
                    children: [
                      // Fullscreen button positioned above timer
                      GestureDetector(
                        onTap: _enterFocusMode,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                          decoration: BoxDecoration(
                            color: Theme.of(context).brightness == Brightness.dark
                                ? Colors.grey[700]
                                : Colors.blue[100],
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: Theme.of(context).brightness == Brightness.dark
                                  ? Colors.grey[600]!
                                  : Colors.blue[300]!,
                              width: 1,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.fullscreen,
                                size: 18,
                                color: Theme.of(context).brightness == Brightness.dark
                                    ? Colors.white
                                    : Colors.blue[700],
                              ),
                              const SizedBox(width: 8),
                              Text(
                                'Focus Mode',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: Theme.of(context).brightness == Brightness.dark
                                      ? Colors.white
                                      : Colors.blue[700],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      // Circular progress indicator with timer
                      AspectRatio(
                        aspectRatio: 1,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 280, maxHeight: 280),
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              // Track ring + progress arc (CustomPaint)
                              TweenAnimationBuilder<double>(
                                tween: Tween<double>(begin: 0, end: progress),
                                duration: const Duration(milliseconds: 900),
                                curve: Curves.linear,
                                builder: (context, p, _) {
                                  return CustomPaint(
                                    painter: TimerProgressPainter(
                                      progress: p,
                                      isFinished: isFinished,
                                      brightness: Theme.of(context).brightness,
                                    ),
                                    size: const Size(280, 280),
                                  );
                                },
                              ),
                              // Center content (time + subtitle)
                              AnimatedBuilder(
                                animation: _startAnimationController,
                                builder: (context, child) {
                                  return Transform.scale(
                                    scale: _scaleAnimation.value,
                                    child: Opacity(
                                      opacity: session.isRunning ? 1.0 : _opacityAnimation.value,
                                      child: ScaleTransition(
                                        scale: Tween<double>(begin: 1.0, end: 1.02).animate(
                                          CurvedAnimation(
                                            parent: _breathController,
                                            curve: Curves.easeInOut,
                                          ),
                                        ),
                                        child: SizedBox(
                                          width: 200,
                                          height: 200,
                                          child: _buildInlineTimePicker(
                                            context,
                                            timerManager,
                                            session.totalSeconds ~/ 60,
                                            isFinished,
                                            session.isRunning,
                                            session.remainingSeconds,
                                            widget.folderId,
                                            Theme.of(context).brightness,
                                          ),
                                        ),
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                // Control buttons
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _buildResetButton(context, session, timerManager),
                    const SizedBox(width: 26),
                    _buildPlayPauseButton(context, session, timerManager),
                    const SizedBox(width: 26),
                    _buildEndSessionButton(context, session, timerManager),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _enterFocusMode() async {
    final result = await Navigator.of(context).push<FocusExitResult>(
      MaterialPageRoute(
        builder: (_) => FocusModeScreen(
          folderId: widget.folderId,
        ),
      ),
    );

    if (!mounted) return;
    if (result == FocusExitResult.goToTimers) {
      Navigator.of(context).pop(FocusExitResult.goToTimers);
    }
  }


  Widget _timePresetButton(BuildContext context, int minutes, String label) {
    return Consumer<TimerManager>(
      builder: (context, timerManager, _) {
        final session = timerManager.currentSession;
        final isActive =
            session != null && session.totalSeconds == minutes * 60;
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: isActive ? Colors.blue : Colors.grey[300],
              foregroundColor: isActive ? Colors.white : Colors.black,
            ),
            onPressed: () => timerManager.updateSessionDuration(widget.folderId, minutes),
            child: Text(label),
          ),
        );
      },
    );
  }

  Widget _buildCustomTimePicker(BuildContext context) {
    return Consumer<TimerManager>(
      builder: (context, timerManager, _) {
        final session = timerManager.getSessionForFolder(widget.folderId);
        if (session == null) return const SizedBox.shrink();

        final totalMinutes = session.totalSeconds ~/ 60;
        final hours = totalMinutes ~/ 60;
        final minutes = totalMinutes % 60;

        final isDarkMode = Theme.of(context).brightness == Brightness.dark;

        return Container(
          margin: const EdgeInsets.all(16),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: isDarkMode
                  ? [
                      Colors.grey[800]!.withValues(alpha: 0.9),
                      Colors.grey[700]!.withValues(alpha: 0.8),
                      Colors.grey[600]!.withValues(alpha: 0.6),
                    ]
                  : [
                      Colors.blue[50]!.withValues(alpha: 0.9),
                      Colors.indigo[50]!.withValues(alpha: 0.8),
                      Colors.purple[50]!.withValues(alpha: 0.6),
                    ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isDarkMode
                  ? Colors.grey[600]!.withValues(alpha: 0.5)
                  : Colors.blue[200]!.withValues(alpha: 0.5),
              width: 1.5,
            ),
            boxShadow: [
              BoxShadow(
                color: isDarkMode
                    ? Colors.black.withValues(alpha: 0.3)
                    : Colors.blue.withValues(alpha: 0.15),
                blurRadius: 15,
                offset: const Offset(0, 5),
                spreadRadius: 2,
              ),
              BoxShadow(
                color: isDarkMode
                    ? Colors.black.withValues(alpha: 0.2)
                    : Colors.white.withValues(alpha: 0.8),
                blurRadius: 10,
                offset: const Offset(0, -2),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header with icon and title
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: isDarkMode
                          ? Colors.grey[700]
                          : Colors.blue[100],
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      Icons.access_time_rounded,
                      color: isDarkMode
                          ? Colors.grey[300]
                          : Colors.blue[700],
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    'Custom Duration',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: isDarkMode
                          ? Colors.white
                          : Colors.black87,
                      letterSpacing: 0.5,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Current time display with enhanced styling
              Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: isDarkMode
                          ? [Colors.grey[600]!, Colors.grey[800]!]
                          : [Colors.blue[600]!, Colors.blue[800]!],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(25),
                    boxShadow: [
                      BoxShadow(
                        color: isDarkMode
                            ? Colors.black.withValues(alpha: 0.5)
                            : Colors.blue.withValues(alpha: 0.3),
                        blurRadius: 8,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.timer,
                        color: Colors.white,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        hours > 0
                            ? '${hours}h ${minutes}m'
                            : '${minutes}m',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Enhanced quick jump buttons with better layout
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: isDarkMode
                      ? Colors.grey[800]!.withOpacity(0.7)
                      : Colors.white.withOpacity(0.7),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: isDarkMode
                        ? Colors.grey[600]!.withOpacity(0.5)
                        : Colors.blue[100]!.withOpacity(0.5),
                    width: 1,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.flash_on,
                          size: 16,
                          color: isDarkMode
                              ? Colors.grey[400]
                              : Colors.blue[600],
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Quick Select',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: isDarkMode
                                ? Colors.white
                                : Colors.blue[800],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        _quickDurationButton(context, timerManager, 1, '1m'),
                        _quickDurationButton(context, timerManager, 5, '5m'),
                        _quickDurationButton(context, timerManager, 15, '15m'),
                        _quickDurationButton(context, timerManager, 30, '30m'),
                        _quickDurationButton(context, timerManager, 60, '1h'),
                        _quickDurationButton(context, timerManager, 120, '2h'),
                        _quickDurationButton(context, timerManager, 480, '8h'),
                        _quickDurationButton(context, timerManager, 1440, '24h'),
                        // Add Preset button integrated with quick select
                        _buildQuickSelectAddButton(context),
                        // User-defined quick durations
                        for (final m in _userQuickDurations)
                          _quickDurationButton(context, timerManager, m, _formatMinutesLabel(m)),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _quickDurationButton(BuildContext context, TimerManager timerManager,
      int minutes, String label) {
    final session = timerManager.currentSession;
    final isActive =
        session != null && session.totalSeconds == minutes * 60;
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;

    return Material(
      elevation: isActive ? 4 : 0,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: () {
          SoundManager().playButtonClick();
          timerManager.updateSessionDuration(widget.folderId, minutes);
        },
        borderRadius: BorderRadius.circular(12),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            gradient: isActive
                ? LinearGradient(
                    colors: [Colors.blue[600]!, Colors.blue[700]!],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  )
                : LinearGradient(
                    colors: isDarkMode
                        ? [Colors.grey[700]!, Colors.grey[600]!]
                        : [Colors.white, Colors.grey[50]!],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
            border: Border.all(
              color: isActive ? Colors.blue[400]! : (isDarkMode ? Colors.grey[500]! : Colors.blue[200]!).withValues(alpha: 0.5),
              width: 1.5,
            ),
            borderRadius: BorderRadius.circular(12),
            boxShadow: isActive
                ? [
                    BoxShadow(
                      color: Colors.blue.withValues(alpha: 0.3),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ]
                : null,
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: isActive ? Colors.white : (isDarkMode ? Colors.white : Colors.blue[700]),
              letterSpacing: 0.3,
            ),
          ),
        ),
      ),
    );
  }

  String _formatMinutesLabel(int minutes) {
    if (minutes >= 60) {
      final h = minutes ~/ 60;
      final m = minutes % 60;
      return m == 0 ? '${h}h' : '${h}h ${m}m';
    }
    return '${minutes}m';
  }

  Widget _buildQuickSelectAddButton(BuildContext context) {
    return Material(
      elevation: 0,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: () {
          SoundManager().playButtonClick();
          _showAddPresetBottomSheet(context);
        },
        borderRadius: BorderRadius.circular(12),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [Colors.white, Colors.grey[50]!],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            border: Border.all(
              color: Colors.blue[200]!.withValues(alpha: 0.5),
              width: 1.5,
            ),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: const [
              Icon(Icons.add, size: 16, color: Colors.blue),
              SizedBox(width: 6),
              Text(
                '+',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: Colors.blue,
                  letterSpacing: 0.3,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCustomPresetChip(BuildContext context, TimerManager timerManager, int minutes) {
    final session = timerManager.currentSession;
    final isActive = session != null && session.totalSeconds == minutes * 60;
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;

    return Material(
      elevation: isActive ? 4 : 0,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: () {
          SoundManager().playButtonClick();
          timerManager.updateSessionDuration(widget.folderId, minutes);
        },
        borderRadius: BorderRadius.circular(12),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            gradient: isActive
                ? LinearGradient(
                    colors: [Colors.blue[600]!, Colors.blue[700]!],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  )
                : LinearGradient(
                    colors: isDarkMode
                        ? [Colors.grey[700]!, Colors.grey[600]!]
                        : [Colors.white, Colors.grey[50]!],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
            border: Border.all(
              color: isActive ? Colors.blue[400]! : (isDarkMode ? Colors.grey[500]! : Colors.blue[200]!).withValues(alpha: 0.5),
              width: 1.5,
            ),
            borderRadius: BorderRadius.circular(12),
            boxShadow: isActive
                ? [
                    BoxShadow(
                      color: Colors.blue.withValues(alpha: 0.3),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ]
                : null,
          ),
          child: Stack(
            children: [
              Center(
                child: Text(
                  _formatMinutesLabel(minutes),
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: isActive ? Colors.white : (isDarkMode ? Colors.white : Colors.blue[700]),
                    letterSpacing: 0.3,
                  ),
                ),
              ),
              Positioned(
                top: -2,
                right: -2,
                child: GestureDetector(
                  onTap: () => _removeCustomPreset(minutes),
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: Colors.red[400],
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.close,
                      size: 10,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _removeCustomPreset(int minutes) {
    setState(() {
      _userQuickDurations.remove(minutes);
    });
    _saveUserQuickDurations();
  }

  Widget _buildPlayPauseButton(BuildContext context, TimerSession session, TimerManager timerManager) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;

    final List<Color> colors = isDarkMode
        ? const <Color>[Color(0xFF2A8F86), Color(0xFF1F6F68)]
        : <Color>[Colors.teal.shade500, Colors.teal.shade700];

    return Container(
      width: 78,
      height: 78,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: colors,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: (isDarkMode ? const Color(0xFF2A8F86) : Colors.teal).withValues(alpha: isDarkMode ? 0.12 : 0.16),
            blurRadius: 9,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: _ScaleOnPress(
        pressedScale: 1.06,
        child: FloatingActionButton(
          heroTag: 'play_pause',
          onPressed: () {
            SoundManager().playButtonClick();
            if (session.isRunning) {
              timerManager.pauseSession();
            } else {
              _startTimerWithAnimation(timerManager);
            }
          },
          backgroundColor: Colors.transparent,
          elevation: 0,
          child: Icon(
            session.isRunning ? Icons.pause : Icons.play_arrow,
            size: 34,
            color: Colors.white,
          ),
        ),
      ),
    );
  }

  Widget _buildResetButton(BuildContext context, TimerSession session, TimerManager timerManager) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;

    final Color fill = isDarkMode ? const Color(0xFF1A2321) : Colors.blueGrey.shade100;
    final Color iconColor = isDarkMode ? Colors.grey.shade200 : Colors.black87;

    return Container(
      width: 60,
      height: 60,
      decoration: BoxDecoration(
        color: fill,
        shape: BoxShape.circle,
      ),
      child: FloatingActionButton(
        heroTag: 'reset',
        onPressed: session.elapsedSeconds > 0
            ? () {
                SoundManager().playButtonClick();
                timerManager.resetSession();
              }
            : null,
        backgroundColor: Colors.transparent,
        elevation: 0,
        child: Icon(
          Icons.replay,
          size: 26,
          color: iconColor,
        ),
      ),
    );
  }

  Widget _buildEndSessionButton(BuildContext context, TimerSession session, TimerManager timerManager) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;

    final List<Color> colors = isDarkMode
        ? const <Color>[Color(0xFFB2556D), Color(0xFF8E3A52)]
        : <Color>[Colors.pink.shade400, Colors.red.shade600];

    return Container(
      width: 60,
      height: 60,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: colors,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: (isDarkMode ? Colors.pink : Colors.red).withValues(alpha: 0.18),
            blurRadius: 9,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: _ScaleOnPress(
        pressedScale: 0.95,
        child: FloatingActionButton(
          heroTag: 'end',
          onPressed: session.elapsedSeconds > 0
              ? () async {
                  SoundManager().playButtonClick();

                  final minutes = (session.totalSeconds / 60).ceil();
                  await timerManager.completeSession();

                  // Create a fresh paused session so this screen does not end up
                  // with a null session and "reload".
                  timerManager.startNewSession(
                    folderId: widget.folderId,
                    folderName: widget.folderName,
                    minutes: minutes,
                  );
                }
              : null,
          backgroundColor: Colors.transparent,
          elevation: 0,
          child: const Icon(
            Icons.check,
            size: 26,
            color: Colors.white,
          ),
        ),
      ),
    );
  }

  Future<void> _showAddPresetBottomSheet(BuildContext context) async {
    int selectedHours = 0;
    int selectedMinutes = 0;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => Container(
          margin: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.1),
                blurRadius: 20,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Colors.purple[400]!, Colors.purple[600]!],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(20),
                    topRight: Radius.circular(20),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.access_time,
                      color: Colors.white,
                      size: 24,
                    ),
                    const SizedBox(width: 12),
                    const Text(
                      'Add Custom Preset',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    const Spacer(),
                    // Done button - returns elapsed time to folders screen
                    IconButton(
                      onPressed: () {
                        final timerManager = context.read<TimerManager>();
                        final session = timerManager.currentSession;
                        if (session != null) {
                          final elapsedSeconds = session.elapsedSeconds;
                          // Complete the session to record time
                          timerManager.completeSession();
                          Navigator.of(context).pop(elapsedSeconds);
                        }
                      },
                      icon: const Icon(
                        Icons.check,
                        color: Colors.white,
                        size: 24,
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(
                        Icons.close,
                        color: Colors.white,
                        size: 24,
                      ),
                    ),
                  ],
                ),
              ),

              // Content
              Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Select Duration',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: Colors.black87,
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Hours Picker
                    const Text(
                      'Hours',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: Colors.black54,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      height: 60,
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.grey[300]!),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: ListView.builder(
                        scrollDirection: Axis.horizontal,
                        itemCount: 25, // 0-24 hours
                        itemBuilder: (context, index) {
                          final isSelected = selectedHours == index;
                          return GestureDetector(
                            onTap: () {
                              setState(() {
                                selectedHours = index;
                              });
                            },
                            child: Container(
                              width: 50,
                              margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                              decoration: BoxDecoration(
                                color: isSelected ? Colors.purple[100] : Colors.transparent,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: isSelected ? Colors.purple[400]! : Colors.grey[300]!,
                                  width: isSelected ? 2 : 1,
                                ),
                              ),
                              child: Center(
                                child: Text(
                                  index.toString(),
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                                    color: isSelected ? Colors.purple[700] : Colors.black87,
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),

                    const SizedBox(height: 16),

                    // Minutes Picker
                    const Text(
                      'Minutes',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: Colors.black54,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      height: 60,
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.grey[300]!),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: ListView.builder(
                        scrollDirection: Axis.horizontal,
                        itemCount: 12, // 0, 5, 10, 15, 20, 25, 30, 35, 40, 45, 50, 55
                        itemBuilder: (context, index) {
                          final minuteValue = index * 5;
                          final isSelected = selectedMinutes == minuteValue;
                          return GestureDetector(
                            onTap: () {
                              setState(() {
                                selectedMinutes = minuteValue;
                              });
                            },
                            child: Container(
                              width: 50,
                              margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                              decoration: BoxDecoration(
                                color: isSelected ? Colors.purple[100] : Colors.transparent,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: isSelected ? Colors.purple[400]! : Colors.grey[300]!,
                                  width: isSelected ? 2 : 1,
                                ),
                              ),
                              child: Center(
                                child: Text(
                                  minuteValue.toString(),
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                                    color: isSelected ? Colors.purple[700] : Colors.black87,
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),

                    const SizedBox(height: 20),

                    // Preview
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.purple[50],
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.purple[200]!),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.access_time,
                            color: Colors.purple,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            selectedHours > 0
                                ? '${selectedHours}h ${selectedMinutes}m'
                                : '${selectedMinutes}m',
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: Colors.purple,
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 20),

                    // Action Buttons
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => Navigator.of(context).pop(),
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              side: BorderSide(color: Colors.grey[400]!),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: Text(
                              'Cancel',
                              style: TextStyle(color: Colors.grey[700]),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: FilledButton(
                            onPressed: () {
                              SoundManager().playButtonClick();
                              final totalMinutes = selectedHours * 60 + selectedMinutes;
                              if (totalMinutes > 0 && !_userQuickDurations.contains(totalMinutes)) {
                                // Update the parent state
                                if (this.mounted) {
                                  this.setState(() {
                                    _userQuickDurations.add(totalMinutes);
                                    _userQuickDurations.sort();
                                  });
                                  _saveUserQuickDurations();
                                }
                                Navigator.of(context).pop();
                              }
                            },
                            style: FilledButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              backgroundColor: Colors.purple[600],
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: const Text('Add Preset'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _timeMarker(int currentMinutes, int markerMinutes, String label) {
    final isNear = (currentMinutes - markerMinutes).abs() <= 5; // Highlight if within 5 minutes

    return Builder(
      builder: (context) {
        final isDarkMode = Theme.of(context).brightness == Brightness.dark;
        return Column(
          children: [
            // Small indicator dot
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isNear ? Colors.blue[600] : (isDarkMode ? Colors.blue[300] : Colors.blue[200]),
                boxShadow: isNear
                    ? [
                        BoxShadow(
                          color: Colors.blue.withValues(alpha: 0.4),
                          blurRadius: 4,
                          spreadRadius: 1,
                        ),
                      ]
                    : null,
              ),
            ),
            const SizedBox(height: 4),
            // Label
            Text(
              label,
              style: TextStyle(
                fontSize: 10,
                fontWeight: isNear ? FontWeight.bold : FontWeight.normal,
                color: isNear ? Colors.blue[800] : (isDarkMode ? Colors.grey[400] : Colors.grey[500]),
              ),
            ),
          ],
        );
      },
    );
  }
}



  Widget _buildInlineTimePicker(BuildContext context, TimerManager timerManager, int totalMinutes, bool isFinished, bool isRunning, int remainingSeconds, String folderId, Brightness brightness) {
    final hours = totalMinutes ~/ 60;
    final minutes = totalMinutes % 60;

    return InlineTimePicker(
      initialHours: hours,
      initialMinutes: minutes,
      isFinished: isFinished,
      isRunning: isRunning,
      remainingSeconds: remainingSeconds,
      brightness: brightness,
      onTimeChanged: (newHours, newMinutes) {
        final newTotalMinutes = newHours * 60 + newMinutes;
        if (newTotalMinutes > 0) {
          timerManager.updateSessionDuration(folderId, newTotalMinutes);
        }
      },
    );
  }

class InlineTimePicker extends StatefulWidget {
  final int initialHours;
  final int initialMinutes;
  final bool isFinished;
  final bool isRunning;
  final int? remainingSeconds; // For countdown display
  final Function(int hours, int minutes) onTimeChanged;
  final Brightness brightness;

  const InlineTimePicker({
    super.key,
    required this.initialHours,
    required this.initialMinutes,
    required this.isFinished,
    required this.isRunning,
    this.remainingSeconds,
    required this.onTimeChanged,
    required this.brightness,
  });

  @override
  State<InlineTimePicker> createState() => _InlineTimePickerState();
}

class _InlineTimePickerState extends State<InlineTimePicker>
    with TickerProviderStateMixin {
  late int _hours;
  late int _minutes;
  bool _isHoursDragging = false;
  bool _isMinutesDragging = false;
  double _hoursDragStartY = 0.0;
  double _minutesDragStartY = 0.0;
  double _hoursDragStartValue = 0.0;
  double _minutesDragStartValue = 0.0;
  double _currentDragY = 0.0;

  late AnimationController _hoursAnimationController;
  late AnimationController _minutesAnimationController;
  late Animation<double> _hoursScaleAnimation;
  late Animation<double> _minutesScaleAnimation;

  @override
  void initState() {
    super.initState();
    _updateDisplayValues();

    _hoursAnimationController = AnimationController(
      duration: const Duration(milliseconds: 150),
      vsync: this,
    );

    _minutesAnimationController = AnimationController(
      duration: const Duration(milliseconds: 150),
      vsync: this,
    );

    _hoursScaleAnimation = Tween<double>(begin: 1.0, end: 1.1).animate(
      CurvedAnimation(
        parent: _hoursAnimationController,
        curve: Curves.easeOut,
      ),
    );

    _minutesScaleAnimation = Tween<double>(begin: 1.0, end: 1.1).animate(
      CurvedAnimation(
        parent: _minutesAnimationController,
        curve: Curves.easeOut,
      ),
    );
  }

  @override
  void dispose() {
    _hoursAnimationController.dispose();
    _minutesAnimationController.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(InlineTimePicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialHours != widget.initialHours ||
        oldWidget.initialMinutes != widget.initialMinutes ||
        oldWidget.isRunning != widget.isRunning ||
        oldWidget.remainingSeconds != widget.remainingSeconds) {
      _updateDisplayValues();
    }
  }

  void _updateDisplayValues() {
    if (widget.remainingSeconds != null) {
      // Always show the current remaining time from the session
      final remaining = widget.remainingSeconds!;
      _hours = remaining ~/ 3600;
      _minutes = (remaining % 3600) ~/ 60;
    } else {
      // Fallback to initial values if no remaining seconds
      _hours = widget.initialHours;
      _minutes = widget.initialMinutes;
    }
  }

  void _onHoursDragStart(DragStartDetails details) {
    if (!widget.isFinished) {
      _isHoursDragging = true;
      _hoursDragStartY = details.localPosition.dy;
      _hoursDragStartValue = _hours.toDouble(); // Store the original value when drag starts
      _currentDragY = _hoursDragStartY;
    }
  }

  void _onHoursDragUpdate(DragUpdateDetails details) {
    if (_isHoursDragging) {
      _currentDragY = details.localPosition.dy;
      // Calculate total drag distance from start position
      final totalDragDistance = _hoursDragStartY - _currentDragY;
      // Each 50px of drag changes by 1 unit
      final valueChange = (totalDragDistance / 50).round();
      // Calculate new value from the original start value
      final newHours = (_hoursDragStartValue + valueChange).clamp(0, 23).toInt();

      if (newHours != _hours) {
        setState(() {
          _hours = newHours;
        });
        // Update duration when dragging, regardless of running state
        widget.onTimeChanged(_hours, _minutes);
        // Add vibration feedback
        HapticFeedback.lightImpact();
      }
    }
  }

  void _onHoursDragEnd(DragEndDetails details) {
    setState(() {
      _isHoursDragging = false;
    });
  }

  void _onMinutesDragStart(DragStartDetails details) {
    if (!widget.isFinished) {
      _isMinutesDragging = true;
      _minutesDragStartY = details.localPosition.dy;
      _minutesDragStartValue = _minutes.toDouble(); // Store the original value when drag starts
      _currentDragY = _minutesDragStartY;
    }
  }

  void _onMinutesDragUpdate(DragUpdateDetails details) {
    if (_isMinutesDragging) {
      _currentDragY = details.localPosition.dy;
      // Calculate total drag distance from start position
      final totalDragDistance = _minutesDragStartY - _currentDragY;
      // Each 50px of drag changes by 1 unit
      final valueChange = (totalDragDistance / 50).round();
      // Calculate new value from the original start value
      final newMinutes = (_minutesDragStartValue + valueChange).clamp(0, 59).toInt();

      if (newMinutes != _minutes) {
        setState(() {
          _minutes = newMinutes;
        });
        // Update duration when dragging, regardless of running state
        widget.onTimeChanged(_hours, _minutes);
        // Add vibration feedback
        HapticFeedback.lightImpact();
      }
    }
  }

  void _onMinutesDragEnd(DragEndDetails details) {
    setState(() {
      _isMinutesDragging = false;
    });
  }

  List<Widget> _buildHoursStackChildren() {
    return [
      // Main hours text with smooth animation
      AnimatedSwitcher(
        duration: const Duration(milliseconds: 200),
        transitionBuilder: (Widget child, Animation<double> animation) {
          return FadeTransition(
            opacity: animation,
            child: ScaleTransition(scale: animation, child: child),
          );
        },
        child: Text(
          _hours.toString().padLeft(2, '0'),
          key: ValueKey<int>(_hours),
          style: TextStyle(
            fontSize: 72,
            fontWeight: FontWeight.bold,
            color: widget.isFinished
                ? Colors.green
                : widget.brightness == Brightness.dark
                    ? Colors.white
                    : Colors.blue[800],
          ),
        ),
      ),
    ];
  }

  List<Widget> _buildMinutesStackChildren() {
    return [
      // Main minutes text with smooth animation
      AnimatedSwitcher(
        duration: const Duration(milliseconds: 200),
        transitionBuilder: (Widget child, Animation<double> animation) {
          return FadeTransition(
            opacity: animation,
            child: ScaleTransition(scale: animation, child: child),
          );
        },
        child: Text(
          _minutes.toString().padLeft(2, '0'),
          key: ValueKey<int>(_minutes),
          style: TextStyle(
            fontSize: 72,
            fontWeight: FontWeight.bold,
            color: widget.isFinished
                ? Colors.green
                : widget.brightness == Brightness.dark
                    ? Colors.white
                    : Colors.blue[800],
          ),
        ),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final statusText = widget.isFinished
        ? 'Finished! 🎉'
        : (_isHoursDragging || _isMinutesDragging)
            ? 'Release to set'
            : widget.isRunning
                ? 'Running...'
                : 'Hold and drag to change';

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        // Time display with draggable numbers
        widget.isRunning
            ? _buildRunningTimeDisplay()
            : FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Hours section
                    GestureDetector(
                      onVerticalDragStart: _onHoursDragStart,
                      onVerticalDragUpdate: _onHoursDragUpdate,
                      onVerticalDragEnd: _onHoursDragEnd,
                      behavior: HitTestBehavior.opaque,
                      child: Stack(
                        children: _buildHoursStackChildren(),
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Text(
                      ':',
                      style: TextStyle(fontSize: 48, fontWeight: FontWeight.bold, color: Colors.grey),
                    ),
                    const SizedBox(width: 8),
                    // Minutes section
                    GestureDetector(
                      onVerticalDragStart: _onMinutesDragStart,
                      onVerticalDragUpdate: _onMinutesDragUpdate,
                      onVerticalDragEnd: _onMinutesDragEnd,
                      behavior: HitTestBehavior.opaque,
                      child: Container(
                        height: 120,
                        width: 90,
                        color: Colors.transparent,
                        child: Stack(
                          alignment: Alignment.center,
                          clipBehavior: Clip.none,
                          children: _buildMinutesStackChildren(),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

        // Subtitle (hide or lower opacity while running)
        if (!widget.isRunning)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                statusText,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                softWrap: false,
                style: TextStyle(
                  fontSize: 12,
                  color: widget.brightness == Brightness.dark
                      ? Colors.grey.shade400
                      : Colors.grey.shade600,
                ),
              ),
            ),
          ),
        if (widget.isRunning)
          const SizedBox.shrink(),
      ],
    );
  }

  Widget _buildRunningTimeDisplay() {
    if (widget.remainingSeconds == null) return const SizedBox();

    final totalSeconds = widget.remainingSeconds!;
    final hours = totalSeconds ~/ 3600;
    final minutes = (totalSeconds % 3600) ~/ 60;
    final seconds = totalSeconds % 60;

    final textColor = widget.brightness == Brightness.dark ? Colors.white : Colors.blue[800];

    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          // Hours (only show if > 0)
          if (hours > 0) ...[
            Text(
              hours.toString().padLeft(2, '0'),
              maxLines: 1,
              softWrap: false,
              style: TextStyle(
                fontSize: 42,
                fontWeight: FontWeight.bold,
                color: textColor,
              ),
            ),
            Text(
              ':',
              maxLines: 1,
              softWrap: false,
              style: TextStyle(
                fontSize: 42,
                fontWeight: FontWeight.bold,
                color: textColor,
              ),
            ),
          ],
          // Minutes
          Text(
            minutes.toString().padLeft(2, '0'),
            maxLines: 1,
            softWrap: false,
            style: TextStyle(
              fontSize: 42,
              fontWeight: FontWeight.bold,
              color: textColor,
            ),
          ),
          // Minutes colon
          Text(
            ':',
            maxLines: 1,
            softWrap: false,
            style: TextStyle(
              fontSize: 42,
              fontWeight: FontWeight.bold,
              color: textColor,
            ),
          ),
          // Seconds
          Text(
            seconds.toString().padLeft(2, '0'),
            maxLines: 1,
            softWrap: false,
            style: TextStyle(
              fontSize: 42,
              fontWeight: FontWeight.bold,
              color: textColor,
            ),
          ),
        ],
      ),
    );
  }
}

class _ConfirmationResult {
  final bool confirmed;
  final bool dontShowAgain;

  _ConfirmationResult({required this.confirmed, required this.dontShowAgain});
}

class _TimerConfirmationDialog extends StatefulWidget {
  const _TimerConfirmationDialog();

  @override
  State<_TimerConfirmationDialog> createState() => _TimerConfirmationDialogState();
}

class _TimerConfirmationDialogState extends State<_TimerConfirmationDialog> {
  bool _dontShowAgain = false;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('End Previous Session?'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'A timer is already running in another folder. '
            'Starting a new timer will end the current session.',
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Checkbox(
                value: _dontShowAgain,
                onChanged: (value) {
                  setState(() {
                    _dontShowAgain = value ?? false;
                  });
                },
              ),
              const Expanded(
                child: Text(
                  "Don't show this again",
                  style: TextStyle(fontSize: 14),
                ),
              ),
            ],
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(
            _ConfirmationResult(confirmed: false, dontShowAgain: _dontShowAgain),
          ),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(
            _ConfirmationResult(confirmed: true, dontShowAgain: _dontShowAgain),
          ),
          child: const Text('End & Start New'),
        ),
      ],
    );
  }
}

class _ScaleOnPress extends StatefulWidget {
  final double pressedScale;
  final Widget child;

  const _ScaleOnPress({
    required this.pressedScale,
    required this.child,
  });

  @override
  State<_ScaleOnPress> createState() => _ScaleOnPressState();
}

class _ScaleOnPressState extends State<_ScaleOnPress> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTapDown: (_) {
        if (!mounted) return;
        setState(() => _pressed = true);
      },
      onTapCancel: () {
        if (!mounted) return;
        setState(() => _pressed = false);
      },
      onTapUp: (_) {
        if (!mounted) return;
        setState(() => _pressed = false);
      },
      child: AnimatedScale(
        scale: _pressed ? widget.pressedScale : 1.0,
        duration: const Duration(milliseconds: 90),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}

// Custom painter for the circular progress indicator
class TimerProgressPainter extends CustomPainter {
  final double progress;
  final bool isFinished;
  final Brightness brightness;

  TimerProgressPainter({required this.progress, required this.isFinished, required this.brightness});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 3; // Adjusted for 6px stroke

    // Draw track ring (full 360°)
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -3.14159 / 2,
      6.28318,
      false,
      Paint()
        ..color = brightness == Brightness.dark
            ? const Color(0xFF4A5552) // Visible but subtle gray
            : Colors.grey[300]!
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6 // Thin ring
        ..strokeCap = StrokeCap.round,
    );

    // Draw progress arc
    if (progress > 0) {
      final activeColor = isFinished
          ? Colors.green
          : brightness == Brightness.dark
              ? const Color(0xFF5BA99C) // Muted accent
              : Colors.blue[800]!;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        -3.14159 / 2,
        6.28318 * progress,
        false,
        Paint()
          ..color = activeColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6 // Thin ring
          ..strokeCap = StrokeCap.round,
      );
    }

    // NO inner disc - transparent center
  }

  @override
  bool shouldRepaint(TimerProgressPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.isFinished != isFinished ||
        oldDelegate.brightness != brightness;
  }
}

class FocusModeScreen extends StatefulWidget {
  final String folderId;

  const FocusModeScreen({
    super.key,
    required this.folderId,
  });

  @override
  State<FocusModeScreen> createState() => _FocusModeScreenState();
}

class _FocusModeScreenState extends State<FocusModeScreen> {
  bool _controlsVisible = true;
  Timer? _controlsHideTimer;
  bool _isExiting = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
      await SystemChrome.setPreferredOrientations([
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
      if (!mounted) return;
      _startControlsAutoHide();
    });
  }

  @override
  void dispose() {
    _controlsHideTimer?.cancel();
    super.dispose();
  }

  void _startControlsAutoHide() {
    _controlsHideTimer?.cancel();
    if (!mounted) return;
    setState(() => _controlsVisible = true);

    _controlsHideTimer = Timer(const Duration(seconds: 3), () {
      if (!mounted || _isExiting) return;
      setState(() => _controlsVisible = false);
    });
  }

  void _toggleControlsVisibility() {
    if (_isExiting) return;
    if (_controlsVisible) {
      _controlsHideTimer?.cancel();
      setState(() => _controlsVisible = false);
      return;
    }
    _startControlsAutoHide();
  }

  Future<void> _restoreSystemUi() async {
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    await SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
    ]);
  }

  Future<void> _exitFromFocusMode({FocusExitResult result = FocusExitResult.none}) async {
    if (_isExiting) return;
    _isExiting = true;
    _controlsHideTimer?.cancel();

    await _restoreSystemUi();
    if (!mounted) return;
    Navigator.of(context).pop(result);
  }

  Future<void> _endFromFocusMode(TimerManager timerManager) async {
    if (_isExiting) return;
    setState(() => _isExiting = true);
    _controlsHideTimer?.cancel();

    await timerManager.completeSessionForFolder(widget.folderId);
    await _restoreSystemUi();

    if (!mounted) return;
    Navigator.of(context).pop(FocusExitResult.goToTimers);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (_, __) {
        _exitFromFocusMode();
      },
      child: Scaffold(
        backgroundColor: const Color(0xFF0A0A0A),
        body: Consumer<TimerManager>(
          builder: (context, timerManager, _) {
            final session = timerManager.getSessionForFolder(widget.folderId);
            if (session == null) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (!mounted) return;
                _exitFromFocusMode();
              });
              return const SizedBox.shrink();
            }

            final progress =
                (session.totalSeconds - session.remainingSeconds) / session.totalSeconds;
            final isFinished = session.remainingSeconds <= 0;
            if (isFinished && !_isExiting) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (!mounted) return;
                _exitFromFocusMode(result: FocusExitResult.goToTimers);
              });
            }

            final hours = session.remainingSeconds ~/ 3600;
            final minutes = (session.remainingSeconds % 3600) ~/ 60;
            final seconds = session.remainingSeconds % 60;

            final timeText = hours > 0
                ? '${hours.toString().padLeft(2, '0')}:${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}'
                : '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';

            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _toggleControlsVisibility,
              child: Stack(
                children: [
                  SafeArea(
                    child: Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(999),
                            child: Container(
                              height: 5,
                              color: const Color(0xFF1E1E1E),
                              child: TweenAnimationBuilder<double>(
                                tween: Tween<double>(
                                  begin: 0.0,
                                  end: progress < 0
                                      ? 0.0
                                      : (progress > 1.0 ? 1.0 : progress),
                                ),
                                duration: const Duration(milliseconds: 250),
                                curve: Curves.easeOut,
                                builder: (context, animatedProgress, _) {
                                  return Align(
                                    alignment: Alignment.centerLeft,
                                    child: FractionallySizedBox(
                                      widthFactor: animatedProgress,
                                      child: Container(
                                        color: const Color(0xFF5BA99C),
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                          ),
                        ),
                        Expanded(
                          child: Center(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 24),
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  timeText,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 180,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.white,
                                    letterSpacing: 2,
                                    shadows: [
                                      Shadow(
                                        color: Color(0x80000000),
                                        offset: Offset(0.0, 2.0),
                                        blurRadius: 6.0,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(999),
                            child: Container(
                              height: 5,
                              color: const Color(0xFF1E1E1E),
                              child: TweenAnimationBuilder<double>(
                                tween: Tween<double>(
                                  begin: 0.0,
                                  end: progress < 0
                                      ? 0.0
                                      : (progress > 1.0 ? 1.0 : progress),
                                ),
                                duration: const Duration(milliseconds: 250),
                                curve: Curves.easeOut,
                                builder: (context, animatedProgress, _) {
                                  return Align(
                                    alignment: Alignment.centerLeft,
                                    child: FractionallySizedBox(
                                      widthFactor: animatedProgress,
                                      child: Container(
                                        color: const Color(0xFF5BA99C),
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  AnimatedPositioned(
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeOut,
                    bottom: _controlsVisible ? 40 : -100,
                    right: 40,
                    child: AnimatedOpacity(
                      opacity: _controlsVisible ? 1.0 : 0.0,
                      duration: const Duration(milliseconds: 200),
                      curve: Curves.easeOut,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          GestureDetector(
                            onTap: _isExiting
                                ? null
                                : () {
                                    if (session.isRunning) {
                                      timerManager.pauseSession();
                                    } else {
                                      timerManager.startSessionForFolder(widget.folderId);
                                    }
                                    _startControlsAutoHide();
                                  },
                            child: Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.08),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.18),
                                  width: 1,
                                ),
                              ),
                              child: Icon(
                                session.isRunning
                                    ? Icons.pause
                                    : Icons.play_arrow,
                                color: Colors.white,
                                size: 22,
                              ),
                            ),
                          ),
                          const SizedBox(width: 14),
                          GestureDetector(
                            onTap: _isExiting
                                ? null
                                : () => _endFromFocusMode(timerManager),
                            child: Opacity(
                              opacity: _isExiting ? 0.5 : 1.0,
                              child: Container(
                                width: 44,
                                height: 44,
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.08),
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.18),
                                    width: 1,
                                  ),
                                ),
                                child: const Icon(
                                  Icons.stop,
                                  color: Colors.white,
                                  size: 22,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  AnimatedPositioned(
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeOut,
                    top: _controlsVisible ? 40 : -100,
                    right: 40,
                    child: AnimatedOpacity(
                      opacity: _controlsVisible ? 1.0 : 0.0,
                      duration: const Duration(milliseconds: 200),
                      curve: Curves.easeOut,
                      child: GestureDetector(
                        onTap: _isExiting
                            ? null
                            : () => _exitFromFocusMode(),
                        child: Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.08),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.18),
                              width: 1,
                            ),
                          ),
                          child: const Icon(
                            Icons.close,
                            color: Colors.white,
                            size: 22,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}







