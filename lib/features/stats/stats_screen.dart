import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import '../../core/theme.dart';

import 'package:provider/provider.dart';
import '../../core/providers/stats_provider.dart';
import '../../core/providers/settings_provider.dart';

class StatsScreen extends StatelessWidget {
  const StatsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final stats = Provider.of<StatsProvider>(context);
    final settings = Provider.of<SettingsProvider>(context);
    
    final usage = stats.dailyUsage;
    final limit = settings.dailyLimit;
    final saved = limit - usage; // Simplified logic for "Time Saved"

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(
          "Weekly Stats",
          style: TextStyle(color: theme.colorScheme.onSurface, fontWeight: FontWeight.bold),
        ),
        backgroundColor: theme.scaffoldBackgroundColor,
        elevation: 0,
        centerTitle: false,
        iconTheme: IconThemeData(color: theme.colorScheme.onSurface),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            children: [
              // Stats Summary
              Row(
                children: [
                  Expanded(child: _StatBox(
                    title: "Time Scrolled", 
                    value: "${usage.inHours}h ${usage.inMinutes % 60}m", 
                    color: Colors.redAccent
                  )),
                  const SizedBox(width: 16),
                  Expanded(child: _StatBox(
                    title: "Time Saved", 
                    value: saved.isNegative ? "0m" : "${saved.inHours}h ${saved.inMinutes % 60}m", 
                    color: ReclaimTheme.successGreen
                  )),
                ],
              ),
              const SizedBox(height: 40),
              // Graph
              const SizedBox(
                height: 300,
                child: _WeeklyBarChart(),
              ),
              const SizedBox(height: 40),
              const _StatRow(label: "Current Streak", value: "5 Days"),
              const Divider(),
              const _StatRow(label: "Challenges Completed", value: "12"),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatBox extends StatelessWidget {
  final String title;
  final String value;
  final Color color;

  const _StatBox({required this.title, required this.value, required this.color});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.dividerColor.withOpacity(0.1)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: TextStyle(fontSize: 14, color: theme.colorScheme.onSurface.withOpacity(0.6))),
          const SizedBox(height: 8),
          Text(value, style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: color)),
        ],
      ),
    );
  }
}

class _StatRow extends StatelessWidget {
  final String label;
  final String value;

  const _StatRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(fontSize: 16, color: theme.colorScheme.onSurface)),
          Text(value, style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: theme.colorScheme.onSurface)),
        ],
      ),
    );
  }
}

class _WeeklyBarChart extends StatelessWidget {
  const _WeeklyBarChart();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final stats = Provider.of<StatsProvider>(context);
    final weeklyUsage = stats.weeklyUsage;

    // Find max value for Y axis to scale comfortably
    double maxY = 4; // Minimum 4 hours
    for (var duration in weeklyUsage.values) {
      double hours = duration.inMinutes / 60.0;
      if (hours > maxY) maxY = hours + 1;
    }

    return BarChart(
      BarChartData(
        alignment: BarChartAlignment.spaceAround,
        maxY: maxY,
        barTouchData: BarTouchData(
          enabled: true,
          touchTooltipData: BarTouchTooltipData(
             getTooltipColor: (_) => theme.cardColor,
             getTooltipItem: (group, groupIndex, rod, rodIndex) {
               return BarTooltipItem(
                 "${rod.toY.toStringAsFixed(1)}h",
                 TextStyle(color: theme.colorScheme.onSurface),
               );
             }
          ),
        ),
        titlesData: FlTitlesData(
          show: true,
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              getTitlesWidget: (double value, TitleMeta meta) {
                final style = TextStyle(
                  color: theme.colorScheme.onSurface.withOpacity(0.6),
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                );
                Widget text;
                // Monday = 0 in our provider logic
                switch (value.toInt()) {
                  case 0: text = Text('M', style: style); break;
                  case 1: text = Text('T', style: style); break;
                  case 2: text = Text('W', style: style); break;
                  case 3: text = Text('T', style: style); break;
                  case 4: text = Text('F', style: style); break;
                  case 5: text = Text('S', style: style); break;
                  case 6: text = Text('S', style: style); break;
                  default: text = Text('', style: style);
                }
                return SideTitleWidget(axisSide: meta.axisSide, child: text);
              },
            ),
          ),
          leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        ),
        gridData: const FlGridData(show: false),
        borderData: FlBorderData(show: false),
        barGroups: List.generate(7, (index) {
          double y = (weeklyUsage[index]?.inMinutes ?? 0) / 60.0;
          return _makeGroup(index, y, maxY, theme);
        }),
      ),
    );
  }

  BarChartGroupData _makeGroup(int x, double y, double maxY, ThemeData theme) {
    return BarChartGroupData(
      x: x,
      barRods: [
        BarChartRodData(
          toY: y,
          color: y > 3.0 ? Colors.redAccent : theme.colorScheme.primary, // 3 hours warning threshold
          width: 12,
          borderRadius: BorderRadius.circular(4),
          backDrawRodData: BackgroundBarChartRodData(
            show: true,
            toY: maxY,
            color: theme.colorScheme.secondary,
          ),
        ),
      ],
    );
  }
}
