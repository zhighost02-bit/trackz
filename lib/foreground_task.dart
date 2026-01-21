import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'data/app_db.dart';

@pragma('vm:entry-point')
void startCallback() {
  FlutterForegroundTask.setTaskHandler(_StudyTaskHandler());
}

class _StudyTaskHandler extends TaskHandler {
  DateTime? _sessionStartTime;
  String _folderName = 'Study Timer';

  @override
  Future<void> onStart(DateTime timestamp, TaskStarter starter) async {
    // Initialize notification when service starts
    try {
      final active = await appDb.getActiveTimer();
      if (active != null) {
        _sessionStartTime = active.activeTimer.startedAt;
        _folderName = active.folderName;
        
        // Show initial notification
        // Debug: log that we're setting the initial notification
        // ignore: avoid_print
        print('ForegroundTask: setting initial notification for "$_folderName"');
        await FlutterForegroundTask.updateService(
          notificationTitle: _folderName,
          notificationText: 'Studying: 0s',
        );
      }
    } catch (e) {
      // ignore: avoid_print
      print('Error in onStart: $e');
    }
  }

  @override
  void onRepeatEvent(DateTime timestamp) {
    // Update notification without async operations
    if (_sessionStartTime != null) {
      final elapsed = DateTime.now().difference(_sessionStartTime!).inSeconds;
      final hours = elapsed ~/ 3600;
      final minutes = (elapsed % 3600) ~/ 60;
      final seconds = elapsed % 60;

      String timeString;
      if (hours > 0) {
        timeString = '${hours}h ${minutes}m ${seconds}s';
      } else if (minutes > 0) {
        timeString = '${minutes}m ${seconds}s';
      } else {
        timeString = '${seconds}s';
      }

      // Update the foreground notification
      // Debug: log update action so we can correlate with Android notify() logs
      // ignore: avoid_print
      print('ForegroundTask: updateService() -> "$timeString"');
      FlutterForegroundTask.updateService(
        notificationTitle: _folderName,
        notificationText: 'Studying: $timeString',
      );

      // Forward tick to main isolate
      FlutterForegroundTask.sendDataToMain({'tick': timestamp.toIso8601String(), 'elapsed': elapsed});
    }
  }

  @override
  Future<void> onDestroy(DateTime timestamp, bool isTimeout) async {
    // Cleanup when the task is destroyed. Keep lightweight to avoid heavy IO here.
    // ignore: avoid_print
    print('ForegroundTask: onDestroy called, isTimeout=$isTimeout');
  }

  @override
  void onReceiveData(Object data) {
    // Handle data sent from main app
    if (data is Map) {
      if (data.containsKey('startTime') && data.containsKey('folderName')) {
        _sessionStartTime = DateTime.parse(data['startTime'] as String);
        _folderName = data['folderName'] as String;
      }
    }
  }

  @override
  void onNotificationButtonPressed(String id) {}

  @override
  void onNotificationPressed() {}

  @override
  void onNotificationDismissed() {}
}