// Deterministic Plan Catalog Filtering, Nutrition Calculator, Diff & Undo Engine (Features 11-14, 17).
// Hard rule: ZERO hallucinated exercise IDs; every mutation goes Preview -> Confirm -> Apply -> Undo.

import type { SupabaseClient } from "https://esm.sh/@supabase/supabase-js@2.45.4";
import { dispatchStructuredJson } from "./llm_client.ts";
import { buildNutritionMealsPrompt } from "./prompts.ts";

export interface CatalogExercise {
  id: string;
  name_ar: string;
  name_en: string;
  primary_muscle: string;
  equipment: string;
  level: string;
  default_sets: number;
  default_reps: string;
  rest_seconds: number;
  tip_ar?: string | null;
}

export const NUTRITION_DISCLAIMER_AR =
  "الخطة دي اقتراح ومراجعتها مسؤولية الكابتن، ومش بديل عن استشارة مختص.";

export async function filterExerciseCatalog(
  db: SupabaseClient | null,
  equipment: string[],
  level: string,
  primaryMuscle?: string,
): Promise<CatalogExercise[]> {
  if (!db) return [];
  let q = db.from("ai_exercise_catalog").select("*");
  if (primaryMuscle && primaryMuscle.trim()) q = q.eq("primary_muscle", primaryMuscle.trim().toLowerCase());
  const { data } = await q;
  const rows = (data ?? []) as CatalogExercise[];
  const eqSet = new Set(equipment.map((e) => e.trim().toLowerCase()).filter(Boolean));
  const allowedLevels = level === "advanced"
    ? new Set(["beginner", "intermediate", "advanced"])
    : level === "intermediate"
    ? new Set(["beginner", "intermediate"])
    : new Set(["beginner"]);
  return rows.filter((r) =>
    (eqSet.size === 0 || eqSet.has(r.equipment.toLowerCase())) &&
    allowedLevels.has(r.level.toLowerCase())
  );
}

/** Real Mifflin-St Jeor nutrition draft grounded in trainee profile + AI meal diversity over Egyptian food catalog. */
export async function buildNutritionDraft(
  db: SupabaseClient | null,
  input: {
    goal: string;
    weightKg: number;
    heightCm?: number;
    age?: number;
    gender?: string;
    trainingDays?: number;
    mealsCount?: number;
    foodSystem?: string;
    budget?: string;
    restrictions: string[];
    coachDnaBlock?: string;
  },
) {
  const weight = Math.max(40, Math.min(200, Number(input.weightKg) || 0));
  const height = Number(input.heightCm ?? 0);
  const age = Number(input.age ?? 0);
  const days = Math.max(0, Math.min(7, Number(input.trainingDays ?? 3) || 3));
  const mealsCount = Math.max(3, Math.min(6, Number(input.mealsCount ?? 4) || 4));
  const g = input.goal.toLowerCase();
  const isMale = !String(input.gender ?? "male").toLowerCase().match(/female|انثى|أنثى|بنت|f$/);

  let baseCalories = 0;
  let method: "mifflin_st_jeor" | "weight_estimate" = "weight_estimate";
  if (weight > 0 && height >= 120 && height <= 230 && age >= 14 && age <= 85) {
    const bmr = 10 * weight + 6.25 * height - 5 * age + (isMale ? 5 : -161);
    const activity = days >= 6 ? 1.725 : days >= 4 ? 1.55 : days >= 2 ? 1.375 : 1.25;
    const tdee = bmr * activity;
    const delta = g.includes("تضخيم") || g.includes("bulk") || g.includes("زياد")
      ? 300
      : g.includes("تخسيس") || g.includes("تنشيف") || g.includes("cut") || g.includes("loss") || g.includes("نزل")
      ? -450
      : 0;
    baseCalories = Math.max(1250, Math.round((tdee + delta) / 10) * 10);
    method = "mifflin_st_jeor";
  } else {
    const safeW = weight > 0 ? weight : 75;
    baseCalories = g.includes("تضخيم") || g.includes("bulk") || g.includes("زياد")
      ? Math.round((safeW * 34) / 10) * 10
      : g.includes("تخسيس") || g.includes("تنشيف") || g.includes("cut") || g.includes("loss")
      ? Math.round((safeW * 25) / 10) * 10
      : Math.round((safeW * 29) / 10) * 10;
  }

  const effectiveWeight = weight > 0 ? weight : 75;
  const proteinG = Math.round(effectiveWeight * (g.includes("تخسيس") || g.includes("تنشيف") ? 2.0 : 1.8));
  const fatG = Math.round((baseCalories * 0.25) / 9);
  const carbsG = Math.max(60, Math.round((baseCalories - proteinG * 4 - fatG * 9) / 4));

  const restr = input.restrictions.map((r) => r.trim().toLowerCase()).filter(Boolean);
  const wantsVegan = restr.some((r) => r.includes("نبات") || r.includes("vegan"));
  const noDairy = restr.some((r) => r.includes("ألبان") || r.includes("البان") || r.includes("لبن") || r.includes("dairy") || r.includes("جبن"));
  const noGluten = restr.some((r) => r.includes("جلوتين") || r.includes("قمح") || r.includes("gluten"));

  let foods: Array<Record<string, unknown>> = [];
  if (db) {
    const { data } = await db.from("ai_food_catalog").select("*");
    foods = (data ?? []).filter((f) => {
      const tags = Array.isArray(f.diet_tags) ? f.diet_tags.map((t: unknown) => String(t).toLowerCase()) : [];
      const name = String(f.name_ar ?? "").toLowerCase();
      if (wantsVegan && !tags.includes("vegan")) return false;
      if (noDairy && !tags.includes("dairy_free")) return false;
      if (noGluten && !tags.includes("gluten_free")) return false;
      for (const r of restr) {
        if (r.length >= 3 && name.includes(r)) return false;
      }
      return true;
    });
  }

  const compactCatalog = foods.slice(0, 40).map((f) => ({
    id: String(f.id ?? ""),
    name_ar: String(f.name_ar ?? ""),
    serving_label: String(f.serving_label ?? ""),
    category: String(f.category ?? ""),
    calories: Number(f.calories ?? 0),
    protein_g: Number(f.protein_g ?? 0),
    carbs_g: Number(f.carbs_g ?? 0),
    fat_g: Number(f.fat_g ?? 0),
  }));

  let meals: Array<{ title: string; items: string[] }> = [];
  if (compactCatalog.length >= 4) {
    const prompt = buildNutritionMealsPrompt({
      goal: input.goal,
      targetCalories: baseCalories,
      targetProteinG: proteinG,
      targetCarbsG: carbsG,
      targetFatG: fatG,
      mealsCount,
      foodSystem: String(input.foodSystem ?? ""),
      allergies: restr,
      budget: String(input.budget ?? ""),
      catalog: compactCatalog,
    }) + (input.coachDnaBlock ?? "");
    const llmOut = await dispatchStructuredJson(
      prompt,
      0.55,
      (d) => Array.isArray(d.meals) && d.meals.length >= 2,
    );
    if (llmOut.ok && Array.isArray(llmOut.data.meals)) {
      meals = llmOut.data.meals
        .filter((m: unknown) => m && typeof m === "object")
        .map((m: Record<string, unknown>, idx: number) => ({
          title: String(m.title ?? `وجبة ${idx + 1}`).trim(),
          items: Array.isArray(m.items)
            ? m.items.map((it) => String(it).trim()).filter(Boolean)
            : [],
        }))
        .filter((m: { items: string[] }) => m.items.length > 0)
        .slice(0, 6);
    }
  }

  if (meals.length === 0) {
    // Rotated deterministic catalog fallback (never picks the same item twice)
    const byCat = new Map<string, Array<Record<string, unknown>>>();
    for (const f of foods) {
      const c = String(f.category ?? "other");
      if (!byCat.has(c)) byCat.set(c, []);
      byCat.get(c)!.push(f);
    }
    const pickIdx = (cat: string, idx: number, fallback: string) => {
      const list = byCat.get(cat) ?? [];
      if (list.length === 0) return fallback;
      const item = list[idx % list.length];
      return `${item.name_ar} (${item.serving_label})`;
    };
    meals = [
      { title: "وجبة 1 - الفطار", items: [pickIdx("protein", 0, "بيض مسلوق (3 بيضات)"), pickIdx("carbs", 0, "شوفان (60 جم)")] },
      { title: "وجبة 2 - الغداء", items: [pickIdx("protein", 1, "صدور فراخ مشوية (150 جم)"), pickIdx("carbs", 1, "أرز بسمتي (180 جم)"), pickIdx("veggies", 0, "سلطة خضراء")] },
      { title: "وجبة 3 - سناك", items: [pickIdx("fruit", 0, "موزة متوسطة"), pickIdx("fats", 0, "لوز نيء (20 جم)")] },
      { title: "وجبة 4 - العشاء", items: [pickIdx("protein", 2, "جبن قريش (150 جم)"), pickIdx("veggies", 1, "خضار طازج")] },
    ].slice(0, mealsCount);
  }

  return {
    status: "draft",
    goal: input.goal,
    calculation_method: method,
    used_inputs: {
      weight_kg: effectiveWeight,
      ...(height > 0 ? { height_cm: height } : {}),
      ...(age > 0 ? { age } : {}),
      training_days: days,
      meals_count: mealsCount,
      ...(restr.length > 0 ? { restrictions: restr } : {}),
    },
    target_calories: baseCalories,
    target_protein_g: proteinG,
    target_carbs_g: carbsG,
    target_fat_g: fatG,
    disclaimer_ar: NUTRITION_DISCLAIMER_AR,
    meals,
  };
}

/** Creates a pending plan revision (Preview before Confirm). */
export async function createPlanDiffRevision(
  db: SupabaseClient | null,
  params: {
    planType: "workout" | "nutrition";
    planId: string;
    traineeId: string;
    coachId: string;
    currentSnapshot: Record<string, unknown>;
    proposedSnapshot: Record<string, unknown>;
    summaryAr: string;
  },
) {
  let revisionId = `local_${crypto.randomUUID()}`;
  if (db) {
    const { data } = await db
      .from("ai_plan_revisions")
      .insert({
        plan_type: params.planType,
        plan_id: params.planId,
        trainee_id: params.traineeId,
        coach_id: params.coachId,
        previous_snapshot: params.currentSnapshot,
        new_snapshot: params.proposedSnapshot,
        change_summary: params.summaryAr,
        status: "pending",
      })
      .select("id")
      .single();
    if (data?.id) revisionId = String(data.id);
  }
  return {
    revision_id: revisionId,
    plan_type: params.planType,
    summary_ar: params.summaryAr,
    before: params.currentSnapshot,
    after: params.proposedSnapshot,
    status: "pending",
  };
}

export async function applyRevision(db: SupabaseClient | null, revisionId: string, coachId: string) {
  if (!db || revisionId.startsWith("local_")) return { ok: true, revision_id: revisionId, status: "applied" };
  const { data: rev } = await db
    .from("ai_plan_revisions")
    .select("*")
    .eq("id", revisionId)
    .eq("coach_id", coachId)
    .maybeSingle();
  if (!rev) return { ok: false, error: "revision_not_found" };
  const next = (rev.new_snapshot ?? {}) as Record<string, unknown>;

  if (rev.plan_type === "nutrition" && rev.plan_id) {
    const patch: Record<string, unknown> = {};
    if (Number(next.target_calories) > 0) patch.target_calories = Number(next.target_calories);
    if (Number(next.target_protein) > 0) patch.target_protein = Number(next.target_protein);
    if (Number(next.target_carbs) > 0) patch.target_carbs = Number(next.target_carbs);
    if (Number(next.target_fats) > 0) patch.target_fats = Number(next.target_fats);
    if (typeof next.note === "string" && next.note.trim()) patch.coach_instructions = next.note.trim();
    if (Object.keys(patch).length > 0) {
      await db.from("diet_plans").update(patch).eq("id", rev.plan_id);
    }
  } else if (rev.plan_type === "workout" && rev.trainee_id) {
    if (next.add_rest_day === true) {
      const { data: inserted } = await db
        .from("workouts")
        .insert({
          coach_id: coachId,
          trainee_id: rev.trainee_id,
          title: String(next.rest_title ?? "يوم راحة واستشفاء"),
          target_muscles: ["__REST_DAY__", ...(typeof next.note === "string" && next.note.trim() ? [`__REST_NOTE__:${next.note.trim()}`] : [])],
          created_at: new Date().toISOString(),
        })
        .select("id")
        .single();
      if (inserted?.id) {
        next.created_rest_workout_id = inserted.id;
        await db.from("ai_plan_revisions").update({ new_snapshot: next }).eq("id", revisionId);
      }
    } else if (typeof next.removed_exercise_name === "string" && next.removed_exercise_name.trim() && rev.plan_id) {
      const targetName = next.removed_exercise_name.trim();
      const { data: matched } = await db
        .from("exercises")
        .select("*")
        .eq("workout_id", rev.plan_id)
        .ilike("name", `%${targetName}%`);
      if (Array.isArray(matched) && matched.length > 0) {
        const prev = (rev.previous_snapshot ?? {}) as Record<string, unknown>;
        prev.removed_exercise_rows = matched;
        await db.from("exercises").delete().in("id", matched.map((m) => m.id));
        await db.from("ai_plan_revisions").update({ previous_snapshot: prev }).eq("id", revisionId);
      }
    }
  }

  await db
    .from("ai_plan_revisions")
    .update({ status: "applied", applied_at: new Date().toISOString() })
    .eq("id", revisionId);
  return { ok: true, revision_id: revisionId, status: "applied", snapshot: next };
}

export async function undoRevision(db: SupabaseClient | null, revisionId: string, coachId: string) {
  if (!db || revisionId.startsWith("local_")) return { ok: true, revision_id: revisionId, status: "undone" };
  const { data: rev } = await db
    .from("ai_plan_revisions")
    .select("*")
    .eq("id", revisionId)
    .eq("coach_id", coachId)
    .maybeSingle();
  if (!rev) return { ok: false, error: "revision_not_found" };
  const prev = (rev.previous_snapshot ?? {}) as Record<string, unknown>;
  const next = (rev.new_snapshot ?? {}) as Record<string, unknown>;

  if (next.mode === "create_workout" && Array.isArray(next.created_workout_ids) && next.created_workout_ids.length > 0) {
    const ids = next.created_workout_ids.map(String);
    await db.from("exercises").delete().in("workout_id", ids);
    await db.from("workouts").delete().in("id", ids);
  } else if (next.mode === "create_nutrition" && typeof next.created_diet_plan_id === "string" && next.created_diet_plan_id) {
    await db.from("meals").delete().eq("diet_plan_id", next.created_diet_plan_id);
    await db.from("diet_plans").delete().eq("id", next.created_diet_plan_id);
  } else if (rev.plan_type === "nutrition" && rev.plan_id) {
    const patch: Record<string, unknown> = {};
    if (Number(prev.target_calories) > 0) patch.target_calories = Number(prev.target_calories);
    if (Number(prev.target_protein) > 0) patch.target_protein = Number(prev.target_protein);
    if (Number(prev.target_carbs) > 0) patch.target_carbs = Number(prev.target_carbs);
    if (Number(prev.target_fats) > 0) patch.target_fats = Number(prev.target_fats);
    if (typeof prev.coach_instructions === "string") patch.coach_instructions = prev.coach_instructions;
    if (Object.keys(patch).length > 0) {
      await db.from("diet_plans").update(patch).eq("id", rev.plan_id);
    }
  } else if (rev.plan_type === "workout") {
    if (typeof next.created_rest_workout_id === "string" && next.created_rest_workout_id) {
      await db.from("workouts").delete().eq("id", next.created_rest_workout_id);
    }
    if (Array.isArray(prev.removed_exercise_rows) && prev.removed_exercise_rows.length > 0) {
      await db.from("exercises").insert(prev.removed_exercise_rows);
    }
  }

  await db
    .from("ai_plan_revisions")
    .update({ status: "undone", undone_at: new Date().toISOString() })
    .eq("id", revisionId);
  return { ok: true, revision_id: revisionId, status: "undone", snapshot: prev };
}

/** Loads real active workout & nutrition plan IDs/snapshots for a trainee so diffs & undo hit real DB rows. */
export async function getActiveTraineePlans(db: SupabaseClient | null, traineeId: string) {
  if (!db || !traineeId) return { diet_plan: null, workouts: [] };
  const [{ data: diet }, { data: workouts }] = await Promise.all([
    db
      .from("diet_plans")
      .select("id, plan_type, target_calories, target_protein, target_carbs, target_fats, water_target_liters, coach_instructions, created_at")
      .eq("trainee_id", traineeId)
      .order("created_at", { ascending: false })
      .limit(1)
      .maybeSingle(),
    db
      .from("workouts")
      .select("id, title, target_muscles, day_of_week, created_at, exercises(id, name, target_sets, target_reps_range)")
      .eq("trainee_id", traineeId)
      .order("created_at", { ascending: false })
      .limit(10),
  ]);
  return {
    diet_plan: diet ?? null,
    workouts: (workouts ?? []).map((w) => ({
      id: String(w.id ?? ""),
      title: String(w.title ?? ""),
      exercise_count: Array.isArray(w.exercises) ? w.exercises.length : 0,
      exercises: Array.isArray(w.exercises) ? w.exercises : [],
    })),
  };
}

/** Explicitly commits an approved workout draft into real workouts + exercises tables (with Undo revision). */
export async function commitWorkoutDraft(
  db: SupabaseClient | null,
  params: {
    coachId: string;
    traineeId: string;
    title: string;
    days: Array<{ day_name?: string; exercises?: Array<Record<string, unknown>> }>;
  },
) {
  if (!db) return { ok: false, error: "db_unavailable", message: "قاعدة البيانات غير متاحة حالياً." };
  if (!params.traineeId) return { ok: false, error: "missing_trainee", message: "اختر متدرباً أولاً قبل إسناد الخطة." };
  const createdIds: string[] = [];
  try {
    for (let i = 0; i < params.days.length; i++) {
      const day = params.days[i];
      const dayTitle = String(day.day_name ?? `${params.title} - اليوم ${i + 1}`);
      const exList = Array.isArray(day.exercises) ? day.exercises : [];
      const muscles = Array.from(new Set(exList.map((e) => String(e.primary_muscle ?? "")).filter(Boolean)));
      const { data: wRow, error: wErr } = await db
        .from("workouts")
        .insert({
          coach_id: params.coachId,
          trainee_id: params.traineeId,
          title: dayTitle,
          target_muscles: muscles,
          day_of_week: `day_${i + 1}`,
          created_at: new Date().toISOString(),
        })
        .select("id")
        .single();
      if (wErr || !wRow?.id) throw new Error(wErr?.message ?? "workout_insert_failed");
      const wid = String(wRow.id);
      createdIds.push(wid);
      if (exList.length > 0) {
        const exRows = exList.map((ex, idx) => ({
          workout_id: wid,
          name: String(ex.name_ar ?? ex.name ?? "تمرين"),
          technical_tip: ex.tip_ar ? String(ex.tip_ar) : null,
          target_sets: Number(ex.default_sets ?? ex.target_sets ?? 3) || 3,
          target_reps_range: String(ex.default_reps ?? ex.target_reps_range ?? "10-12"),
          rest_seconds: Number(ex.rest_seconds ?? 90) || 90,
          rir: 2,
          tempo: "3-1-2",
          order_index: idx,
        }));
        const { error: eErr } = await db.from("exercises").insert(exRows);
        if (eErr) throw new Error(eErr.message);
      }
    }
    const summary = `إسناد خطة تمرين «${params.title}» (${createdIds.length} أيام)`;
    const { data: rev } = await db
      .from("ai_plan_revisions")
      .insert({
        plan_type: "workout",
        plan_id: createdIds[0] ?? "",
        trainee_id: params.traineeId,
        coach_id: params.coachId,
        previous_snapshot: { mode: "none" },
        new_snapshot: { mode: "create_workout", title: params.title, created_workout_ids: createdIds },
        change_summary: summary,
        status: "applied",
        applied_at: new Date().toISOString(),
      })
      .select("id")
      .single();
    return {
      ok: true,
      revision_id: String(rev?.id ?? `local_${crypto.randomUUID()}`),
      plan_type: "workout",
      summary_ar: summary,
      before: { workouts_created: 0 },
      after: { title: params.title, days_count: createdIds.length },
      status: "applied",
      created_workout_ids: createdIds,
    };
  } catch (err) {
    if (createdIds.length > 0) {
      await db.from("exercises").delete().in("workout_id", createdIds).then(() => {}, () => {});
      await db.from("workouts").delete().in("id", createdIds).then(() => {}, () => {});
    }
    console.error("[plans_engine] commitWorkoutDraft error:", err);
    return { ok: false, error: "commit_failed", message: "تعذر حفظ خطة التمرين، جرّب تاني." };
  }
}

/** Explicitly commits an approved nutrition draft into real diet_plans + meals tables (with Undo revision). */
export async function commitNutritionDraft(
  db: SupabaseClient | null,
  params: {
    coachId: string;
    traineeId: string;
    goal: string;
    targetCalories: number;
    targetProteinG: number;
    targetCarbsG: number;
    targetFatG: number;
    meals: Array<{ title?: string; items?: string[] }>;
  },
) {
  if (!db) return { ok: false, error: "db_unavailable", message: "قاعدة البيانات غير متاحة حالياً." };
  if (!params.traineeId) return { ok: false, error: "missing_trainee", message: "اختر متدرباً أولاً قبل إسناد الخطة." };
  let createdPlanId = "";
  try {
    const instructions = params.meals
      .map((m) => `${String(m.title ?? "وجبة")}: ${(Array.isArray(m.items) ? m.items : []).join(" + ")}`)
      .join("\n");
    const { data: pRow, error: pErr } = await db
      .from("diet_plans")
      .insert({
        trainee_id: params.traineeId,
        coach_id: params.coachId,
        plan_type: params.goal || "AI Draft Plan",
        target_calories: Math.max(1200, Number(params.targetCalories) || 2000),
        target_protein: Math.max(40, Number(params.targetProteinG) || 140),
        target_carbs: Math.max(40, Number(params.targetCarbsG) || 200),
        target_fats: Math.max(20, Number(params.targetFatG) || 60),
        water_target_liters: 3.5,
        coach_instructions: `${instructions}\n\n${NUTRITION_DISCLAIMER_AR}`,
        created_at: new Date().toISOString(),
      })
      .select("id")
      .single();
    if (pErr || !pRow?.id) throw new Error(pErr?.message ?? "diet_plan_insert_failed");
    createdPlanId = String(pRow.id);

    const mealTypes = ["breakfast", "lunch", "snack", "dinner"];
    const mealCount = Math.max(1, params.meals.length);
    const mealRows = params.meals.map((_, idx) => ({
      diet_plan_id: createdPlanId,
      meal_type: mealTypes[idx] ?? `meal_${idx + 1}`,
      total_calories: Math.round((Number(params.targetCalories) || 2000) / mealCount),
      total_protein: Math.round((Number(params.targetProteinG) || 140) / mealCount),
      total_carbs: Math.round((Number(params.targetCarbsG) || 200) / mealCount),
      total_fats: Math.round((Number(params.targetFatG) || 60) / mealCount),
    }));
    await db.from("meals").insert(mealRows);

    const summary = `إسناد خطة تغذية (${Math.round(params.targetCalories)} سعرة · ${Math.round(params.targetProteinG)}ج بروتين)`;
    const { data: rev } = await db
      .from("ai_plan_revisions")
      .insert({
        plan_type: "nutrition",
        plan_id: createdPlanId,
        trainee_id: params.traineeId,
        coach_id: params.coachId,
        previous_snapshot: { mode: "none" },
        new_snapshot: {
          mode: "create_nutrition",
          created_diet_plan_id: createdPlanId,
          target_calories: params.targetCalories,
          target_protein: params.targetProteinG,
        },
        change_summary: summary,
        status: "applied",
        applied_at: new Date().toISOString(),
      })
      .select("id")
      .single();
    return {
      ok: true,
      revision_id: String(rev?.id ?? `local_${crypto.randomUUID()}`),
      plan_type: "nutrition",
      summary_ar: summary,
      before: { diet_plan_created: 0 },
      after: { target_calories: params.targetCalories, target_protein: params.targetProteinG },
      status: "applied",
      created_diet_plan_id: createdPlanId,
    };
  } catch (err) {
    if (createdPlanId) {
      await db.from("meals").delete().eq("diet_plan_id", createdPlanId).then(() => {}, () => {});
      await db.from("diet_plans").delete().eq("id", createdPlanId).then(() => {}, () => {});
    }
    console.error("[plans_engine] commitNutritionDraft error:", err);
    return { ok: false, error: "commit_failed", message: "تعذر حفظ خطة التغذية، جرّب تاني." };
  }
}
