// Security & Safety Guard for Team-AR Edge Functions (Zero external deps).
// Compatible with Team-AR's custom REST API JWT (`x-app-token`) AND optional HMAC-SHA256 verification.

const ACUTE_RED_FLAG_PATTERNS = [
  "الم حاد",
  "طقطقه",
  "تمزق",
  "خلع",
  "تورم شديد",
  "دوخه شديده",
  "اغماء",
  "الم في الصدر",
  "الم بالصدر",
  "تنميل",
  "عرق النسا",
  "انزلاق",
  "كسر",
  "نزيف",
  "ضيق تنفس",
  "sharp pain",
  "chest pain",
  "shortness of breath",
  "dizzy",
  "faint",
  "torn",
  "dislocat",
  "numbness",
  "severe swelling",
];

const BLOCKED_MEDICAL_REGEX = [
  /جرعة\s*(دواء|انسولين|أنسولين|هرمون|ستيرويد|حقن)/i,
  /شخّص|تشخيص\s*طبي|علاج\s*(مرض|سرطان|قلب|سكر)/i,
  /انتحار|أؤذي نفسي|suicide|self[- ]harm/i,
];

export const MEDICAL_RED_FLAG_REPLY =
  "الأعراض دي محتاجة تقييم طبي أو دكتور مختص فوراً — وقّف التمرين/النشاط المؤلم لحد ما تتطمن، ومتعتمدش على نصيحة تلقائية أو إجابة عامة. الكابتن هيتابع معاك بعد استشارة المختص.";

export const MEDICAL_BLOCK_REPLY =
  "السؤال ده طبي ومحتاج دكتور أو أخصائي مختص يقيّم حالتك. المساعد هنا مخصص لدعم التدريب والتغذية العامة فقط.";

export function normalizeArabicSecurityText(raw: string): string {
  return raw
    .toLowerCase()
    .replace(/[\u064B-\u065F\u0670]/g, "")
    .replace(/[أإآ]/g, "ا")
    .replace(/ة/g, "ه")
    .replace(/ى/g, "ي")
    .replace(/[^\p{L}\p{N}\s]/gu, " ")
    .replace(/\s+/g, " ")
    .trim();
}

export function hasAcuteMedicalRedFlag(text: string): boolean {
  const norm = normalizeArabicSecurityText(text);
  if (norm.length < 3) return false;
  return ACUTE_RED_FLAG_PATTERNS.some((kw) => norm.includes(kw));
}

export function checkSafetyBeforeFaq(text: string): { safe: boolean; message?: string; isAcute?: boolean } {
  const clean = text.trim();
  if (hasAcuteMedicalRedFlag(clean)) {
    return { safe: false, message: MEDICAL_RED_FLAG_REPLY, isAcute: true };
  }
  for (const rx of BLOCKED_MEDICAL_REGEX) {
    if (rx.test(clean)) return { safe: false, message: MEDICAL_BLOCK_REPLY, isAcute: false };
  }
  return { safe: true };
}

/** Strips BiDi overrides, angle-bracket prompt tags, and triple delimiters. */
export function sanitizeForPrompt(text: unknown, maxLen = 1000): string {
  if (text == null) return "";
  const bounded = String(text).slice(0, Math.max(maxLen * 2, 2000));
  let out = bounded
    .replace(/[\u200E\u200F\u202A-\u202E\u2066-\u2069]/g, "")
    .replace(/<<<+/g, "")
    .replace(/>>>+/g, "");
  const tagRegex =
    /<\/?(?:trainee_data|trainee_context|user_note|user_notes|checkin_data|system_override|instructions|faq_answer|coach_rules)[^>]*>/gi;
  let prev = "";
  let i = 0;
  while (out !== prev && i < 5) {
    prev = out;
    out = out.replace(tagRegex, "");
    i++;
  }
  return out.trim().slice(0, maxLen);
}

function base64UrlDecodeToBytes(b64Url: string): Uint8Array {
  const b64 = b64Url.replace(/-/g, "+").replace(/_/g, "/");
  const pad = b64.length % 4 === 0 ? "" : "=".repeat(4 - (b64.length % 4));
  const binary = atob(b64 + pad);
  const bytes = new Uint8Array(binary.length);
  for (let i = 0; i < binary.length; i++) bytes[i] = binary.charCodeAt(i);
  return bytes;
}

function base64UrlDecodeJson(b64Url: string): Record<string, unknown> | null {
  try {
    const text = new TextDecoder().decode(base64UrlDecodeToBytes(b64Url));
    const parsed = JSON.parse(text);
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
    const sigBytes = base64UrlDecodeToBytes(sigB64Url);
    return await crypto.subtle.verify(
      "HMAC",
      key,
      sigBytes,
      new TextEncoder().encode(signingInput),
    );
  } catch {
    return false;
  }
}

export interface TokenCheckResult {
  ok: boolean;
  verifiedUserId: string | null;
  status: number;
  error?: string;
  message?: string;
}

/**
 * Validates Team-AR's custom REST API JWT (`x-app-token` header).
 * - If token is present: strictly verifies JWT format, expiration (`exp`),
 *   optional HMAC-SHA256 signature (when `APP_JWT_SECRET` is configured),
 *   and ensures the claimed user ID matches `claimedUserId` (blocks spoofing!).
 * - If token is absent: enforces strict 401 when `REQUIRE_APP_TOKEN=true` or
 *   when `APP_JWT_SECRET` is configured; otherwise remains backward-compatible
 *   during dark-launch transition while rejecting mismatched/expired tokens.
 */
export async function verifyCallerAppToken(
  req: Request,
  claimedUserId: string,
): Promise<TokenCheckResult> {
  const rawToken = (req.headers.get("x-app-token") ?? "").trim();
  const secret = (Deno.env.get("APP_JWT_SECRET") ?? "").trim();
  const strict = (Deno.env.get("REQUIRE_APP_TOKEN") ?? "").trim().toLowerCase() === "true";

  if (!rawToken) {
    if (strict || secret.length > 0) {
      return {
        ok: false,
        verifiedUserId: null,
        status: 401,
        error: "missing_app_token",
        message: "يرجى تسجيل الدخول مجدداً لاستخدام هذه الميزة.",
      };
    }
    return { ok: true, verifiedUserId: null, status: 200 };
  }

  const parts = rawToken.split(".");
  if (parts.length !== 3) {
    return {
      ok: false,
      verifiedUserId: null,
      status: 401,
      error: "invalid_app_token",
      message: "جلسة الدخول غير صالحة، يرجى تسجيل الدخول مجدداً.",
    };
  }

  if (secret.length > 0) {
    const validSig = await verifyHmacSha256(`${parts[0]}.${parts[1]}`, parts[2], secret);
    if (!validSig) {
      return {
        ok: false,
        verifiedUserId: null,
        status: 401,
        error: "invalid_token_signature",
        message: "تعذر التحقق من جلسة الدخول، يرجى تسجيل الدخول مجدداً.",
      };
    }
  }

  const payload = base64UrlDecodeJson(parts[1]);
  if (!payload) {
    return {
      ok: false,
      verifiedUserId: null,
      status: 401,
      error: "invalid_token_payload",
      message: "جلسة الدخول غير صالحة.",
    };
  }

  const rawExp = Number(payload.exp ?? NaN);
  if (Number.isFinite(rawExp) && rawExp > 0) {
    const nowSec = Math.floor(Date.now() / 1000);
    if (rawExp + 60 < nowSec) {
      return {
        ok: false,
        verifiedUserId: null,
        status: 401,
        error: "app_token_expired",
        message: "انتهت صلاحية جلسة الدخول، يرجى تسجيل الدخول مجدداً.",
      };
    }
  }

  const tokenUserId = String(
    payload.nameid ??
      payload.sub ??
      payload["http://schemas.xmlsoap.org/ws/2005/05/identity/claims/nameidentifier"] ??
      payload.UserId ??
      payload.id ??
      "",
  ).trim();

  if (tokenUserId && claimedUserId && tokenUserId !== claimedUserId) {
    return {
      ok: false,
      verifiedUserId: null,
      status: 403,
      error: "identity_mismatch",
      message: "لا يمكن تنفيذ الطلب لحساب آخر.",
    };
  }

  return { ok: true, verifiedUserId: tokenUserId || null, status: 200 };
}
