import 'package:flutter/material.dart';
import 'summary_nav_card.dart';
import 'progress_screen.dart';

class ProgressDashboard extends StatelessWidget {
  const ProgressDashboard({super.key});

  @override
  Widget build(BuildContext context) {
    return SummaryNavCard(
      icon: Icons.trending_up,
      title: 'Progress',
      value: '',
      largeTitle: true,
      onTap: () {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => const ProgressScreen(),
          ),
        );
      },
    );
  }
}
