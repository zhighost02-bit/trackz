import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'main.dart';
import 'package:flutter/widgets.dart';
import 'foreground_task.dart';
import 'data/app_db.dart';

class TimerSession {
  final int folderId;
  final String folderName;
  int totalSeconds;
  final DateTime startTime;
  int remainingSeconds;
  bool isRunning;
  Timer? _internalTimer;

  TimerSession({
    required this.folderId,
    required this.folderName,
    required this.totalSeconds,
    required this.startTime,
  })  : remainingSeconds = totalSeconds,
        isRunning = false,  // Start paused, not running
        _internalTimer = null;

  int get elapsedSeconds => totalSeconds - remainingSeconds;

  void startTicking(VoidCallback onTick) {
    if (isRunning) return;
    isRunning = true;
    _internalTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (remainingSeconds > 0) {
        remainingSeconds--;
        onTick();
      } else {
        _internalTimer?.cancel();
        isRunning = false;
        onTick(); // Call onTick for the final update when timer completes
      }
    });
  }

  void pause() {
    _internalTimer?.cancel();
    isRunning = false;
  }

  void resume() {
    isRunning = true;
  }

  void reset() {
    _internalTimer?.cancel();
    remainingSeconds = totalSeconds;
    isRunning = false;
  }

  void dispose() {
    _internalTimer?.cancel();
  }

  String formatTime(int seconds) {
    final mins = seconds ~/ 60;
    final secs = seconds % 60;
    return '${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
  }
}

class TimerManager extends ChangeNotifier {
  final Map<int, TimerSession> _folderSessions = {};
  TimerSession? _currentActiveSession;
  bool _showConfirmation = true;
  DateTime? _timerStartTime;
  int _lastElapsedSeconds = 0;
  
  // Callback to notify when folder time should be updated
  void Function(int folderId, int seconds)? onFolderTimeUpdate;

  TimerSession? get currentSession => _currentActiveSession;
  bool get showConfirmation => _showConfirmation;
  bool get hasActiveSession => _currentActiveSession != null;

  TimerManager() {
    _loadConfirmationSetting();
  }

  Future<void> _persistStudySessionChunk({
    required int folderId,
    required int seconds,
  }) async {
    if (seconds <= 0) return;

    final endAt = DateTime.now();
    final startAt = endAt.subtract(Duration(seconds: seconds));

    try {
      await appDb.addSession(
        folderId: folderId,
        startAt: startAt,
        endAt: endAt,
      );
    } catch (_) {
      // ignore failures to avoid breaking the timer UX
    }
  }

  Future<void> _loadConfirmationSetting() async {
    // Load user preference for confirmation dialog
    // For now, just use default
    _showConfirmation = true;
  }

  // Get session for a specific folder
  TimerSession? getSessionForFolder(int folderId) => _folderSessions[folderId];

  void startNewSession({
    required int folderId,
    required String folderName,
    required int minutes,
  }) {
    // Stop any currently running timer
    _currentActiveSession?.pause();
    _currentActiveSession = null;

    // Create or update session for this folder
    final existingSession = _folderSessions[folderId];
    if (existingSession != null) {
      // Update existing session
      existingSession.totalSeconds = minutes * 60;
      existingSession.remainingSeconds = minutes * 60;
      existingSession.isRunning = false;
    } else {
      // Create new session
      _folderSessions[folderId] = TimerSession(
        folderId: folderId,
        folderName: folderName,
        totalSeconds: minutes * 60,
        startTime: DateTime.now(),
      );
    }

    notifyListeners();
  }

  Future<void> _startForegroundTask(TimerSession session) async {
    // Send data to foreground task
    FlutterForegroundTask.sendDataToTask({
      'startTime': session.startTime.toIso8601String(),
      'folderName': session.folderName,
    });

    // Start the foreground task
    await FlutterForegroundTask.startService(
      notificationTitle: session.folderName,
      notificationText: 'Studying: 0s',
      callback: startCallback,
    );
  }

  Future<void> _stopForegroundTask() async {
    await FlutterForegroundTask.stopService();
  }

  void pauseSession() {
    final session = _currentActiveSession;
    if (session == null) return;

    final elapsedSeconds = session.elapsedSeconds;
    if (elapsedSeconds > 0) {
      _addElapsedTimeToFolder(session.folderId, elapsedSeconds);

      // Robust model: commit a chunk at pause, then treat the remaining time
      // as a fresh session on resume.
      session.totalSeconds = session.remainingSeconds;
      _lastElapsedSeconds = 0;
    }

    session.pause();
    _stopForegroundTask();
    _stopTimerNotification();

    // Keep session active and preserve elapsed time.
    _timerStartTime = null;
    _lastElapsedSeconds = session.elapsedSeconds;
    notifyListeners();
  }

  void resumeSession() {
    if (_currentActiveSession != null && _timerStartTime != null) {
      _startTimerNotification(_currentActiveSession!);

      // Start a timer that updates based on actual elapsed time
      _currentActiveSession!.startTicking(() {
        if (_timerStartTime != null) {
          final elapsed = DateTime.now().difference(_timerStartTime!).inSeconds;
          if (elapsed != _lastElapsedSeconds) {
            _lastElapsedSeconds = elapsed;
            // Calculate remaining time based on actual elapsed time
            _currentActiveSession!.remainingSeconds = (_currentActiveSession!.totalSeconds - elapsed).clamp(0, _currentActiveSession!.totalSeconds);

            notifyListeners();

            // Update notification asynchronously
            _updateTimerNotification(_currentActiveSession!).catchError((e) {
              // Silently handle errors to avoid breaking the timer
            });

            // Check if timer completed
            if (_currentActiveSession!.remainingSeconds <= 0 && _currentActiveSession!.isRunning) {
              _onTimerComplete();
            }
          }
        }
      });
    }
  }

  void resetSession() {
    final session = _currentActiveSession;
    if (session == null) return;

    // Reset is local: stop if running and set elapsed back to 0,
    // but keep the session active (do not finalize or save).
    session.reset();
    _stopForegroundTask();
    _stopTimerNotification();
    _timerStartTime = null;
    _lastElapsedSeconds = 0;
    notifyListeners();
  }

  void updateSessionDuration(int folderId, int newMinutes) {
    final session = _folderSessions[folderId];
    if (session != null) {
      final newTotalSeconds = newMinutes * 60;
      if (session.isRunning) {
        // If running, adjust remaining time based on elapsed time
        final elapsed = session.elapsedSeconds;
        session.totalSeconds = newTotalSeconds;
        session.remainingSeconds = newTotalSeconds - elapsed;
      } else {
        // If paused, just update the total time
        session.totalSeconds = newTotalSeconds;
        session.remainingSeconds = newTotalSeconds;
      }
      notifyListeners();
    }
  }

  // Start session for a specific folder
  void startSessionForFolder(int folderId) {
    final session = _folderSessions[folderId];
    if (session != null && !session.isRunning) {
      // Stop any currently running timer
      _currentActiveSession?.pause();
      _currentActiveSession = session;

      // Record the actual start time while preserving any already elapsed time.
      // This allows pause/resume without losing elapsed progress.
      final alreadyElapsed = session.elapsedSeconds;
      _timerStartTime = DateTime.now().subtract(Duration(seconds: alreadyElapsed));
      _lastElapsedSeconds = alreadyElapsed;

      // Start foreground task for notifications
      _startForegroundTask(session);

      // Start timer notification
      _startTimerNotification(session);

      // Start the timer
      resumeSession();
      notifyListeners();
    }
  }

  String _formatTime(int seconds) {
    final hours = seconds ~/ 3600;
    final minutes = (seconds % 3600) ~/ 60;
    final secs = seconds % 60;

    if (hours > 0) {
      return '${hours.toString().padLeft(2, '0')}:${minutes.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
    } else {
      return '${minutes.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
    }
  }

  Future<void> _startTimerNotification(TimerSession session) async {
    const AndroidNotificationDetails androidPlatformChannelSpecifics =
        AndroidNotificationDetails(
      'study_timer_channel',
      'Study Timer',
      channelDescription: 'Shows study timer notifications',
      importance: Importance.max,
      priority: Priority.high,
      ongoing: true,
      autoCancel: false,
      showWhen: false,
      onlyAlertOnce: true, // Prevent alert sound/vibration on updates
    );

    const NotificationDetails platformChannelSpecifics =
        NotificationDetails(android: androidPlatformChannelSpecifics);

    // Use the same notification ID (0) and tag ('study_timer') to ensure updates replace the notification
    await flutterLocalNotificationsPlugin.show(
      0,
      'Studying: ${session.folderName}',
      'Time remaining: ${_formatTime(session.remainingSeconds)}',
      platformChannelSpecifics,
      payload: 'study_timer', // Consistent payload
    );
  }

  Future<void> _stopTimerNotification() async {
    await flutterLocalNotificationsPlugin.cancel(0);
  }

  Future<void> _updateTimerNotification(TimerSession session) async {
    if (session.isRunning && _currentActiveSession != null) {
      const AndroidNotificationDetails androidPlatformChannelSpecifics =
          AndroidNotificationDetails(
        'study_timer_channel',
        'Study Timer',
        channelDescription: 'Shows study timer notifications',
        importance: Importance.max,
        priority: Priority.high,
        ongoing: true,
        autoCancel: false,
        showWhen: false,
        onlyAlertOnce: true, // Prevent alert sound/vibration on updates
      );

      const NotificationDetails platformChannelSpecifics =
          NotificationDetails(android: androidPlatformChannelSpecifics);

      // Using the same notification ID (0) and payload will update the existing notification
      // This replaces the notification instead of creating a new one
      await flutterLocalNotificationsPlugin.show(
        0,
        'Studying: ${session.folderName}',
        'Time remaining: ${_formatTime(session.remainingSeconds)}',
        platformChannelSpecifics,
        payload: 'study_timer', // Consistent payload
      );
    }
  }

  void setDontShowConfirmation(bool value) {
    _showConfirmation = !value;
    notifyListeners();
  }

  void _onTimerComplete() {
    final session = _currentActiveSession;
    if (session == null) return;

    // This path is used when the countdown reaches 0.
    completeSessionForFolder(session.folderId);
  }

  Future<void> completeSession() async {
    final session = _currentActiveSession;
    if (session == null) {
      notifyListeners();
      return;
    }

    await completeSessionForFolder(session.folderId);
  }

  Future<void> completeSessionForFolder(int folderId) async {
    final session = _folderSessions[folderId];
    if (session == null) {
      notifyListeners();
      return;
    }

    final elapsedSeconds = session.elapsedSeconds;
    if (elapsedSeconds > 0) {
      _addElapsedTimeToFolder(folderId, elapsedSeconds);
    }

    // If this is the currently active session, stop any foreground/notification.
    final wasActive = _currentActiveSession?.folderId == folderId;
    if (wasActive) {
      session.pause();
      _currentActiveSession = null;
      _timerStartTime = null;
      _lastElapsedSeconds = 0;
      await _stopForegroundTask();
      _stopTimerNotification();
    }

    session.dispose();
    _folderSessions.remove(folderId);
    notifyListeners();
  }

  /// Record elapsed time for the current active session but keep the timer
  /// running. This writes the elapsed chunk to the folder (via callback),
  /// then reduces the session's `totalSeconds` to the remaining seconds
  /// and resets internal elapsed tracking so counting continues from now.
  void checkpointSession() {
    if (_currentActiveSession == null) return;
    final session = _currentActiveSession!;
    final elapsedSeconds = session.elapsedSeconds;
    if (elapsedSeconds > 0) {
      _addElapsedTimeToFolder(session.folderId, elapsedSeconds);
    }

    // Make remaining time the new total so future elapsed doesn't double-count
    session.totalSeconds = session.remainingSeconds;

    // Reset internal timers so resumeSession uses fresh start time
    _timerStartTime = DateTime.now();
    _lastElapsedSeconds = 0;

    // Update notification/state
    _updateTimerNotification(session).catchError((_) {});
    notifyListeners();
  }

  void _addElapsedTimeToFolder(int folderId, int seconds) {
    // Use callback to notify folder controller about time update
    _persistStudySessionChunk(folderId: folderId, seconds: seconds);
    onFolderTimeUpdate?.call(folderId, seconds);
  }

  void clearSession() {
    if (_currentActiveSession != null) {
      final folderId = _currentActiveSession!.folderId;
      _currentActiveSession!.dispose();
      _folderSessions.remove(folderId);
      _currentActiveSession = null;
    }
    notifyListeners();
  }

  @override
  void dispose() {
    for (final session in _folderSessions.values) {
      session.dispose();
    }
    _folderSessions.clear();
    _currentActiveSession = null;
    FlutterForegroundTask.stopService();
    super.dispose();
  }
}
