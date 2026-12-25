/// Capture mode used for visual meal, nutrition label, or water/drink analysis.
enum ScanMode {
  plate,
  label,
  water;

  static ScanMode fromString(String? raw) {
    switch (raw?.trim().toLowerCase()) {
      case 'label':
        return ScanMode.label;
      case 'water':
      case 'drink':
      case 'hydration':
        return ScanMode.water;
      default:
        return ScanMode.plate;
    }
  }

  String get apiValue => name;
}

/// Optional plate size anchor improving volumetric weight precision.
enum PlateSizeHint {
  small,
  medium,
  large;

  String get apiValue => name;
}

/// Transparent provenance of how nutrition / hydration numbers were derived.
enum ScanSourceType {
  aiPlate,
  aiLabel,
  aiWater,
  barcode,
  waterQuick,
  verifiedDb,
  repeatMeal,
  cacheHit;

  static ScanSourceType fromString(String? raw) {
    switch (raw?.trim().toLowerCase()) {
      case 'ai_label':
      case 'ailabel':
        return ScanSourceType.aiLabel;
      case 'ai_water':
      case 'aiwater':
        return ScanSourceType.aiWater;
      case 'barcode':
        return ScanSourceType.barcode;
      case 'water_quick':
      case 'waterquick':
        return ScanSourceType.waterQuick;
      case 'verified_db':
      case 'verifieddb':
        return ScanSourceType.verifiedDb;
      case 'repeat_meal':
      case 'repeatmeal':
        return ScanSourceType.repeatMeal;
      case 'cache_hit':
      case 'cachehit':
        return ScanSourceType.cacheHit;
      default:
        return ScanSourceType.aiPlate;
    }
  }

  String get apiValue => switch (this) {
        ScanSourceType.aiPlate => 'ai_plate',
        ScanSourceType.aiLabel => 'ai_label',
        ScanSourceType.aiWater => 'ai_water',
        ScanSourceType.barcode => 'barcode',
        ScanSourceType.waterQuick => 'water_quick',
        ScanSourceType.verifiedDb => 'verified_db',
        ScanSourceType.repeatMeal => 'repeat_meal',
        ScanSourceType.cacheHit => 'cache_hit',
      };

  bool get isZeroAi => switch (this) {
        ScanSourceType.barcode ||
        ScanSourceType.waterQuick ||
        ScanSourceType.verifiedDb ||
        ScanSourceType.repeatMeal ||
        ScanSourceType.cacheHit =>
          true,
        ScanSourceType.aiPlate ||
        ScanSourceType.aiLabel ||
        ScanSourceType.aiWater =>
          false,
      };
}

/// Beverage category used to apply scientific hydration coefficients.
enum DrinkType {
  pureWater,
  electrolyte,
  milk,
  proteinShake,
  coffeeTea,
  juiceSoda;

  static DrinkType? fromString(String? raw) {
    switch (raw?.trim().toLowerCase()) {
      case 'pure_water':
      case 'water':
        return DrinkType.pureWater;
      case 'electrolyte':
        return DrinkType.electrolyte;
      case 'milk':
        return DrinkType.milk;
      case 'protein_shake':
        return DrinkType.proteinShake;
      case 'coffee_tea':
        return DrinkType.coffeeTea;
      case 'juice_soda':
        return DrinkType.juiceSoda;
      default:
        return null;
    }
  }

  String get apiValue => switch (this) {
        DrinkType.pureWater => 'pure_water',
        DrinkType.electrolyte => 'electrolyte',
        DrinkType.milk => 'milk',
        DrinkType.proteinShake => 'protein_shake',
        DrinkType.coffeeTea => 'coffee_tea',
        DrinkType.juiceSoda => 'juice_soda',
      };

  double get defaultHydrationFactor => switch (this) {
        DrinkType.pureWater || DrinkType.electrolyte || DrinkType.milk => 1.0,
        DrinkType.proteinShake => 0.90,
        DrinkType.coffeeTea => 0.85,
        DrinkType.juiceSoda => 0.75,
      };
}

/// Personalized health judgment returned by the nutrition engine.
enum HealthVerdict {
  ideal,
  moderate,
  caution,
  avoid;

  static HealthVerdict fromString(String? raw, {int fallbackScore = 7}) {
    switch (raw?.trim().toLowerCase()) {
      case 'ideal':
        return HealthVerdict.ideal;
      case 'moderate':
        return HealthVerdict.moderate;
      case 'caution':
        return HealthVerdict.caution;
      case 'avoid':
        return HealthVerdict.avoid;
      default:
        if (fallbackScore >= 8) return HealthVerdict.ideal;
        if (fallbackScore >= 6) return HealthVerdict.moderate;
        if (fallbackScore >= 4) return HealthVerdict.caution;
        return HealthVerdict.avoid;
    }
  }
}

/// Alignment between a scanned meal and the trainee's active diet plan.
enum PlanMatchStatus {
  inPlan,
  smartSwap,
  outOfPlan,
  noPlan;

  static PlanMatchStatus fromString(String? raw) {
    switch (raw?.trim().toLowerCase()) {
      case 'in_plan':
      case 'inplan':
        return PlanMatchStatus.inPlan;
      case 'smart_swap':
      case 'smartswap':
        return PlanMatchStatus.smartSwap;
      case 'out_of_plan':
      case 'outofplan':
        return PlanMatchStatus.outOfPlan;
      default:
        return PlanMatchStatus.noPlan;
    }
  }

  String get dbValue => switch (this) {
        PlanMatchStatus.inPlan => 'in_plan',
        PlanMatchStatus.smartSwap => 'smart_swap',
        PlanMatchStatus.outOfPlan => 'out_of_plan',
        PlanMatchStatus.noPlan => 'no_plan',
      };
}

/// Estimated blood-glucose impact tier for a scanned meal.
enum GlycemicLoadLevel {
  low,
  medium,
  high;

  static GlycemicLoadLevel fromString(String? raw) {
    switch (raw?.trim().toLowerCase()) {
      case 'low':
        return GlycemicLoadLevel.low;
      case 'high':
        return GlycemicLoadLevel.high;
      default:
        return GlycemicLoadLevel.medium;
    }
  }
}

/// Food processing classification for dietary quality evaluation.
enum ProcessingLevel {
  whole,
  minimallyProcessed,
  ultraProcessed;

  static ProcessingLevel fromString(String? raw) {
    switch (raw?.trim().toLowerCase()) {
      case 'whole':
        return ProcessingLevel.whole;
      case 'ultra_processed':
      case 'ultraprocessed':
        return ProcessingLevel.ultraProcessed;
      default:
        return ProcessingLevel.minimallyProcessed;
    }
  }

  String get apiValue => switch (this) {
        ProcessingLevel.whole => 'whole',
        ProcessingLevel.minimallyProcessed => 'minimally_processed',
        ProcessingLevel.ultraProcessed => 'ultra_processed',
      };
}
