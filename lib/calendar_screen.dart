import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'data/app_db.dart';
import 'data/calendar_repository.dart';

class CalendarScreen extends StatefulWidget {
  const CalendarScreen({super.key});

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  late DateTime _selectedDate;
  int _viewMode = 0; // 0: Month, 1: Week, 2: Day
  late final CalendarRepository _calendarRepository;

  @override
  void initState() {
    super.initState();
    _selectedDate = DateTime.now();
    _calendarRepository = CalendarRepository(appDb);
  }

  String _formatSeconds(int totalSeconds) {
    final d = Duration(seconds: totalSeconds);
    final hours = d.inHours;
    final minutes = d.inMinutes.remainder(60);
    final seconds = d.inSeconds.remainder(60);

    if (hours > 0) {
      return '${hours}h ${minutes}m ${seconds}s';
    } else if (minutes > 0) {
      return '${minutes}m ${seconds}s';
    } else {
      return '${seconds}s';
    }
  }

  @override
  Widget build(BuildContext context) {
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
              title: const Text('Calendar'),
              actions: [
                Padding(
                  padding: const EdgeInsets.all(8.0),
                  child: Align(
                    alignment: Alignment.center,
                    child: Text(
                      _selectedDate.toString().split(' ')[0],
                      style: const TextStyle(fontSize: 14),
                    ),
                  ),
                ),
              ],
            ),
            body: Column(
              children: [
                SizedBox(height: kToolbarHeight + MediaQuery.of(context).padding.top),
                // Header
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  child: Row(
                    children: [
                      Text(
                        'Calendar',
                        style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: Theme.of(context).brightness == Brightness.dark
                              ? Colors.white
                              : Colors.black87,
                        ),
                      ),
                    ],
                  ),
                ),
                // View switcher buttons
                Padding(
                  padding: const EdgeInsets.all(12.0),
                  child: SegmentedButton<int>(
                    segments: const [
                      ButtonSegment(label: Text('Month'), value: 0),
                      ButtonSegment(label: Text('Week'), value: 1),
                      ButtonSegment(label: Text('Day'), value: 2),
                    ],
                    selected: {_viewMode},
                    onSelectionChanged: (Set<int> newSelection) {
                      setState(() {
                        _viewMode = newSelection.first;
                      });
                    },
                  ),
                ),
                // View content
                Expanded(
                  child: _buildViewContent(),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildViewContent() {
    switch (_viewMode) {
      case 0:
        return _buildMonthView();
      case 1:
        return _buildWeekView();
      case 2:
        return _buildDayView();
      default:
        return const SizedBox();
    }
  }

  // ===== MONTH VIEW =====
  Widget _buildMonthView() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(12),
      child: Column(
        children: [
          // Month/Year selector
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                icon: const Icon(Icons.chevron_left),
                onPressed: () {
                  setState(() {
                    _selectedDate =
                        DateTime(_selectedDate.year, _selectedDate.month - 1, 1);
                  });
                },
              ),
              Text(
                '${_monthName(_selectedDate.month)} ${_selectedDate.year}',
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              IconButton(
                icon: const Icon(Icons.chevron_right),
                onPressed: () {
                  setState(() {
                    _selectedDate =
                        DateTime(_selectedDate.year, _selectedDate.month + 1, 1);
                  });
                },
              ),
            ],
          ),
          const SizedBox(height: 16),
          // Weekday headers
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: const [
              Text('Sun', style: TextStyle(fontWeight: FontWeight.bold)),
              Text('Mon', style: TextStyle(fontWeight: FontWeight.bold)),
              Text('Tue', style: TextStyle(fontWeight: FontWeight.bold)),
              Text('Wed', style: TextStyle(fontWeight: FontWeight.bold)),
              Text('Thu', style: TextStyle(fontWeight: FontWeight.bold)),
              Text('Fri', style: TextStyle(fontWeight: FontWeight.bold)),
              Text('Sat', style: TextStyle(fontWeight: FontWeight.bold)),
            ],
          ),
          const SizedBox(height: 8),
          // Calendar grid
          StreamBuilder<Map<int, int>>(
            stream: _calendarRepository.watchTotalsByDayInMonth(
              _selectedDate.year,
              _selectedDate.month,
            ),
            builder: (context, snapshot) {
              final studyByDay = snapshot.data ?? {};
              final firstDayOfMonth =
                  DateTime(_selectedDate.year, _selectedDate.month, 1);
              final lastDayOfMonth = DateTime(
                _selectedDate.year,
                _selectedDate.month + 1,
                0,
              );

              final daysInMonth = lastDayOfMonth.day;
              final firstWeekday = firstDayOfMonth.weekday % 7; // 0 = Sunday

              final weeks = <List<int>>[];
              var currentWeek = List<int>.filled(7, 0);
              var weekIndex = 0;

              // Fill leading empty days
              for (var i = firstWeekday; i > 0; i--) {
                currentWeek[7 - i] = 0;
              }

              // Fill days of month
              for (var day = 1; day <= daysInMonth; day++) {
                currentWeek[weekIndex] = day;
                weekIndex++;

                if (weekIndex == 7) {
                  weeks.add(List.from(currentWeek));
                  currentWeek = List.filled(7, 0);
                  weekIndex = 0;
                }
              }

              // Add remaining week if not complete
              if (weekIndex > 0) {
                weeks.add(currentWeek);
              }

              return Column(
                children: weeks
                    .map(
                      (week) => Padding(
                        padding: const EdgeInsets.only(bottom: 8.0),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: week
                              .map(
                                (day) => SizedBox(
                                  width: 50,
                                  child: day == 0
                                      ? const SizedBox()
                                      : _buildDayCell(
                                          day,
                                          studyByDay[day] ?? 0,
                                        ),
                                ),
                              )
                              .toList(),
                        ),
                      ),
                    )
                    .toList(),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildDayCell(int day, int seconds) {
    final timeStr = _formatSeconds(seconds);
    final isToday = DateTime.now().day == day &&
        DateTime.now().month == _selectedDate.month &&
        DateTime.now().year == _selectedDate.year;

    return GestureDetector(
      onTap: () {
        setState(() {
          _selectedDate = DateTime(_selectedDate.year, _selectedDate.month, day);
          _viewMode = 2; // Switch to day view
        });
      },
      child: Card(
        color: isToday ? Colors.teal[100] : null,
        child: Padding(
          padding: const EdgeInsets.all(4.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '$day',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: isToday ? Colors.teal[900] : null,
                ),
              ),
              const SizedBox(height: 2),
              if (seconds > 0)
                Text(
                  timeStr,
                  style: const TextStyle(fontSize: 10),
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
            ],
          ),
        ),
      ),
    );
  }

  // ===== WEEK VIEW =====
  Widget _buildWeekView() {
    final now = _selectedDate;
    final startOfWeek =
        now.subtract(Duration(days: now.weekday % 7)); // Start on Sunday
    final endOfWeek = startOfWeek.add(const Duration(days: 7));

    return StreamBuilder<Map<DateTime, int>>(
      stream: _calendarRepository.watchTotalsPerDay(start: startOfWeek, end: endOfWeek),
      builder: (context, snapshot) {
        final totalsByDay = snapshot.data ?? {};

        return SingleChildScrollView(
          padding: const EdgeInsets.all(12),
          child: Column(
            children: [
              // Week header
              Text(
                '${_monthName(startOfWeek.month)} ${startOfWeek.day} - ${_monthName(endOfWeek.month)} ${endOfWeek.day}',
                style:
                    const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 16),
              // Days of week
              ...List.generate(7, (i) {
                final date = startOfWeek.add(Duration(days: i));
                final seconds = totalsByDay[DateTime(date.year, date.month, date.day)] ?? 0;
                final isToday = date.day == DateTime.now().day &&
                    date.month == DateTime.now().month &&
                    date.year == DateTime.now().year;

                return Padding(
                  padding: const EdgeInsets.only(bottom: 12.0),
                  child: Card(
                    color: isToday ? Colors.teal[100] : null,
                    child: Padding(
                      padding: const EdgeInsets.all(12.0),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _dayName(date.weekday),
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Text(
                                '${date.month}/${date.day}',
                                style: const TextStyle(fontSize: 12),
                              ),
                            ],
                          ),
                          Text(
                            _formatSeconds(seconds),
                            style: const TextStyle(fontSize: 16),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }),
            ],
          ),
        );
      },
    );
  }

  // ===== DAY VIEW =====
  Widget _buildDayView() {
    return StreamBuilder<int>(
      stream: _calendarRepository.watchTotalSecondsForDate(_selectedDate),
      builder: (context, snapshot) {
        final totalSeconds = snapshot.data ?? 0;

        return SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Date header
              Text(
                '${_dayName(_selectedDate.weekday)}, ${_monthName(_selectedDate.month)} ${_selectedDate.day}, ${_selectedDate.year}',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 32),
              // Total time display
              Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.teal[50],
                ),
                padding: const EdgeInsets.all(48),
                child: Column(
                  children: [
                    const Text(
                      'Total Studied',
                      style: TextStyle(
                        fontSize: 16,
                        color: Colors.grey,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      _formatSeconds(totalSeconds),
                      style: const TextStyle(
                        fontSize: 36,
                        fontWeight: FontWeight.bold,
                        color: Colors.teal,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 32),
              // Navigation buttons
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  FilledButton.tonalIcon(
                    onPressed: () {
                      setState(() {
                        _selectedDate =
                            _selectedDate.subtract(const Duration(days: 1));
                      });
                    },
                    icon: const Icon(Icons.chevron_left),
                    label: const Text('Previous'),
                  ),
                  FilledButton(
                    onPressed: () {
                      setState(() {
                        _selectedDate = DateTime.now();
                      });
                    },
                    child: const Text('Today'),
                  ),
                  FilledButton.tonalIcon(
                    onPressed: () {
                      setState(() {
                        _selectedDate =
                            _selectedDate.add(const Duration(days: 1));
                      });
                    },
                    icon: const Icon(Icons.chevron_right),
                    label: const Text('Next'),
                  ),
                ],
              ),
              const SizedBox(height: 32),
              // Sessions list
              StreamBuilder<List<StudySession>>(
                stream: _calendarRepository.watchSessionsForDay(_selectedDate),
                builder: (context, snapshot) {
                  final sessions = snapshot.data ?? [];
                  if (sessions.isEmpty) {
                    return const Text(
                      'No sessions recorded for this day',
                      style: TextStyle(color: Colors.grey),
                    );
                  }

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Sessions',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 12),
                      ...sessions.map((session) {
                        return Card(
                          child: Padding(
                            padding: const EdgeInsets.all(12.0),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${session.startAt.hour.toString().padLeft(2, '0')}:${session.startAt.minute.toString().padLeft(2, '0')} - ${session.endAt.hour.toString().padLeft(2, '0')}:${session.endAt.minute.toString().padLeft(2, '0')}',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                                Text(_formatSeconds(session.durationSeconds)),
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                    ],
                  );
                },
              ),
            ],
          ),
        );
      },
    );
  }

  String _monthName(int month) {
    const months = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December'
    ];
    return months[month - 1];
  }

  String _dayName(int weekday) {
    const days = ['Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday'];
    return days[weekday % 7];
  }
}
