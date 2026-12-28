// Verified Nutrition Reference & Deterministic Math Reconciliation Engine.
// Cross-checks AI visual item estimates against USDA / Egyptian sports nutrition
// density bounds, Self-Learned Priors, and Atwater energy physics.

import type { LearnedFoodPrior } from "./learned_priors.ts";

export type ScanModeApi = "plate" | "label" | "water";

export interface RawItem {
  name_ar?: unknown;
  name_en?: unknown;
  estimated_grams?: unknown;
  weight_min_grams?: unknown;
  weight_max_grams?: unknown;
  calories?: unknown;
  protein_g?: unknown;
  carbs_g?: unknown;
  fats_g?: unknown;
  saturated_fat_g?: unknown;
  fiber_g?: unknown;
  sugar_g?: unknown;
  sodium_mg?: unknown;
  confidence_pct?: unknown;
  confidence_reason_ar?: unknown;
}

export interface RawAdjustment {
  id?: unknown;
  label_ar?: unknown;
  delta_weight_g?: unknown;
  delta_calories?: unknown;
  delta_protein_g?: unknown;
  delta_carbs_g?: unknown;
  delta_fats_g?: unknown;
}

interface VerifiedPer100g {
  kw: string[];
  ex?: string[];
  kcal: number;
  p: number;
  c: number;
  f: number;
  dev?: number;
}

const VERIFIED_TABLE: VerifiedPer100g[] = [
  { kw: ["صدر دجاج مشوي", "صدور دجاج مشوية", "grilled chicken breast", "boiled chicken breast"], ex: ["مقلي", "بانيه", "fried", "breaded", "crispy"], kcal: 165, p: 31, c: 0, f: 3.6, dev: 0.25 },
  { kw: ["أرز أبيض مطبوخ", "ارز ابيض", "أرز بسمتي مطبوخ", "ارز بسمتي", "cooked white rice", "cooked basmati rice", "steamed rice"], ex: ["نيء", "جاف", "raw", "dry", "uncooked", "مقلي", "fried"], kcal: 130, p: 2.7, c: 28, f: 0.3, dev: 0.30 },
  { kw: ["مكرونة مسلوقة", "معكرونة مسلوقة", "cooked pasta", "boiled pasta"], ex: ["بشاميل", "وايت صوص", "alfredo", "creamy", "raw", "dry"], kcal: 131, p: 5.0, c: 25.0, f: 1.1, dev: 0.30 },
  { kw: ["بيض مسلوق", "boiled egg", "hard boiled egg"], ex: ["مقلي", "أومليت", "fried", "omelette"], kcal: 155, p: 13.0, c: 1.1, f: 11.0, dev: 0.22 },
  { kw: ["بياض بيض", "egg white"], kcal: 52, p: 11.0, c: 0.7, f: 0.2, dev: 0.25 },
  { kw: ["عيش بلدي", "خبز بلدي", "baladi bread"], kcal: 270, p: 9.0, c: 54.0, f: 1.8, dev: 0.25 },
  { kw: ["جبنة قريش", "جبن قريش", "quraish cheese", "cottage cheese"], kcal: 98, p: 11.5, c: 3.4, f: 4.0, dev: 0.30 },
  { kw: ["تونة مصفاة", "تونة بالماء", "tuna in water", "canned tuna"], ex: ["زيت", "oil", "مايونيز", "mayo"], kcal: 116, p: 25.5, c: 0, f: 1.0, dev: 0.25 },
  { kw: ["شوفان مطبوخ", "cooked oats", "oatmeal"], ex: ["جاف", "raw", "dry"], kcal: 71, p: 2.5, c: 12.0, f: 1.5, dev: 0.35 },
  { kw: ["بطاطا حلوة مشوية", "بطاطا حلوة مسلوقة", "roasted sweet potato", "baked sweet potato"], kcal: 90, p: 2.0, c: 20.7, f: 0.2, dev: 0.28 },
  { kw: ["بطاطس مسلوقة", "بطاطس مشوية", "boiled potato", "baked potato"], ex: ["مقلية", "محمرة", "fries", "fried"], kcal: 87, p: 1.9, c: 20.1, f: 0.1, dev: 0.28 },
  { kw: ["سلطة خضراء", "green salad", "fresh salad"], ex: ["دريسنج", "سيزر", "مايونيز", "dressing", "caesar"], kcal: 22, p: 1.2, c: 4.0, f: 0.2, dev: 0.50 },
  { kw: ["سمك بلطي مشوي", "فيليه سمك مشوي", "grilled tilapia", "grilled white fish"], ex: ["مقلي", "fried"], kcal: 128, p: 26.0, c: 0, f: 2.7, dev: 0.28 },
  { kw: ["سلمون مشوي", "grilled salmon"], kcal: 206, p: 22.0, c: 0, f: 12.4, dev: 0.25 },
  { kw: ["مياه", "ماء", "pure water", "bottled water", "mineral water", "drinking water"], ex: ["منكهة", "سكر", "flavored", "sweetened", "coconut", "جوز هند"], kcal: 0, p: 0, c: 0, f: 0, dev: 0.05 },
];

export const round1 = (value: unknown): number => {
  const num = typeof value === "number" ? value : Number(value ?? 0);
  return Number.isFinite(num) ? Math.round(num * 10) / 10 : 0;
};

export const nonNeg1 = (value: unknown): number => Math.max(0, round1(value));

export function clampInt(value: unknown, min: number, max: number, fallback: number): number {
  const num = typeof value === "number" ? Math.round(value) : Math.round(Number(value ?? fallback));
  return Number.isFinite(num) ? Math.min(max, Math.max(min, num)) : fallback;
}

export function sanitizeStringList(value: unknown): string[] {
  return Array.isArray(value)
    ? value.map((v) => String(v ?? "").trim()).filter((v) => v.length > 0)
    : [];
}

export function pickEnum(value: unknown, allowed: string[], fallback: string): string {
  const normalized = String(value ?? "").trim().toLowerCase();
  return allowed.includes(normalized) ? normalized : fallback;
}

const norm = (s: string) =>
  s.toLowerCase().replace(/[أإآ]/g, "ا").replace(/ة/g, "ه").replace(/ى/g, "ي").trim();

function findReferenceEntry(nameAr: string, nameEn: string): VerifiedPer100g | null {
  const combined = `${norm(nameAr)} ${norm(nameEn)}`;
  for (const ref of VERIFIED_TABLE) {
    if (ref.ex?.some((e) => combined.includes(norm(e)))) continue;
    if (ref.kw.some((k) => combined.includes(norm(k)))) return ref;
  }
  return null;
}

function findLearnedPrior(
  nameAr: string,
  nameEn: string,
  priors: LearnedFoodPrior[],
  coachOnly: boolean,
): LearnedFoodPrior | null {
  if (priors.length === 0) return null;
  const combined = `${norm(nameAr)} ${norm(nameEn)}`;
  for (const p of priors) {
    if (coachOnly && !p.is_coach_verified) continue;
    if (!coachOnly && p.is_coach_verified) continue;
    const keyNorm = norm(p.food_key);
    const arNorm = norm(p.display_name_ar);
    const enNorm = norm(p.display_name_en);
    if (
      (keyNorm.length >= 3 && combined.includes(keyNorm)) ||
      (arNorm.length >= 3 && combined.includes(arNorm)) ||
      (enNorm.length >= 4 && combined.includes(enNorm))
    ) {
      return p;
    }
  }
  return null;
}

function defaultHydrationFactor(drinkType: string): number {
  if (drinkType === "pure_water" || drinkType === "electrolyte" || drinkType === "milk") return 1.0;
  if (drinkType === "protein_shake") return 0.9;
  if (drinkType === "coffee_tea") return 0.85;
  if (drinkType === "juice_soda") return 0.75;
  return 0.9;
}

export function reconcileNutritionMath(
  parsed: Record<string, unknown>,
  requestedScanMode: ScanModeApi,
  locale: "ar" | "en" = "ar",
  learnedPriors: LearnedFoodPrior[] = [],
): Record<string, unknown> {
  const isFood = typeof parsed.is_food === "boolean" ? parsed.is_food : true;
  const scanMode = pickEnum(parsed.scan_mode, ["plate", "label", "water"], requestedScanMode) as ScanModeApi;
  const isEn = locale === "en";

  if (!isFood) {
    return {
      is_food: false,
      scan_mode: scanMode,
      source_type: `ai_${scanMode}`,
      meal_name_ar: String(parsed.meal_name_ar ?? (isEn ? (scanMode === "water" ? "No drink detected" : "Not a food meal") : (scanMode === "water" ? "لم يتم رصد مياه أو مشروب" : "ليست وجبة غذائية"))),
      meal_name_en: String(parsed.meal_name_en ?? "Not Food"),
      cooking_method_ar: "",
      estimated_weight_grams: 0,
      weight_min_grams: 0,
      weight_max_grams: 0,
      water_ml: 0,
      hydration_factor: 1.0,
      drink_type: null,
      container_label_ar: "",
      fill_level_pct: 0,
      total_calories: 0,
      protein_g: 0,
      carbs_g: 0,
      fats_g: 0,
      saturated_fat_g: 0,
      fiber_g: 0,
      sugar_g: 0,
      sodium_mg: 0,
      health_score: 1,
      confidence_score: clampInt(parsed.confidence_score, 1, 100, 90),
      glycemic_load: "low",
      processing_level: "whole",
      health_verdict: "caution",
      verdict_title_ar: String(parsed.verdict_title_ar ?? (isEn ? "No food or drink detected" : "لم يتم رصد طعام أو مشروب")),
      verdict_summary_ar: String(parsed.verdict_summary_ar ?? ""),
      pros_ar: [],
      cons_ar: [],
      how_to_improve_ar: "",
      allergy_warnings: [],
      plan_alignment_note_ar: "",
      swap_suggestion_ar: "",
      coach_tip_ar: String(parsed.coach_tip_ar ?? (isEn ? "No clear meal, label, or drink detected. Please capture a clearer photo." : "لم يتم التعرف على طعام أو مشروب واضح في الصورة، يرجى التصوير بإضاءة أوضح.")),
      quick_adjustments: [],
      items: [],
    };
  }

  let verifiedRefMatches = 0;
  let learnedMatches = 0;
  const rawItems = Array.isArray(parsed.items) ? (parsed.items as RawItem[]) : [];
  const items = rawItems.map((item) => {
    const nameAr = String(item.name_ar ?? "عنصر غذائي").trim() || "عنصر غذائي";
    const nameEn = String(item.name_en ?? "Food Item").trim() || "Food Item";
    let grams = nonNeg1(item.estimated_grams);
    let protein = nonNeg1(item.protein_g);
    let carbs = nonNeg1(item.carbs_g);
    let fats = nonNeg1(item.fats_g);
    let calories = nonNeg1(item.calories);

    const coachPrior = scanMode === "plate" ? findLearnedPrior(nameAr, nameEn, learnedPriors, true) : null;
    const crowdPrior = (!coachPrior && scanMode === "plate")
      ? findLearnedPrior(nameAr, nameEn, learnedPriors, false)
      : null;
    const activePrior = coachPrior ?? crowdPrior;

    if (activePrior && grams > 0 && Math.abs(activePrior.portion_scale_factor - 1.0) >= 0.08) {
      grams = nonNeg1(grams * activePrior.portion_scale_factor);
      learnedMatches++;
    }

    if (grams > 0 && protein + carbs + fats > grams * 1.05) {
      const scale = grams / (protein + carbs + fats);
      protein = round1(protein * scale);
      carbs = round1(carbs * scale);
      fats = round1(fats * scale);
    }

    if (scanMode === "plate" && grams > 0) {
      if (coachPrior) {
        verifiedRefMatches++;
        learnedMatches++;
        calories = Math.round((coachPrior.kcal_per_100g * grams) / 100);
        protein = round1((coachPrior.protein_per_100g * grams) / 100);
        carbs = round1((coachPrior.carbs_per_100g * grams) / 100);
        fats = round1((coachPrior.fats_per_100g * grams) / 100);
      } else {
        const ref = findReferenceEntry(nameAr, nameEn);
        if (ref) {
          verifiedRefMatches++;
          const expectedKcal = (ref.kcal * grams) / 100;
          const maxDev = ref.dev ?? 0.30;
          if (expectedKcal === 0 && calories > 5) {
            calories = 0; protein = 0; carbs = 0; fats = 0;
          } else if (expectedKcal > 15 && Math.abs(calories - expectedKcal) / expectedKcal > maxDev) {
            calories = Math.round(expectedKcal);
            protein = round1((ref.p * grams) / 100);
            carbs = round1((ref.c * grams) / 100);
            fats = round1((ref.f * grams) / 100);
          }
        } else if (crowdPrior) {
          const expectedKcal = (crowdPrior.kcal_per_100g * grams) / 100;
          if (expectedKcal > 15 && Math.abs(calories - expectedKcal) / expectedKcal > 0.26) {
            verifiedRefMatches++;
            learnedMatches++;
            calories = Math.round(expectedKcal);
            protein = round1((crowdPrior.protein_per_100g * grams) / 100);
            carbs = round1((crowdPrior.carbs_per_100g * grams) / 100);
            fats = round1((crowdPrior.fats_per_100g * grams) / 100);
          }
        }
      }
    }

    const atwater = 4 * protein + 4 * carbs + 9 * fats;
    if (atwater > 10 && Math.abs(calories - atwater) / atwater > 0.18) {
      calories = Math.round(atwater);
    }

    let itemSatFat = nonNeg1(item.saturated_fat_g);
    if (fats > 0 && itemSatFat > fats) itemSatFat = fats;
    const itemFiber = nonNeg1(item.fiber_g);
    let itemSugar = nonNeg1(item.sugar_g);
    if (carbs > 0 && itemSugar > carbs) itemSugar = carbs;
    const itemSodium = nonNeg1(item.sodium_mg);

    const itemConf = clampInt(
      item.confidence_pct,
      35,
      100,
      scanMode === "label" ? 95 : scanMode === "water" ? 92 : (verifiedRefMatches > 0 ? 88 : 76),
    );
    const defaultReason = scanMode === "label"
      ? "مقروء من بطاقة القيم الغذائية"
      : scanMode === "water"
      ? "مقدّر من حجم العبوة ومستوى الامتلاء"
      : itemConf >= 85
      ? "واضح بصرياً ومطابق للقيم المرجعية"
      : itemConf >= 65
      ? "تقدير بصري — راجع الكمية أو الوعاء"
      : "مكوّن مختلط أو عمق الطبق غير واضح";
    const itemReason = String(item.confidence_reason_ar ?? "").trim() || defaultReason;

    let itemWMin = nonNeg1(item.weight_min_grams);
    let itemWMax = nonNeg1(item.weight_max_grams);
    if (scanMode === "label" || scanMode === "water") {
      itemWMin = grams;
      itemWMax = grams;
    } else if (grams > 0) {
      const down = itemConf >= 85 ? 0.90 : itemConf >= 65 ? 0.85 : 0.78;
      const up = itemConf >= 85 ? 1.12 : itemConf >= 65 ? 1.20 : 1.28;
      if (itemWMin <= 0 || itemWMin >= grams) itemWMin = nonNeg1(grams * down);
      if (itemWMax <= grams) itemWMax = nonNeg1(grams * up);
    }

    return {
      name_ar: nameAr,
      name_en: nameEn,
      estimated_grams: grams,
      weight_min_grams: itemWMin,
      weight_max_grams: itemWMax,
      calories,
      protein_g: protein,
      carbs_g: carbs,
      fats_g: fats,
      saturated_fat_g: itemSatFat,
      fiber_g: itemFiber,
      sugar_g: itemSugar,
      sodium_mg: itemSodium,
      confidence_pct: itemConf,
      confidence_reason_ar: itemReason,
    };
  });

  let weightGrams = nonNeg1(parsed.estimated_weight_grams);
  let proteinG = nonNeg1(parsed.protein_g);
  let carbsG = nonNeg1(parsed.carbs_g);
  let fatsG = nonNeg1(parsed.fats_g);
  let totalCalories = nonNeg1(parsed.total_calories);
  let fiberG = nonNeg1(parsed.fiber_g);
  let sugarG = nonNeg1(parsed.sugar_g);
  let saturatedFatG = nonNeg1(parsed.saturated_fat_g);
  let sodiumMg = nonNeg1(parsed.sodium_mg);
  let caloriesMin = totalCalories;
  let caloriesMax = totalCalories;
  let itemSumWMin = 0;
  let itemSumWMax = 0;

  if (scanMode === "plate" && items.length > 0) {
    const sumWeight = round1(items.reduce((s, i) => s + i.estimated_grams, 0));
    if (sumWeight > 0) weightGrams = sumWeight;
    itemSumWMin = round1(items.reduce((s, i) => s + i.weight_min_grams, 0));
    itemSumWMax = round1(items.reduce((s, i) => s + i.weight_max_grams, 0));
    proteinG = round1(items.reduce((s, i) => s + i.protein_g, 0));
    carbsG = round1(items.reduce((s, i) => s + i.carbs_g, 0));
    fatsG = round1(items.reduce((s, i) => s + i.fats_g, 0));
    totalCalories = Math.round(items.reduce((s, i) => s + i.calories, 0));
    caloriesMin = Math.round(items.reduce((s, i) => s + (i.estimated_grams > 0 ? i.calories * (i.weight_min_grams / i.estimated_grams) : i.calories), 0));
    caloriesMax = Math.round(items.reduce((s, i) => s + (i.estimated_grams > 0 ? i.calories * (i.weight_max_grams / i.estimated_grams) : i.calories), 0));
    const sumFib = round1(items.reduce((s, i) => s + i.fiber_g, 0));
    const sumSat = round1(items.reduce((s, i) => s + i.saturated_fat_g, 0));
    const sumSug = round1(items.reduce((s, i) => s + i.sugar_g, 0));
    const sumSod = Math.round(items.reduce((s, i) => s + i.sodium_mg, 0));
    if (sumFib > 0 || fiberG === 0) fiberG = sumFib;
    if (sumSat > 0 || saturatedFatG === 0) saturatedFatG = sumSat;
    if (sumSug > 0 || sugarG === 0) sugarG = sumSug;
    if (sumSod > 0 || sodiumMg === 0) sodiumMg = sumSod;
  }

  let waterMl = nonNeg1(parsed.water_ml);
  const rawDrinkType = String(parsed.drink_type ?? "").trim().toLowerCase();
  const allowedDrinks = ["pure_water", "coffee_tea", "protein_shake", "juice_soda", "electrolyte", "milk"];
  const drinkType = allowedDrinks.includes(rawDrinkType)
    ? rawDrinkType
    : scanMode === "water" ? "pure_water" : null;

  let hydrationFactor = Number(parsed.hydration_factor ?? (drinkType ? defaultHydrationFactor(drinkType) : 1.0));
  if (!Number.isFinite(hydrationFactor) || hydrationFactor <= 0 || hydrationFactor > 1.0) {
    hydrationFactor = drinkType ? defaultHydrationFactor(drinkType) : 1.0;
  }
  hydrationFactor = Math.round(hydrationFactor * 100) / 100;

  if (scanMode === "water") {
    if (waterMl <= 0 && weightGrams > 0) waterMl = weightGrams;
    waterMl = Math.min(5000, Math.max(25, Math.round(waterMl)));
    if (weightGrams <= 0) weightGrams = waterMl;
    if (drinkType === "pure_water") {
      totalCalories = 0; proteinG = 0; carbsG = 0; fatsG = 0;
    }
  } else if (waterMl > 5000) {
    waterMl = 5000;
  }

  const totalAtwater = 4 * proteinG + 4 * carbsG + 9 * fatsG;
  if (totalAtwater > 15 && Math.abs(totalCalories - totalAtwater) / totalAtwater > 0.18) {
    totalCalories = Math.round(totalAtwater);
  }

  if (drinkType === "pure_water") sugarG = 0;
  if (carbsG > 0 && sugarG > carbsG) sugarG = carbsG;
  if (fatsG > 0 && saturatedFatG > fatsG) saturatedFatG = fatsG;
  const allergyWarnings = sanitizeStringList(parsed.allergy_warnings);

  let healthScore = clampInt(parsed.health_score, 1, 10, drinkType === "pure_water" ? 10 : 7);
  let confidenceScore = clampInt(parsed.confidence_score, 1, 100, scanMode === "label" ? 95 : scanMode === "water" ? 92 : 86);
  if (verifiedRefMatches > 0 && scanMode === "plate") {
    confidenceScore = Math.min(98, Math.max(confidenceScore, learnedMatches > 0 ? 92 : 89));
  }

  let healthVerdict = pickEnum(
    parsed.health_verdict,
    ["ideal", "moderate", "caution", "avoid"],
    healthScore >= 8 ? "ideal" : healthScore >= 6 ? "moderate" : healthScore >= 4 ? "caution" : "avoid",
  );
  if (allergyWarnings.length > 0) {
    healthVerdict = "avoid";
    healthScore = Math.min(healthScore, 2);
  }

  const rawAdjustments = Array.isArray(parsed.quick_adjustments) ? (parsed.quick_adjustments as RawAdjustment[]) : [];
  const quickAdjustments = rawAdjustments
    .slice(0, 4)
    .map((adj, idx) => ({
      id: String(adj.id ?? `adj_${idx + 1}`).trim() || `adj_${idx + 1}`,
      label_ar: String(adj.label_ar ?? "").trim(),
      delta_weight_g: round1(adj.delta_weight_g),
      delta_calories: round1(adj.delta_calories),
      delta_protein_g: round1(adj.delta_protein_g),
      delta_carbs_g: round1(adj.delta_carbs_g),
      delta_fats_g: round1(adj.delta_fats_g),
    }))
    .filter((adj) => adj.label_ar.length > 0);

  let weightMinGrams = itemSumWMin > 0 ? itemSumWMin : nonNeg1(parsed.weight_min_grams);
  let weightMaxGrams = itemSumWMax > 0 ? itemSumWMax : nonNeg1(parsed.weight_max_grams);
  if (scanMode === "label" || scanMode === "water") {
    weightMinGrams = weightGrams;
    weightMaxGrams = weightGrams;
    caloriesMin = totalCalories;
    caloriesMax = totalCalories;
  } else if (weightGrams > 0) {
    if (weightMinGrams <= 0 || weightMinGrams >= weightGrams) {
      weightMinGrams = weightGrams < 25 ? Math.max(1, Math.round(weightGrams - 2)) : Math.max(5, Math.round((weightGrams * 0.90) / 5) * 5);
    }
    if (weightMaxGrams <= weightGrams) {
      weightMaxGrams = weightGrams < 25 ? Math.round(weightGrams + 2) : Math.max(weightMinGrams + 5, Math.round((weightGrams * 1.15) / 5) * 5);
    }
    if (caloriesMin <= 0 || caloriesMin > totalCalories) {
      caloriesMin = Math.round(totalCalories * (weightMinGrams / weightGrams));
    }
    if (caloriesMax < totalCalories) {
      caloriesMax = Math.round(totalCalories * (weightMaxGrams / weightGrams));
    }
  }

  return {
    is_food: true,
    scan_mode: scanMode,
    source_type: `ai_${scanMode}`,
    meal_name_ar: String(parsed.meal_name_ar ?? (isEn ? (scanMode === "water" ? "Water / Drink" : "Meal") : (scanMode === "water" ? "مياه / مشروب" : "وجبة غذائية"))).trim() || (isEn ? "Meal" : "وجبة غذائية"),
    meal_name_en: String(parsed.meal_name_en ?? "Meal").trim() || "Meal",
    cooking_method_ar: String(parsed.cooking_method_ar ?? "").trim(),
    estimated_weight_grams: weightGrams,
    weight_min_grams: weightMinGrams,
    weight_max_grams: weightMaxGrams,
    water_ml: waterMl,
    hydration_factor: hydrationFactor,
    drink_type: drinkType,
    container_label_ar: String(parsed.container_label_ar ?? "").trim(),
    fill_level_pct: clampInt(parsed.fill_level_pct, 0, 100, scanMode === "water" ? 100 : 0),
    total_calories: totalCalories,
    calories_min: caloriesMin,
    calories_max: caloriesMax,
    protein_g: proteinG,
    carbs_g: carbsG,
    fats_g: fatsG,
    saturated_fat_g: saturatedFatG,
    fiber_g: fiberG,
    sugar_g: sugarG,
    sodium_mg: sodiumMg,
    health_score: healthScore,
    confidence_score: confidenceScore,
    glycemic_load: pickEnum(parsed.glycemic_load, ["low", "medium", "high"], "medium"),
    processing_level: pickEnum(parsed.processing_level, ["whole", "minimally_processed", "ultra_processed"], "minimally_processed"),
    health_verdict: healthVerdict,
    verdict_title_ar: String(parsed.verdict_title_ar ?? "").trim(),
    verdict_summary_ar: String(parsed.verdict_summary_ar ?? "").trim(),
    pros_ar: sanitizeStringList(parsed.pros_ar),
    cons_ar: sanitizeStringList(parsed.cons_ar),
    how_to_improve_ar: String(parsed.how_to_improve_ar ?? "").trim(),
    allergy_warnings: allergyWarnings,
    plan_alignment_note_ar: String(parsed.plan_alignment_note_ar ?? "").trim(),
    swap_suggestion_ar: String(parsed.swap_suggestion_ar ?? "").trim(),
    coach_tip_ar: String(parsed.coach_tip_ar ?? "").trim(),
    learned_calibration_applied: learnedMatches > 0,
    quick_adjustments: quickAdjustments,
    items,
  };
}
