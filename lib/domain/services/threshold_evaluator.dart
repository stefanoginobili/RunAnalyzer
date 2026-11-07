import '../models/coaching_insight.dart';

class ThresholdEvaluator {
  const ThresholdEvaluator();

  MetricStatusZone evaluateCadence(double spm, double speedMs) {
    final ref = 152.0 + (6.5 * speedMs);
    if (spm >= ref - 4.0) return MetricStatusZone.optimal;
    if (spm >= ref - 10.0) return MetricStatusZone.monitor;
    return MetricStatusZone.actionNeeded;
  }

  MetricStatusZone evaluateGct(double gctMs, double speedMs) {
    final ref = 325.0 - (24.0 * speedMs);
    if (gctMs <= ref + 10.0) return MetricStatusZone.optimal;
    if (gctMs <= ref + 28.0) return MetricStatusZone.monitor;
    return MetricStatusZone.actionNeeded;
  }

  MetricStatusZone evaluateDutyFactor(double dfPct) {
    if (dfPct >= 62.0 && dfPct <= 74.0) return MetricStatusZone.optimal;
    if ((dfPct >= 55.0 && dfPct < 62.0) || (dfPct > 74.0 && dfPct <= 80.0)) {
      return MetricStatusZone.monitor;
    }
    return MetricStatusZone.actionNeeded;
  }

  MetricStatusZone evaluateFlightTime(double tfMs) {
    if (tfMs >= 75.0 && tfMs <= 140.0) return MetricStatusZone.optimal;
    if (tfMs >= 45.0 && tfMs < 75.0) return MetricStatusZone.monitor;
    return MetricStatusZone.actionNeeded;
  }

  MetricStatusZone evaluateVerticalOscillation(double voCm) {
    if (voCm >= 6.2 && voCm <= 9.2) return MetricStatusZone.optimal;
    if (voCm > 9.2 && voCm <= 10.8) return MetricStatusZone.monitor;
    return MetricStatusZone.actionNeeded;
  }

  MetricStatusZone evaluateVerticalRatio(double vrPct) {
    if (vrPct < 8.2) return MetricStatusZone.optimal;
    if (vrPct <= 9.8) return MetricStatusZone.monitor;
    return MetricStatusZone.actionNeeded;
  }

  MetricStatusZone evaluateNormalizedLegStiffness(double normKLeg) {
    if (normKLeg >= 0.14) return MetricStatusZone.optimal;
    if (normKLeg >= 0.11) return MetricStatusZone.monitor;
    return MetricStatusZone.actionNeeded;
  }

  MetricStatusZone evaluateNormalizedVerticalStiffness(double normKVert) {
    if (normKVert >= 0.32) return MetricStatusZone.optimal;
    if (normKVert >= 0.25) return MetricStatusZone.monitor;
    return MetricStatusZone.actionNeeded;
  }

  MetricStatusZone evaluateGctBalance(double bLPct) {
    final dev = (bLPct - 50.0).abs();
    if (dev <= 0.8) return MetricStatusZone.optimal;
    if (dev <= 1.8) return MetricStatusZone.monitor;
    return MetricStatusZone.actionNeeded;
  }

  MetricStatusZone evaluateAsymmetryShift(double shiftPct) {
    if (shiftPct <= 0.4) return MetricStatusZone.optimal;
    if (shiftPct <= 0.9) return MetricStatusZone.monitor;
    return MetricStatusZone.actionNeeded;
  }

  MetricStatusZone evaluateAerobicDecoupling(double decouplingPct) {
    if (decouplingPct < 3.5) return MetricStatusZone.optimal;
    if (decouplingPct <= 5.5) return MetricStatusZone.monitor;
    return MetricStatusZone.actionNeeded;
  }

  MetricStatusZone evaluateRunningEffectiveness(double reGap) {
    if (reGap >= 0.96) return MetricStatusZone.optimal;
    if (reGap >= 0.88) return MetricStatusZone.monitor;
    return MetricStatusZone.actionNeeded;
  }

  MetricStatusZone evaluateOri(double ori) {
    if (ori < 25.0) return MetricStatusZone.optimal;
    if (ori <= 50.0) return MetricStatusZone.monitor;
    return MetricStatusZone.actionNeeded;
  }

  MetricStatusZone evaluateBfdi(double bfdi) {
    if (bfdi < 20.0) return MetricStatusZone.optimal;
    if (bfdi <= 45.0) return MetricStatusZone.monitor;
    return MetricStatusZone.actionNeeded;
  }

  HealthPillarScores computeHealthScores({
    double? normKLeg,
    double? normKVert,
    double? sefPct,
    double? dfPct,
    double? gctMs,
    double? tfMs,
    double? vrPct,
    double? reGap,
    double? ori,
    double? bLPct,
    double? deltaAsymShift,
    double? decouplingPaHr,
    double? decouplingPwHr,
    double? bfdi,
    double avgSpeedMs = 3.5,
  }) {
    // 1. Spring-Mass Elasticity (0..100)
    int springScore = 80;
    if (normKLeg != null) {
      if (normKLeg >= 0.16) {
        springScore += 10;
      } else if (normKLeg < 0.12) {
        springScore -= 20;
      }
    }
    if (sefPct != null) {
      if (sefPct >= 50.0) {
        springScore += 10;
      } else if (sefPct < 35.0) {
        springScore -= 15;
      }
    }
    springScore = springScore.clamp(20, 100);

    // 2. Gait & Propulsion Economy (0..100)
    int gaitScore = 80;
    if (ori != null) {
      if (ori < 20.0) {
        gaitScore += 10;
      } else if (ori > 50.0) {
        gaitScore -= 25;
      } else if (ori > 30.0) {
        gaitScore -= 10;
      }
    }
    if (vrPct != null) {
      if (vrPct < 7.5) {
        gaitScore += 10;
      } else if (vrPct > 9.5) {
        gaitScore -= 20;
      }
    }
    if (reGap != null) {
      if (reGap >= 0.98) {
        gaitScore += 10;
      } else if (reGap < 0.90) {
        gaitScore -= 15;
      }
    }
    gaitScore = gaitScore.clamp(20, 100);

    // 3. Bilateral Symmetry (0..100)
    int symScore = 90;
    if (bLPct != null) {
      final dev = (bLPct - 50.0).abs();
      if (dev <= 0.5) {
        symScore += 10;
      } else if (dev > 2.0) {
        symScore -= 35;
      } else if (dev > 1.0) {
        symScore -= 15;
      }
    }
    if (deltaAsymShift != null && deltaAsymShift > 0.4) {
      symScore -= 15;
    }
    symScore = symScore.clamp(20, 100);

    // 4. Durability (Cardiovascular & Neuromuscular) (0..100)
    int durScore = 85;
    final dec = decouplingPaHr ?? decouplingPwHr;
    if (dec != null) {
      if (dec < 3.0) {
        durScore += 10;
      } else if (dec > 6.0) {
        durScore -= 25;
      } else if (dec > 4.5) {
        durScore -= 10;
      }
    }
    if (bfdi != null) {
      if (bfdi < 15.0) {
        durScore += 5;
      } else if (bfdi > 45.0) {
        durScore -= 25;
      } else if (bfdi > 25.0) {
        durScore -= 10;
      }
    }
    durScore = durScore.clamp(20, 100);

    final overall = ((springScore * 0.25) +
            (gaitScore * 0.30) +
            (symScore * 0.20) +
            (durScore * 0.25))
        .round()
        .clamp(0, 100);

    return HealthPillarScores(
      overallScore: overall,
      springMassElasticity: springScore,
      gaitPropulsionEconomy: gaitScore,
      bilateralSymmetry: symScore,
      cardiovascularNeuromuscularDurability: durScore,
    );
  }
}
