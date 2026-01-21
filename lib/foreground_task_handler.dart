// This file intentionally left minimal to avoid duplicate foreground task handlers.
// The real foreground task handler is in `foreground_task.dart`.

@pragma('vm:entry-point')
void startCallback() {
  // No-op: delegate to the primary handler in foreground_task.dart
}