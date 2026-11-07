import 'package:flutter/material.dart';
import '../../domain/models/coaching_insight.dart';
import '../common/section_card.dart';
import '../common/status_badge.dart';
import '../theme/lab_theme.dart';

class VirtualCoachPanel extends StatelessWidget {
  final List<CoachingStrength> strengths;
  final List<CoachingPrescription> prescriptions;

  const VirtualCoachPanel({
    super.key,
    required this.strengths,
    required this.prescriptions,
  });

  @override
  Widget build(BuildContext context) {
    return SectionCard(
      title: '3-Layer Virtual Running Coach',
      subtitle: 'Clinical diagnosis, real-time in-run mental cues, and corrective drills derived from your telemetry',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Strengths Section
          if (strengths.isNotEmpty) ...[
            const Text(
              'BIOMECHANICAL STRENGTHS',
              style: TextStyle(
                color: LabTheme.optimalGreen,
                fontSize: 11,
                fontWeight: FontWeight.bold,
                letterSpacing: 0.8,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: strengths.map((s) => _strengthBadge(s)).toList(),
            ),
            const SizedBox(height: 18),
            const Divider(color: LabTheme.border),
            const SizedBox(height: 14),
          ],

          // Prescriptions Section
          const Text(
            'COACHING PRESCRIPTIONS & ACTION PLAN',
            style: TextStyle(
              color: LabTheme.primaryCyan,
              fontSize: 11,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: 10),
          if (prescriptions.isEmpty)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: LabTheme.optimalGreenBg.withOpacity(0.2),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: LabTheme.optimalGreen.withOpacity(0.4)),
              ),
              child: const Row(
                children: [
                  Icon(Icons.check_circle, color: LabTheme.optimalGreen, size: 20),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Outstanding mechanics! All evaluated biomechanical parameters fall squarely within optimal laboratory thresholds.',
                      style: TextStyle(color: LabTheme.textPrimary, fontSize: 13),
                    ),
                  ),
                ],
              ),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: prescriptions.length,
              separatorBuilder: (_, __) => const SizedBox(height: 14),
              itemBuilder: (ctx, idx) => _prescriptionCard(prescriptions[idx]),
            ),
        ],
      ),
    );
  }

  Widget _strengthBadge(CoachingStrength s) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: LabTheme.optimalGreenBg.withOpacity(0.25),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: LabTheme.optimalGreen.withOpacity(0.5), width: 0.8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.verified, size: 14, color: LabTheme.optimalGreen),
          const SizedBox(width: 6),
          Text(
            '${s.title} (${s.metricHighlight})',
            style: const TextStyle(
              color: LabTheme.textPrimary,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _prescriptionCard(CoachingPrescription p) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: LabTheme.cardSurfaceLight,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: p.severity == MetricStatusZone.actionNeeded
              ? LabTheme.actionRed.withOpacity(0.5)
              : LabTheme.monitorAmber.withOpacity(0.5),
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header: Status Badge + Title
          Row(
            children: [
              StatusBadge(zone: p.severity),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  p.title,
                  style: const TextStyle(
                    color: LabTheme.textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Layer 1: Plain-Language Diagnosis
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: LabTheme.background.withOpacity(0.6),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.medical_services_outlined, size: 16, color: LabTheme.primaryCyan),
                const SizedBox(width: 8),
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      style: const TextStyle(fontFamily: 'Roboto'),
                      children: [
                        const TextSpan(
                          text: 'Diagnosis: ',
                          style: TextStyle(color: LabTheme.primaryCyan, fontWeight: FontWeight.bold, fontSize: 12, fontFamily: 'Roboto'),
                        ),
                        TextSpan(
                          text: p.diagnosis,
                          style: const TextStyle(color: LabTheme.textPrimary, fontSize: 12, height: 1.35, fontFamily: 'Roboto'),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),

          // Layer 2: In-Run Mental Cues
          const Text(
            'LAYER 2 — IN-RUN MENTAL CUES:',
            style: TextStyle(color: LabTheme.textMuted, fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 0.5),
          ),
          const SizedBox(height: 4),
          Column(
            children: p.mentalCues.map((cue) {
              return Padding(
                padding: const EdgeInsets.only(left: 4, bottom: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('• ', style: TextStyle(color: LabTheme.accentIndigo, fontWeight: FontWeight.bold)),
                    Expanded(
                      child: Text(
                        cue,
                        style: const TextStyle(color: LabTheme.textSecondary, fontSize: 11.5, fontStyle: FontStyle.italic),
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 6),

          // Layer 3: Corrective Drills & Strength
          const Text(
            'LAYER 3 — CORRECTIVE DRILLS & STRENGTH PRESCRIPTIONS:',
            style: TextStyle(color: LabTheme.textMuted, fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 0.5),
          ),
          const SizedBox(height: 4),
          Column(
            children: p.correctiveDrills.map((drill) {
              return Padding(
                padding: const EdgeInsets.only(left: 4, bottom: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('-> ', style: TextStyle(color: LabTheme.optimalGreen, fontWeight: FontWeight.bold, fontFamily: 'Roboto')),
                    Expanded(
                      child: Text(
                        drill,
                        style: const TextStyle(color: LabTheme.textPrimary, fontSize: 11.5),
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}
