// In-memory cached loader for self-learned food priors & empirical model accuracy scores.
// Zero blocking penalty in steady state (5-min TTL) and graceful fallback before SQL migration runs.

export interface LearnedFoodPrior {
  food_key: string;
  display_name_ar: string;
  display_name_en: string;
  scan_mode: string;
  kcal_per_100g: number;
  protein_per_100g: number;
  carbs_per_100g: number;
  fats_per_100g: number;
  portion_scale_factor: number;
  typical_grams: number;
  distinct_contributors: number;
  is_coach_verified: boolean;
}

export interface ModelAccuracyStat {
  model_used: string;
  confirmed_accurate_count: number;
  corrected_count: number;
  avg_abs_weight_error_pct: number;
  accuracy_score: number;
}

export interface LearnedSnapshot {
  priors: LearnedFoodPrior[];
  modelScores: Map<string, ModelAccuracyStat>;
}

const PRIORS_TTL_MS = 5 * 60_000;
const EMPTY_FALLBACK_TTL_MS = 60_000;
const FETCH_TIMEOUT_MS = 3_000;

let cachedSnapshot: LearnedSnapshot | null = null;
let cacheExpiresAt = 0;

function restConfig(): { url: string; key: string } | null {
  const url = (Deno.env.get("SUPABASE_URL") ?? "").trim().replace(/\/$/, "");
  const key = (Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? Deno.env.get("SUPABASE_ANON_KEY") ?? "").trim();
  return url && key ? { url, key } : null;
}

async function fastGetJson(url: string, key: string): Promise<unknown> {
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), FETCH_TIMEOUT_MS);
  try {
    const resp = await fetch(url, {
      headers: { apikey: key, Authorization: `Bearer ${key}`, "Content-Type": "application/json" },
      signal: controller.signal,
    });
    if (!resp.ok) return null;
    return await resp.json();
  } catch {
    return null;
  } finally {
    clearTimeout(timer);
  }
}

export function invalidateLearnedSnapshot(): void {
  cacheExpiresAt = 0;
}

export async function getLearnedSnapshot(): Promise<LearnedSnapshot> {
  if (cachedSnapshot && Date.now() < cacheExpiresAt) return cachedSnapshot;
  const cfg = restConfig();
  if (!cfg) return { priors: [], modelScores: new Map() };

  const [rawPriors, rawStats] = await Promise.all([
    fastGetJson(
      `${cfg.url}/rest/v1/food_learned_priors?status=eq.active&order=is_coach_verified.desc,distinct_contributors.desc&limit=120`,
      cfg.key,
    ),
    fastGetJson(
      `${cfg.url}/rest/v1/food_model_accuracy_stats?order=accuracy_score.desc&limit=12`,
      cfg.key,
    ),
  ]);

  const priors: LearnedFoodPrior[] = Array.isArray(rawPriors)
    ? rawPriors.map((r: Record<string, unknown>) => ({
      food_key: String(r.food_key ?? "").trim(),
      display_name_ar: String(r.display_name_ar ?? "").trim(),
      display_name_en: String(r.display_name_en ?? "").trim(),
      scan_mode: String(r.scan_mode ?? "plate").trim(),
      kcal_per_100g: Number(r.kcal_per_100g ?? 0),
      protein_per_100g: Number(r.protein_per_100g ?? 0),
      carbs_per_100g: Number(r.carbs_per_100g ?? 0),
      fats_per_100g: Number(r.fats_per_100g ?? 0),
      portion_scale_factor: Math.min(1.65, Math.max(0.55, Number(r.portion_scale_factor ?? 1.0) || 1.0)),
      typical_grams: Number(r.typical_grams ?? 100),
      distinct_contributors: Number(r.distinct_contributors ?? 1),
      is_coach_verified: r.is_coach_verified === true,
    })).filter((p) => p.food_key.length >= 2 && p.kcal_per_100g >= 0)
    : [];

  const modelScores = new Map<string, ModelAccuracyStat>();
  if (Array.isArray(rawStats)) {
    for (const r of rawStats as Record<string, unknown>[]) {
      const m = String(r.model_used ?? "").trim();
      if (!m) continue;
      modelScores.set(m, {
        model_used: m,
        confirmed_accurate_count: Number(r.confirmed_accurate_count ?? 0),
        corrected_count: Number(r.corrected_count ?? 0),
        avg_abs_weight_error_pct: Number(r.avg_abs_weight_error_pct ?? 0),
        accuracy_score: Number(r.accuracy_score ?? 90),
      });
    }
  }

  cachedSnapshot = { priors, modelScores };
  cacheExpiresAt = Date.now() + (rawPriors === null ? EMPTY_FALLBACK_TTL_MS : PRIORS_TTL_MS);
  return cachedSnapshot;
}

/** Promotes empirically higher-accuracy models once >= 8 real human evaluations exist. */
export function rankModelsByEmpiricalAccuracy(
  chain: string[],
  scores: Map<string, ModelAccuracyStat>,
  pinnedFirst = "",
): string[] {
  if (scores.size === 0 || chain.length <= 1) return chain;
  return [...chain].sort((a, b) => {
    if (pinnedFirst && a === pinnedFirst) return -1;
    if (pinnedFirst && b === pinnedFirst) return 1;
    const sa = scores.get(a);
    const sb = scores.get(b);
    const samplesA = (sa?.confirmed_accurate_count ?? 0) + (sa?.corrected_count ?? 0);
    const samplesB = (sb?.confirmed_accurate_count ?? 0) + (sb?.corrected_count ?? 0);
    if (samplesA >= 8 && samplesB >= 8 && Math.abs((sa!.accuracy_score) - (sb!.accuracy_score)) >= 3) {
      return sb!.accuracy_score - sa!.accuracy_score;
    }
    return chain.indexOf(a) - chain.indexOf(b);
  });
}

export async function recordLearningFeedbackViaRest(
  payload: Record<string, unknown>,
): Promise<Record<string, unknown>> {
  const url = (Deno.env.get("SUPABASE_URL") ?? "").trim().replace(/\/$/, "");
  const serviceKey = (Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "").trim();
  if (!url || !serviceKey) return { ok: false, reason: "service_role_unconfigured" };
  try {
    const resp = await fetch(`${url}/rest/v1/rpc/record_food_learning_feedback`, {
      method: "POST",
      headers: {
        apikey: serviceKey,
        Authorization: `Bearer ${serviceKey}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify({ p_payload: payload }),
    });
    if (!resp.ok) return { ok: false, status: resp.status };
    const out = await resp.json();
    if (out && typeof out === "object" && (out as Record<string, unknown>).coach_verified === true) {
      invalidateLearnedSnapshot();
    }
    return (out && typeof out === "object") ? out as Record<string, unknown> : { ok: true };
  } catch {
    return { ok: false, reason: "rpc_unreachable" };
  }
}
