import 'fit_device_catalog.g.dart';

class GarminProductSpec {
  final String name;
  final bool isWristRdCapable;
  final bool isRdCapableStrap;
  final bool isWaistRdPod;
  final bool isHrOnlyStrap;

  const GarminProductSpec({
    required this.name,
    this.isWristRdCapable = false,
    this.isRdCapableStrap = false,
    this.isWaistRdPod = false,
    this.isHrOnlyStrap = false,
  });
}

/// 100% offline, stateless manufacturer/product/capability lookup registry.
class FitDeviceRegistry {
  static const Map<int, String> manufacturers = {
    1: 'Garmin',
    15: 'Dynastream',
    23: 'Suunto',
    32: 'Wahoo Fitness',
    113: 'RunScribe',
    123: 'Polar',
    255: 'Apple',
    265: 'Stryd',
    294: 'COROS',
    312: 'Zwift',
  };

  static const Map<int, GarminProductSpec> garminProducts = {
    // Garmin Epix (Gen 2) & Epix Pro (Gen 2)
    3943: GarminProductSpec(
      name: 'Garmin Epix (Gen 2)',
      isWristRdCapable: true,
    ),
    4312: GarminProductSpec(
      name: 'Garmin Epix Pro (Gen 2) 42mm',
      isWristRdCapable: true,
    ),
    4313: GarminProductSpec(
      name: 'Garmin Epix Pro (Gen 2) 47mm',
      isWristRdCapable: true,
    ),
    4314: GarminProductSpec(
      name: 'Garmin Epix Pro (Gen 2) 51mm',
      isWristRdCapable: true,
    ),

    // Garmin fēnix 8 & fēnix E
    4532: GarminProductSpec(
      name: 'Garmin fēnix 8 Solar (47mm)',
      isWristRdCapable: true,
    ),
    4533: GarminProductSpec(
      name: 'Garmin fēnix 8 Solar (51mm)',
      isWristRdCapable: true,
    ),
    4534: GarminProductSpec(
      name: 'Garmin fēnix 8 AMOLED (43mm)',
      isWristRdCapable: true,
    ),
    4536: GarminProductSpec(
      name: 'Garmin fēnix 8 AMOLED (47/51mm)',
      isWristRdCapable: true,
    ),
    4666: GarminProductSpec(
      name: 'Garmin fēnix E',
      isWristRdCapable: true,
    ),

    // Garmin fēnix 7 & 7 Pro
    3905: GarminProductSpec(
      name: 'Garmin fēnix 7S',
      isWristRdCapable: true,
    ),
    3906: GarminProductSpec(
      name: 'Garmin fēnix 7',
      isWristRdCapable: true,
    ),
    3907: GarminProductSpec(
      name: 'Garmin fēnix 7X',
      isWristRdCapable: true,
    ),
    4374: GarminProductSpec(
      name: 'Garmin fēnix 7S Pro',
      isWristRdCapable: true,
    ),
    4375: GarminProductSpec(
      name: 'Garmin fēnix 7 Pro',
      isWristRdCapable: true,
    ),
    4376: GarminProductSpec(
      name: 'Garmin fēnix 7X Pro',
      isWristRdCapable: true,
    ),

    // Garmin Forerunner Series
    3990: GarminProductSpec(
      name: 'Garmin Forerunner 255',
      isWristRdCapable: true,
    ),
    3991: GarminProductSpec(
      name: 'Garmin Forerunner 255S',
      isWristRdCapable: true,
    ),
    3992: GarminProductSpec(
      name: 'Garmin Forerunner 255 Music',
      isWristRdCapable: true,
    ),
    3993: GarminProductSpec(
      name: 'Garmin Forerunner 255S Music',
      isWristRdCapable: true,
    ),
    4257: GarminProductSpec(
      name: 'Garmin Forerunner 265',
      isWristRdCapable: true,
    ),
    4258: GarminProductSpec(
      name: 'Garmin Forerunner 265S',
      isWristRdCapable: true,
    ),
    4024: GarminProductSpec(
      name: 'Garmin Forerunner 955',
      isWristRdCapable: true,
    ),
    4315: GarminProductSpec(
      name: 'Garmin Forerunner 965',
      isWristRdCapable: true,
    ),
    4570: GarminProductSpec(
      name: 'Garmin Forerunner 570',
      isWristRdCapable: true,
    ),
    4571: GarminProductSpec(
      name: 'Garmin Forerunner 970',
      isWristRdCapable: true,
    ),

    // Garmin Enduro, tactix, MARQ, Venu, Instinct
    4341: GarminProductSpec(
      name: 'Garmin Enduro 2',
      isWristRdCapable: true,
    ),
    4575: GarminProductSpec(
      name: 'Garmin Enduro 3',
      isWristRdCapable: true,
    ),
    4135: GarminProductSpec(
      name: 'Garmin tactix 7 Pro',
      isWristRdCapable: true,
    ),
    4535: GarminProductSpec(
      name: 'Garmin tactix 8',
      isWristRdCapable: true,
    ),
    4105: GarminProductSpec(
      name: 'Garmin MARQ (Gen 2)',
      isWristRdCapable: true,
    ),
    4260: GarminProductSpec(
      name: 'Garmin Venu 3',
      isWristRdCapable: true,
    ),
    4600: GarminProductSpec(
      name: 'Garmin Venu 4',
      isWristRdCapable: true,
    ),
    4585: GarminProductSpec(
      name: 'Garmin Instinct 3',
      isWristRdCapable: true,
    ),

    // Garmin External Running Sensors
    2593: GarminProductSpec(
      name: 'Garmin Running Dynamics Pod',
      isWaistRdPod: true,
    ),
    4606: GarminProductSpec(
      name: 'Garmin HRM 200',
      isHrOnlyStrap: true,
      isRdCapableStrap: false,
    ),
    3299: GarminProductSpec(
      name: 'Garmin HRM-Dual',
      isHrOnlyStrap: true,
      isRdCapableStrap: false,
    ),
    1752: GarminProductSpec(
      name: 'Garmin HRM-Run',
      isRdCapableStrap: true,
    ),
    2327: GarminProductSpec(
      name: 'Garmin HRM-Run',
      isRdCapableStrap: true,
    ),
    1743: GarminProductSpec(
      name: 'Garmin HRM-Tri',
      isRdCapableStrap: true,
    ),
    3300: GarminProductSpec(
      name: 'Garmin HRM-Pro',
      isRdCapableStrap: true,
    ),
    4130: GarminProductSpec(
      name: 'Garmin HRM-Pro Plus',
      isRdCapableStrap: true,
    ),
    4440: GarminProductSpec(
      name: 'Garmin HRM-Fit',
      isRdCapableStrap: true,
    ),
    4607: GarminProductSpec(
      name: 'Garmin HRM 600',
      isRdCapableStrap: true,
    ),
  };

  static String? manufacturerName(int? manufacturerId) {
    if (manufacturerId == null) return null;
    return manufacturers[manufacturerId] ?? fitSdkManufacturers[manufacturerId];
  }

  static String? generatedGarminProductName({
    int? manufacturerId,
    int? productId,
  }) {
    if (productId == null) return null;
    if (manufacturerId != null && manufacturerId != 1) return null;
    return fitSdkGarminProducts[productId];
  }

  static GarminProductSpec? garminSpec({
    int? manufacturerId,
    int? productId,
  }) {
    if (productId == null) return null;
    if (manufacturerId != null && manufacturerId != 1) return null;
    return garminProducts[productId];
  }

  static String resolveDeviceDisplayName({
    int? manufacturerId,
    int? productId,
    int? deviceType,
    int? sourceType,
    String? productName,
    String? friendlyName,
  }) {
    // Prefer canonical curated Garmin registry entry when manufacturer/product matches.
    final spec = garminSpec(
      manufacturerId: manufacturerId,
      productId: productId,
    );
    if (spec != null) {
      return spec.name;
    }

    // Fallback to the full auto-generated official FIT SDK Garmin product catalog.
    final sdkGarminName = generatedGarminProductName(
      manufacturerId: manufacturerId,
      productId: productId,
    );
    if (sdkGarminName != null) {
      return sdkGarminName;
    }

    if (friendlyName != null &&
        friendlyName.trim().isNotEmpty &&
        !isNumericOnly(friendlyName)) {
      return friendlyName.trim();
    }

    if (productName != null && productName.trim().isNotEmpty) {
      return productName.trim();
    }

    if (manufacturerId == 265) {
      return productId != null ? 'Stryd Footpod (ID $productId)' : 'Stryd Footpod';
    }
    if (manufacturerId == 113) {
      return productId != null
          ? 'RunScribe Footpod (ID $productId)'
          : 'RunScribe Footpod';
    }

    final mfgName = manufacturerName(manufacturerId);
    if (mfgName != null && productId != null) {
      return '$mfgName Device (ID $productId)';
    }
    if (mfgName != null) {
      return '$mfgName Device';
    }

    if ((sourceType == 1 && deviceType == 120) ||
        (sourceType == 3 && deviceType == 1)) {
      return 'External Heart Rate Strap';
    }
    if (sourceType == 1 && deviceType == 30) {
      return 'ANT+ Running Dynamics Pod';
    }
    if (sourceType == 1 && deviceType == 124) {
      return 'ANT+ Footpod (SDM)';
    }

    if (productId != null) {
      return 'Unknown Device (ID $productId)';
    }
    return 'Unknown Recording Device';
  }

  static bool isNumericOnly(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return false;
    return RegExp(r'^\d+$').hasMatch(trimmed);
  }

  static bool isAudioPeripheralName(String? name) {
    if (name == null || name.trim().isEmpty) return false;
    final lower = name.toLowerCase();
    const audioKeywords = [
      'shokz',
      'openrun',
      'openswim',
      'openfit',
      'opencomm',
      'aftershokz',
      'airpods',
      'headphone',
      'headset',
      'earbud',
      'earphone',
      'audio',
      'jabra',
      'jaybird',
      'beats',
      'bose',
      'sony wf-',
      'sony wh-',
    ];
    return audioKeywords.any(lower.contains);
  }

  static bool isShoeOrGearName(String? name) {
    if (name == null || name.trim().isEmpty) return false;
    final lower = name.toLowerCase();
    const gearKeywords = [
      'shoe',
      'shoes',
      'footwear',
      'sneaker',
      'vaporfly',
      'alphafly',
      'pegasus',
      'invincible',
      'nimbus',
      'novablast',
      'superblast',
      'endorphin',
      'clifton',
      'mach ',
      'scarpe',
    ];
    return gearKeywords.any(lower.contains);
  }

  static bool isSmartphoneAppName(String? name) {
    if (name == null || name.trim().isEmpty) return false;
    final lower = name.toLowerCase();
    const appKeywords = [
      'runnerup',
      'pixel',
      'iphone',
      'ipad',
      'android',
      'strava',
      'runkeeper',
      'samsung',
      'galaxy',
      'smartphone',
      'phone',
      'xiaomi',
      'oneplus',
      'huawei',
      'mapmyrun',
      'nike run',
      'adidas running',
      'runtastic',
    ];
    return appKeywords.any(lower.contains);
  }

  static bool isAmbiguousMultiMountPodName(String? name) {
    if (name == null || name.trim().isEmpty) return false;
    final lower = name.toLowerCase();
    return lower.contains('coros pod') || lower.contains('pod 2');
  }

  static bool isPelvicRdPod({
    int? manufacturerId,
    int? productId,
    int? deviceType,
    int? sourceType,
    String? name,
  }) {
    final spec = garminSpec(manufacturerId: manufacturerId, productId: productId);
    if (spec != null && spec.isWaistRdPod) return true;
    if (sourceType == 1 && deviceType == 30) return true;
    if (name != null) {
      final lower = name.toLowerCase();
      if (lower.contains('rd pod') ||
          lower.contains('running dynamics pod') ||
          lower.contains('lumo run')) {
        return true;
      }
    }
    return false;
  }

  static bool isHrOnlyStrap({
    int? manufacturerId,
    int? productId,
    String? name,
  }) {
    final spec = garminSpec(manufacturerId: manufacturerId, productId: productId);
    if (spec != null && spec.isHrOnlyStrap) return true;
    if (name != null) {
      final lower = name.toLowerCase();
      if (lower.contains('hrm 200') ||
          lower.contains('hrm-200') ||
          lower.contains('hrm-dual') ||
          lower.contains('hrm dual') ||
          lower.contains('polar h10') ||
          lower.contains('polar h9') ||
          (lower.contains('tickr') && !lower.contains('tickr x'))) {
        return true;
      }
    }
    return false;
  }

  static bool isRdCapableChestStrap({
    int? manufacturerId,
    int? productId,
    String? name,
  }) {
    if (isHrOnlyStrap(
      manufacturerId: manufacturerId,
      productId: productId,
      name: name,
    )) {
      return false;
    }
    final spec = garminSpec(manufacturerId: manufacturerId, productId: productId);
    if (spec != null && spec.isRdCapableStrap) return true;
    if (name != null) {
      final lower = name.toLowerCase();
      const rdStrapNames = [
        'hrm-run',
        'hrm run',
        'hrm-tri',
        'hrm tri',
        'hrm-pro',
        'hrm pro',
        'hrm-fit',
        'hrm fit',
        'hrm 600',
        'hrm-600',
        'tickr x',
        'tickr-x',
      ];
      return rdStrapNames.any(lower.contains);
    }
    return false;
  }

  static bool isExternalHrStrap({
    int? manufacturerId,
    int? productId,
    int? deviceType,
    int? sourceType,
    String? name,
  }) {
    if (sourceType == 5) return false;
    if (sourceType == 1 && deviceType == 120) return true;
    if (sourceType == 3 && deviceType == 1) return true;
    final spec = garminSpec(manufacturerId: manufacturerId, productId: productId);
    if (spec != null && (spec.isHrOnlyStrap || spec.isRdCapableStrap)) {
      return true;
    }
    if (name != null) {
      final lower = name.toLowerCase();
      if (lower.contains('hrm') ||
          lower.contains('heart rate') ||
          lower.contains('tickr') ||
          lower.contains('polar h')) {
        return true;
      }
    }
    return false;
  }

  static bool isStrydDevice({
    int? manufacturerId,
    String? name,
  }) {
    if (manufacturerId == 265) return true;
    if (name != null && name.toLowerCase().contains('stryd')) return true;
    return false;
  }

  static bool isFootpod({
    int? manufacturerId,
    int? deviceType,
    int? sourceType,
    String? name,
  }) {
    if (isAmbiguousMultiMountPodName(name)) return false;
    if (isStrydDevice(manufacturerId: manufacturerId, name: name)) return true;
    if (manufacturerId == 113) return true; // RunScribe
    if (sourceType == 1 && deviceType == 124) return true;
    if (name != null) {
      final lower = name.toLowerCase();
      if (lower.contains('runscribe') || lower.contains('footpod')) {
        return true;
      }
    }
    return false;
  }

  static bool isWristRdCapableWatch({
    int? manufacturerId,
    int? productId,
    String? name,
  }) {
    final spec = garminSpec(manufacturerId: manufacturerId, productId: productId);
    if (spec != null && spec.isWristRdCapable) return true;
    if (name != null) {
      final lower = name.toLowerCase();
      if (lower.contains('vantage v3') ||
          lower.contains('grit x2 pro') ||
          lower.contains('apple watch ultra') ||
          lower.contains('apple watch series 8') ||
          lower.contains('apple watch series 9') ||
          lower.contains('apple watch series 10') ||
          lower.contains('fēnix 9') ||
          lower.contains('fenix 9') ||
          lower.contains('fēnix 8') ||
          lower.contains('fenix 8') ||
          lower.contains('fēnix 7') ||
          lower.contains('fenix 7') ||
          lower.contains('epix pro') ||
          lower.contains('epix (gen 2)') ||
          lower.contains('forerunner 170') ||
          lower.contains('forerunner 255') ||
          lower.contains('forerunner 265') ||
          lower.contains('forerunner 955') ||
          lower.contains('forerunner 965') ||
          lower.contains('forerunner 570') ||
          lower.contains('forerunner 970') ||
          lower.contains('enduro 2') ||
          lower.contains('enduro 3') ||
          lower.contains('enduro 4')) {
        return true;
      }
    }
    return false;
  }

  static bool isKnownOhrWatch({
    int? manufacturerId,
    int? productId,
    String? name,
  }) {
    if (isSmartphoneAppName(name)) return false;
    if (isWristRdCapableWatch(
      manufacturerId: manufacturerId,
      productId: productId,
      name: name,
    )) {
      return true;
    }
    if (manufacturerId == 1 ||
        manufacturerId == 23 ||
        manufacturerId == 123 ||
        manufacturerId == 255 ||
        manufacturerId == 294) {
      return true;
    }
    return false;
  }
}
