class FitFieldScaling {
  /// FIT epoch offset in seconds: 1989-12-31T00:00:00Z -> Unix epoch offset = 631065600 s
  static const int fitEpochOffsetSec = 631065600;

  static DateTime decodeTimestamp(int raw) {
    final unixSeconds = raw + fitEpochOffsetSec;
    return DateTime.fromMillisecondsSinceEpoch(unixSeconds * 1000, isUtc: true);
  }

  static double decodeSemicircles(int raw) {
    return raw * (180.0 / 2147483648.0);
  }

  static double decodeDistance(int raw) {
    return raw / 100.0; // meters
  }

  static double decodeSpeed(int raw) {
    return raw / 1000.0; // m/s
  }

  static double decodeAltitude(int raw) {
    return (raw / 5.0) - 500.0; // meters
  }

  static double decodeGrade(int raw) {
    return raw / 100.0; // %
  }

  static double decodeCadence(int cadence, [int? fractionalCadence]) {
    final frac = fractionalCadence != null ? fractionalCadence / 128.0 : 0.0;
    return 2.0 * (cadence.toDouble() + frac); // total steps/min (both feet)
  }

  static double decodeVerticalOscillation(int raw) {
    return raw / 10.0; // mm
  }

  static double decodeStanceTime(int raw) {
    return raw / 10.0; // ms
  }

  static double decodeStanceTimePercent(int raw) {
    return raw / 100.0; // %
  }

  static double decodeVerticalRatio(int raw) {
    return raw / 100.0; // %
  }

  static double decodeStanceTimeBalance(int raw) {
    return raw / 100.0; // % Left
  }

  static double decodeStepLength(int raw) {
    return raw / 10.0; // mm
  }

  static bool isInvalidSentinel(int baseType, dynamic value) {
    if (value == null) return true;
    switch (baseType) {
      case 0: // enum
      case 2: // uint8
      case 13: // byte
        return value == 0xFF;
      case 1: // sint8
        return value == 0x7F;
      case 131: // sint16
        return value == 0x7FFF;
      case 132: // uint16
        return value == 0xFFFF;
      case 133: // sint32
        return value == 0x7FFFFFFF;
      case 134: // uint32
        return value == 0xFFFFFFFF;
      case 10: // uint8z
        return value == 0;
      case 139: // uint16z
        return value == 0;
      case 140: // uint32z
        return value == 0;
      case 136: // float32
        return value is double && (value.isNaN || value.isInfinite);
      case 137: // float64
        return value is double && (value.isNaN || value.isInfinite);
      default:
        return false;
    }
  }

  /// Verifies physical plausibility on decoded metric values to catch any 10x scale anomalies.
  static bool isPhysicallyPlausible(String fieldName, double value) {
    switch (fieldName) {
      case 'speedMs':
        return value >= 0.0 && value <= 15.0;
      case 'heartRateBpm':
        return value >= 30.0 && value <= 240.0;
      case 'cadenceSpm':
        return value >= 80.0 && value <= 260.0;
      case 'stanceTimeMs':
        return value >= 100.0 && value <= 600.0;
      case 'verticalOscillationMm':
        return value >= 20.0 && value <= 250.0;
      case 'stanceTimeBalancePercent':
        return value >= 35.0 && value <= 65.0;
      case 'stepLengthMm':
        return value >= 300.0 && value <= 3000.0;
      case 'powerWatts':
        return value >= 0.0 && value <= 1500.0;
      default:
        return true;
    }
  }
}
