import 'package:flutter/material.dart';

import '../../core/growth_assessment.dart';
import '../../core/nutrition_classifier.dart';

/// Badge warna status gizi sesuai tingkat keparahan klinis.
class RiskBadge extends StatelessWidget {
  final String label;
  final bool isAlert;
  final bool isSevere;

  const RiskBadge({
    super.key,
    required this.label,
    required this.isAlert,
    this.isSevere = false,
  });

  @override
  Widget build(BuildContext context) {
    final Color bg;
    final Color fg;
    if (!isAlert) {
      bg = Colors.teal.shade50;
      fg = Colors.teal.shade900;
    } else if (isSevere) {
      bg = Colors.red.shade50;
      fg = Colors.red.shade900;
    } else {
      bg = Colors.orange.shade50;
      fg = Colors.deepOrange.shade900;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: fg.withValues(alpha: 0.25)),
      ),
      child: Text(
        label,
        style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: fg),
      ),
    );
  }
}

/// Kartu indikator Z-score / Waterlow lengkap dengan posisi garis -3 .. 0 .. +3 SD
/// dan tombol opsional untuk membuka kurva WHO indikator terkait.
class IndicatorZCard extends StatelessWidget {
  final GrowthIndicatorResult result;
  final bool isWaterlowPct;
  final VoidCallback? onOpenChart;

  const IndicatorZCard({
    super.key,
    required this.result,
    this.isWaterlowPct = false,
    this.onOpenChart,
  });

  @override
  Widget build(BuildContext context) {
    final s = result.status;
    final isSevere = s == NutritionStatus.severeStunting ||
        s == NutritionStatus.severeWasting ||
        s == NutritionStatus.severeUnderweight ||
        s == NutritionStatus.obese;
    final color = !s.isAlert
        ? Colors.teal.shade700
        : (isSevere ? Colors.red.shade700 : Colors.deepOrange.shade700);

    final zVal = result.z.zScore;
    final norm = isWaterlowPct
        ? ((zVal.clamp(60.0, 140.0) - 60.0) / 80.0)
        : ((zVal.clamp(-3.5, 3.5) + 3.5) / 7.0);

    return Card(
      elevation: 0,
      color: Colors.white,
      margin: const EdgeInsets.only(bottom: 8),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: s.isAlert ? color.withValues(alpha: 0.35) : Colors.grey.shade200,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    result.indicator.code,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: color,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    result.indicator.label,
                    style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                  ),
                ),
                Text(
                  isWaterlowPct
                      ? '${zVal.toStringAsFixed(1)}% (Waterlow)'
                      : 'Z = ${zVal >= 0 ? "+" : ""}${zVal.toStringAsFixed(2)} SD',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: color,
                  ),
                ),
                if (onOpenChart != null) ...[
                  const SizedBox(width: 6),
                  IconButton(
                    icon: const Icon(Icons.show_chart, size: 18),
                    tooltip: 'Lihat Kurva WHO ${result.indicator.code}',
                    onPressed: onOpenChart,
                    visualDensity: VisualDensity.compact,
                  ),
                ],
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: Text(
                    s.label,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.bold,
                      color: color,
                    ),
                  ),
                ),
                if (!isWaterlowPct && result.z.median > 0)
                  Text(
                    'Median: ${result.z.median.toStringAsFixed(1)} | (-2..+2: ${result.z.sd2neg.toStringAsFixed(1)}–${result.z.sd2pos.toStringAsFixed(1)})',
                    style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            SizedBox(
              height: 10,
              child: LayoutBuilder(
                builder: (ctx, c) => Stack(
                  alignment: Alignment.centerLeft,
                  children: [
                    Container(
                      height: 3,
                      width: c.maxWidth,
                      decoration: BoxDecoration(
                        color: Colors.grey.shade200,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    Positioned(
                      left: c.maxWidth / 2 - 1,
                      child: Container(width: 2, height: 10, color: Colors.grey.shade500),
                    ),
                    Positioned(
                      left: (norm * (c.maxWidth - 10)).clamp(0.0, c.maxWidth - 10),
                      child: Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: color,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
