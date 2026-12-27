// Tiered vision dispatcher: Gemini key pool -> Groq vision pool -> OpenRouter free vision -> optional engine gateway.
// Per-model slow-error isolation ensures one stalled model never aborts healthy models in the same provider.

import { discoverKeys, isCooled, markCooldown, rotatedKeys, type ProviderId } from "./key_pool.ts";
import { type ModelAccuracyStat, rankModelsByEmpiricalAccuracy } from "./learned_priors.ts";
import {
  callEngineGateway,
  callGemini,
  callGroq,
  callOpenRouter,
  extractJsonObject,
  type CallResult,
  type VisionRequest,
} from "./vision_providers.ts";

export type TierId = ProviderId | "engine";

export interface VisionOutcome {
  ok: true;
  data: Record<string, unknown>;
  tier: TierId;
  model: string;
  keyName: string;
  attempts: string[];
}

export interface VisionFailure {
  ok: false;
  attempts: string[];
}

const TOTAL_BUDGET_MS = 40_000;
const MIN_REMAINING_BUDGET_MS = 1_500;
const MAX_ATTEMPTS_PER_TIER = 12;
const GROQ_MAX_B64 = 3_800_000;

function csv(name: string, fallback: string[]): string[] {
  const raw = (Deno.env.get(name) ?? "").trim();
  const list = raw.split(",").map((s) => s.trim()).filter((s) => s.length > 0);
  return list.length > 0 ? list : fallback;
}

export function geminiModelChain(modelScores?: Map<string, ModelAccuracyStat>): string[] {
  const configured = (Deno.env.get("GEMINI_MODEL") ?? "").trim();
  const base = [
    configured,
    "gemini-3.5-flash-lite",
    "gemini-3.8-flash",
    "gemini-3.1-flash-lite",
    "gemini-flash-latest",
    "gemini-4-hydrogen",
  ].filter((m, i, a) => m.length > 0 && a.indexOf(m) === i);
  return modelScores ? rankModelsByEmpiricalAccuracy(base, modelScores, configured) : base;
}

export function hasAnyConfiguredVisionProvider(): boolean {
  const engineUrl = (Deno.env.get("AI_ENGINE_VISION_URL") ?? "").trim();
  return (
    discoverKeys("gemini").length > 0 ||
    discoverKeys("groq").length > 0 ||
    discoverKeys("openrouter").length > 0 ||
    engineUrl.length > 0
  );
}

function cooldownFor(status: number, detail: string): { ms: number; wholeKey: boolean; wholeModel: boolean } {
  if (status === 401 || status === 403) return { ms: 30 * 60_000, wholeKey: true, wholeModel: false };
  if (status === 404) return { ms: 60 * 60_000, wholeKey: false, wholeModel: true };
  if (status === 400 && /image|vision|multimodal|media/i.test(detail)) {
    return { ms: 60 * 60_000, wholeKey: false, wholeModel: true };
  }
  if (status === 429) return { ms: 60_000, wholeKey: false, wholeModel: false };
  return { ms: 25_000, wholeKey: false, wholeModel: false };
}

function isUsableVisionJson(data: Record<string, unknown> | null): data is Record<string, unknown> {
  if (!data) return false;
  if (typeof data.is_food === "boolean") return true;
  if (data.is_food === "true") {
    data.is_food = true;
    return true;
  }
  if (data.is_food === "false") {
    data.is_food = false;
    return true;
  }
  return typeof data.meal_name_ar === "string" || Array.isArray(data.items) || typeof data.water_ml === "number";
}

type Caller = (key: string, model: string, req: VisionRequest, deadlineMs?: number) => Promise<CallResult>;

async function runPoolTier(
  tier: ProviderId,
  models: string[],
  caller: Caller,
  req: VisionRequest,
  attempts: string[],
  deadline: number,
): Promise<VisionOutcome | null> {
  const keys = discoverKeys(tier);
  if (keys.length === 0) return null;
  const orderedKeys = rotatedKeys(tier, keys);
  let used = 0;

  for (const model of models) {
    let modelSlowErrors = 0;
    let modelRateLimits = 0;

    for (const key of orderedKeys) {
      if (deadline - Date.now() < MIN_REMAINING_BUDGET_MS || used >= MAX_ATTEMPTS_PER_TIER) return null;
      if (isCooled(tier, key.name, model)) continue;
      used++;

      const res = await caller(key.value, model, req, deadline);
      if (res.ok) {
        const data = extractJsonObject(res.text);
        if (isUsableVisionJson(data)) {
          return { ok: true, data, tier, model, keyName: key.name, attempts };
        }
        attempts.push(`${tier}:${model}:${key.name}:bad_json`);
        markCooldown(tier, key.name, model, 15_000);
        continue;
      }

      attempts.push(`${tier}:${model}:${key.name}:${res.status}`);
      const cd = cooldownFor(res.status, res.detail);
      if (cd.wholeKey) markCooldown(tier, key.name, "*", cd.ms);
      else if (cd.wholeModel) markCooldown(tier, "*", model, cd.ms);
      else markCooldown(tier, key.name, model, cd.ms);

      // Move directly to next model if this model is 404 or unsupported for images.
      if (cd.wholeModel) break;

      // One timeout on a heavy model switches immediately to the next faster model in this provider.
      if (res.status === 408) {
        markCooldown(tier, "*", model, 45_000);
        break;
      }
      if (res.status === 0 || res.status >= 500) {
        modelSlowErrors++;
        if (modelSlowErrors >= 2) {
          markCooldown(tier, "*", model, 45_000);
          break;
        }
      }
      if (tier === "openrouter" && res.status === 429) {
        modelRateLimits++;
        if (modelRateLimits >= 2) break;
      }
    }
  }
  return null;
}

export async function dispatchVision(
  req: VisionRequest,
  modelScores?: Map<string, ModelAccuracyStat>,
): Promise<VisionOutcome | VisionFailure> {
  const attempts: string[] = [];
  const deadline = Date.now() + TOTAL_BUDGET_MS;

  const gemini = await runPoolTier("gemini", geminiModelChain(modelScores), callGemini, req, attempts, deadline);
  if (gemini) return gemini;

  if (req.imageBase64.length <= GROQ_MAX_B64) {
    const groqModels = csv("GROQ_VISION_MODELS", ["qwen/qwen3.8-27b"]);
    const groq = await runPoolTier("groq", groqModels, callGroq, req, attempts, deadline);
    if (groq) return groq;
  }

  const orModels = csv("OPENROUTER_VISION_MODELS", [
    "google/gemma-4-31b-it:free",
    "nvidia/nemotron-3.5-super-vl:free",
    "openrouter/free",
  ]);
  const openrouter = await runPoolTier("openrouter", orModels, callOpenRouter, req, attempts, deadline);
  if (openrouter) return openrouter;

  const engineUrl = (Deno.env.get("AI_ENGINE_VISION_URL") ?? "").trim();
  if (engineUrl.length > 0 && deadline - Date.now() >= MIN_REMAINING_BUDGET_MS) {
    const token = (Deno.env.get("AI_ENGINE_VISION_TOKEN") ?? "").trim();
    const res = await callEngineGateway(engineUrl, token, req, deadline);
    if (res.ok) {
      const data = extractJsonObject(res.text);
      if (isUsableVisionJson(data)) {
        return { ok: true, data, tier: "engine", model: "ai-execution-engine", keyName: "engine", attempts };
      }
      attempts.push("engine:bad_json");
    } else {
      attempts.push(`engine:${res.status}`);
    }
  }

  return { ok: false, attempts };
}
