// Supabase REST helpers for SHA-256 image cache and fair per-trainee daily AI quota.

import type { ScanModeApi } from "./nutrition_reference.ts";

export interface QuotaState {
  used: number;
  limit: number;
  remaining: number;
  enforced: boolean;
}

function getSupabaseRestConfig(): { url: string; key: string } | null {
  const url = (Deno.env.get("SUPABASE_URL") ?? "").trim().replace(/\/$/, "");
  const key = (
    Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ??
    Deno.env.get("SUPABASE_ANON_KEY") ??
    ""
  ).trim();
  return url && key ? { url, key } : null;
}

function supabaseHeaders(key: string, prefer?: string): Record<string, string> {
  return {
    apikey: key,
    Authorization: `Bearer ${key}`,
    "Content-Type": "application/json",
    ...(prefer ? { Prefer: prefer } : {}),
  };
}

export async function computeSha256Hex(input: string): Promise<string> {
  const bytes = new TextEncoder().encode(input);
  const digest = await crypto.subtle.digest("SHA-256", bytes);
  return Array.from(new Uint8Array(digest))
    .map((b) => b.toString(16).padStart(2, "0"))
    .join("");
}

function getTodayDateKey(): string {
  // Cairo/Egypt default offset UTC+2 for daily quota resets
  const now = new Date(Date.now() + 2 * 60 * 60 * 1000);
  return now.toISOString().slice(0, 10);
}

export async function readScanCache(
  cacheKey: string,
): Promise<Record<string, unknown> | null> {
  const cfg = getSupabaseRestConfig();
  if (!cfg) return null;
  try {
    const resp = await fetch(
      `${cfg.url}/rest/v1/food_scan_cache?cache_key=eq.${encodeURIComponent(cacheKey)}&select=response_json,model_used,hit_count&limit=1`,
      { headers: supabaseHeaders(cfg.key) },
    );
    if (!resp.ok) return null;
    const rows = await resp.json();
    if (!Array.isArray(rows) || rows.length === 0) return null;
    const row = rows[0] as Record<string, unknown>;
    const cached = row.response_json as Record<string, unknown> | null;
    if (!cached || typeof cached !== "object") return null;

    // Atomic non-blocking hit counter (falls back silently if RPC is not yet pushed).
    fetch(`${cfg.url}/rest/v1/rpc/bump_food_scan_cache_hit`, {
      method: "POST",
      headers: supabaseHeaders(cfg.key),
      body: JSON.stringify({ p_cache_key: cacheKey }),
    }).catch(() => {});

    return {
      ...cached,
      model_used: row.model_used ?? cached.model_used ?? "cache",
      cache_hit: true,
    };
  } catch {
    return null;
  }
}

export async function writeScanCache(
  cacheKey: string,
  scanMode: ScanModeApi,
  locale: string,
  modelUsed: string,
  reconciled: Record<string, unknown>,
): Promise<void> {
  const cfg = getSupabaseRestConfig();
  if (!cfg) return;
  try {
    await fetch(`${cfg.url}/rest/v1/food_scan_cache?on_conflict=cache_key`, {
      method: "POST",
      headers: supabaseHeaders(cfg.key, "resolution=merge-duplicates,return=minimal"),
      body: JSON.stringify({
        cache_key: cacheKey,
        scan_mode: scanMode,
        locale,
        model_used: modelUsed,
        response_json: reconciled,
        hit_count: 1,
        last_hit_at: new Date().toISOString(),
      }),
    });
  } catch {
    // Non-fatal
  }
}

export async function getDailyQuotaState(
  traineeId: string,
  isAdminOrTrainer: boolean,
): Promise<QuotaState> {
  const limit = Math.max(1, Number(Deno.env.get("DAILY_AI_QUOTA") ?? "10") || 10);
  if (!traineeId || isAdminOrTrainer) {
    return { used: 0, limit, remaining: limit, enforced: false };
  }
  const cfg = getSupabaseRestConfig();
  if (!cfg) {
    return { used: 0, limit, remaining: limit, enforced: false };
  }
  try {
    const dateKey = getTodayDateKey();
    const resp = await fetch(
      `${cfg.url}/rest/v1/trainee_ai_scan_usage?trainee_id=eq.${encodeURIComponent(traineeId)}&date_key=eq.${encodeURIComponent(dateKey)}&select=ai_calls_used&limit=1`,
      { headers: supabaseHeaders(cfg.key) },
    );
    if (!resp.ok) return { used: 0, limit, remaining: limit, enforced: false };
    const rows = await resp.json();
    const used = Array.isArray(rows) && rows.length > 0
      ? Number((rows[0] as Record<string, unknown>).ai_calls_used ?? 0)
      : 0;
    return { used, limit, remaining: Math.max(0, limit - used), enforced: true };
  } catch {
    return { used: 0, limit, remaining: limit, enforced: false };
  }
}

export async function incrementDailyQuota(
  traineeId: string,
  currentUsed: number,
  limit: number,
): Promise<QuotaState> {
  const cfg = getSupabaseRestConfig();
  if (!cfg || !traineeId) {
    const nextUsed = currentUsed + 1;
    return { used: nextUsed, limit, remaining: Math.max(0, limit - nextUsed), enforced: false };
  }
  const dateKey = getTodayDateKey();
  try {
    const rpcResp = await fetch(`${cfg.url}/rest/v1/rpc/increment_trainee_ai_scan_usage`, {
      method: "POST",
      headers: supabaseHeaders(cfg.key),
      body: JSON.stringify({ p_trainee_id: traineeId, p_date_key: dateKey }),
    });
    if (rpcResp.ok) {
      const val = Number(await rpcResp.json());
      if (Number.isFinite(val) && val > 0) {
        return { used: val, limit, remaining: Math.max(0, limit - val), enforced: true };
      }
    }
  } catch {
    // Fall back to direct merge-duplicate upsert below if RPC unavailable
  }

  const nextUsed = currentUsed + 1;
  try {
    await fetch(
      `${cfg.url}/rest/v1/trainee_ai_scan_usage?on_conflict=trainee_id,date_key`,
      {
        method: "POST",
        headers: supabaseHeaders(cfg.key, "resolution=merge-duplicates,return=minimal"),
        body: JSON.stringify({
          trainee_id: traineeId,
          date_key: dateKey,
          ai_calls_used: nextUsed,
          last_call_at: new Date().toISOString(),
        }),
      },
    );
  } catch {
    // Non-fatal
  }
  return { used: nextUsed, limit, remaining: Math.max(0, limit - nextUsed), enforced: true };
}
