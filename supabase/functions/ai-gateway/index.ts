// Team-AR AI Gateway — Unified backend for all 17 AI Assistant features.
// Zero API keys ever leave the server. Fail-closed when flags are OFF.

import { serve } from "https://deno.land/std@0.168.0/http/server.ts";
import {
  computePriorityAlerts,
  computeTraineeStatus,
  computeWeekComparison,
  executeMetricTool,
} from "./analytics_engine.ts";
import {
  checkRateLimit,
  createAdminDb,
  isFlagAllowed,
  loadConfig,
  logAudit,
  resolvePromptOverride,
} from "./config_and_audit.ts";
import { hasAnyProvider, poolHealthSnapshot } from "./key_pool.ts";
import { handleCopilotTurn } from "./copilot_engine.ts";
import { dispatchStructuredJson, redactPii } from "./llm_client.ts";
import {
  applyRevision,
  buildNutritionDraft,
  commitNutritionDraft,
  commitWorkoutDraft,
  createPlanDiffRevision,
  filterExerciseCatalog,
  getActiveTraineePlans,
  undoRevision,
} from "./plans_engine.ts";
import {
  buildFridayTriageDeck,
  computeMacroRescue,
  dispatchDueReminders,
  explainExerciseForTrainee,
  handleChangeRequests,
  handleCoachDnaRules,
  loadActiveCoachDnaPromptBlock,
} from "./fusion_engine.ts";
import {
  buildAlternativesRankPrompt,
  buildFaqRephrasePrompt,
  buildGeneralChatPrompt,
  buildMetricsIntentPrompt,
  buildSuggestReplyPrompt,
  buildVoiceIntentPrompt,
  buildWorkoutPickPrompt,
} from "./prompts.ts";
import {
  checkSafetyBeforeFaq,
  sanitizeForPrompt,
  verifyCallerAppToken,
} from "./security_guard.ts";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type, x-platform, x-app-token",
  "Access-Control-Allow-Methods": "GET, POST, OPTIONS",
};

const json = (payload: unknown, status = 200) =>
  new Response(JSON.stringify(payload), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });

function resolveAction(url: URL, body: Record<string, unknown>, method: string): string {
  const path = url.pathname.replace(/^\/functions\/v1\/ai-gateway\/?/, "").replace(/^\/ai-gateway\/?/, "").replace(/^\/+|\/+$/g, "");
  if (path && path !== "ai-gateway") return path;
  if (method === "GET") return "config";
  return String(body.action ?? "config").trim().toLowerCase();
}

const FLAG_FOR_ACTION: Record<string, string> = {
  "suggest-reply": "ai_suggest_reply",
  "trainee-status": "ai_trainee_status",
  "priority-alerts": "ai_priority_alerts",
  "weekly-summary": "ai_weekly_summary",
  "compare-weeks": "ai_compare_weeks",
  "plan/workout": "ai_plan_workout",
  "plan/nutrition": "ai_plan_nutrition",
  "plan/active": "ai_plan_edit",
  "plan/commit-workout": "ai_plan_workout",
  "plan/commit-nutrition": "ai_plan_nutrition",
  "plan/edit-preview": "ai_plan_edit",
  "plan/apply": "ai_plan_edit",
  "plan/undo": "ai_plan_edit",
  "plan/exercise-alternatives": "ai_exercise_alternatives",
  "metrics": "ai_metrics",
  "trainee-lookup": "ai_trainee_lookup",
  "voice/intent": "ai_voice_commands",
  "reminders/schedule": "ai_workout_reminder",
  "reminders/dispatch-due": "ai_workout_reminder",
  "faqs/list": "ai_faq_auto_reply",
  "faqs/upsert": "ai_faq_auto_reply",
  "faqs/delete": "ai_faq_auto_reply",
  "trainee/explain-exercise": "ai_exercise_alternatives",
  "change-requests/submit": "ai_faq_auto_reply",
  "change-requests/list": "ai_priority_alerts",
  "change-requests/resolve": "ai_priority_alerts",
  "coach-dna/list": "ai_tone_adaptation",
  "coach-dna/upsert": "ai_tone_adaptation",
  "coach-dna/decide": "ai_tone_adaptation",
  "nutrition/macro-rescue": "ai_plan_nutrition",
  "coach/friday-triage": "ai_weekly_summary",
};

serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  const startedAt = Date.now();
  const db = createAdminDb();
  const url = new URL(req.url);
  const body = req.method === "POST" ? await req.json().catch(() => ({})) as Record<string, unknown> : {};
  const action = resolveAction(url, body, req.method);
  const platform = String(body.platform ?? req.headers.get("x-platform") ?? "android").toLowerCase();
  const claimedUserId = String(body.userId ?? body.coachId ?? "").trim();

  const cfg = await loadConfig(db);
  if (action === "health") {
    return json({ status: hasAnyProvider() ? "ready" : "unconfigured", kill_switch: cfg.kill_switch, pools: poolHealthSnapshot() });
  }
  if (action === "config") {
    return json({
      kill_switch: cfg.kill_switch,
      ai_enabled_android: cfg.ai_enabled_android,
      ai_enabled_ios: cfg.ai_enabled_ios,
      rollout_percent: cfg.rollout_percent,
      allowed_user_ids: cfg.allowed_user_ids,
      prompt_version: cfg.prompt_version,
      inactivity_hours: cfg.inactivity_hours,
      high_risk_days: cfg.high_risk_days,
      medium_risk_days: cfg.medium_risk_days,
      flags: cfg.flags,
    });
  }

  // Verify Team-AR custom app token (JWT exp + claim match + optional HMAC signature)
  // Cron-secret dispatch bypasses app token check.
  const cronSecret = (Deno.env.get("CRON_SECRET") ?? "").trim();
  const isCronDispatch = action === "reminders/dispatch-due" && Boolean(
    cronSecret && (req.headers.get("x-cron-secret") ?? "").trim() === cronSecret,
  );
  let userId = claimedUserId;
  if (!isCronDispatch) {
    const tokenCheck = await verifyCallerAppToken(req, claimedUserId);
    if (!tokenCheck.ok) {
      return json({ error: tokenCheck.error, message: tokenCheck.message }, tokenCheck.status);
    }
    if (tokenCheck.verifiedUserId && !userId) userId = tokenCheck.verifiedUserId;
  }

  if (action === "feedback") {
    if (db) {
      await db.from("ai_feedback").insert({
        user_id: userId || "anonymous",
        feature_flag: String(body.featureFlag ?? "general"),
        request_ref: body.requestRef ? String(body.requestRef) : null,
        rating: ["up", "down", "report"].includes(String(body.rating)) ? String(body.rating) : "report",
        reason: body.reason ? String(body.reason).slice(0, 400) : null,
      }).then(() => {}, () => {});
    }
    return json({ ok: true });
  }

  const requiredFlag = action === "chat"
    ? (body.mode === "faq" ? "ai_faq_auto_reply" : body.mode === "trainee_lookup" ? "ai_trainee_lookup" : "ai_suggest_reply")
    : FLAG_FOR_ACTION[action];

  if (action === "copilot/turn") {
    const anyAllowed = cfg.kill_switch === false &&
      ((platform === "ios" ? cfg.ai_enabled_ios : cfg.ai_enabled_android) || cfg.allowed_user_ids.includes(userId));
    if (!anyAllowed) {
      return json({ error: "feature_disabled", message: "الميزة غير مفعلة حالياً" }, 403);
    }
  } else if (requiredFlag && !isFlagAllowed(cfg, requiredFlag, platform, userId)) {
    return json({ error: "feature_disabled", message: "الميزة غير مفعلة حالياً" }, 403);
  }

  if (!(await checkRateLimit(db, userId || "anon", cfg.hourly_rate_limit))) {
    await logAudit(db, { userId, featureFlag: requiredFlag ?? action, promptVersion: cfg.prompt_version, outcome: "rate_limited" });
    return json({ error: "rate_limited", message: "تم تجاوز الحد المسموح لهذه الساعة، جرّب بعد قليل." }, 429);
  }

  try {
    // 1 & 2) Suggest Reply with Tone Adaptation + Active Coach DNA Injection
    if (action === "suggest-reply") {
      const tone = String(body.tone ?? "auto");
      const coachId = String(body.coachId ?? userId);
      const trainee = redactPii((body.trainee ?? {}) as Record<string, unknown>);
      const convo = Array.isArray(body.conversation)
        ? (redactPii(body.conversation) as Array<{ role: string; text: string }>).map((m) => ({
          role: m.role === "coach" ? "coach" : "trainee",
          text: sanitizeForPrompt(m.text, 500),
        }))
        : [];
      const dnaBlock = await loadActiveCoachDnaPromptBlock(db, coachId, ["communication", "training", "nutrition", "general"]);
      const prompt = await resolvePromptOverride(db, cfg.prompt_version, "suggest_reply", buildSuggestReplyPrompt(tone, trainee, convo)) + dnaBlock;
      const out = await dispatchStructuredJson(prompt, 0.55, (d) => Array.isArray(d.replies) && d.replies.length > 0);
      await logAudit(db, {
        userId, coachId: String(body.coachId ?? ""), traineeId: String(body.traineeId ?? ""),
        featureFlag: "ai_suggest_reply", promptVersion: cfg.prompt_version,
        provider: out.ok ? out.provider : undefined, model: out.ok ? out.model : undefined,
        latencyMs: Date.now() - startedAt, outcome: out.ok ? "ok" : "error",
      });
      if (!out.ok) return json({ error: out.reason, message: "مش قادر أساعد دلوقتي، جرّب تاني" }, 502);
      return json({ replies: out.data.replies });
    }

    // 5) FAQ CRUD + Safe FAQ-grounded Chat (never invents answers!)
    if (action === "faqs/list") {
      if (!db) return json({ faqs: [] });
      const { data } = await db.from("ai_coach_faqs").select("*").eq("coach_id", String(body.coachId ?? userId)).order("updated_at", { ascending: false });
      return json({ faqs: data ?? [] });
    }
    if (action === "faqs/upsert") {
      if (!db) return json({ error: "db_unavailable" }, 503);
      const q = String(body.question ?? "").trim();
      const a = String(body.answer ?? "").trim();
      if (q.length < 3 || a.length < 3) return json({ error: "invalid_input" }, 400);
      const payload = {
        ...(body.id ? { id: String(body.id) } : {}),
        coach_id: String(body.coachId ?? userId),
        question: q,
        answer: a,
        keywords: Array.isArray(body.keywords) ? body.keywords.map(String) : q.split(/\s+/).filter((w) => w.length > 2),
        is_active: true,
        updated_at: new Date().toISOString(),
      };
      const { data } = await db.from("ai_coach_faqs").upsert(payload).select().single();
      return json({ faq: data });
    }
    if (action === "faqs/delete") {
      if (db && body.id) await db.from("ai_coach_faqs").delete().eq("id", String(body.id)).eq("coach_id", String(body.coachId ?? userId));
      return json({ ok: true });
    }

    if (action === "chat") {
      const message = sanitizeForPrompt(body.message ?? "", 1000);
      // Acute medical red flags & safety check ALWAYS run BEFORE FAQ matching!
      const safety = checkSafetyBeforeFaq(message);
      if (!safety.safe) {
        await logAudit(db, { userId, featureFlag: requiredFlag ?? "ai_faq_auto_reply", promptVersion: cfg.prompt_version, outcome: "blocked_safety" });
        return json({ answer: safety.message, escalated: false, blocked_safety: true, is_acute: Boolean(safety.isAcute) });
      }
      if (body.mode === "faq") {
        const coachId = String(body.coachId ?? "");
        const { data: faqs } = db
          ? await db.from("ai_coach_faqs").select("*").eq("is_active", true).eq("coach_id", coachId)
          : { data: [] };
        const norm = message.toLowerCase();
        const match = (faqs ?? []).find((f) => {
          const qMatch = String(f.question ?? "").toLowerCase().includes(norm.slice(0, 12));
          const kMatch = Array.isArray(f.keywords) && f.keywords.some((kw: string) => norm.includes(String(kw).toLowerCase()));
          return qMatch || kMatch;
        });
        if (!match) {
          if (db) {
            await db.from("ai_faq_escalations").insert({ coach_id: coachId, trainee_id: userId, question: message }).then(() => {}, () => {});
          }
          return json({ answer: "مش متأكد من الإجابة دي، هسأل الكابتن ويرد عليك قريباً.", escalated: true, source_faq_id: null });
        }
        const out = await dispatchStructuredJson(buildFaqRephrasePrompt(message, String(match.answer)), 0.3);
        const answer = out.ok && String(out.data.answer ?? "").trim() ? String(out.data.answer) : String(match.answer);
        return json({ answer, escalated: false, source_faq_id: match.id });
      }
      const dnaBlock = await loadActiveCoachDnaPromptBlock(db, String(body.coachId ?? ""), ["communication", "training", "nutrition", "general"]);
      const out = await dispatchStructuredJson(buildGeneralChatPrompt(message, redactPii((body.context ?? {}) as Record<string, unknown>)) + dnaBlock, 0.45);
      if (!out.ok) return json({ error: out.reason, message: "مش قادر أساعد دلوقتي، جرّب تاني" }, 502);
      return json({ answer: String(out.data.answer ?? "مش قادر أساعد دلوقتي، جرّب تاني") });
    }

    // 7, 8, 9, 10) Deterministic Analytics
    if (action === "trainee-status") {
      return json(await computeTraineeStatus(db, String(body.traineeId ?? ""), String(body.traineeName ?? ""), cfg));
    }
    if (action === "priority-alerts") {
      const trainees = Array.isArray(body.trainees) ? body.trainees as Array<{ id: string; name: string }> : [];
      return json({ alerts: await computePriorityAlerts(db, trainees, cfg) });
    }
    if (action === "weekly-summary") {
      const trainees = Array.isArray(body.trainees) ? body.trainees as Array<{ id: string; name: string }> : [];
      const weekStart = new Date(Date.now() - 6 * 86_400_000).toISOString().slice(0, 10);
      const statuses = await Promise.all(trainees.slice(0, 20).map((t) => computeTraineeStatus(db, t.id, t.name, cfg)));
      const avgAdherence = statuses.length ? Math.round(statuses.reduce((s, x) => s + x.adherence_pct, 0) / statuses.length) : 0;
      const stalled = statuses.filter((x) => x.days_inactive >= cfg.medium_risk_days).map((x) => x.trainee_name);
      const progressed = statuses.filter((x) => x.adherence_pct >= 75).map((x) => x.trainee_name);
      const summary = `متوسط التزام الأسبوع: ${avgAdherence}% (${statuses.length} متدرب). المتقدمون: ${progressed.length} · يحتاجون متابعة: ${stalled.length}.`;
      if (db && userId) {
        await db.from("ai_weekly_snapshots").upsert({
          coach_id: userId,
          trainee_id: body.traineeId ? String(body.traineeId) : null,
          week_start: weekStart,
          metrics_json: { avg_adherence: avgAdherence, total: statuses.length, progressed, stalled },
          summary_text: summary,
        }).then(() => {}, () => {});
      }
      return json({ week_start: weekStart, avg_adherence_pct: avgAdherence, total_trainees: statuses.length, progressed, stalled, summary_text: summary });
    }
    if (action === "compare-weeks") {
      return json(await computeWeekComparison(db, String(body.traineeId ?? userId)));
    }

    // 11) Workout Plan Generator (strictly library IDs!)
    if (action === "plan/workout") {
      const equipment = Array.isArray(body.equipment) ? body.equipment.map(String) : ["dumbbell", "bodyweight"];
      const level = String(body.level ?? "beginner");
      const daysCount = Math.max(1, Math.min(6, Number(body.daysPerWeek ?? 3)));
      const goal = String(body.goal ?? "لياقة عامة");
      const catalog = await filterExerciseCatalog(db, equipment, level);
      if (catalog.length === 0) return json({ error: "empty_catalog", message: "لا توجد تمارين مطابقة للأدوات المتاحة." }, 404);
      const validById = new Map(catalog.map((c) => [c.id, c]));
      const dnaBlock = await loadActiveCoachDnaPromptBlock(db, String(body.coachId ?? userId), ["training", "general"]);
      const out = await dispatchStructuredJson(
        buildWorkoutPickPrompt(goal, daysCount, level, catalog.map(({ id, name_ar, primary_muscle, equipment }) => ({ id, name_ar, primary_muscle, equipment }))) + dnaBlock,
        0.35,
      );
      let days: Array<{ day_name: string; exercises: unknown[] }> = [];
      let title = `خطة ${goal} (${daysCount} أيام)`;
      if (out.ok && Array.isArray(out.data.days)) {
        title = String(out.data.title ?? title);
        for (const d of out.data.days) {
          const rec = d as Record<string, unknown>;
          const ids = Array.isArray(rec.exercise_ids) ? rec.exercise_ids.map(String) : [];
          // Anti-hallucination gate: keep ONLY IDs present in DB catalog
          const verified = ids.filter((id) => validById.has(id)).map((id) => validById.get(id)!);
          if (verified.length > 0) days.push({ day_name: String(rec.day_name ?? "يوم تمرين"), exercises: verified });
        }
      }
      if (days.length === 0) {
        // Deterministic fallback from catalog so zero hallucination ever happens
        const chunk = Math.max(2, Math.ceil(catalog.length / daysCount));
        for (let i = 0; i < daysCount; i++) {
          const exs = catalog.slice(i * chunk, (i + 1) * chunk);
          if (exs.length > 0) days.push({ day_name: `اليوم ${i + 1}`, exercises: exs });
        }
      }
      return json({ status: "draft", title, days });
    }

    // 12) Nutrition Plan Generator (Mifflin-St Jeor + AI varied Egyptian meals + mandatory disclaimer)
    if (action === "plan/nutrition") {
      const dnaBlock = await loadActiveCoachDnaPromptBlock(db, String(body.coachId ?? userId), ["nutrition", "general"]);
      return json(await buildNutritionDraft(db, {
        goal: String(body.goal ?? "لياقة"),
        weightKg: Number(body.weightKg ?? 0),
        heightCm: Number(body.heightCm ?? 0) || undefined,
        age: Number(body.age ?? 0) || undefined,
        gender: body.gender ? String(body.gender) : undefined,
        trainingDays: Number(body.trainingDays ?? 0) || undefined,
        mealsCount: Number(body.mealsCount ?? 0) || undefined,
        foodSystem: body.foodSystem ? String(body.foodSystem) : undefined,
        budget: body.budget ? String(body.budget) : undefined,
        restrictions: Array.isArray(body.restrictions) ? body.restrictions.map(String) : [],
        coachDnaBlock: dnaBlock,
      }));
    }

    // Unified Role-Aware Multi-Turn Copilot Turn (Coach & Trainee)
    if (action === "copilot/turn") {
      const out = await handleCopilotTurn(db, body, userId, cfg);
      await logAudit(db, {
        userId,
        coachId: String(body.coachId ?? ""),
        traineeId: String((body.focusTrainee as Record<string, unknown> | undefined)?.id ?? ""),
        featureFlag: "copilot_turn",
        promptVersion: cfg.prompt_version,
        latencyMs: Date.now() - startedAt,
        outcome: out.blocked_safety === true ? "blocked_safety" : "ok",
      });
      return json(out);
    }

    // 13 & 17) Real Active Plans Fetch, Draft Commit, Edit Preview -> Apply -> Undo
    if (action === "plan/active") {
      return json(await getActiveTraineePlans(db, String(body.traineeId ?? "")));
    }
    if (action === "plan/commit-workout") {
      const res = await commitWorkoutDraft(db, {
        coachId: String(body.coachId ?? userId),
        traineeId: String(body.traineeId ?? ""),
        title: String(body.title ?? "خطة تمرين"),
        days: Array.isArray(body.days) ? body.days as Array<{ day_name?: string; exercises?: Array<Record<string, unknown>> }> : [],
      });
      return json(res, res.ok ? 200 : 400);
    }
    if (action === "plan/commit-nutrition") {
      const res = await commitNutritionDraft(db, {
        coachId: String(body.coachId ?? userId),
        traineeId: String(body.traineeId ?? ""),
        goal: String(body.goal ?? "لياقة"),
        targetCalories: Number(body.targetCalories ?? 2000),
        targetProteinG: Number(body.targetProteinG ?? 140),
        targetCarbsG: Number(body.targetCarbsG ?? 200),
        targetFatG: Number(body.targetFatG ?? 60),
        meals: Array.isArray(body.meals) ? body.meals as Array<{ title?: string; items?: string[] }> : [],
      });
      return json(res, res.ok ? 200 : 400);
    }
    if (action === "plan/edit-preview") {
      const current = (body.currentPlan ?? {}) as Record<string, unknown>;
      const proposed = (body.proposedPlan ?? {}) as Record<string, unknown>;
      return json(await createPlanDiffRevision(db, {
        planType: body.planType === "nutrition" ? "nutrition" : "workout",
        planId: String(body.planId ?? ""),
        traineeId: String(body.traineeId ?? ""),
        coachId: String(body.coachId ?? userId),
        currentSnapshot: current,
        proposedSnapshot: proposed,
        summaryAr: String(body.summaryAr ?? "معاينة تعديل الخطة"),
      }));
    }
    if (action === "plan/apply") {
      return json(await applyRevision(db, String(body.revisionId ?? ""), String(body.coachId ?? userId)));
    }
    if (action === "plan/undo") {
      return json(await undoRevision(db, String(body.revisionId ?? ""), String(body.coachId ?? userId)));
    }

    // 14) Exercise Alternatives (strictly same muscle & available equipment)
    if (action === "plan/exercise-alternatives") {
      const muscle = String(body.primaryMuscle ?? "").trim().toLowerCase();
      const equip = Array.isArray(body.availableEquipment) ? body.availableEquipment.map(String) : ["dumbbell", "bodyweight", "band"];
      const candidates = await filterExerciseCatalog(db, equip, "advanced", muscle || undefined);
      if (candidates.length === 0) return json({ alternatives: [], message: "مفيش بديل مناسب متاح في المكتبة." });
      const byId = new Map(candidates.map((c) => [c.id, c]));
      const out = await dispatchStructuredJson(
        buildAlternativesRankPrompt(String(body.exerciseName ?? ""), candidates.map(({ id, name_ar, equipment }) => ({ id, name_ar, equipment }))),
        0.3,
      );
      const ranked = out.ok && Array.isArray(out.data.alternatives)
        ? (out.data.alternatives as Array<{ id: string; reason_ar?: string }>)
          .filter((a) => byId.has(String(a.id)))
          .map((a) => ({ ...byId.get(String(a.id))!, reason_ar: String(a.reason_ar ?? "بديل مناسب لنفس العضلة") }))
        : candidates.slice(0, 4).map((c) => ({ ...c, reason_ar: "بديل بنفس العضلة الأساسية بالأدوات المتاحة" }));
      return json({ alternatives: ranked });
    }

    // 15) Metrics Q&A (whitelisted tools only — zero free-form SQL!)
    if (action === "metrics") {
      const question = String(body.question ?? "").trim();
      const out = await dispatchStructuredJson(buildMetricsIntentPrompt(question), 0.1);
      const tool = out.ok ? String(out.data.tool ?? "") : "count_active_trainees";
      const metric = await executeMetricTool(db, tool, (body.coachStats ?? {}) as Record<string, unknown>);
      if (!metric) return json({ error: "unsupported_metric", message: "ممكن توضح الرقم اللي محتاجه؟ (متدربين جدد، نشطون، دخل الشهر، اشتراكات قريبة الانتهاء)" });
      return json(metric);
    }

    // 16) Trainee Lookup by Name (never merges duplicate names!)
    if (action === "trainee-lookup") {
      const query = String(body.query ?? "").trim().toLowerCase();
      const list = Array.isArray(body.trainees) ? body.trainees as Array<{ id: string; name: string; image?: string }> : [];
      const matches = list.filter((t) => String(t.name ?? "").toLowerCase().includes(query)).slice(0, 10);
      return json({
        needs_disambiguation: matches.length > 1,
        matches,
        message: matches.length === 0 ? "مفيش متدرب بالاسم ده" : matches.length > 1 ? "فيه أكتر من متدرب بنفس الاسم، اختار الشخص المقصود:" : "",
      });
    }

    // 17) Voice Intent (preview diff before confirm!)
    if (action === "voice/intent") {
      const transcript = sanitizeForPrompt(body.transcript ?? "", 500);
      const currentPlan = (body.currentPlan ?? {}) as Record<string, unknown>;
      const safety = checkSafetyBeforeFaq(transcript);
      if (!safety.safe) return json({ intent: "blocked_safety", clarification_question: safety.message, is_acute: Boolean(safety.isAcute) });
      const out = await dispatchStructuredJson(buildVoiceIntentPrompt(transcript, currentPlan), 0.15);
      if (!out.ok) return json({ error: out.reason, message: "مش قادر أفهم الأمر دلوقتي، جرّب تاني" }, 502);
      const d = out.data;
      if (d.intent === "ambiguous" && d.clarification_question) {
        return json({ intent: "ambiguous", clarification_question: String(d.clarification_question), transcript });
      }
      const proposed = { ...currentPlan };
      const deltaCal = Number(d.delta_calories ?? 0);
      let planType: "workout" | "nutrition" = "workout";
      if (d.intent === "calorie_delta" && deltaCal !== 0) {
        planType = "nutrition";
        proposed.target_calories = Math.max(1200, (Number(currentPlan.target_calories ?? 2000) || 2000) + deltaCal);
      } else if (d.intent === "remove_exercise" && d.exercise_name) {
        proposed.removed_exercise_name = String(d.exercise_name).trim();
      } else if (d.intent === "add_rest_day") {
        proposed.add_rest_day = true;
        proposed.rest_title = "يوم راحة واستشفاء";
        if (d.note) proposed.note = String(d.note);
      } else if (d.intent === "general_note" && d.note) {
        proposed.note = String(d.note);
      }
      const revision = await createPlanDiffRevision(db, {
        planType,
        planId: String(body.planId ?? ""),
        traineeId: String(body.traineeId ?? ""),
        coachId: String(body.coachId ?? userId),
        currentSnapshot: currentPlan,
        proposedSnapshot: proposed,
        summaryAr: String(d.summary_ar ?? transcript),
      });
      return json({ intent: String(d.intent ?? "general_note"), transcript, revision });
    }

    // 3, 4, 6) Server-Scheduled Digest Reminders (capped at 3 attempts)
    if (action === "reminders/schedule") {
      const reminderType = ["workout", "meal", "appointment", "inactivity"].includes(String(body.type))
        ? String(body.type)
        : "workout";
      const scheduledFor = String(body.scheduledFor ?? new Date(Date.now() + 3_600_000).toISOString());
      const payload = {
        coach_id: String(body.coachId ?? userId),
        trainee_id: String(body.traineeId ?? ""),
        reminder_type: reminderType,
        title: String(body.title ?? "تذكير من الكابتن").slice(0, 120),
        body: String(body.body ?? "").slice(0, 280),
        scheduled_for: scheduledFor,
        deep_link: `teamar://trainee/${String(body.traineeId ?? "")}`,
        status: "scheduled",
        attempts: 0,
      };
      if (db) {
        const { data } = await db.from("ai_reminders_queue").insert(payload).select("id").single();
        return json({ ok: true, id: data?.id ?? null, status: "scheduled" });
      }
      return json({ ok: true, id: null, status: "scheduled" });
    }

    if (action === "reminders/dispatch-due") {
      const cronSecret = (Deno.env.get("CRON_SECRET") ?? "").trim();
      const provided = (req.headers.get("x-cron-secret") ?? "").trim();
      const isCron = Boolean(cronSecret && provided && provided === cronSecret);
      const coachScope = isCron ? undefined : String(body.coachId ?? userId);
      if (!isCron && !coachScope) return json({ error: "unauthorized" }, 401);
      return json(await dispatchDueReminders(db, coachScope));
    }

    // Team-AR x KORVIA AI 2.5 Fusion Endpoints
    if (action === "nutrition/macro-rescue") {
      return json(await computeMacroRescue(db, {
        remainingCalories: Number(body.remainingCalories ?? 450),
        remainingProteinG: Number(body.remainingProteinG ?? 35),
      }));
    }
    if (action === "trainee/explain-exercise") {
      const qSafe = body.question ? sanitizeForPrompt(body.question, 400) : undefined;
      if (qSafe) {
        const safety = checkSafetyBeforeFaq(qSafe);
        if (!safety.safe) {
          return json({
            exercise_name: String(body.exerciseName ?? ""),
            explanation_ar: safety.message,
            blocked_safety: true,
            is_acute: Boolean(safety.isAcute),
          });
        }
      }
      return json(await explainExerciseForTrainee({
        exerciseName: sanitizeForPrompt(body.exerciseName ?? "", 120),
        targetSets: Number(body.targetSets ?? 3),
        targetReps: sanitizeForPrompt(body.targetReps ?? "10-12", 40),
        tempo: sanitizeForPrompt(body.tempo ?? "3-1-2", 20),
        rir: Number(body.rir ?? 2),
        coachTip: sanitizeForPrompt(body.coachTip ?? "", 400),
        question: qSafe,
      }));
    }
    if (action === "change-requests/submit") {
      return json(await handleChangeRequests(db, "submit", body, userId));
    }
    if (action === "change-requests/list") {
      return json(await handleChangeRequests(db, "list", body, userId));
    }
    if (action === "change-requests/resolve") {
      return json(await handleChangeRequests(db, "resolve", body, userId));
    }
    if (action === "coach-dna/list") {
      return json(await handleCoachDnaRules(db, "list", body, String(body.coachId ?? userId)));
    }
    if (action === "coach-dna/upsert") {
      return json(await handleCoachDnaRules(db, "upsert", body, String(body.coachId ?? userId)));
    }
    if (action === "coach-dna/decide") {
      return json(await handleCoachDnaRules(db, "decide", body, String(body.coachId ?? userId)));
    }
    if (action === "coach/friday-triage") {
      const trainees = Array.isArray(body.trainees) ? body.trainees as Array<{ id: string; name: string }> : [];
      return json(await buildFridayTriageDeck(db, String(body.coachId ?? userId), trainees, cfg));
    }

    return json({ error: "unknown_action" }, 404);
  } catch (err) {
    console.error("[ai-gateway] error:", err);
    await logAudit(db, {
      userId,
      featureFlag: requiredFlag ?? action,
      promptVersion: cfg.prompt_version,
      latencyMs: Date.now() - startedAt,
      outcome: "error",
    });
    return json({ error: "internal_error", message: "مش قادر أساعد دلوقتي، جرّب تاني" }, 500);
  }
});
