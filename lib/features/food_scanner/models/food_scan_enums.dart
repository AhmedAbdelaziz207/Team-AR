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

/// Interactive container shape & size question shown both before scanning and
/// directly on the result screen to correct systematic VLM underestimation.
enum ContainerSizeHint {
  smallBowl,
  mediumPlate,
  largePlate,
  deepBowl,
  takeoutBox;

  String get apiValue => switch (this) {
        ContainerSizeHint.smallBowl => 'small_bowl',
        ContainerSizeHint.mediumPlate => 'medium_plate',
        ContainerSizeHint.largePlate => 'large_plate',
        ContainerSizeHint.deepBowl => 'deep_bowl',
        ContainerSizeHint.takeoutBox => 'takeout_box',
      };

  String get labelAr => switch (this) {
        ContainerSizeHint.smallBowl => 'صحن صغير',
        ContainerSizeHint.mediumPlate => 'طبق وسط',
        ContainerSizeHint.largePlate => 'طبق كبير',
        ContainerSizeHint.deepBowl => 'وعاء عميق',
        ContainerSizeHint.takeoutBox => 'علبة دليفري',
      };

  String get shortHintAr => switch (this) {
        ContainerSizeHint.smallBowl => '20 سم',
        ContainerSizeHint.mediumPlate => '26 سم',
        ContainerSizeHint.largePlate => '30 سم',
        ContainerSizeHint.deepBowl => 'عمق عالٍ',
        ContainerSizeHint.takeoutBox => 'حصة مطعم',
      };

  /// Calibrated volumetric multiplier relative to a standard flat medium plate.
  double get volumeMultiplier => switch (this) {
        ContainerSizeHint.smallBowl => 0.80,
        ContainerSizeHint.mediumPlate => 1.00,
        ContainerSizeHint.largePlate => 1.22,
        ContainerSizeHint.deepBowl => 1.18,
        ContainerSizeHint.takeoutBox => 1.25,
      };

  /// Corresponding capture [PlateSizeHint] for backend backward compatibility.
  PlateSizeHint get asPlateHint => switch (this) {
        ContainerSizeHint.smallBowl => PlateSizeHint.small,
        ContainerSizeHint.mediumPlate => PlateSizeHint.medium,
        ContainerSizeHint.largePlate ||
        ContainerSizeHint.deepBowl ||
        ContainerSizeHint.takeoutBox =>
          PlateSizeHint.large,
      };

  static ContainerSizeHint fromString(String? raw) {
    switch (raw?.trim().toLowerCase()) {
      case 'small_bowl':
      case 'small':
        return ContainerSizeHint.smallBowl;
      case 'large_plate':
      case 'large':
        return ContainerSizeHint.largePlate;
      case 'deep_bowl':
        return ContainerSizeHint.deepBowl;
      case 'takeout_box':
        return ContainerSizeHint.takeoutBox;
      default:
        return ContainerSizeHint.mediumPlate;
    }
  }
}

/// Clear qualitative confidence tier replacing vague lone percentages.
enum IngredientConfidenceTier {
  high,
  medium,
  low;

  static IngredientConfidenceTier fromPct(int pct) {
    if (pct >= 85) return IngredientConfidenceTier.high;
    if (pct >= 65) return IngredientConfidenceTier.medium;
    return IngredientConfidenceTier.low;
  }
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
