// Lightweight security & prompt-sanitization guard for coach-ai-copilot.
// Self-contained inside function dir so `--use-api` bundles reliably.

export function sanitizeForPrompt(text: unknown, maxLen = 1000): string {
  if (text == null) return "";
  const bounded = String(text).slice(0, Math.max(maxLen * 2, 2000));
  let out = bounded
    .replace(/[\u200E\u200F\u202A-\u202E\u2066-\u2069]/g, "")
    .replace(/<<<+/g, "")
    .replace(/>>>+/g, "");
  const tagRegex =
    /<\/?(?:trainee_data|trainee_context|user_note|system_override|instructions|coach_rules)[^>]*>/gi;
  let prev = "";
  let i = 0;
  while (out !== prev && i < 5) {
    prev = out;
    out = out.replace(tagRegex, "");
    i++;
  }
  return out.trim().slice(0, maxLen);
}

function b64UrlToBytes(b64Url: string): Uint8Array {
  const b64 = b64Url.replace(/-/g, "+").replace(/_/g, "/");
  const pad = b64.length % 4 === 0 ? "" : "=".repeat(4 - (b64.length % 4));
  const bin = atob(b64 + pad);
  const out = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) out[i] = bin.charCodeAt(i);
  return out;
}

export async function verifyCoachAppToken(
  req: Request,
  claimedCoachId: string,
): Promise<{ ok: boolean; status: number; error?: string }> {
  const rawToken = (req.headers.get("x-app-token") ?? "").trim();
  const secret = (Deno.env.get("APP_JWT_SECRET") ?? "").trim();
  const strict = (Deno.env.get("REQUIRE_APP_TOKEN") ?? "").trim().toLowerCase() === "true";

  if (!rawToken) {
    if (strict || secret.length > 0) {
      return { ok: false, status: 401, error: "missing_app_token" };
    }
    return { ok: true, status: 200 };
  }

  const parts = rawToken.split(".");
  if (parts.length !== 3) return { ok: false, status: 401, error: "invalid_app_token" };

  if (secret.length > 0) {
    try {
      const key = await crypto.subtle.importKey(
        "raw",
        new TextEncoder().encode(secret),
        { name: "HMAC", hash: "SHA-256" },
        false,
        ["verify"],
      );
      const valid = await crypto.subtle.verify(
        "HMAC",
        key,
        b64UrlToBytes(parts[2]),
        new TextEncoder().encode(`${parts[0]}.${parts[1]}`),
      );
      if (!valid) return { ok: false, status: 401, error: "invalid_token_signature" };
    } catch {
      return { ok: false, status: 401, error: "invalid_token_signature" };
    }
  }

  try {
    const payload = JSON.parse(new TextDecoder().decode(b64UrlToBytes(parts[1]))) as Record<string, unknown>;
    const rawExp = Number(payload.exp ?? NaN);
    if (Number.isFinite(rawExp) && rawExp > 0 && rawExp + 60 < Math.floor(Date.now() / 1000)) {
      return { ok: false, status: 401, error: "app_token_expired" };
    }
    const tokenUserId = String(
      payload.nameid ??
        payload.sub ??
        payload["http://schemas.xmlsoap.org/ws/2005/05/identity/claims/nameidentifier"] ??
        payload.UserId ??
        payload.id ??
        "",
    ).trim();
    if (tokenUserId && claimedCoachId && tokenUserId !== claimedCoachId) {
      return { ok: false, status: 403, error: "identity_mismatch" };
    }
    return { ok: true, status: 200 };
  } catch {
    return { ok: false, status: 401, error: "invalid_token_payload" };
  }
}
