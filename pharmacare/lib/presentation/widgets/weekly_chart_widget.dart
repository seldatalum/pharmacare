import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';

class WeeklyComplianceChart extends StatelessWidget {
  final List<double> weeklyData;

  const WeeklyComplianceChart({super.key, required this.weeklyData});

  @override
  Widget build(BuildContext context) {
    final days = ['Pzt', 'Sal', 'Çar', 'Per', 'Cum', 'Cmt', 'Paz'].reversed.toList();
    final reversedData = weeklyData.reversed.toList();

    return SizedBox(
      height: 240, // Yüksekliği yazı sığması için 20 birim artırdık
      child: AspectRatio(
        aspectRatio: 1.6,
        child: RotatedBox(
          quarterTurns: 1,
          child: BarChart(
            duration: const Duration(milliseconds: 300),
            BarChartData(
              alignment: BarChartAlignment.spaceAround,
              // --- KRİTİK DÜZELTME: maxY 115 yapılarak yazının sığacağı alan açıldı ---
              maxY: 115, 
              barTouchData: BarTouchData(
                enabled: true,
                touchTooltipData: BarTouchTooltipData(
                  // Arka planı projenin ana rengi yapıyoruz
                  getTooltipColor: (group) => AppTheme.primary,
                  tooltipBorderRadius: BorderRadius.circular(8),
                  tooltipPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  // Yazıyı bara yaklaştırıyoruz
                  tooltipMargin: 4, 
                  getTooltipItem: (group, groupIndex, rod, rodIndex) {
                    return BarTooltipItem(
                      '%${rod.toY.round()}',
                      const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 12, // Okunabilir olması için ideal boyut
                      ),
                    );
                  },
                ),
              ),
              titlesData: FlTitlesData(
                show: true,
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 35,
                    getTitlesWidget: (value, meta) {
                      int index = value.toInt();
                      if (index < 0 || index >= days.length) return const SizedBox();
                      return RotatedBox(
                        quarterTurns: 3, 
                        child: Text(
                          days[index],
                          style: const TextStyle(
                            fontSize: 11, 
                            fontWeight: FontWeight.bold, 
                            color: Colors.grey
                          ),
                        ),
                      );
                    },
                  ),
                ),
                leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              ),
              gridData: const FlGridData(show: false),
              borderData: FlBorderData(show: false),
              barGroups: List.generate(reversedData.length, (index) {
                return BarChartGroupData(
                  x: index,
                  barRods: [
                    BarChartRodData(
                      // Veriler 0.0-1.0 arası geldiği için 100 ile çarpıyoruz
                      toY: (reversedData[index] * 100).clamp(0, 100),
                      color: reversedData[index] >= 0.8 ? AppTheme.primary : AppTheme.warning,
                      width: 18, // Barlar biraz daha dolgun
                      borderRadius: BorderRadius.circular(4),
                      backDrawRodData: BackgroundBarChartRodData(
                        show: true,
                        toY: 100,
                        color: AppTheme.primary.withOpacity(0.05),
                      ),
                    ),
                  ],
                );
              }),
            ),
          ),
        ),
      ),
    );
  }
}