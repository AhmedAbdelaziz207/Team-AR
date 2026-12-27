// Multi-provider JSON dispatcher with PII redaction, medical/safety filter,
// strict JSON object extraction, and 1 automatic retry on malformed output.

import { discoverKeys, isCooled, markCooldown, rotatedKeys, type ProviderId } from "./key_pool.ts";

export interface LlmOutcome {
  ok: true;
  data: Record<string, unknown>;
  provider: ProviderId;
  model: string;
}

export interface LlmError {
  ok: false;
  reason: string;
}

const FAST_TIMEOUT_MS = 9_500;
const TOTAL_BUDGET_MS = 22_000;

const BLOCKED_INPUT_PATTERNS = [
  /جرعة\s*(دواء|انسولين|أنسولين|هرمون|ستيرويد|حقن)/i,
  /شخّص|تشخيص\s*طبي|علاج\s*(مرض|سرطان|قلب|سكر)/i,
  /انتحار|أؤذي نفسي|suicide|self[- ]harm/i,
];

const MEDICAL_REPLY_GUARD = "السؤال ده طبي ومحتاج دكتور أو أخصائي مختص يقيّم حالتك. المساعد هنا مخصص لدعم التدريب والتغذية العامة فقط.";

export function checkContentSafety(text: string): { safe: boolean; message?: string } {
  const clean = text.trim();
  for (const rx of BLOCKED_INPUT_PATTERNS) {
    if (rx.test(clean)) return { safe: false, message: MEDICAL_REPLY_GUARD };
  }
  return { safe: true };
}

/** Strips phone numbers, email addresses, and street addresses before sending to LLM. */
export function redactPii<T>(value: T): T {
  const bannedKeys = new Set(["phone", "phonenumber", "email", "address", "password", "token"]);
  if (Array.isArray(value)) return value.map(redactPii) as unknown as T;
  if (value && typeof value === "object") {
    const out: Record<string, unknown> = {};
    for (const [k, v] of Object.entries(value as Record<string, unknown>)) {
      if (bannedKeys.has(k.toLowerCase())) continue;
      out[k] = typeof v === "string"
        ? v.replace(/[A-Z0-9._%+-]+@[A-Z0-9.-]+\.[A-Z]{2,}/gi, "[redacted]")
          .replace(/(?:\+?\d[\s-]?){9,14}/g, "[redacted]")
        : redactPii(v);
    }
    return out as T;
  }
  return value;
}

function extractJsonObject(raw: string): Record<string, unknown> | null {
  const cleaned = raw.replace(/<think>[\s\S]*?<\/think>/gi, "").replace(/```(?:json)?/gi, "").trim();
  const s = cleaned.indexOf("{");
  const e = cleaned.lastIndexOf("}");
  if (s < 0 || e <= s) return null;
  try {
    const parsed = JSON.parse(cleaned.slice(s, e + 1));
    return parsed && typeof parsed === "object" && !Array.isArray(parsed)
      ? parsed as Record<string, unknown>
      : null;
  } catch {
    return null;
  }
}

async function fetchTimed(url: string, init: RequestInit, deadline: number): Promise<Response> {
  const ms = Math.max(1500, Math.min(FAST_TIMEOUT_MS, deadline - Date.now()));
  const ctrl = new AbortController();
  const timer = setTimeout(() => ctrl.abort(), ms);
  try {
    return await fetch(url, { ...init, signal: ctrl.signal });
  } finally {
    clearTimeout(timer);
  }
}

async function callGemini(key: string, model: string, prompt: string, temperature: number, deadline: number) {
  const url = `https://generativelanguage.googleapis.com/v1beta/models/${encodeURIComponent(model)}:generateContent`;
  const resp = await fetchTimed(url, {
    method: "POST",
    headers: { "Content-Type": "application/json", "x-goog-api-key": key },
    body: JSON.stringify({
      contents: [{ parts: [{ text: prompt }] }],
      generationConfig: { temperature, responseMimeType: "application/json" },
    }),
  }, deadline);
  if (!resp.ok) return { ok: false as const, status: resp.status };
  const j = await resp.json();
  const parts = j?.candidates?.[0]?.content?.parts ?? [];
  let text = "";
  for (const p of parts) {
    if (p?.thought === true) continue;
    if (typeof p?.text === "string" && p.text.trim()) text = p.text;
  }
  return text ? { ok: true as const, text } : { ok: false as const, status: 502 };
}

async function callCompat(
  url: string,
  key: string,
  model: string,
  prompt: string,
  temperature: number,
  deadline: number,
  headers: Record<string, string>,
) {
  const resp = await fetchTimed(url, {
    method: "POST",
    headers: { "Content-Type": "application/json", Authorization: `Bearer ${key}`, ...headers },
    body: JSON.stringify({
      model,
      temperature,
      max_tokens: 900,
      messages: [{ role: "user", content: `${prompt}\n\nReturn ONLY a valid JSON object.` }],
      response_format: { type: "json_object" },
    }),
  }, deadline);
  if (!resp.ok) return { ok: false as const, status: resp.status };
  const j = await resp.json();
  const text = String(j?.choices?.[0]?.message?.content ?? "").trim();
  return text ? { ok: true as const, text } : { ok: false as const, status: 502 };
}

async function dispatchOnce(prompt: string, temperature: number): Promise<LlmOutcome | LlmError> {
  const deadline = Date.now() + TOTAL_BUDGET_MS;

  // Optional primary bridge to upgraded AI-Execution-Engine v2.0 (if configured in env)
  const engineUrl = (Deno.env.get("AI_ENGINE_BASE_URL") ?? "").trim().replace(/\/+$/, "");
  const engineKey = (Deno.env.get("AI_ENGINE_API_KEY") ?? "").trim();
  if (engineUrl) {
    try {
      const resp = await fetchTimed(`${engineUrl}/v1/chat/completions`, {
        method: "POST",
        headers: {
          "Content-Type": "application/json",
          ...(engineKey ? { Authorization: `Bearer ${engineKey}` } : {}),
        },
        body: JSON.stringify({
          model: "arabic_coaching",
          temperature,
          response_format: { type: "json_object" },
          messages: [{ role: "user", content: `${prompt}\n\nReturn ONLY a valid JSON object.` }],
        }),
      }, deadline);
      if (resp.ok) {
        const j = await resp.json();
        const parsed = extractJsonObject(String(j?.choices?.[0]?.message?.content ?? ""));
        if (parsed) return { ok: true, data: parsed, provider: "gemini", model: String(j?.model ?? "engine-v2") };
      }
    } catch {
      // Seamless failover to direct 15-key fleet below
    }
  }

  const chain: Array<{ provider: ProviderId; model: string; url?: string; headers?: Record<string, string> }> = [
    { provider: "gemini", model: "gemini-3.5-flash-lite" },
    { provider: "gemini", model: "gemini-3.8-flash" },
    { provider: "gemini", model: "gemini-3.1-flash-lite" },
    { provider: "gemini", model: "gemini-flash-latest" },
    { provider: "groq", model: "qwen/qwen3.8-27b", url: "https://api.groq.com/openai/v1/chat/completions" },
    { provider: "groq", model: "openai/gpt-oss-120b", url: "https://api.groq.com/openai/v1/chat/completions" },
    { provider: "groq", model: "openai/gpt-oss-20b", url: "https://api.groq.com/openai/v1/chat/completions" },
    {
      provider: "openrouter",
      model: "google/gemma-4-31b-it:free",
      url: "https://openrouter.ai/api/v1/chat/completions",
      headers: { "HTTP-Referer": "https://team-ar.app", "X-Title": "Team-AR AI Gateway" },
    },
    {
      provider: "openrouter",
      model: "nvidia/nemotron-3.5-super-vl:free",
      url: "https://openrouter.ai/api/v1/chat/completions",
      headers: { "HTTP-Referer": "https://team-ar.app", "X-Title": "Team-AR AI Gateway" },
    },
    {
      provider: "openrouter",
      model: "openrouter/free",
      url: "https://openrouter.ai/api/v1/chat/completions",
      headers: { "HTTP-Referer": "https://team-ar.app", "X-Title": "Team-AR AI Gateway" },
    },
  ];

  for (const step of chain) {
    if (Date.now() > deadline - 1200) break;
    const keys = rotatedKeys(step.provider, discoverKeys(step.provider));
    for (const k of keys) {
      if (isCooled(step.provider, k.name, step.model)) continue;
      try {
        const res = step.provider === "gemini"
          ? await callGemini(k.value, step.model, prompt, temperature, deadline)
          : await callCompat(step.url!, k.value, step.model, prompt, temperature, deadline, step.headers ?? {});
        if (!res.ok) {
          if (res.status === 429) markCooldown(step.provider, k.name, step.model, 60_000);
          else if (res.status === 401 || res.status === 403) markCooldown(step.provider, k.name, "*", 300_000);
          continue;
        }
        const parsed = extractJsonObject(res.text);
        if (parsed) return { ok: true, data: parsed, provider: step.provider, model: step.model };
      } catch {
        continue;
      }
    }
  }
  return { ok: false, reason: "upstream_unavailable" };
}

/** Dispatches prompt and retries once automatically if JSON validation fails. */
export async function dispatchStructuredJson(
  prompt: string,
  temperature: number,
  validator?: (d: Record<string, unknown>) => boolean,
): Promise<LlmOutcome | LlmError> {
  for (let attempt = 0; attempt < 2; attempt++) {
    const suffix = attempt === 1 ? "\nIMPORTANT: Strictly return valid JSON matching the exact schema." : "";
    const out = await dispatchOnce(prompt + suffix, attempt === 1 ? 0.1 : temperature);
    if (!out.ok) return out;
    if (!validator || validator(out.data)) return out;
  }
  return { ok: false, reason: "invalid_schema" };
}
