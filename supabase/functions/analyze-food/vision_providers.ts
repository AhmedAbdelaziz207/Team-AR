// Single-shot vision calls per provider. Each returns a normalized result and never throws on HTTP errors.

export interface VisionRequest {
  prompt: string;
  imageBase64: string;
  mimeType: string;
  /** Gemini OpenAPI-style response schema (also embedded as text for non-Gemini providers). */
  schema: Record<string, unknown>;
  temperature: number;
}

export type CallResult =
  | { ok: true; text: string }
  | { ok: false; status: number; detail: string };

const FAST_TIMEOUT_MS = 11_000;
const AGGREGATOR_TIMEOUT_MS = 16_000;

function fail(status: number, detail: string): CallResult {
  return { ok: false, status, detail: detail.slice(0, 160) };
}

async function readErr(resp: Response): Promise<string> {
  try {
    return await resp.text();
  } catch {
    return "";
  }
}

function errorStatus(err: unknown): CallResult {
  const name = err instanceof Error ? err.name : "";
  return fail(name === "TimeoutError" || name === "AbortError" ? 408 : 0, name || "network_error");
}

function effectiveTimeout(baseMs: number, deadlineMs?: number): number {
  if (!deadlineMs) return baseMs;
  return Math.max(1500, Math.min(baseMs, deadlineMs - Date.now()));
}

async function fetchWithTimeout(url: string, init: RequestInit, timeoutMs: number): Promise<Response> {
  const controller = new AbortController();
  const id = setTimeout(() => controller.abort(), timeoutMs);
  try {
    return await fetch(url, { ...init, signal: controller.signal });
  } finally {
    clearTimeout(id);
  }
}

export async function callGemini(
  apiKey: string,
  model: string,
  req: VisionRequest,
  deadlineMs?: number,
): Promise<CallResult> {
  const url = `https://generativelanguage.googleapis.com/v1beta/models/${encodeURIComponent(model)}:generateContent`;
  const base = {
    contents: [{ parts: [{ text: req.prompt }, { inline_data: { mime_type: req.mimeType, data: req.imageBase64 } }] }],
  };
  const genConfig = { temperature: req.temperature, responseMimeType: "application/json", responseSchema: req.schema };

  const send = (cfg: Record<string, unknown>) =>
    fetchWithTimeout(
      url,
      {
        method: "POST",
        headers: { "Content-Type": "application/json", "x-goog-api-key": apiKey },
        body: JSON.stringify({ ...base, generationConfig: cfg }),
      },
      effectiveTimeout(FAST_TIMEOUT_MS, deadlineMs),
    );

  try {
    let resp = model.startsWith("gemini-4-")
      ? await send({ ...genConfig, thinkingConfig: { thinkingLevel: "LOW" } })
      : await send(genConfig);
    if (resp.status === 400 && model.startsWith("gemini-4-")) {
      await resp.body?.cancel().catch(() => {});
      resp = await send(genConfig);
    }
    if (!resp.ok) return fail(resp.status, await readErr(resp));

    const json = await resp.json();
    const parts = json?.candidates?.[0]?.content?.parts ?? [];
    let text = "";
    for (const p of parts) {
      if (p?.thought === true) continue;
      if (typeof p?.text === "string" && p.text.trim().length > 0) text = p.text;
    }
    return text ? { ok: true, text } : fail(502, "empty_response");
  } catch (e) {
    return errorStatus(e);
  }
}

/** Shared OpenAI-compatible vision call used by Groq and OpenRouter. */
async function callOpenAiCompatible(
  endpoint: string,
  apiKey: string,
  model: string,
  req: VisionRequest,
  extraHeaders: Record<string, string>,
  jsonMode: boolean,
  deadlineMs?: number,
): Promise<CallResult> {
  const schemaText = JSON.stringify(req.schema);
  const instruction =
    `${req.prompt}\n\nRETURN ONLY ONE valid JSON object (no markdown, no commentary) that follows this JSON-schema ` +
    `(types are OpenAPI-style: OBJECT/ARRAY/STRING/NUMBER/INTEGER/BOOLEAN). Include EVERY required key:\n${schemaText}`;

  const body: Record<string, unknown> = {
    model,
    temperature: req.temperature,
    max_tokens: 2048,
    messages: [{
      role: "user",
      content: [
        { type: "text", text: instruction },
        { type: "image_url", image_url: { url: `data:${req.mimeType};base64,${req.imageBase64}` } },
      ],
    }],
  };
  const sendCompat = (withJsonMode: boolean) => {
    const payload = withJsonMode ? { ...body, response_format: { type: "json_object" } } : body;
    return fetchWithTimeout(
      endpoint,
      {
        method: "POST",
        headers: { "Content-Type": "application/json", Authorization: `Bearer ${apiKey}`, ...extraHeaders },
        body: JSON.stringify(payload),
      },
      effectiveTimeout(jsonMode ? FAST_TIMEOUT_MS : AGGREGATOR_TIMEOUT_MS, deadlineMs),
    );
  };

  try {
    let resp = await sendCompat(jsonMode);
    if (resp.status === 400 && jsonMode) {
      await resp.body?.cancel().catch(() => {});
      resp = await sendCompat(false);
    }
    if (!resp.ok) return fail(resp.status, await readErr(resp));
    const json = await resp.json();
    const text = json?.choices?.[0]?.message?.content;
    return typeof text === "string" && text.trim().length > 0 ? { ok: true, text } : fail(502, "empty_response");
  } catch (e) {
    return errorStatus(e);
  }
}

export function callGroq(apiKey: string, model: string, req: VisionRequest, deadlineMs?: number): Promise<CallResult> {
  return callOpenAiCompatible("https://api.groq.com/openai/v1/chat/completions", apiKey, model, req, {}, true, deadlineMs);
}

export function callOpenRouter(apiKey: string, model: string, req: VisionRequest, deadlineMs?: number): Promise<CallResult> {
  return callOpenAiCompatible(
    "https://openrouter.ai/api/v1/chat/completions",
    apiKey,
    model,
    req,
    { "HTTP-Referer": "https://team-ar.app", "X-Title": "Team-AR Food Scanner" },
    false,
    deadlineMs,
  );
}

/**
 * Optional 4th safety net: a self-hosted AI-Execution-Engine vision gateway.
 * Contract: POST {prompt,imageBase64,mimeType,schema,temperature} -> {text: "<json string>"} | {result: {...}}.
 */
export async function callEngineGateway(
  url: string,
  token: string,
  req: VisionRequest,
  deadlineMs?: number,
): Promise<CallResult> {
  try {
    const resp = await fetchWithTimeout(
      url,
      {
        method: "POST",
        headers: { "Content-Type": "application/json", ...(token ? { Authorization: `Bearer ${token}` } : {}) },
        body: JSON.stringify(req),
      },
      effectiveTimeout(AGGREGATOR_TIMEOUT_MS, deadlineMs),
    );
    if (!resp.ok) return fail(resp.status, await readErr(resp));
    const json = await resp.json();
    if (typeof json?.text === "string" && json.text.length > 0) return { ok: true, text: json.text };
    if (json?.result && typeof json.result === "object") return { ok: true, text: JSON.stringify(json.result) };
    return fail(502, "empty_response");
  } catch (e) {
    return errorStatus(e);
  }
}

/** Tolerant JSON extraction: strips <think> blocks and markdown fences. */
export function extractJsonObject(raw: string): Record<string, unknown> | null {
  const cleaned = raw.replace(/<think>[\s\S]*?<\/think>/gi, "").replace(/```(?:json)?/gi, "").trim();
  const start = cleaned.indexOf("{");
  const end = cleaned.lastIndexOf("}");
  if (start < 0 || end <= start) return null;
  try {
    const parsed = JSON.parse(cleaned.slice(start, end + 1));
    return parsed && typeof parsed === "object" && !Array.isArray(parsed) ? parsed as Record<string, unknown> : null;
  } catch {
    return null;
  }
}
