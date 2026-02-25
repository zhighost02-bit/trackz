import 'package:flutter_foreground_task/flutter_foreground_task.dart';

class StudyTimerTaskHandler extends TaskHandler {
  @override
  Future<void> onStart(DateTime timestamp, TaskStarter starter) async {
    // Called when the task starts
  }

  @override
  void onRepeatEvent(DateTime timestamp) {
    // Called periodically
  }

  @override
  Future<void> onDestroy(DateTime timestamp) async {
    // Called when destroyed
  }

  @override
  void onReceiveData(Object data) {
    // Receive data from main
  }
}

@pragma('vm:entry-point')
void startCallback() {
  FlutterForegroundTask.setTaskHandler(StudyTimerTaskHandler());
}
