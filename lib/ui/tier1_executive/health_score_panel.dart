import 'package:flutter/material.dart';
import '../../domain/models/coaching_insight.dart';
import '../common/section_card.dart';
import '../common/status_badge.dart';
import '../theme/lab_theme.dart';

class HealthScorePanel extends StatelessWidget {
  final HealthPillarScores scores;

  const HealthScorePanel({super.key, required this.scores});

  @override
  Widget build(BuildContext context) {
    return SectionCard(
      title: 'Tier 1 — Biomechanical & Physiological Health Scores',
      subtitle: 'Holistic 0–100 laboratory composite scores evaluating mechanical economy and injury resilience',
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isNarrow = constraints.maxWidth < 750;

          if (isNarrow) {
            return Column(
              children: [
                _buildOverallGauge(),
                const SizedBox(height: 16),
                const Divider(color: LabTheme.border),
                const SizedBox(height: 16),
                _buildPillarGauges(),
              ],
            );
          }

          return Row(
            children: [
              Expanded(flex: 3, child: _buildOverallGauge()),
              Container(width: 1, height: 110, color: LabTheme.border),
              const SizedBox(width: 24),
              Expanded(flex: 7, child: _buildPillarGauges()),
            ],
          );
        },
      ),
    );
  }

  Widget _buildOverallGauge() {
    final score = scores.overallScore;
    final zone = _zoneForScore(score);
    final color = _colorForScore(score);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Stack(
          alignment: Alignment.center,
          children: [
            SizedBox(
              width: 90,
              height: 90,
              child: CircularProgressIndicator(
                value: score / 100.0,
                strokeWidth: 8,
                backgroundColor: LabTheme.border,
                valueColor: AlwaysStoppedAnimation<Color>(color),
              ),
            ),
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '$score',
                  style: TextStyle(
                    color: color,
                    fontSize: 28,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -1,
                  ),
                ),
                const Text(
                  '/ 100',
                  style: TextStyle(color: LabTheme.textMuted, fontSize: 10, fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 8),
        StatusBadge(zone: zone, customLabel: 'Overall Form: ${zone.label}'),
      ],
    );
  }

  Widget _buildPillarGauges() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceAround,
      children: [
        _pillarItem('Spring-Mass', 'Elasticity', scores.springMassElasticity, Icons.line_axis),
        _pillarItem('Gait & Propulsion', 'Economy', scores.gaitPropulsionEconomy, Icons.directions_run),
        _pillarItem('Bilateral', 'Symmetry', scores.bilateralSymmetry, Icons.balance),
        _pillarItem('Durability', 'Decoupling', scores.cardiovascularNeuromuscularDurability, Icons.battery_charging_full),
      ],
    );
  }

  Widget _pillarItem(String line1, String line2, int score, IconData icon) {
    final color = _colorForScore(score);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: color),
        const SizedBox(height: 6),
        Text(
          '$score%',
          style: TextStyle(color: color, fontSize: 16, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 4),
        SizedBox(
          width: 60,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: LinearProgressIndicator(
              value: score / 100.0,
              minHeight: 4,
              backgroundColor: LabTheme.border,
              valueColor: AlwaysStoppedAnimation<Color>(color),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          line1,
          style: const TextStyle(color: LabTheme.textSecondary, fontSize: 10, fontWeight: FontWeight.w600),
          textAlign: TextAlign.center,
        ),
        Text(
          line2,
          style: const TextStyle(color: LabTheme.textMuted, fontSize: 9.5),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }

  MetricStatusZone _zoneForScore(int score) {
    if (score >= 80) return MetricStatusZone.optimal;
    if (score >= 60) return MetricStatusZone.monitor;
    return MetricStatusZone.actionNeeded;
  }

  Color _colorForScore(int score) {
    if (score >= 80) return LabTheme.optimalGreen;
    if (score >= 60) return LabTheme.monitorAmber;
    return LabTheme.actionRed;
  }
}
