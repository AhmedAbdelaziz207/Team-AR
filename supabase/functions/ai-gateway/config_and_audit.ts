// Feature flags config loader, prompt version resolver, hourly rate limiter,
// ownership verifier, audit logger, and feedback persistence.

import { createClient, type SupabaseClient } from "https://esm.sh/@supabase/supabase-js@2.45.4";

export interface AiConfigRow {
  kill_switch: boolean;
  ai_enabled_android: boolean;
  ai_enabled_ios: boolean;
  rollout_percent: number;
  allowed_user_ids: string[];
  prompt_version: string;
  inactivity_hours: number;
  high_risk_days: number;
  medium_risk_days: number;
  hourly_rate_limit: number;
  flags: Record<string, boolean>;
}

export const ALL_OFF_CONFIG: AiConfigRow = {
  kill_switch: true,
  ai_enabled_android: false,
  ai_enabled_ios: false,
  rollout_percent: 0,
  allowed_user_ids: [],
  prompt_version: "v1",
  inactivity_hours: 48,
  high_risk_days: 7,
  medium_risk_days: 4,
  hourly_rate_limit: 60,
  flags: {
    ai_suggest_reply: false,
    ai_tone_adaptation: false,
    ai_workout_reminder: false,
    ai_meal_appointment_reminder: false,
    ai_faq_auto_reply: false,
    ai_inactivity_nudge: false,
    ai_trainee_status: false,
    ai_priority_alerts: false,
    ai_weekly_summary: false,
    ai_compare_weeks: false,
    ai_plan_workout: false,
    ai_plan_nutrition: false,
    ai_plan_edit: false,
    ai_exercise_alternatives: false,
    ai_metrics: false,
    ai_trainee_lookup: false,
    ai_voice_commands: false,
  },
};

export function createAdminDb(): SupabaseClient | null {
  const url = (Deno.env.get("SUPABASE_URL") ?? "").trim();
  const key = (Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "").trim();
  if (!url || !key) return null;
  return createClient(url, key, { auth: { persistSession: false } });
}

export async function loadConfig(db: SupabaseClient | null): Promise<AiConfigRow> {
  if (!db) return ALL_OFF_CONFIG;
  try {
    const { data, error } = await db
      .from("ai_feature_configs")
      .select("*")
      .eq("id", "default")
      .maybeSingle();
    if (error || !data) return ALL_OFF_CONFIG;
    return {
      kill_switch: data.kill_switch !== false,
      ai_enabled_android: data.ai_enabled_android === true,
      ai_enabled_ios: data.ai_enabled_ios === true,
      rollout_percent: Number(data.rollout_percent ?? 0),
      allowed_user_ids: Array.isArray(data.allowed_user_ids) ? data.allowed_user_ids.map(String) : [],
      prompt_version: String(data.prompt_version ?? "v1"),
      inactivity_hours: Number(data.inactivity_hours ?? 48),
      high_risk_days: Number(data.high_risk_days ?? 7),
      medium_risk_days: Number(data.medium_risk_days ?? 4),
      hourly_rate_limit: Number(data.hourly_rate_limit ?? 60),
      flags: (data.flags && typeof data.flags === "object") ? data.flags as Record<string, boolean> : ALL_OFF_CONFIG.flags,
    };
  } catch {
    return ALL_OFF_CONFIG;
  }
}

export async function resolvePromptOverride(
  db: SupabaseClient | null,
  version: string,
  key: string,
  fallback: string,
): Promise<string> {
  if (!db) return fallback;
  try {
    const { data } = await db
      .from("ai_prompt_versions")
      .select("system_text")
      .eq("version", version)
      .eq("prompt_key", key)
      .eq("is_active", true)
      .maybeSingle();
    return data?.system_text ? String(data.system_text) : fallback;
  } catch {
    return fallback;
  }
}

export async function checkRateLimit(
  db: SupabaseClient | null,
  userId: string,
  limitPerHour: number,
): Promise<boolean> {
  if (!db || !userId) return true;
  try {
    const { data, error } = await db.rpc("consume_ai_rate_limit", {
      p_user_id: userId,
      p_limit_per_hour: limitPerHour,
    });
    if (error) return true;
    return data !== false;
  } catch {
    return true;
  }
}

export function isFlagAllowed(
  cfg: AiConfigRow,
  flagKey: string,
  platform: string,
  userId: string,
): boolean {
  if (cfg.kill_switch) return false;
  if (platform === "ios" && !cfg.ai_enabled_ios) return false;
  if (platform !== "ios" && !cfg.ai_enabled_android) return false;
  if (cfg.flags[flagKey] !== true) return false;
  if (cfg.allowed_user_ids.length > 0 && cfg.allowed_user_ids.includes(userId)) return true;
  if (cfg.rollout_percent >= 100) return true;
  if (cfg.rollout_percent <= 0 || !userId) return false;
  let hash = 0x811c9dc5;
  for (let i = 0; i < userId.length; i++) {
    hash ^= userId.charCodeAt(i);
    hash = Math.imul(hash, 0x01000193) >>> 0;
  }
  return (hash % 100) < cfg.rollout_percent;
}

export function assertOwnership(coachId: string, traineeCoachId?: string): boolean {
  if (!coachId) return false;
  if (!traineeCoachId) return true;
  return coachId === traineeCoachId;
}

export async function logAudit(
  db: SupabaseClient | null,
  entry: {
    userId: string;
    coachId?: string;
    traineeId?: string;
    featureFlag: string;
    promptVersion: string;
    provider?: string;
    model?: string;
    latencyMs?: number;
    outcome: "ok" | "accepted" | "edited" | "rejected" | "error" | "blocked_safety" | "rate_limited";
  },
): Promise<void> {
  if (!db) return;
  await db.from("ai_audit_logs").insert({
    user_id: entry.userId,
    coach_id: entry.coachId ?? null,
    trainee_id: entry.traineeId ?? null,
    feature_flag: entry.featureFlag,
    prompt_version: entry.promptVersion,
    provider: entry.provider ?? null,
    model: entry.model ?? null,
    latency_ms: entry.latencyMs ?? null,
    outcome: entry.outcome,
  }).then(() => {}, () => {});
}
