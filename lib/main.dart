import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';

import 'folders_screen.dart';
import 'calendar_screen.dart';
import 'quiz_screen.dart';
import 'more_screen.dart';
import 'custom_timer_screen.dart';
import 'achievements_screen.dart';
import 'timer_manager.dart';
import 'theme_provider.dart';
import 'package:study_tracker/sound/sfx.dart';
import 'achievement_toast_service.dart';
import 'achievements_store.dart';
import 'data/app_db.dart';

final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
    FlutterLocalNotificationsPlugin();

final GlobalKey<NavigatorState> rootNavKey = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final db = AppDb();
  appDb = db;

  // Initialize sound manager
  await SoundManager().initialize();

  // Initialize foreground task for background timer
  // FlutterForegroundTask.init(
  //   androidNotificationOptions: AndroidNotificationOptions(
  //     channelId: 'study_timer_channel',
  //     channelName: 'Study Timer',
  //     channelDescription: 'Shows study timer notifications',
  //   ),
  //   iosNotificationOptions: const IOSNotificationOptions(),
  //   foregroundTaskOptions: ForegroundTaskOptions(
  //     eventAction: ForegroundTaskEventAction.repeat(1000),
  //   ),
  // );

  // Initialize local notifications
  const AndroidInitializationSettings initializationSettingsAndroid =
      AndroidInitializationSettings('@mipmap/ic_launcher');

  const DarwinInitializationSettings initializationSettingsIOS =
      DarwinInitializationSettings();

  const InitializationSettings initializationSettings = InitializationSettings(
    android: initializationSettingsAndroid,
    iOS: initializationSettingsIOS,
  );

  await flutterLocalNotificationsPlugin.initialize(initializationSettings);

  // Create notification channel for Android
  const AndroidNotificationChannel channel = AndroidNotificationChannel(
    'study_timer_channel',
    'Study Timer',
    description: 'Shows study timer notifications',
    importance: Importance.max,
  );

  await flutterLocalNotificationsPlugin
      .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>()
      ?.createNotificationChannel(channel);

  // Initialize achievement toast service
  AchievementToastService.init(rootNavKey);

  // Request notification permission on Android 13+.
  if (Platform.isAndroid) {
    try {
      await Permission.notification.request();
    } catch (_) {}
  }

  await AchievementsStore.instance.init(db);

  runApp(const StudyTrackerApp());
}

class StudyTrackerApp extends StatelessWidget {
  const StudyTrackerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => TimerManager()),
        ChangeNotifierProvider(create: (_) => ThemeProvider()),
      ],
      child: Consumer<ThemeProvider>(
        builder: (context, themeProvider, child) {
          return MaterialApp(
            debugShowCheckedModeBanner: false,
            navigatorKey: rootNavKey,
            title: 'Study Tracker',
            theme: ThemeData(
              useMaterial3: true,
              scaffoldBackgroundColor: const Color(0xFF0F1413),
              colorSchemeSeed: Colors.teal,
              brightness: Brightness.light,
            ),
            darkTheme: ThemeData(
              useMaterial3: true,
              scaffoldBackgroundColor: const Color(0xFF0F1413),
              colorSchemeSeed: Colors.teal,
              brightness: Brightness.dark,
            ),
            themeMode: themeProvider.themeMode,
            home: const RootScaffold(),
          );
        },
      ),
    );
  }
}

class RootScaffold extends StatefulWidget {
  const RootScaffold({super.key});

  @override
  State<RootScaffold> createState() => _RootScaffoldState();
}

class _RootScaffoldState extends State<RootScaffold> {
  int _index = 0;

  void _setIndex(int i) {
    setState(() => _index = i);
  }

  @override
  void dispose() {
    SoundManager().dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      FoldersScreen(
        onGoToAchievements: () {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => const AchievementsScreen(),
            ),
          );
        },
      ),
      const CalendarPlaceholder(),
      const QuizScreen(),
      const MoreScreen(),
    ];

    return Scaffold(
      body: Stack(
        children: [
          IndexedStack(
            index: _index,
            children: pages,
          ),
          // Floating timer widget - only show when timer is actively running
          Consumer<TimerManager>(
            builder: (context, timerManager, _) {
              if (!timerManager.hasActiveSession) {
                return const SizedBox.shrink();
              }
              return _FloatingTimerWidget(
                session: timerManager.currentSession!,
                onFinish: () => timerManager.completeSession(),
                onTap: () {
                  // Navigate to the timer view for the currently active session.
                  final s = timerManager.currentSession;
                  if (s == null) return;
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => CustomTimerScreen(
                        folderName: s.folderName,
                        folderId: s.folderId,
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) {
          SoundManager().playButtonClick();
          _setIndex(i);
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.folder_outlined),
            selectedIcon: Icon(Icons.folder),
            label: 'Folders',
          ),
          NavigationDestination(
            icon: Icon(Icons.calendar_month_outlined),
            selectedIcon: Icon(Icons.calendar_month),
            label: 'Calendar',
          ),
          NavigationDestination(
            icon: Icon(Icons.quiz_outlined),
            selectedIcon: Icon(Icons.quiz),
            label: 'Quiz',
          ),
          NavigationDestination(
            icon: Icon(Icons.more_horiz_outlined),
            selectedIcon: Icon(Icons.more_horiz),
            label: 'More',
          ),
        ],
      ),
    );
  }

  void _showFinishDialog(BuildContext context, TimerManager timerManager) {
    if (!timerManager.showConfirmation) {
      _completeSession(context, timerManager);
      return;
    }

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Complete Session?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Are you sure you want to finish this session?'),
            const SizedBox(height: 16),
            CheckboxListTile(
              value: !timerManager.showConfirmation,
              onChanged: (v) {
                timerManager.setDontShowConfirmation(v ?? false);
              },
              title: const Text('Don\'t show again'),
              dense: true,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.pop(ctx);
              _completeSession(context, timerManager);
            },
            child: const Text('Finish'),
          ),
        ],
      ),
    );
  }

  void _completeSession(BuildContext context, TimerManager timerManager) {
    final session = timerManager.currentSession;
    if (session == null) return;
    // Record the elapsed time but keep the timer running as requested.
    // This will add the elapsed chunk to the folder and continue counting
    // from the remaining time.
    timerManager.checkpointSession();

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Session recorded; timer continues. You studied for ${session.formatTime(session.elapsedSeconds)}',
          ),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  void _saveSessionToDatabase(TimerSession session) async {
    try {
      // TODO: Convert string folderId to int for database storage
      // For now, we skip database storage since folder times are updated via callback
      // await appDb.addSession(
      //   folderId: int.tryParse(session.folderId) ?? 0,
      //   startAt: session.startTime,
      //   endAt: session.startTime.add(Duration(seconds: session.elapsedSeconds)),
      // );
    } catch (e) {
      // ignore: avoid_print
      print('Failed to save session: $e');
    }
  }
}

class CalendarPlaceholder extends StatelessWidget {
  const CalendarPlaceholder({super.key});

  @override
  Widget build(BuildContext context) {
    return const CalendarScreen();
  }
}

// Floating timer widget - appears near bottom without blocking nav bar
class _FloatingTimerWidget extends StatefulWidget {
  final TimerSession session;
  final Future<void> Function() onFinish;
  final VoidCallback onTap;

  const _FloatingTimerWidget({
    required this.session,
    required this.onFinish,
    required this.onTap,
  });

  @override
  State<_FloatingTimerWidget> createState() => _FloatingTimerWidgetState();
}

class _FloatingTimerWidgetState extends State<_FloatingTimerWidget>
    with WidgetsBindingObserver {
  late StreamController<void> _updateStream;

  @override
  void initState() {
    super.initState();
    _updateStream = StreamController<void>.broadcast();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _updateStream.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Positioned(
      bottom: 80, // Above the nav bar
      right: 16,
      left: 16,
      child: StreamBuilder<void>(
        stream: _updateStream.stream,
        initialData: null,
        builder: (context, _) {
          return Container(
            decoration: BoxDecoration(
              color: widget.session.remainingSeconds <= 0
                  ? Colors.green
                  : Colors.blue,
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.2),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                // Timer display
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: widget.onTap,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          widget.session.folderName,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                            fontSize: 12,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          widget.session.formatTime(widget.session.remainingSeconds),
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 20,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                // Control buttons
                if (widget.session.isRunning)
                  IconButton(
                    icon: const Icon(Icons.pause, color: Colors.white),
                    onPressed: () {
                      context.read<TimerManager>().pauseSession();
                      _updateStream.add(null);
                    },
                  )
                else
                  IconButton(
                    icon: const Icon(Icons.play_arrow, color: Colors.white),
                    onPressed: () {
                      context.read<TimerManager>().startSessionForFolder(widget.session.folderId);
                      _updateStream.add(null);
                    },
                  ),
                IconButton(
                  icon: const Icon(Icons.check_circle, color: Colors.white),
                  onPressed: () async {
                    await widget.onFinish();
                    _updateStream.add(null);
                  },
                  tooltip: 'Finish session',
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
