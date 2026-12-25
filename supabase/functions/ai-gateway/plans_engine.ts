// Deterministic Plan Catalog Filtering, Nutrition Calculator, Diff & Undo Engine (Features 11-14, 17).
// Hard rule: ZERO hallucinated exercise IDs; every mutation goes Preview -> Confirm -> Apply -> Undo.

import type { SupabaseClient } from "https://esm.sh/@supabase/supabase-js@2.45.4";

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

/** Deterministic BMR/TDEE nutrition draft grounded in local food catalog. */
export async function buildNutritionDraft(
  db: SupabaseClient | null,
  input: { goal: string; weightKg: number; restrictions: string[] },
) {
  const weight = Math.max(40, Math.min(200, Number(input.weightKg) || 75));
  const g = input.goal.toLowerCase();
  const baseCalories = g.includes("تضخيم") || g.includes("bulk")
    ? Math.round(weight * 34)
    : g.includes("تخسيس") || g.includes("cut") || g.includes("loss")
    ? Math.round(weight * 25)
    : Math.round(weight * 29);
  const proteinG = Math.round(weight * 1.9);
  const fatG = Math.round((baseCalories * 0.25) / 9);
  const carbsG = Math.max(60, Math.round((baseCalories - proteinG * 4 - fatG * 9) / 4));

  const restr = input.restrictions.map((r) => r.trim().toLowerCase());
  const wantsVegan = restr.some((r) => r.includes("نبات") || r.includes("vegan"));
  const noDairy = restr.some((r) => r.includes("ألبان") || r.includes("dairy"));

  let foods: Array<Record<string, unknown>> = [];
  if (db) {
    const { data } = await db.from("ai_food_catalog").select("*");
    foods = (data ?? []).filter((f) => {
      const tags = Array.isArray(f.diet_tags) ? f.diet_tags.map(String) : [];
      if (wantsVegan && !tags.includes("vegan")) return false;
      if (noDairy && !tags.includes("dairy_free")) return false;
      return true;
    });
  }

  const pick = (cat: string, fallback: string) => {
    const found = foods.find((f) => f.category === cat);
    return found ? `${found.name_ar} (${found.serving_label})` : fallback;
  };

  return {
    status: "draft",
    goal: input.goal,
    target_calories: baseCalories,
    target_protein_g: proteinG,
    target_carbs_g: carbsG,
    target_fat_g: fatG,
    disclaimer_ar: NUTRITION_DISCLAIMER_AR,
    meals: [
      { title: "وجبة 1 - الفطار", items: [pick("carbs", "شوفان بالماء (60 جم)"), pick("protein", "بيض مسلوق (3 بيضات)")] },
      { title: "وجبة 2 - الغداء", items: [pick("protein", "صدور فراخ مشوية (150 جم)"), pick("carbs", "أرز بسمتي (180 جم)"), pick("veggies", "سلطة خضراء")] },
      { title: "وجبة 3 - سناك", items: [pick("fruit", "موزة متوسطة"), pick("fats", "لوز نيء (20 جم)")] },
      { title: "وجبة 4 - العشاء", items: [pick("protein", "جبن قريش (150 جم)"), pick("veggies", "سلطة خضراء")] },
    ],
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
  if (rev.plan_type === "nutrition" && rev.plan_id) {
    const nextCalories = Number((rev.new_snapshot as Record<string, unknown>)?.target_calories);
    if (nextCalories > 0) {
      await db.from("diet_plans").update({ target_calories: nextCalories }).eq("id", rev.plan_id);
    }
  }
  await db
    .from("ai_plan_revisions")
    .update({ status: "applied", applied_at: new Date().toISOString() })
    .eq("id", revisionId);
  return { ok: true, revision_id: revisionId, status: "applied", snapshot: rev.new_snapshot };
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
  if (rev.plan_type === "nutrition" && rev.plan_id) {
    const prevCalories = Number((rev.previous_snapshot as Record<string, unknown>)?.target_calories);
    if (prevCalories > 0) {
      await db.from("diet_plans").update({ target_calories: prevCalories }).eq("id", rev.plan_id);
    }
  }
  await db
    .from("ai_plan_revisions")
    .update({ status: "undone", undone_at: new Date().toISOString() })
    .eq("id", revisionId);
  return { ok: true, revision_id: revisionId, status: "undone", snapshot: rev.previous_snapshot };
}
