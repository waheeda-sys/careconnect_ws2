import 'package:fl_chart/fl_chart.dart';

class ChartData {
  final List<FlSpot> spots;
  final List<String> labels;
  final double average;
  final double min;
  final double max;
  final String trend;
  final String unit;

  ChartData({
    required this.spots,
    required this.labels,
    required this.average,
    required this.min,
    required this.max,
    required this.trend,
    required this.unit,
  });

  factory ChartData.empty() {
    return ChartData(
      spots: [],
      labels: [],
      average: 0,
      min: 0,
      max: 0,
      trend: 'stable',
      unit: '',
    );
  }
}