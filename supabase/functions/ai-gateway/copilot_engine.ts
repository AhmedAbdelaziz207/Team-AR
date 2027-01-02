// Unified Role-Aware Copilot Orchestrator for Team-AR (`copilot/turn`).
// Guarantees:
// 1. Acute medical red-flag check BEFORE any router or LLM call.
// 2. Strict Coach vs Trainee persona isolation (Coach is NEVER addressed as a trainee!).
// 3. Multi-turn conversation history + real team/trainee profile grounding.
// 4. Smart Egyptian-Arabic intent routing returning structured in-chat generative cards.

import type { SupabaseClient } from "https://esm.sh/@supabase/supabase-js@2.45.4";
import {
  computePriorityAlerts,
  computeTraineeStatus,
  computeWeekComparison,
  executeMetricTool,
} from "./analytics_engine.ts";
import type { AiConfigRow } from "./config_and_audit.ts";
import { loadActiveCoachDnaPromptBlock } from "./fusion_engine.ts";
import { dispatchStructuredJson, redactPii } from "./llm_client.ts";
import {
  buildNutritionDraft,
  createPlanDiffRevision,
  filterExerciseCatalog,
  getActiveTraineePlans,
} from "./plans_engine.ts";
import {
  buildAlternativesRankPrompt,
  buildCopilotChatPrompt,
  buildCopilotRouterPrompt,
  buildFaqRephrasePrompt,
  buildSuggestReplyPrompt,
  buildVoiceIntentPrompt,
  buildWorkoutPickPrompt,
} from "./prompts.ts";
import { checkSafetyBeforeFaq, sanitizeForPrompt } from "./security_guard.ts";

interface TraineeBrief {
  id: string;
  name: string;
  goal?: string;
  weight_kg?: number;
  height_cm?: number;
  age?: number;
  gender?: string;
  training_days?: number;
  meals_count?: number;
  food_system?: string;
  pains?: string;
  allergies?: string;
  budget?: string;
  remind_days?: number;
}

function normalizeArabic(s: string): string {
  return s
    .toLowerCase()
    .replace(/[\u064B-\u065F\u0670]/g, "")
    .replace(/[أإآ]/g, "ا")
    .replace(/ة/g, "ه")
    .replace(/ى/g, "ي")
    .trim();
}

function fastIntentMatch(message: string, role: "coach" | "trainee"): string | null {
  const m = normalizeArabic(message);
  if (role === "coach") {
    if (/(مين|من)\s+(اللي\s+)?(متوقف|غايب|نايم|محتاج|متاخر|مقصر|بعيد)|متدربين متوقف|اولويات المتابع|حالات الغياب|محتاجين متابعه/.test(m)) return "priority_alerts";
    if (/(ملخص|تقرير)\s*(ال)?(اسبوع|فريق|شهر|متدربين)/.test(m) && !/(التزام|قارن)/.test(m)) return "weekly_summary";
    if (/(دخل|ايراد|فلوس|اشتراك|جدد|جديد|كم متدرب|كام متدرب|عدد المتدربين|قرب ينتهي|تنتهي)/.test(m)) return "metrics";
    if (/(خطه تمرين|جدول تمرين|برنامج تمرين|اعمل تمرين|ابني تمرين|صمم تمرين)/.test(m)) return "workout_plan";
    if (/(خطه تغذيه|نظام اكل|دايت|سعرات|وجبات|خطه اكل)/.test(m)) return "nutrition_plan";
    if (/(زود|قلل|نقص|شيل|احذف|ضيف يوم راحه|غير السعرات)/.test(m)) return "plan_edit";
    if (/(اقترح رد|رساله متابعه|اكتب رساله|باسلوبي|رد عليه)/.test(m)) return "suggest_reply";
    if (/(بديل|مفيش ادوات|معنديش جهاز|بدل تمرين)/.test(m)) return "exercise_alternatives";
    if (/(التزام|قارن|حاله|مستواه|اخباره)\s+\S/.test(m)) return "trainee_status";
  } else {
    if (/(التزامي|مستوايا|ملخص اسبوعي|قارن)/.test(m)) return "trainee_status";
    if (/(بديل|مفيش ادوات|معنديش جهاز|بدل تمرين)/.test(m)) return "exercise_alternatives";
  }
  return null;
}

function fastMetricTool(message: string): string {
  const m = normalizeArabic(message);
  if (/(دخل|ايراد|فلوس|مبيعات)/.test(m)) return "revenue_this_month";
  if (/(جدد|جديد)/.test(m)) return "count_new_trainees";
  if (/(تنتهي|ينتهي|قريب الانتهاء|تجديد)/.test(m)) return "expiring_soon_trainees";
  if (/(متوقف|غايب|نايم)/.test(m)) return "inactive_trainees";
  if (/(معلق|متابعات)/.test(m)) return "pending_checkins";
  return "count_active_trainees";
}

function parseRestrictions(raw?: string): string[] {
  if (!raw) return [];
  const clean = raw.trim();
  if (!clean || /^(لا|لا يوجد|مفيش|none|no|-)$/i.test(clean)) return [];
  return clean.split(/[,،/+\n]+/).map((s) => s.trim()).filter((s) => s.length >= 2);
}

function filterOutPainConflicts<T extends { name_ar: string; primary_muscle: string }>(
  catalog: T[],
  painsRaw?: string,
): T[] {
  const pains = normalizeArabic(painsRaw ?? "");
  if (!pains || /^(لا|لا يوجد|مفيش|none|no|-)$/.test(pains)) return catalog;
  return catalog.filter((ex) => {
    const n = normalizeArabic(ex.name_ar);
    if (pains.includes("ركب") && /(سكوات|قفز|طعن)/.test(n)) return false;
    if (/(ضهر|ظهر|اسفل الظهر|انزلاق)/.test(pains) && /(ديدلفت|انحناء بالبار|تجديف بالبار)/.test(n)) return false;
    if (pains.includes("كتف") && /(فوق الراس|بالبار خلف)/.test(n)) return false;
    return true;
  });
}

function findTraineesByName(trainees: TraineeBrief[], query: string): TraineeBrief[] {
  const q = normalizeArabic(query);
  if (q.length < 2) return [];
  return trainees.filter((t) => normalizeArabic(t.name).includes(q)).slice(0, 8);
}

function detectTraineeInMessage(trainees: TraineeBrief[], message: string): TraineeBrief[] {
  const m = normalizeArabic(message);
  const hits: TraineeBrief[] = [];
  for (const t of trainees) {
    const normName = normalizeArabic(t.name);
    if (normName.length >= 3 && m.includes(normName)) {
      hits.push(t);
      continue;
    }
    const first = normName.split(/\s+/)[0] ?? "";
    if (first.length >= 3 && new RegExp(`(?:ل|مع|عن|بتاع|ال)?\\s*${first}(?:\\s|$)`).test(m)) {
      hits.push(t);
    }
  }
  return hits.slice(0, 6);
}

export async function handleCopilotTurn(
  db: SupabaseClient | null,
  body: Record<string, unknown>,
  userId: string,
  cfg: AiConfigRow,
): Promise<Record<string, unknown>> {
  const role: "coach" | "trainee" = String(body.role ?? "").toLowerCase() === "coach" ? "coach" : "trainee";
  const coachId = String(body.coachId ?? (role === "coach" ? userId : "admin")).trim();
  const displayName = sanitizeForPrompt(body.displayName ?? "", 80);
  const message = sanitizeForPrompt(body.message ?? "", 1000);
  const faqMode = role === "trainee" && body.faqMode === true;

  if (!message) {
    return {
      answer: role === "coach" ? "أمرني يا كابتن، عايز تسأل عن إيه؟" : "أهلاً بيك، حابب تسأل عن إيه النهارده؟",
      intent: "chat",
      card_type: "none",
    };
  }

  // 1) Acute safety & medical block ALWAYS runs FIRST
  const safety = checkSafetyBeforeFaq(message);
  if (!safety.safe) {
    return {
      answer: safety.message,
      intent: "blocked_safety",
      card_type: "none",
      blocked_safety: true,
      is_acute: Boolean(safety.isAcute),
    };
  }

  // Optional trainee-only FAQ mode (never shown to coaches!)
  if (faqMode) {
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
      return {
        answer: "مش متأكد من الإجابة دي، هسأل الكابتن ويرد عليك قريباً.",
        intent: "faq",
        card_type: "none",
        escalated: true,
      };
    }
    const rephrased = await dispatchStructuredJson(buildFaqRephrasePrompt(message, String(match.answer)), 0.3);
    return {
      answer: rephrased.ok && String(rephrased.data.answer ?? "").trim()
        ? String(rephrased.data.answer)
        : String(match.answer),
      intent: "faq",
      card_type: "none",
      source_faq_id: match.id,
    };
  }

  const rawHistory = Array.isArray(body.history) ? body.history : [];
  const history = rawHistory
    .filter((h): h is Record<string, unknown> => Boolean(h && typeof h === "object"))
    .slice(-10)
    .map((h) => ({
      role: String(h.role ?? "user") === "assistant" ? "assistant" : "user",
      text: sanitizeForPrompt(h.text ?? "", 400),
    }))
    .filter((h) => h.text.length > 0);

  const trainees: TraineeBrief[] = Array.isArray(body.trainees)
    ? body.trainees
      .filter((t): t is Record<string, unknown> => Boolean(t && typeof t === "object" && t.id))
      .slice(0, 120)
      .map((t) => ({
        id: String(t.id),
        name: sanitizeForPrompt(t.name ?? "", 80),
        goal: t.goal ? String(t.goal) : undefined,
        weight_kg: Number(t.weight_kg ?? 0) || undefined,
        height_cm: Number(t.height_cm ?? 0) || undefined,
        age: Number(t.age ?? 0) || undefined,
        gender: t.gender ? String(t.gender) : undefined,
        training_days: Number(t.training_days ?? 0) || undefined,
        meals_count: Number(t.meals_count ?? 0) || undefined,
        food_system: t.food_system ? String(t.food_system) : undefined,
        pains: t.pains ? String(t.pains) : undefined,
        allergies: t.allergies ? String(t.allergies) : undefined,
        budget: t.budget ? String(t.budget) : undefined,
        remind_days: t.remind_days != null ? Number(t.remind_days) : undefined,
      }))
    : [];

  let focusTrainee: TraineeBrief | null = (body.focusTrainee && typeof body.focusTrainee === "object")
    ? {
      id: String((body.focusTrainee as Record<string, unknown>).id ?? ""),
      name: sanitizeForPrompt((body.focusTrainee as Record<string, unknown>).name ?? "", 80),
      goal: (body.focusTrainee as Record<string, unknown>).goal ? String((body.focusTrainee as Record<string, unknown>).goal) : undefined,
      weight_kg: Number((body.focusTrainee as Record<string, unknown>).weight_kg ?? 0) || undefined,
      height_cm: Number((body.focusTrainee as Record<string, unknown>).height_cm ?? 0) || undefined,
      age: Number((body.focusTrainee as Record<string, unknown>).age ?? 0) || undefined,
      gender: (body.focusTrainee as Record<string, unknown>).gender ? String((body.focusTrainee as Record<string, unknown>).gender) : undefined,
      training_days: Number((body.focusTrainee as Record<string, unknown>).training_days ?? 0) || undefined,
      meals_count: Number((body.focusTrainee as Record<string, unknown>).meals_count ?? 0) || undefined,
      food_system: (body.focusTrainee as Record<string, unknown>).food_system ? String((body.focusTrainee as Record<string, unknown>).food_system) : undefined,
      pains: (body.focusTrainee as Record<string, unknown>).pains ? String((body.focusTrainee as Record<string, unknown>).pains) : undefined,
      allergies: (body.focusTrainee as Record<string, unknown>).allergies ? String((body.focusTrainee as Record<string, unknown>).allergies) : undefined,
      budget: (body.focusTrainee as Record<string, unknown>).budget ? String((body.focusTrainee as Record<string, unknown>).budget) : undefined,
      remind_days: (body.focusTrainee as Record<string, unknown>).remind_days != null ? Number((body.focusTrainee as Record<string, unknown>).remind_days) : undefined,
    }
    : null;
  if (focusTrainee && !focusTrainee.id) focusTrainee = null;

  const coachStats = (body.coachStats && typeof body.coachStats === "object")
    ? body.coachStats as Record<string, unknown>
    : {};

  // 2) Route Intent (LLM router + fast deterministic backup)
  const fastIntent = fastIntentMatch(message, role);
  const routerRes = await dispatchStructuredJson(
    buildCopilotRouterPrompt({
      role,
      message,
      history,
      hasFocusTrainee: Boolean(focusTrainee),
      focusTraineeName: focusTrainee?.name ?? "",
    }),
    0.1,
  );
  const rData = routerRes.ok ? routerRes.data : {};
  let intent = String(rData.intent ?? fastIntent ?? "chat").trim().toLowerCase();
  if (intent === "chat" && fastIntent) intent = fastIntent;

  // Enforce role boundaries on server
  const coachOnlyIntents = new Set([
    "priority_alerts",
    "weekly_summary",
    "metrics",
    "lookup_trainee",
    "workout_plan",
    "nutrition_plan",
    "plan_edit",
    "suggest_reply",
  ]);
  if (role === "trainee" && coachOnlyIntents.has(intent)) {
    intent = "chat";
  }

  // Auto-resolve trainee mentioned by name for Coach
  if (role === "coach" && !focusTrainee && trainees.length > 0) {
    const queryStr = String(rData.trainee_query ?? "").trim();
    const matched = queryStr
      ? findTraineesByName(trainees, queryStr)
      : detectTraineeInMessage(trainees, message);
    if (matched.length === 1) {
      focusTrainee = matched[0];
    } else if (
      matched.length > 1 &&
      ["trainee_status", "lookup_trainee", "workout_plan", "nutrition_plan", "plan_edit", "suggest_reply"].includes(intent)
    ) {
      return {
        answer: "فيه أكتر من متدرب بنفس الاسم، اختار المتدرب المقصود عشان أكمل بدقة:",
        intent: "lookup_trainee",
        card_type: "disambiguate",
        card_payload: { matches: matched.map((t) => ({ id: t.id, name: t.name })) },
      };
    }
  }

  const dnaBlock = await loadActiveCoachDnaPromptBlock(
    db,
    coachId,
    ["communication", "training", "nutrition", "general"],
  );

  // 3) Execute Tool Based on Intent
  if (intent === "priority_alerts" && role === "coach") {
    const alerts = await computePriorityAlerts(db, trainees.map((t) => ({ id: t.id, name: t.name })), cfg);
    return {
      answer: alerts.length === 0
        ? "تمام يا كابتن، مفيش متدربين موقوفين أو متأخرين حالياً بناءً على آخر سجلات التمرين."
        : `دول أهم ${alerts.length} حالات محتاجين متابعة منك دلوقتي يا كابتن (اضغط على أي اسم للتركيز عليه):`,
      intent,
      card_type: "alerts",
      card_payload: { alerts },
    };
  }

  if (intent === "weekly_summary" && role === "coach") {
    const statuses = await Promise.all(
      trainees.slice(0, 20).map((t) => computeTraineeStatus(db, t.id, t.name, cfg)),
    );
    const avgAdherence = statuses.length
      ? Math.round(statuses.reduce((s, x) => s + x.adherence_pct, 0) / statuses.length)
      : 0;
    const stalled = statuses.filter((x) => x.days_inactive >= cfg.medium_risk_days).map((x) => x.trainee_name);
    const progressed = statuses.filter((x) => x.adherence_pct >= 75).map((x) => x.trainee_name);
    const summaryText = `متوسط التزام الأسبوع: ${avgAdherence}% (${statuses.length} متدرب). المتقدمون: ${progressed.length} · يحتاجون متابعة: ${stalled.length}.`;
    return {
      answer: `ده ملخص أداء فريقك يا كابتن لآخر 7 أيام:`,
      intent,
      card_type: "weekly_summary",
      card_payload: {
        week_start: new Date(Date.now() - 6 * 86_400_000).toISOString().slice(0, 10),
        avg_adherence_pct: avgAdherence,
        total_trainees: statuses.length,
        progressed,
        stalled,
        summary_text: summaryText,
      },
    };
  }

  if (intent === "metrics" && role === "coach") {
    const tool = String(rData.metric_tool ?? "").trim() || fastMetricTool(message);
    const metric = await executeMetricTool(db, tool, coachStats);
    if (metric) {
      return {
        answer: `ده الرقم الفعلي من بيانات فريقك يا كابتن:`,
        intent,
        card_type: "metric",
        card_payload: metric,
      };
    }
  }

  if (intent === "lookup_trainee" && role === "coach") {
    const q = String(rData.trainee_query ?? message).trim();
    const matches = focusTrainee ? [focusTrainee] : findTraineesByName(trainees, q);
    if (matches.length === 0) {
      return {
        answer: "ملقتش متدرب بالاسم ده في قائمتك الحالية. ممكن تكتب الاسم بالكامل أو تختاره من الزر اللي فوق؟",
        intent,
        card_type: "none",
      };
    }
    if (matches.length > 1) {
      return {
        answer: "فيه أكتر من متدرب مطابق للاسم ده، اختار المقصود:",
        intent,
        card_type: "disambiguate",
        card_payload: { matches: matches.map((t) => ({ id: t.id, name: t.name })) },
      };
    }
    const target = matches[0];
    const [status, comparison] = await Promise.all([
      computeTraineeStatus(db, target.id, target.name, cfg),
      computeWeekComparison(db, target.id),
    ]);
    return {
      answer: `تمام يا كابتن، فتحتلك ملف «${target.name}» ودي حالته الحالية:`,
      intent: "trainee_status",
      card_type: "trainee_status",
      selected_trainee: target,
      card_payload: { status, comparison },
    };
  }

  if (intent === "trainee_status") {
    const targetId = role === "trainee" ? userId : (focusTrainee?.id ?? "");
    const targetName = role === "trainee" ? (displayName || "أدائي") : (focusTrainee?.name ?? "");
    if (!targetId) {
      return {
        answer: "اختار المتدرب الأول من «اختيار متدرب» فوق أو اكتب اسمه عشان أعرضلك التزامه ووجباته بدقة.",
        intent,
        card_type: "none",
      };
    }
    const [status, comparison] = await Promise.all([
      computeTraineeStatus(db, targetId, targetName, cfg),
      computeWeekComparison(db, targetId),
    ]);
    return {
      answer: role === "coach"
        ? `دي حالة «${targetName}» الفعلية من سجلات التمرين والوجبات:`
        : "ده ملخص التزامك الفعلي ومقارنتك بالأسبوع اللي فات:",
      intent,
      card_type: "trainee_status",
      ...(role === "coach" && focusTrainee ? { selected_trainee: focusTrainee } : {}),
      card_payload: { status, comparison },
    };
  }

  if (intent === "workout_plan" && role === "coach") {
    const explicitDays = Number(rData.days_per_week ?? 0);
    const days = explicitDays >= 2 && explicitDays <= 6 ? explicitDays : (focusTrainee?.training_days ?? 0);
    const goal = String(rData.goal ?? "").trim() || (focusTrainee?.goal ?? "").trim();
    const level = String(rData.level ?? "").trim() || "beginner";
    if (!focusTrainee && (days === 0 || !goal)) {
      return {
        answer: "قبل ما أختار التمارين عشوائي، حدد المتدرب أو أدخل الهدف وعدد الأيام هنا عشان أبني خطة مظبوطة على ملفه:",
        intent,
        card_type: "missing_plan_inputs",
        card_payload: { plan_type: "workout", missing_fields: ["trainee", "goal", "days_per_week"] },
      };
    }
    const useDays = days >= 2 ? days : 3;
    const useGoal = goal || "لياقة عامة";
    const equip = ["dumbbell", "bodyweight", "barbell", "machine", "band"];
    const rawCatalog = await filterExerciseCatalog(db, equip, level === "beginner" ? "intermediate" : level);
    const catalog = filterOutPainConflicts(rawCatalog, focusTrainee?.pains);
    if (catalog.length === 0) {
      return { answer: "مفيش تمارين مطابقة في الكتالوج حالياً بعد فلترة الإصابات.", intent, card_type: "none" };
    }
    const validById = new Map(catalog.map((c) => [c.id, c]));
    const out = await dispatchStructuredJson(
      buildWorkoutPickPrompt(
        useGoal,
        useDays,
        level,
        catalog.map(({ id, name_ar, primary_muscle, equipment }) => ({ id, name_ar, primary_muscle, equipment })),
      ) + dnaBlock + (focusTrainee?.pains ? `\nتجنب أي تمرين يضغط على: ${focusTrainee.pains}\n` : ""),
      0.35,
    );
    const outDays: Array<{ day_name: string; exercises: unknown[] }> = [];
    let title = `خطة ${useGoal}${focusTrainee?.name ? ` - ${focusTrainee.name}` : ""} (${useDays} أيام)`;
    if (out.ok && Array.isArray(out.data.days)) {
      title = String(out.data.title ?? title);
      for (const d of out.data.days) {
        const rec = d as Record<string, unknown>;
        const ids = Array.isArray(rec.exercise_ids) ? rec.exercise_ids.map(String) : [];
        const verified = ids.filter((id) => validById.has(id)).map((id) => validById.get(id)!);
        if (verified.length > 0) outDays.push({ day_name: String(rec.day_name ?? "يوم تمرين"), exercises: verified });
      }
    }
    if (outDays.length === 0) {
      const chunk = Math.max(3, Math.ceil(catalog.length / useDays));
      for (let i = 0; i < useDays; i++) {
        const exs = catalog.slice(i * chunk, (i + 1) * chunk);
        if (exs.length > 0) outDays.push({ day_name: `اليوم ${i + 1}`, exercises: exs });
      }
    }
    return {
      answer: focusTrainee
        ? `جهّزت مسودة تمرين مبنية على ملف «${focusTrainee.name}»${focusTrainee.pains ? ` (بعد استبعاد تعارضات: ${focusTrainee.pains})` : ""}. راجعها أو عدّل المعطيات قبل الإسناد:`
        : `دي مسودة تمرين (${useDays} أيام للهدف ${useGoal}) — اختار متدرب أو عدّل المعطيات قبل الإسناد:`,
      intent,
      card_type: "workout_draft",
      ...(focusTrainee ? { selected_trainee: focusTrainee } : {}),
      card_payload: { status: "draft", title, days: outDays },
    };
  }

  if (intent === "nutrition_plan" && role === "coach") {
    const explicitW = Number(rData.weight_kg ?? 0);
    const weightKg = explicitW >= 40 && explicitW <= 200 ? explicitW : (focusTrainee?.weight_kg ?? 0);
    const goal = String(rData.goal ?? "").trim() || (focusTrainee?.goal ?? "").trim();
    if (!weightKg) {
      return {
        answer: "مش هخمن وزن وهمي! اختار متدرب من فوق (هسحب وزنه وطوله وسنه وحساسياته تلقائياً) أو عدّل المعطيات هنا:",
        intent,
        card_type: "missing_plan_inputs",
        card_payload: { plan_type: "nutrition", missing_fields: ["weight_kg", "goal"] },
      };
    }
    const draft = await buildNutritionDraft(db, {
      goal: goal || "تخسيس",
      weightKg,
      heightCm: focusTrainee?.height_cm,
      age: focusTrainee?.age,
      gender: focusTrainee?.gender,
      trainingDays: focusTrainee?.training_days,
      mealsCount: focusTrainee?.meals_count,
      foodSystem: focusTrainee?.food_system,
      budget: focusTrainee?.budget,
      restrictions: parseRestrictions(focusTrainee?.allergies),
      coachDnaBlock: dnaBlock,
    });
    const methodLabel = draft.calculation_method === "mifflin_st_jeor"
      ? "معادلة Mifflin-St Jeor الدقيقة (وزن + طول + سن + أيام تمرين)"
      : "تقدير بالوزن (الطول أو السن غير مسجل بالملف)";
    return {
      answer: `جهّزت مسودة تغذية لـ «${focusTrainee?.name ?? "المتدرب"}» باستخدام ${methodLabel}. تقدر تعتمدها أو تعدّل المعطيات:`,
      intent,
      card_type: "nutrition_draft",
      ...(focusTrainee ? { selected_trainee: focusTrainee } : {}),
      card_payload: draft,
    };
  }

  if (intent === "plan_edit" && role === "coach") {
    if (!focusTrainee) {
      return {
        answer: "اختار المتدرب اللي عايز تعدّل خطته الأول عشان أعرضلك معاينة قبل وبعد التعديل الحقيقي.",
        intent,
        card_type: "none",
      };
    }
    const active = await getActiveTraineePlans(db, focusTrainee.id);
    const diet = active.diet_plan as Record<string, unknown> | null;
    const planId = String(diet?.id ?? (active.workouts[0]?.id ?? ""));
    const currentSnapshot: Record<string, unknown> = diet
      ? {
        target_calories: Number(diet.target_calories ?? 2000),
        target_protein: Number(diet.target_protein ?? 140),
        target_carbs: Number(diet.target_carbs ?? 200),
        target_fats: Number(diet.target_fats ?? 60),
      }
      : { goal: focusTrainee.goal ?? "لياقة", target_calories: 2000 };
    const out = await dispatchStructuredJson(buildVoiceIntentPrompt(message, currentSnapshot), 0.15);
    if (!out.ok || (out.data.intent === "ambiguous" && out.data.clarification_question)) {
      return {
        answer: String(out.ok ? out.data.clarification_question : "ممكن توضح التعديل المطلوب بالأرقام أو اسم التمرين؟"),
        intent: "plan_edit",
        card_type: "none",
      };
    }
    const d = out.data;
    const proposed = { ...currentSnapshot };
    let planType: "workout" | "nutrition" = "workout";
    const deltaCal = Number(d.delta_calories ?? 0);
    if (d.intent === "calorie_delta" && deltaCal !== 0) {
      planType = "nutrition";
      proposed.target_calories = Math.max(1200, (Number(currentSnapshot.target_calories ?? 2000) || 2000) + deltaCal);
    } else if (d.intent === "remove_exercise" && d.exercise_name) {
      proposed.removed_exercise_name = String(d.exercise_name).trim();
    } else if (d.intent === "add_rest_day") {
      proposed.add_rest_day = true;
      proposed.rest_title = "يوم راحة واستشفاء";
    } else if (d.note) {
      proposed.note = String(d.note);
    }
    const revision = await createPlanDiffRevision(db, {
      planType,
      planId,
      traineeId: focusTrainee.id,
      coachId,
      currentSnapshot,
      proposedSnapshot: proposed,
      summaryAr: String(d.summary_ar ?? message),
    });
    return {
      answer: `دي معاينة التعديل على خطة «${focusTrainee.name}» قبل ما يُطبّق فعلياً:`,
      intent,
      card_type: "plan_diff",
      selected_trainee: focusTrainee,
      card_payload: revision,
    };
  }

  if (intent === "suggest_reply" && role === "coach") {
    const traineeData = redactPii((focusTrainee ?? { note: "متدرب عام" }) as Record<string, unknown>);
    const convo = history.slice(-6).map((h) => ({ role: h.role === "assistant" ? "coach" : "trainee", text: h.text }));
    const out = await dispatchStructuredJson(
      buildSuggestReplyPrompt("auto", traineeData, convo) + dnaBlock,
      0.55,
      (d) => Array.isArray(d.replies) && d.replies.length > 0,
    );
    if (!out.ok) {
      return { answer: "مش قادر أجهز اقتراحات دلوقتي، جرّب تاني بعد ثواني.", intent, card_type: "none" };
    }
    return {
      answer: focusTrainee
        ? `دول 3 اقتراحات رسائل لـ «${focusTrainee.name}» بأسلوبك — اضغط نسخ لأي واحدة:`
        : "دول 3 اقتراحات رسائل بأسلوبك:",
      intent,
      card_type: "reply_suggestions",
      card_payload: { replies: out.data.replies },
    };
  }

  if (intent === "exercise_alternatives") {
    const muscle = String(rData.primary_muscle ?? "").trim().toLowerCase();
    const exerciseName = sanitizeForPrompt(rData.exercise_name ?? message, 120);
    const candidates = await filterExerciseCatalog(db, ["dumbbell", "bodyweight", "band"], "advanced", muscle || undefined);
    if (candidates.length === 0) {
      return { answer: "ملقتش بدائل مطابقة في المكتبة حالياً.", intent, card_type: "none" };
    }
    const byId = new Map(candidates.map((c) => [c.id, c]));
    const out = await dispatchStructuredJson(
      buildAlternativesRankPrompt(exerciseName, candidates.map(({ id, name_ar, equipment }) => ({ id, name_ar, equipment }))),
      0.3,
    );
    const ranked = out.ok && Array.isArray(out.data.alternatives)
      ? (out.data.alternatives as Array<{ id: string; reason_ar?: string }>)
        .filter((a) => byId.has(String(a.id)))
        .map((a) => ({ ...byId.get(String(a.id))!, reason_ar: String(a.reason_ar ?? "بديل مناسب لنفس العضلة") }))
      : candidates.slice(0, 4).map((c) => ({ ...c, reason_ar: "بديل بنفس العضلة بالأدوات المتاحة" }));
    return {
      answer: "دي أنسب البدائل المتاحة من الكتالوج المعتمد:",
      intent,
      card_type: "alternatives",
      card_payload: { alternatives: ranked },
    };
  }

  // 4) Grounded, Role-Aware Multi-Turn General Chat
  let liveContext: Record<string, unknown>;
  if (role === "coach") {
    liveContext = {
      role: "coach",
      coach_name: displayName,
      team_stats: coachStats,
      team_count: trainees.length,
      sample_trainees: trainees.slice(0, 25).map((t) => ({ name: t.name, goal: t.goal, weight_kg: t.weight_kg, remind_days: t.remind_days })),
      ...(focusTrainee ? { focused_trainee: redactPii(focusTrainee) } : {}),
    };
  } else {
    const active = userId ? await getActiveTraineePlans(db, userId) : { diet_plan: null, workouts: [] };
    liveContext = {
      role: "trainee",
      trainee_profile: focusTrainee ? redactPii(focusTrainee) : {},
      active_diet_plan: active.diet_plan,
      active_workouts: active.workouts.slice(0, 5),
    };
  }

  const chatRes = await dispatchStructuredJson(
    buildCopilotChatPrompt({
      role,
      displayName,
      message,
      history,
      context: liveContext,
    }) + dnaBlock,
    0.45,
  );
  if (!chatRes.ok) {
    return { answer: "مش قادر أرد دلوقتي، جرّب تاني بعد ثواني.", intent: "chat", card_type: "none" };
  }
  return {
    answer: String(chatRes.data.answer ?? "ممكن توضح سؤالك أكتر؟"),
    intent: "chat",
    card_type: "none",
  };
}
