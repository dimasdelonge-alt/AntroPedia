import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../core/nutrition_classifier.dart';
import '../../core/who_growth_data.dart';
import '../../core/zscore_calculator.dart';
import '../../data/antro_models.dart';

/// Widget kurva pertumbuhan WHO interaktif untuk satu indikator, lengkap dengan
/// garis referensi SD (-3, -2, 0, +1/+2/+3) dan plot seluruh riwayat pengukuran pasien.
class WhoGrowthChartWidget extends StatefulWidget {
  final AntroPatient patient;
  final GrowthIndicator indicator;

  const WhoGrowthChartWidget({
    super.key,
    required this.patient,
    required this.indicator,
  });

  @override
  State<WhoGrowthChartWidget> createState() => _WhoGrowthChartWidgetState();
}

class _WhoGrowthChartWidgetState extends State<WhoGrowthChartWidget> {
  final _transformationController = TransformationController();
  FlSpot? _tappedSpot;
  String? _tappedInfo;

  bool get _isAgeBased =>
      widget.indicator != GrowthIndicator.weightForLengthHeight;

  @override
  void dispose() {
    _transformationController.dispose();
    super.dispose();
  }

  ({double minX, double maxX, double minY, double maxY}) _computeDataRange(
      List<LineChartBarData> bars) {
    double minX = double.infinity, maxX = -double.infinity;
    double minY = double.infinity, maxY = -double.infinity;
    for (final bar in bars) {
      for (final s in bar.spots) {
        if (s.x < minX) minX = s.x;
        if (s.x > maxX) maxX = s.x;
        if (s.y < minY) minY = s.y;
        if (s.y > maxY) maxY = s.y;
      }
    }
    return (minX: minX, maxX: maxX, minY: minY, maxY: maxY);
  }

  FlSpot? _pixelToData({
    required Offset tapLocal,
    required Size chartSize,
    required double minX,
    required double maxX,
    required double minY,
    required double maxY,
  }) {
    const double leftPad = 52;
    const double bottomPad = 44;

    final drawLeft = leftPad;
    final drawRight = chartSize.width;
    const drawTop = 0.0;
    final drawBottom = chartSize.height - bottomPad;

    if (tapLocal.dx < drawLeft ||
        tapLocal.dx > drawRight ||
        tapLocal.dy < drawTop ||
        tapLocal.dy > drawBottom) {
      return null;
    }

    final dataX =
        minX + (tapLocal.dx - drawLeft) / (drawRight - drawLeft) * (maxX - minX);
    final dataY =
        maxY - (tapLocal.dy - drawTop) / (drawBottom - drawTop) * (maxY - minY);

    return FlSpot(dataX, dataY);
  }

  void _onChartTapped(FlSpot spot, bool measuredLying) {
    final unit = _getYUnit(widget.indicator);
    final xText = _isAgeBased
        ? 'Umur: ${spot.x.toStringAsFixed(1)} bln'
        : 'Tinggi/Panjang: ${spot.x.toStringAsFixed(1)} cm';
    final yVal = spot.y.toStringAsFixed(1);

    String zInfo = '';
    try {
      final who = WhoGrowthData.instance;
      if (_isAgeBased) {
        final z = who.zscoreForAge(
          indicator: widget.indicator,
          sex: widget.patient.sex,
          value: spot.y,
          ageDays: spot.x * 30.4375,
        );
        if (z != null) {
          final status = NutritionClassifier.classify(
            widget.indicator,
            z.zScore,
            ageMonths: spot.x.round(),
          );
          zInfo = ' • Z-Score: ${z.zScore.toStringAsFixed(2)} (${status.label})';
        }
      } else {
        final z = who.zscoreWeightForLength(
          sex: widget.patient.sex,
          weightKg: spot.y,
          lengthHeightCm: spot.x,
          measuredLying: measuredLying,
        );
        if (z != null) {
          final status = NutritionClassifier.classify(
            widget.indicator,
            z.zScore,
            ageMonths: 12,
          );
          zInfo = ' • Z-Score: ${z.zScore.toStringAsFixed(2)} (${status.label})';
        }
      }
    } catch (_) {}

    setState(() {
      _tappedSpot = spot;
      _tappedInfo = '$xText, $yVal $unit$zInfo';
    });
  }

  @override
  Widget build(BuildContext context) {
    final sorted = widget.patient.sortedMeasurements;
    final latest = sorted.isNotEmpty ? sorted.last : null;
    final measuredLying = latest?.measuredLying ?? false;

    final table = WhoGrowthData.instance.tableFor(
      indicator: widget.indicator,
      sex: widget.patient.sex,
      measuredLying: measuredLying,
    );

    if (table == null || table.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text('Tabel referensi kurva WHO belum tersedia untuk indikator ini.'),
        ),
      );
    }

    final zLines = NutritionClassifier.referenceLines(widget.indicator);
    double toDisplayX(double x) => _isAgeBased ? x / 30.4375 : x;

    final lineBars = <LineChartBarData>[];
    for (final z in zLines) {
      final spots = <FlSpot>[];
      for (final p in table) {
        spots.add(FlSpot(toDisplayX(p.x), ZScoreCalculator.valueAtZ(p, z)));
      }
      final isMedian = z == 0;
      lineBars.add(LineChartBarData(
        spots: spots,
        isCurved: true,
        barWidth: isMedian ? 2.4 : 1.2,
        color: _zColor(z),
        dotData: const FlDotData(show: false),
      ));
    }

    final patientSpots = <FlSpot>[];
    for (final m in sorted) {
      final assessment = widget.patient.assess(m);
      final res = assessment.byIndicator(widget.indicator);
      if (res != null) {
        patientSpots.add(FlSpot(toDisplayX(res.chartX), res.value));
      }
    }
    patientSpots.sort((a, b) => a.x.compareTo(b.x));

    if (patientSpots.isNotEmpty) {
      lineBars.add(LineChartBarData(
        spots: patientSpots,
        isCurved: false,
        barWidth: 2.4,
        color: Colors.indigo.shade800,
        dashArray: patientSpots.length > 1 ? [5, 4] : null,
        dotData: FlDotData(
          show: true,
          getDotPainter: (spot, percent, barData, index) {
            final isLast = index == patientSpots.length - 1;
            return FlDotCirclePainter(
              radius: isLast ? 5.5 : 4.0,
              color: isLast ? Colors.red.shade700 : Colors.indigo.shade800,
              strokeWidth: 1.8,
              strokeColor: Colors.white,
            );
          },
        ),
      ));
    }

    final range = _computeDataRange(lineBars);

    if (_tappedSpot != null) {
      lineBars.add(LineChartBarData(
        spots: [FlSpot(range.minX, _tappedSpot!.y), _tappedSpot!],
        isCurved: false,
        barWidth: 1.2,
        color: Colors.teal.shade600.withValues(alpha: 0.8),
        dashArray: [4, 4],
        dotData: const FlDotData(show: false),
      ));
      lineBars.add(LineChartBarData(
        spots: [FlSpot(_tappedSpot!.x, range.minY), _tappedSpot!],
        isCurved: false,
        barWidth: 1.2,
        color: Colors.teal.shade600.withValues(alpha: 0.8),
        dashArray: [4, 4],
        dotData: const FlDotData(show: false),
      ));
      lineBars.add(LineChartBarData(
        spots: [_tappedSpot!],
        barWidth: 0,
        color: Colors.transparent,
        dotData: FlDotData(
          show: true,
          getDotPainter: (s, _, _, _) => FlDotCirclePainter(
            radius: 6,
            color: Colors.teal,
            strokeWidth: 2,
            strokeColor: Colors.white,
          ),
        ),
      ));
    }

    final xAxisLabel = _isAgeBased ? 'Umur (bulan)' : 'Panjang/Tinggi (cm)';

    return Column(
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            ...zLines.map((z) => Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(width: 16, height: 3, color: _zColor(z)),
                    const SizedBox(width: 4),
                    Text(
                      z == 0 ? 'Median (0)' : 'SD ${z > 0 ? '+$z' : z}',
                      style: const TextStyle(fontSize: 11),
                    ),
                  ],
                )),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: Colors.red.shade700,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 4),
                Text(
                  'Data Pasien (${patientSpots.length} titik)',
                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ],
        ),
        if (_tappedInfo != null) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.teal.shade50,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.teal.shade200),
            ),
            child: Row(
              children: [
                const Icon(Icons.info_outline, size: 16, color: Colors.teal),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _tappedInfo!,
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                ),
                InkWell(
                  onTap: () => setState(() {
                    _tappedSpot = null;
                    _tappedInfo = null;
                  }),
                  child: const Icon(Icons.close, size: 16),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 10),
        Expanded(
          child: InteractiveViewer(
            transformationController: _transformationController,
            panEnabled: true,
            scaleEnabled: true,
            minScale: 1.0,
            maxScale: 5.0,
            child: LayoutBuilder(
              builder: (context, constraints) {
                return GestureDetector(
                  onTapUp: (details) {
                    final spot = _pixelToData(
                      tapLocal: details.localPosition,
                      chartSize: Size(constraints.maxWidth, constraints.maxHeight),
                      minX: range.minX,
                      maxX: range.maxX,
                      minY: range.minY,
                      maxY: range.maxY,
                    );
                    if (spot != null) _onChartTapped(spot, measuredLying);
                  },
                  child: LineChart(
                    LineChartData(
                      lineBarsData: lineBars,
                      titlesData: FlTitlesData(
                        topTitles: const AxisTitles(
                            sideTitles: SideTitles(showTitles: false)),
                        rightTitles: const AxisTitles(
                            sideTitles: SideTitles(showTitles: false)),
                        bottomTitles: AxisTitles(
                          axisNameWidget: Text(xAxisLabel,
                              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
                          sideTitles: SideTitles(
                            showTitles: true,
                            reservedSize: 28,
                            getTitlesWidget: (v, meta) => Text(
                              v.toStringAsFixed(0),
                              style: const TextStyle(fontSize: 10),
                            ),
                          ),
                        ),
                        leftTitles: AxisTitles(
                          axisNameWidget: Text(widget.indicator.code,
                              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
                          sideTitles: SideTitles(
                            showTitles: true,
                            reservedSize: 36,
                            getTitlesWidget: (v, meta) => Text(
                              v.toStringAsFixed(0),
                              style: const TextStyle(fontSize: 10),
                            ),
                          ),
                        ),
                      ),
                      gridData: const FlGridData(show: true),
                      borderData: FlBorderData(show: true),
                      lineTouchData: const LineTouchData(enabled: false),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Klik titik manapun di grafik untuk cek nilai Z-score • Gunakan scroll/pinch untuk zoom',
          style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }

  Color _zColor(double z) {
    if (z == 0) return Colors.green.shade700;
    if (z.abs() == 1) return Colors.lightGreen.shade600;
    if (z.abs() == 2) return Colors.orange.shade700;
    return Colors.red.shade700;
  }

  String _getYUnit(GrowthIndicator indicator) {
    switch (indicator) {
      case GrowthIndicator.weightForAge:
      case GrowthIndicator.weightForLengthHeight:
        return 'kg';
      case GrowthIndicator.lengthHeightForAge:
      case GrowthIndicator.headCircumferenceForAge:
        return 'cm';
      case GrowthIndicator.bmiForAge:
        return 'kg/m²';
    }
  }
}
