import 'app_locale.dart';

class RunTypeCoefficients {
  final double ifMin;
  final double ifMax;
  final double ifMid;
  final double deltaIfWarn;

  final double hrMinFactor;
  final double hrMaxFactor;
  final double deltaHrWarn;

  final double powerMinFactor;
  final double powerMaxFactor;

  final double cadenceShiftSpm;
  final double gctAllowanceMs;

  final double dfOptMax;
  final double dfWarnMax;

  final double flightOptMinMs;
  final double flightWarnMinMs;

  final double normKLegOptMin;
  final double normKLegOptMax;
  final double normKLegWarnMin;

  final double normKVertOptMin;
  final double normKVertOptMax;

  final double vrOptMax;
  final double vrWarnMax;

  final double decouplingOptMax;
  final double decouplingWarnMax;

  final double bfdiOptMax;
  final double bfdiWarnMax;

  const RunTypeCoefficients({
    required this.ifMin,
    required this.ifMax,
    required this.ifMid,
    required this.deltaIfWarn,
    required this.hrMinFactor,
    required this.hrMaxFactor,
    required this.deltaHrWarn,
    required this.powerMinFactor,
    required this.powerMaxFactor,
    required this.cadenceShiftSpm,
    required this.gctAllowanceMs,
    required this.dfOptMax,
    required this.dfWarnMax,
    required this.flightOptMinMs,
    required this.flightWarnMinMs,
    required this.normKLegOptMin,
    required this.normKLegOptMax,
    required this.normKLegWarnMin,
    required this.normKVertOptMin,
    required this.normKVertOptMax,
    required this.vrOptMax,
    required this.vrWarnMax,
    required this.decouplingOptMax,
    required this.decouplingWarnMax,
    required this.bfdiOptMax,
    required this.bfdiWarnMax,
  });
}

enum RunTypeMode {
  singleSession,
  perLap,
}

enum SessionRunType {
  recovery,
  easyAerobic,
  longRun,
  marathonSteady,
  tempoThreshold,
  intervalSpeed;

  int get intensityOrder {
    switch (this) {
      case SessionRunType.recovery:
        return 0;
      case SessionRunType.easyAerobic:
        return 1;
      case SessionRunType.longRun:
        return 2;
      case SessionRunType.marathonSteady:
        return 3;
      case SessionRunType.tempoThreshold:
        return 4;
      case SessionRunType.intervalSpeed:
        return 5;
    }
  }

  String get id {
    switch (this) {
      case SessionRunType.recovery:
        return 'recovery';
      case SessionRunType.easyAerobic:
        return 'easy_aerobic';
      case SessionRunType.longRun:
        return 'long_run';
      case SessionRunType.marathonSteady:
        return 'marathon_steady';
      case SessionRunType.tempoThreshold:
        return 'tempo_threshold';
      case SessionRunType.intervalSpeed:
        return 'interval_speed';
    }
  }

  String get displayName => label(AppLocale.en);

  String label(AppLocale locale) {
    switch (this) {
      case SessionRunType.recovery:
        return locale == AppLocale.it ? 'Corsa Rigenerante (CR)' : 'Recovery Run';
      case SessionRunType.easyAerobic:
        return locale == AppLocale.it ? 'Corsa Lenta (CL)' : 'Easy Aerobic (CL)';
      case SessionRunType.longRun:
        return locale == AppLocale.it ? 'Lungo / Lunghissimo (LL)' : 'Long Endurance Run (LL)';
      case SessionRunType.marathonSteady:
        return locale == AppLocale.it ? 'Medio / Ritmo Maratona (FM / RM)' : 'Steady / Marathon Pace (RM)';
      case SessionRunType.tempoThreshold:
        return locale == AppLocale.it ? 'Corto Veloce / Soglia (CV / SAN)' : 'Tempo / Lactate Threshold (CV)';
      case SessionRunType.intervalSpeed:
        return locale == AppLocale.it ? 'Ripetute / VO2max & Velocità' : 'Intervals / VO2max & Speed';
    }
  }

  String shortLabel(AppLocale locale) {
    switch (this) {
      case SessionRunType.recovery:
        return 'CR';
      case SessionRunType.easyAerobic:
        return 'CL';
      case SessionRunType.longRun:
        return 'LL';
      case SessionRunType.marathonSteady:
        return 'RM';
      case SessionRunType.tempoThreshold:
        return 'CV';
      case SessionRunType.intervalSpeed:
        return locale == AppLocale.it ? 'RIP' : 'INT';
    }
  }

  String domainDescription(AppLocale locale) {
    switch (this) {
      case SessionRunType.recovery:
        return locale == AppLocale.it
            ? 'Zona 1 — Recupero Attivo (< LT1)'
            : 'Zone 1 — Active Recovery (< LT1)';
      case SessionRunType.easyAerobic:
        return locale == AppLocale.it
            ? 'Zona 2 — Aerobico Fondamentale (<= LT1)'
            : 'Zone 2 — Fundamental Aerobic (<= LT1)';
      case SessionRunType.longRun:
        return locale == AppLocale.it
            ? 'Zona 2 a Bassa Zona 3 — Glicogeno e Tenuta Neuromuscolare'
            : 'Zone 2 to Lower Zone 3 — Glycogen & Neuromuscular Durability';
      case SessionRunType.marathonSteady:
        return locale == AppLocale.it
            ? 'Zona 3 — Stato Stazionario Aerobico (LT1 <-> LT2)'
            : 'Zone 3 — Aerobic Steady State (LT1 <-> LT2)';
      case SessionRunType.tempoThreshold:
        return locale == AppLocale.it
            ? 'Zona 4 — Massimo Stato Stazionario del Lattato (~ LT2)'
            : 'Zone 4 — Maximal Lactate Steady State (~ LT2)';
      case SessionRunType.intervalSpeed:
        return locale == AppLocale.it
            ? 'Zona 5 — Potenza Aerobica VO2max e Capacita Anaerobica (> LT2)'
            : 'Zone 5 — Aerobic Power VO2max & Anaerobic Capacity (> LT2)';
    }
  }

  RunTypeCoefficients get coefficients {
    switch (this) {
      case SessionRunType.recovery:
        return const RunTypeCoefficients(
          ifMin: 0.70,
          ifMax: 0.80,
          ifMid: 0.75,
          deltaIfWarn: 0.04,
          hrMinFactor: 0.68,
          hrMaxFactor: 0.78,
          deltaHrWarn: 0.03,
          powerMinFactor: 0.68,
          powerMaxFactor: 0.79,
          cadenceShiftSpm: -2.0,
          gctAllowanceMs: 16.0,
          dfOptMax: 78.0,
          dfWarnMax: 82.0,
          flightOptMinMs: 50.0,
          flightWarnMinMs: 35.0,
          normKLegOptMin: 0.105,
          normKLegOptMax: 0.175,
          normKLegWarnMin: 0.090,
          normKVertOptMin: 0.26,
          normKVertOptMax: 0.42,
          vrOptMax: 8.8,
          vrWarnMax: 10.2,
          decouplingOptMax: 4.0,
          decouplingWarnMax: 6.0,
          bfdiOptMax: 18.0,
          bfdiWarnMax: 38.0,
        );
      case SessionRunType.easyAerobic:
        return const RunTypeCoefficients(
          ifMin: 0.78,
          ifMax: 0.88,
          ifMid: 0.83,
          deltaIfWarn: 0.04,
          hrMinFactor: 0.76,
          hrMaxFactor: 0.86,
          deltaHrWarn: 0.03,
          powerMinFactor: 0.77,
          powerMaxFactor: 0.88,
          cadenceShiftSpm: 0.0,
          gctAllowanceMs: 12.0,
          dfOptMax: 76.0,
          dfWarnMax: 80.0,
          flightOptMinMs: 60.0,
          flightWarnMinMs: 42.0,
          normKLegOptMin: 0.115,
          normKLegOptMax: 0.190,
          normKLegWarnMin: 0.098,
          normKVertOptMin: 0.28,
          normKVertOptMax: 0.45,
          vrOptMax: 8.4,
          vrWarnMax: 9.8,
          decouplingOptMax: 3.5,
          decouplingWarnMax: 5.5,
          bfdiOptMax: 20.0,
          bfdiWarnMax: 42.0,
        );
      case SessionRunType.longRun:
        return const RunTypeCoefficients(
          ifMin: 0.80,
          ifMax: 0.91,
          ifMid: 0.855,
          deltaIfWarn: 0.04,
          hrMinFactor: 0.78,
          hrMaxFactor: 0.90,
          deltaHrWarn: 0.035,
          powerMinFactor: 0.80,
          powerMaxFactor: 0.92,
          cadenceShiftSpm: 0.0,
          gctAllowanceMs: 14.0,
          dfOptMax: 76.5,
          dfWarnMax: 80.5,
          flightOptMinMs: 62.0,
          flightWarnMinMs: 45.0,
          normKLegOptMin: 0.115,
          normKLegOptMax: 0.195,
          normKLegWarnMin: 0.100,
          normKVertOptMin: 0.29,
          normKVertOptMax: 0.46,
          vrOptMax: 8.3,
          vrWarnMax: 9.7,
          decouplingOptMax: 5.0,
          decouplingWarnMax: 7.5,
          bfdiOptMax: 25.0,
          bfdiWarnMax: 48.0,
        );
      case SessionRunType.marathonSteady:
        return const RunTypeCoefficients(
          ifMin: 0.88,
          ifMax: 0.96,
          ifMid: 0.92,
          deltaIfWarn: 0.03,
          hrMinFactor: 0.86,
          hrMaxFactor: 0.95,
          deltaHrWarn: 0.03,
          powerMinFactor: 0.88,
          powerMaxFactor: 0.96,
          cadenceShiftSpm: 1.5,
          gctAllowanceMs: 10.0,
          dfOptMax: 74.0,
          dfWarnMax: 78.5,
          flightOptMinMs: 75.0,
          flightWarnMinMs: 55.0,
          normKLegOptMin: 0.125,
          normKLegOptMax: 0.210,
          normKLegWarnMin: 0.108,
          normKVertOptMin: 0.31,
          normKVertOptMax: 0.49,
          vrOptMax: 7.9,
          vrWarnMax: 9.2,
          decouplingOptMax: 3.8,
          decouplingWarnMax: 5.8,
          bfdiOptMax: 20.0,
          bfdiWarnMax: 42.0,
        );
      case SessionRunType.tempoThreshold:
        return const RunTypeCoefficients(
          ifMin: 0.96,
          ifMax: 1.04,
          ifMid: 1.00,
          deltaIfWarn: 0.03,
          hrMinFactor: 0.95,
          hrMaxFactor: 1.02,
          deltaHrWarn: 0.025,
          powerMinFactor: 0.96,
          powerMaxFactor: 1.04,
          cadenceShiftSpm: 3.0,
          gctAllowanceMs: 8.0,
          dfOptMax: 72.0,
          dfWarnMax: 76.5,
          flightOptMinMs: 88.0,
          flightWarnMinMs: 65.0,
          normKLegOptMin: 0.135,
          normKLegOptMax: 0.225,
          normKLegWarnMin: 0.115,
          normKVertOptMin: 0.34,
          normKVertOptMax: 0.52,
          vrOptMax: 7.5,
          vrWarnMax: 8.8,
          decouplingOptMax: 3.5,
          decouplingWarnMax: 5.5,
          bfdiOptMax: 18.0,
          bfdiWarnMax: 38.0,
        );
      case SessionRunType.intervalSpeed:
        return const RunTypeCoefficients(
          ifMin: 1.04,
          ifMax: 1.20,
          ifMid: 1.10,
          deltaIfWarn: 0.05,
          hrMinFactor: 0.96,
          hrMaxFactor: 1.06,
          deltaHrWarn: 0.03,
          powerMinFactor: 1.04,
          powerMaxFactor: 1.22,
          cadenceShiftSpm: 6.0,
          gctAllowanceMs: 6.0,
          dfOptMax: 69.0,
          dfWarnMax: 74.0,
          flightOptMinMs: 105.0,
          flightWarnMinMs: 80.0,
          normKLegOptMin: 0.150,
          normKLegOptMax: 0.250,
          normKLegWarnMin: 0.128,
          normKVertOptMin: 0.38,
          normKVertOptMax: 0.58,
          vrOptMax: 7.1,
          vrWarnMax: 8.4,
          decouplingOptMax: 6.5,
          decouplingWarnMax: 9.5,
          bfdiOptMax: 28.0,
          bfdiWarnMax: 52.0,
        );
    }
  }

  static SessionRunType fromId(String? id) {
    if (id == null) return SessionRunType.easyAerobic;
    switch (id.toLowerCase().trim()) {
      case 'recovery':
        return SessionRunType.recovery;
      case 'easy_aerobic':
      case 'easyaerobic':
        return SessionRunType.easyAerobic;
      case 'long_run':
      case 'longrun':
        return SessionRunType.longRun;
      case 'marathon_steady':
      case 'marathonsteady':
        return SessionRunType.marathonSteady;
      case 'tempo_threshold':
      case 'tempothreshold':
        return SessionRunType.tempoThreshold;
      case 'interval_speed':
      case 'intervalspeed':
        return SessionRunType.intervalSpeed;
      default:
        return SessionRunType.easyAerobic;
    }
  }
}
