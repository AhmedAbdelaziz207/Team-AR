import { serve } from "https://deno.land/std@0.168.0/http/server.ts";
import {
  computeSha256Hex,
  getDailyQuotaState,
  incrementDailyQuota,
  readScanCache,
  writeScanCache,
} from "./cache_quota.ts";
import { poolHealthSnapshot } from "./key_pool.ts";
import { getLearnedSnapshot, recordLearningFeedbackViaRest } from "./learned_priors.ts";
import { reconcileNutritionMath, type ScanModeApi } from "./nutrition_reference.ts";
import { buildPrompt, NUTRITION_SCHEMA } from "./prompts.ts";
import { sanitizeForPrompt, validateImageMagicBytes, verifyFeedbackCaller } from "./image_validator.ts";
import { dispatchVision, hasAnyConfiguredVisionProvider } from "./vision_dispatcher.ts";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type, x-app-token",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

function jsonResponse(payload: unknown, status = 200): Response {
  return new Response(JSON.stringify(payload), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });
}

serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") return jsonResponse({ error: "Method not allowed" }, 405);

  try {
    const body = await req.json();
    const action = String(body?.action ?? "analyze").trim().toLowerCase();
    const traineeId = String(body?.traineeId ?? body?.traineeContext?.trainee_id ?? "").trim();
    const traineeRole = String(body?.traineeRole ?? "").trim().toLowerCase();
    const isAdminOrTrainer = ["admin", "adimn", "administrator", "trainer"].includes(traineeRole);

    if (action === "health") {
      const learned = await getLearnedSnapshot();
      const topModel = Array.from(learned.modelScores.values())[0] ?? null;
      return jsonResponse({
        status: hasAnyConfiguredVisionProvider() ? "ready" : "unconfigured",
        pools: poolHealthSnapshot(),
        engine_gateway_configured: (Deno.env.get("AI_ENGINE_VISION_URL") ?? "").trim().length > 0,
        learning_flywheel: {
          active_learned_priors: learned.priors.length,
          tracked_models: learned.modelScores.size,
          top_accurate_model: topModel ? `${topModel.model_used} (${topModel.accuracy_score}%)` : null,
        },
      });
    }

    if (action === "feedback") {
      const payload = (body?.payload && typeof body.payload === "object")
        ? body.payload as Record<string, unknown>
        : body as Record<string, unknown>;
      // Explicit opt-in consent gate: NEVER persist training/dataset feedback unless consented!
      if (payload.consent_for_dataset !== true) {
        return jsonResponse({ ok: true, skipped: true, reason: "consent_not_granted" }, 200);
      }
      // Require authenticated caller & derive role/identity from JWT (prevents spoofing/poisoning).
      const caller = await verifyFeedbackCaller(req);
      if (!caller.ok) {
        return jsonResponse({ ok: false, error: caller.error }, caller.status);
      }
      const rawEventType = String(payload.event_type ?? "meal_calibrate").trim().toLowerCase();
      const safeEventType = (!caller.isCoach && rawEventType === "coach_verified")
        ? "meal_calibrate"
        : rawEventType;
      const safePayload: Record<string, unknown> = {
        ...payload,
        consent_for_dataset: true,
        actor_role: caller.normalizedRole,
        event_type: safeEventType,
        trainee_id: caller.isCoach
          ? String(payload.trainee_id ?? caller.userId).trim() || caller.userId
          : caller.userId,
      };
      if (!caller.isCoach) {
        delete safePayload.healed_response_json;
      }
      const result = await recordLearningFeedbackViaRest(safePayload);
      return jsonResponse(result, result.ok === false ? 422 : 200);
    }

    if (action === "quota") {
      const quota = await getDailyQuotaState(traineeId, isAdminOrTrainer);
      return jsonResponse({ quota }, 200);
    }

    if (!hasAnyConfiguredVisionProvider()) {
      return jsonResponse({ error: "No vision AI provider keys are configured in Supabase secrets." }, 500);
    }

    const rawImageBase64 = String(body?.imageBase64 ?? "").trim();
    const rawMimeType = String(body?.mimeType ?? "image/jpeg").trim();
    const rawScanMode = String(body?.scanMode ?? "plate").trim().toLowerCase();
    const scanMode: ScanModeApi = rawScanMode === "label" ? "label" : rawScanMode === "water" ? "water" : "plate";
    const locale: "ar" | "en" = String(body?.locale ?? "ar").trim().toLowerCase().startsWith("en") ? "en" : "ar";
    const userNote = sanitizeForPrompt(body?.userNote ?? "", 400);
    const plateSizeHint = String(body?.plateSizeHint ?? "").trim().toLowerCase();
    const containerSizeHint = String(body?.containerSizeHint ?? "").trim().toLowerCase();
    const traineeContext = body?.traineeContext ?? null;

    if (!rawImageBase64) return jsonResponse({ error: "Missing imageBase64 payload." }, 400);
    const imgCheck = validateImageMagicBytes(rawImageBase64, rawMimeType);
    if (!imgCheck.ok) {
      return jsonResponse({ error: imgCheck.error }, imgCheck.status);
    }
    const imageBase64 = imgCheck.compactBase64;
    const mimeType = imgCheck.mimeType;

    const clientHash = String(body?.imageHash ?? "").trim();
    const imageHash = clientHash.length >= 16 ? clientHash.slice(0, 64) : await computeSha256Hex(imageBase64);
    const cacheable = userNote.length === 0;
    const cacheKey = `${imageHash}_${scanMode}_${containerSizeHint || plateSizeHint || "std"}_${locale}`;

    if (cacheable) {
      const cached = await readScanCache(cacheKey);
      if (cached) {
        // Strip personalized fields from the previous user so shared image cache
        // never leaks another trainee's diet-plan notes, swaps, or allergy warnings.
        const sanitizedCached = {
          ...cached,
          plan_alignment_note_ar: "",
          allergy_warnings: [],
          swap_suggestion_ar: "",
        };
        const quota = await getDailyQuotaState(traineeId, isAdminOrTrainer);
        return jsonResponse({ ...sanitizedCached, image_hash: imageHash, quota });
      }
    }

    const [quota, learned] = await Promise.all([
      getDailyQuotaState(traineeId, isAdminOrTrainer),
      getLearnedSnapshot(),
    ]);
    if (quota.enforced && quota.used >= quota.limit) {
      return jsonResponse(
        {
          error_code: "DAILY_QUOTA_EXCEEDED",
          error: locale === "en"
            ? `You reached today's smart photo limit (${quota.limit}/${quota.limit}). Use Barcode, Water Quick-Log, or Food Search for free unlimited logging!`
            : `استهلكت حد التحليل الذكي للصور اليوم (${quota.limit}/${quota.limit}). يمكنك استخدام الباركود أو تسجيل المياه السريع أو البحث في قاعدة الأطعمة مجاناً وبلا حدود!`,
          quota,
        },
        429,
      );
    }

    const prompt = buildPrompt(scanMode, userNote, traineeContext, plateSizeHint, locale, learned.priors, containerSizeHint);
    const outcome = await dispatchVision(
      {
        prompt,
        imageBase64,
        mimeType,
        schema: NUTRITION_SCHEMA,
        temperature: 0.12,
      },
      learned.modelScores,
    );

    if (!outcome.ok) {
      return jsonResponse(
        { error: "Upstream AI service error", tried_models: outcome.attempts },
        502,
      );
    }

    const reconciled = reconcileNutritionMath(outcome.data, scanMode, locale, learned.priors);

    let updatedQuota = quota;
    if (reconciled.is_food === true) {
      const persistenceTasks: Promise<unknown>[] = [];
      if (quota.enforced) {
        persistenceTasks.push(
          incrementDailyQuota(traineeId, quota.used, quota.limit).then((q) => {
            updatedQuota = q;
          }),
        );
      }
      if (cacheable) {
        persistenceTasks.push(writeScanCache(cacheKey, scanMode, locale, outcome.model, reconciled));
      }
      if (persistenceTasks.length > 0) await Promise.allSettled(persistenceTasks);
    }

    return jsonResponse({
      ...reconciled,
      image_hash: imageHash,
      model_used: outcome.model,
      provider_used: outcome.tier,
      used_overflow: outcome.tier !== "gemini" || outcome.keyName !== "GEMINI_API_KEY",
      cache_hit: false,
      quota: updatedQuota,
    });
  } catch (err) {
    return jsonResponse({ error: err instanceof Error ? err.message : "Unknown error" }, 500);
  }
});
