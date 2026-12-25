// Fast multi-provider JSON text dispatcher reusing the 15-key fleet (Gemini -> Groq -> OpenRouter).

import { discoverKeys, isCooled, markCooldown, rotatedKeys, type ProviderId } from "./key_pool.ts";

export interface TextResult {
  ok: true;
  data: Record<string, unknown>;
  provider: ProviderId;
  model: string;
}

export interface TextFailure {
  ok: false;
  attempts: string[];
}

const FAST_TIMEOUT_MS = 9_500;
const TOTAL_BUDGET_MS = 24_000;

export function hasAnyTextProvider(): boolean {
  return (
    discoverKeys("gemini").length > 0 ||
    discoverKeys("groq").length > 0 ||
    discoverKeys("openrouter").length > 0
  );
}

function extractJson(raw: string): Record<string, unknown> | null {
  const cleaned = raw.replace(/<think>[\s\S]*?<\/think>/gi, "").replace(/```(?:json)?/gi, "").trim();
  const start = cleaned.indexOf("{");
  const end = cleaned.lastIndexOf("}");
  if (start < 0 || end <= start) return null;
  try {
    const parsed = JSON.parse(cleaned.slice(start, end + 1));
    return parsed && typeof parsed === "object" && !Array.isArray(parsed)
      ? parsed as Record<string, unknown>
      : null;
  } catch {
    return null;
  }
}

async function fetchTimed(url: string, init: RequestInit, deadline: number): Promise<Response> {
  const ms = Math.max(1500, Math.min(FAST_TIMEOUT_MS, deadline - Date.now()));
  const controller = new AbortController();
  const id = setTimeout(() => controller.abort(), ms);
  try {
    return await fetch(url, { ...init, signal: controller.signal });
  } finally {
    clearTimeout(id);
  }
}

async function callGeminiText(
  key: string,
  model: string,
  prompt: string,
  deadline: number,
  temperature: number,
): Promise<{ ok: true; text: string } | { ok: false; status: number }> {
  const url = `https://generativelanguage.googleapis.com/v1beta/models/${encodeURIComponent(model)}:generateContent`;
  try {
    const resp = await fetchTimed(
      url,
      {
        method: "POST",
        headers: { "Content-Type": "application/json", "x-goog-api-key": key },
        body: JSON.stringify({
          contents: [{ parts: [{ text: prompt }] }],
          generationConfig: { temperature, responseMimeType: "application/json" },
        }),
      },
      deadline,
    );
    if (!resp.ok) return { ok: false, status: resp.status };
    const json = await resp.json();
    const parts = json?.candidates?.[0]?.content?.parts ?? [];
    let text = "";
    for (const p of parts) {
      if (p?.thought === true) continue;
      if (typeof p?.text === "string" && p.text.trim()) text = p.text;
    }
    return text ? { ok: true, text } : { ok: false, status: 502 };
  } catch {
    return { ok: false, status: 408 };
  }
}

async function callCompatText(
  endpoint: string,
  key: string,
  model: string,
  prompt: string,
  deadline: number,
  temperature: number,
  extraHeaders: Record<string, string>,
  jsonMode: boolean,
): Promise<{ ok: true; text: string } | { ok: false; status: number }> {
  const send = (withJson: boolean) =>
    fetchTimed(
      endpoint,
      {
        method: "POST",
        headers: { "Content-Type": "application/json", Authorization: `Bearer ${key}`, ...extraHeaders },
        body: JSON.stringify({
          model,
          temperature,
          max_tokens: 700,
          messages: [{ role: "user", content: `${prompt}\n\nReturn ONLY a single valid JSON object.` }],
          ...(withJson ? { response_format: { type: "json_object" } } : {}),
        }),
      },
      deadline,
    );
  try {
    let resp = await send(jsonMode);
    if (resp.status === 400 && jsonMode) {
      await resp.body?.cancel().catch(() => {});
      resp = await send(false);
    }
    if (!resp.ok) return { ok: false, status: resp.status };
    const json = await resp.json();
    const text = json?.choices?.[0]?.message?.content;
    return typeof text === "string" && text.trim() ? { ok: true, text } : { ok: false, status: 502 };
  } catch {
    return { ok: false, status: 408 };
  }
}

async function runTier(
  tier: ProviderId,
  models: string[],
  caller: (key: string, model: string, prompt: string, deadline: number, temperature: number) => Promise<{ ok: true; text: string } | { ok: false; status: number }>,
  prompt: string,
  temperature: number,
  deadline: number,
  attempts: string[],
): Promise<TextResult | null> {
  const keys = discoverKeys(tier);
  if (keys.length === 0) return null;
  const ordered = rotatedKeys(tier, keys);
  let used = 0;

  for (const model of models) {
    let slowErrs = 0;
    let rateLimits = 0;
    for (const key of ordered) {
      if (deadline - Date.now() < 1500 || used >= 8) return null;
      if (isCooled(tier, key.name, model)) continue;
      used++;

      const res = await caller(key.value, model, prompt, deadline, temperature);
      if (res.ok) {
        const data = extractJson(res.text);
        if (data) return { ok: true, data, provider: tier, model };
        attempts.push(`${tier}:${model}:${key.name}:bad_json`);
        continue;
      }
      attempts.push(`${tier}:${model}:${key.name}:${res.status}`);
      if (res.status === 401 || res.status === 403) markCooldown(tier, key.name, "*", 30 * 60_000);
      else if (res.status === 404) {
        markCooldown(tier, "*", model, 60 * 60_000);
        break;
      } else if (res.status === 429) {
        markCooldown(tier, key.name, model, 60_000);
        rateLimits++;
        if (tier === "openrouter" && rateLimits >= 2) break;
      } else if (res.status === 408) {
        markCooldown(tier, "*", model, 45_000);
        break;
      } else {
        slowErrs++;
        if (slowErrs >= 2) {
          markCooldown(tier, "*", model, 45_000);
          break;
        }
      }
    }
  }
  return null;
}

export async function dispatchTextJson(
  prompt: string,
  temperature = 0.55,
): Promise<TextResult | TextFailure> {
  const attempts: string[] = [];
  const deadline = Date.now() + TOTAL_BUDGET_MS;

  const gemini = await runTier(
    "gemini",
    ["gemini-3.5-flash-lite", "gemini-3.8-flash", "gemini-3.1-flash-lite", "gemini-flash-latest"],
    callGeminiText,
    prompt,
    temperature,
    deadline,
    attempts,
  );
  if (gemini) return gemini;

  const groq = await runTier(
    "groq",
    ["qwen/qwen3.8-27b", "openai/gpt-oss-20b"],
    (k, m, p, d, t) => callCompatText("https://api.groq.com/openai/v1/chat/completions", k, m, p, d, t, {}, true),
    prompt,
    temperature,
    deadline,
    attempts,
  );
  if (groq) return groq;

  const orRes = await runTier(
    "openrouter",
    ["google/gemma-4-31b-it:free", "nvidia/nemotron-3.5-super-vl:free", "openrouter/free"],
    (k, m, p, d, t) =>
      callCompatText(
        "https://openrouter.ai/api/v1/chat/completions",
        k,
        m,
        p,
        d,
        t,
        { "HTTP-Referer": "https://team-ar.app", "X-Title": "Team-AR Coach Copilot" },
        false,
      ),
    prompt,
    temperature,
    deadline,
    attempts,
  );
  if (orRes) return orRes;

  return { ok: false, attempts };
}
