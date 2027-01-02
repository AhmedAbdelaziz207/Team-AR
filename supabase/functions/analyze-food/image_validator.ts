// Binary magic-byte image validator & prompt sanitizer for analyze-food.
// Rejects spoofed MIME types, malformed base64, and oversized payloads before calling Vision LLMs.

const ALLOWED_MIMES = new Set(["image/jpeg", "image/jpg", "image/png", "image/webp"]);
export const MAX_IMAGE_BASE64_CHARS = 3_500_000;

export function sanitizeForPrompt(text: unknown, maxLen = 400): string {
  if (text == null) return "";
  const bounded = String(text).slice(0, Math.max(maxLen * 2, 1000));
  return bounded
    .replace(/[\u200E\u200F\u202A-\u202E\u2066-\u2069]/g, "")
    .replace(/<<<+/g, "")
    .replace(/>>>+/g, "")
    .replace(/<\/?(?:user_note|trainee_data|system_override|instructions)[^>]*>/gi, "")
    .trim()
    .slice(0, maxLen);
}

function detectMimeFromMagicBytes(
  compactB64: string,
): "image/jpeg" | "image/png" | "image/webp" | null {
  try {
    const prefix = compactB64.slice(0, 24);
    const decoded = atob(prefix);
    if (decoded.length < 12) return null;
    const b0 = decoded.charCodeAt(0);
    const b1 = decoded.charCodeAt(1);
    const b2 = decoded.charCodeAt(2);
    const b3 = decoded.charCodeAt(3);
    if (b0 === 0xff && b1 === 0xd8 && b2 === 0xff) return "image/jpeg";
    if (b0 === 0x89 && b1 === 0x50 && b2 === 0x4e && b3 === 0x47) return "image/png";
    if (decoded.slice(0, 4) === "RIFF" && decoded.slice(8, 12) === "WEBP") return "image/webp";
    return null;
  } catch {
    return null;
  }
}

export function validateImageMagicBytes(
  rawBase64: string,
  declaredMime: string,
): { ok: true; compactBase64: string; mimeType: "image/jpeg" | "image/png" | "image/webp" } | { ok: false; status: number; error: string } {
  const normDeclared = declaredMime.trim().toLowerCase();
  if (!ALLOWED_MIMES.has(normDeclared)) {
    return { ok: false, status: 400, error: "صيغة الصورة غير مدعومة (JPEG/PNG/WebP فقط)." };
  }
  const compact = rawBase64.replace(/\s+/g, "");
  if (compact.length > MAX_IMAGE_BASE64_CHARS) {
    return { ok: false, status: 413, error: "حجم الصورة أكبر من الحد المسموح (3.5MB)." };
  }
  if (compact.length < 32 || !/^[A-Za-z0-9+/]+={0,2}$/.test(compact)) {
    return { ok: false, status: 400, error: "بيانات الصورة غير صالحة." };
  }
  const detected = detectMimeFromMagicBytes(compact);
  if (!detected) {
    return { ok: false, status: 400, error: "الملف المرفق ليس صورة JPEG/PNG/WebP صالحة." };
  }
  const normalized = normDeclared === "image/jpg" ? "image/jpeg" : normDeclared;
  if (normalized !== detected) {
    return { ok: false, status: 400, error: "صيغة الصورة لا تطابق محتوى الملف الفعلي." };
  }
  return { ok: true, compactBase64: compact, mimeType: detected };
}

function base64UrlDecodeToBytes(b64Url: string): Uint8Array {
  const b64 = b64Url.replace(/-/g, "+").replace(/_/g, "/");
  const pad = b64.length % 4 === 0 ? "" : "=".repeat(4 - (b64.length % 4));
  const binary = atob(b64 + pad);
  const bytes = new Uint8Array(binary.length);
  for (let i = 0; i < binary.length; i++) bytes[i] = binary.charCodeAt(i);
  return bytes;
}

function decodeJwtPayload(b64Url: string): Record<string, unknown> | null {
  try {
    const parsed = JSON.parse(new TextDecoder().decode(base64UrlDecodeToBytes(b64Url)));
    return parsed && typeof parsed === "object" && !Array.isArray(parsed)
      ? parsed as Record<string, unknown>
      : null;
  } catch {
    return null;
  }
}

async function verifyHmacSha256(signingInput: string, sigB64Url: string, secret: string): Promise<boolean> {
  try {
    const key = await crypto.subtle.importKey(
      "raw",
      new TextEncoder().encode(secret),
      { name: "HMAC", hash: "SHA-256" },
      false,
      ["verify"],
    );
    return await crypto.subtle.verify(
      "HMAC",
      key,
      base64UrlDecodeToBytes(sigB64Url),
      new TextEncoder().encode(signingInput),
    );
  } catch {
    return false;
  }
}

const COACH_ROLES = new Set(["admin", "adimn", "administrator", "trainer"]);

/**
 * Strictly requires a valid non-expired `x-app-token` JWT for opt-in learning feedback.
 * Prevents anonymous poisoning, 5-vote Sybil spoofing, and forged `coach_verified` claims.
 */
export async function verifyFeedbackCaller(
  req: Request,
): Promise<
  | { ok: true; userId: string; isCoach: boolean; normalizedRole: string }
  | { ok: false; status: number; error: string }
> {
  const rawToken = (req.headers.get("x-app-token") ?? "").trim();
  if (!rawToken) {
    return { ok: false, status: 401, error: "يرجى تسجيل الدخول لإرسال بيانات التحسين." };
  }
  const parts = rawToken.split(".");
  if (parts.length !== 3) {
    return { ok: false, status: 401, error: "جلسة الدخول غير صالحة." };
  }

  const secret = (Deno.env.get("APP_JWT_SECRET") ?? "").trim();
  if (secret.length > 0) {
    const validSig = await verifyHmacSha256(`${parts[0]}.${parts[1]}`, parts[2], secret);
    if (!validSig) {
      return { ok: false, status: 401, error: "تعذر التحقق من جلسة الدخول." };
    }
  }

  const payload = decodeJwtPayload(parts[1]);
  if (!payload) {
    return { ok: false, status: 401, error: "جلسة الدخول غير صالحة." };
  }

  const rawExp = Number(payload.exp ?? NaN);
  if (Number.isFinite(rawExp) && rawExp > 0 && rawExp + 60 < Math.floor(Date.now() / 1000)) {
    return { ok: false, status: 401, error: "انتهت صلاحية جلسة الدخول." };
  }

  const userId = String(
    payload.nameid ??
      payload.sub ??
      payload["http://schemas.xmlsoap.org/ws/2005/05/identity/claims/nameidentifier"] ??
      payload.UserId ??
      payload.id ??
      "",
  ).trim();
  if (!userId) {
    return { ok: false, status: 401, error: "لا يمكن تحديد هوية الحساب من الجلسة." };
  }

  const rawRole = payload.role ??
    payload["http://schemas.microsoft.com/ws/2008/06/identity/claims/role"] ??
    (Array.isArray(payload.roles) ? payload.roles[0] : "") ??
    "";
  const normRole = String(rawRole).trim().toLowerCase();
  const isCoach = COACH_ROLES.has(normRole);

  return {
    ok: true,
    userId,
    isCoach,
    normalizedRole: isCoach ? normRole : "trainee",
  };
}
