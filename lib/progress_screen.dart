import 'package:flutter/material.dart';
import '../data/app_db.dart';

enum TimeScope {
  day,
  week,
  month,
  all,
}

class ProgressScreen extends StatefulWidget {
  const ProgressScreen({super.key});

  @override
  State<ProgressScreen> createState() => _ProgressScreenState();
}

class _ProgressScreenState extends State<ProgressScreen> {
  TimeScope _selectedScope = TimeScope.week;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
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

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(
        children: [
          // Full-screen gradient background
          Positioned.fill(
            child: Container(
              decoration: BoxDecoration(
                gradient: gradient,
              ),
            ),
          ),
          // Content
          Scaffold(
            backgroundColor: Colors.transparent,
            appBar: AppBar(
              title: const Text('Progress'),
              backgroundColor: Colors.transparent,
              elevation: 0,
              surfaceTintColor: Colors.transparent,
            ),
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Time Scope Selector
                  _buildTimeScopeSelector(),
                  
                  const SizedBox(height: 20),
                  
                  // Summary Cards
                  _buildSummaryCards(),
                  
                  const SizedBox(height: 24),
                  
                  // Chart (only for week and month)
                  if (_selectedScope == TimeScope.week || _selectedScope == TimeScope.month)
                    _buildChart(),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTimeScopeSelector() {
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).brightness == Brightness.dark
            ? const Color(0xFF1A2321)
            : Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(12),
      ),
      child: SegmentedButton<TimeScope>(
        segments: const [
          ButtonSegment<TimeScope>(
            value: TimeScope.day,
            label: Text('Day'),
          ),
          ButtonSegment<TimeScope>(
            value: TimeScope.week,
            label: Text('Week'),
          ),
          ButtonSegment<TimeScope>(
            value: TimeScope.month,
            label: Text('Month'),
          ),
          ButtonSegment<TimeScope>(
            value: TimeScope.all,
            label: Text('All'),
          ),
        ],
        selected: {_selectedScope},
        onSelectionChanged: (Set<TimeScope> newSelection) {
          setState(() {
            _selectedScope = newSelection.first;
          });
        },
        showSelectedIcon: false,
        style: SegmentedButton.styleFrom(
          backgroundColor: Colors.transparent,
          foregroundColor: Theme.of(context).colorScheme.onSurface,
          selectedForegroundColor: Theme.of(context).colorScheme.onPrimary,
          selectedBackgroundColor: Theme.of(context).colorScheme.primary,
        ),
      ),
    );
  }

  Widget _buildSummaryCards() {
    final days = _getDaysForScope();
    
    return StreamBuilder<ProgressStats>(
      stream: appDb.watchProgressStats(days),
      builder: (context, snapshot) {
        final stats = snapshot.data;
        
        return Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: _buildSummaryCard(
                    context,
                    'Study Time',
                    _formatStudyTime(stats?.totalStudyTimeMs ?? 0),
                    Icons.timer,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildSummaryCard(
                    context,
                    'Questions Answered',
                    '${stats?.totalQuestionsAnswered ?? 0}',
                    Icons.quiz,
                  ),
                ),
              ],
            ),
            
            const SizedBox(height: 12),
            
            Row(
              children: [
                Expanded(
                  child: StreamBuilder<ProgressStats>(
                    stream: appDb.watchProgressStats(days),
                    builder: (context, snapshot) {
                      final stats = snapshot.data;
                      
                      return _buildSummaryCard(
                        context,
                        'Wrong Answers',
                        '${stats?.totalWrongAnswers ?? 0}',
                        Icons.close,
                        color: Theme.of(context).colorScheme.error,
                      );
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: StreamBuilder<int>(
                    stream: appDb.watchQuestionsAddedCount(days),
                    builder: (context, snapshot) {
                      final count = snapshot.data ?? 0;
                      
                      return _buildSummaryCard(
                        context,
                        'Questions Added',
                        '$count',
                        Icons.add_circle,
                        color: Theme.of(context).colorScheme.primary,
                      );
                    },
                  ),
                ),
              ],
            ),
          ],
        );
      },
    );
  }

  Widget _buildChart() {
    if (_selectedScope == TimeScope.week) {
      return StreamBuilder<List<DailyProgressData>>(
        stream: appDb.watchWeeklyProgressData(),
        builder: (context, snapshot) {
          final data = snapshot.data ?? [];
          
          return Card(
            elevation: 2,
            shadowColor: Theme.of(context).shadowColor.withOpacity(0.1),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
            color: Theme.of(context).brightness == Brightness.dark
                ? const Color(0xFF1A2321)
                : Theme.of(context).cardColor,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Questions Answered (Last 7 Days)',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    height: 200,
                    child: data.isEmpty
                        ? const Center(child: Text('No activity yet'))
                        : _buildWeeklyChart(context, data),
                  ),
                ],
              ),
            ),
          );
        },
      );
    } else if (_selectedScope == TimeScope.month) {
      return StreamBuilder<List<DailyProgressData>>(
        stream: appDb.watchMonthlyProgressData(),
        builder: (context, snapshot) {
          final data = snapshot.data ?? [];
          
          return Card(
            elevation: 2,
            shadowColor: Theme.of(context).shadowColor.withOpacity(0.1),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
            color: Theme.of(context).brightness == Brightness.dark
                ? const Color(0xFF1A2321)
                : Theme.of(context).cardColor,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Questions Answered (Last 30 Days)',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    height: 200,
                    child: data.isEmpty
                        ? const Center(child: Text('No activity yet'))
                        : _buildMonthlyChart(context, data),
                  ),
                ],
              ),
            ),
          );
        },
      );
    }
    
    return const SizedBox.shrink();
  }

  int _getDaysForScope() {
    switch (_selectedScope) {
      case TimeScope.day:
        return 1;
      case TimeScope.week:
        return 7;
      case TimeScope.month:
        return 30;
      case TimeScope.all:
        return 99999; // Large number to represent all time
    }
  }

  Widget _buildMonthlyChart(BuildContext context, List<DailyProgressData> data) {
    final maxValue = data.map((d) => d.questionsAnswered).fold(0, (max, value) => value > max ? value : max);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: data.asMap().entries.map((entry) {
          final dayData = entry.value;
          final barHeight = maxValue > 0 ? (dayData.questionsAnswered / maxValue) * 160.0 : 0.0;
          
          return SizedBox(
            width: 20,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 1),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Container(
                    height: barHeight,
                    decoration: BoxDecoration(
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(2)),
                      color: dayData.questionsAnswered > 0
                          ? Theme.of(context).colorScheme.primary
                          : isDark ? Colors.grey.shade700 : Colors.grey.shade300,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${dayData.day}',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
                      fontSize: 8,
                    ),
                  ),
                ],
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildSummaryCard(
    BuildContext context,
    String title,
    String value,
    IconData icon, {
    Color? color,
  }) {
    final cardColor = Theme.of(context).brightness == Brightness.dark
        ? const Color(0xFF1A2321)
        : Theme.of(context).cardColor;
    
    final iconColor = color ?? Theme.of(context).colorScheme.primary;
    
    return Card(
      elevation: 2,
      shadowColor: Theme.of(context).shadowColor.withOpacity(0.1),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      color: cardColor,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    color: iconColor.withOpacity(0.1),
                  ),
                  child: Icon(
                    icon,
                    color: iconColor,
                    size: 20,
                  ),
                ),
                const Spacer(),
                Text(
                  value,
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: Theme.of(context).brightness == Brightness.dark
                        ? Colors.white
                        : Colors.black87,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              title,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).brightness == Brightness.dark
                    ? Colors.grey.shade300
                    : Colors.grey.shade600,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWeeklyChart(BuildContext context, List<DailyProgressData> data) {
    final maxValue = data.map((d) => d.questionsAnswered).fold(0, (max, value) => value > max ? value : max);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    
    return Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: data.asMap().entries.map((entry) {
          final dayData = entry.value;
          final barHeight = maxValue > 0 ? (dayData.questionsAnswered / maxValue) * 160.0 : 0.0;
          
          return Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Container(
                    height: barHeight,
                    decoration: BoxDecoration(
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
                      color: dayData.questionsAnswered > 0
                          ? Theme.of(context).colorScheme.primary
                          : isDark ? Colors.grey.shade700 : Colors.grey.shade300,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _getDayAbbreviation(dayData.date),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
                      fontSize: 10,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${dayData.questionsAnswered}',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: isDark ? Colors.grey.shade300 : Colors.grey.shade700,
                      fontSize: 10,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          );
        }).toList(),
      );
  }

  String _getDayAbbreviation(DateTime date) {
    const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    return days[date.weekday - 1];
  }

  String _formatStudyTime(int totalMs) {
    if (totalMs == 0) return '0m';
    
    final totalSeconds = totalMs ~/ 1000;
    final hours = totalSeconds ~/ 3600;
    final minutes = (totalSeconds % 3600) ~/ 60;
    
    if (hours > 0) {
      return '${hours}h ${minutes}m';
    } else {
      return '${minutes}m';
    }
  }
}
