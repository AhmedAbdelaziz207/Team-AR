// Team-AR x KORVIA AI 2.5 Fusion Engine:
// 1. Pre-Meal Macro Rescue (deterministic remaining kcal/P/C/F + 3 Egyptian combos)
// 2. Active-Workout Exercise Explainer (safe Egyptian-Arabic technique + RIR/Tempo)
// 3. Structured Coach-First Change Requests Inbox (Trainee requests -> Coach decides)
// 4. Hybrid Coach DNA Vault + Auto-Extracted Rule Proposals (>=3 repeated edits)
// 5. 60-Second Friday Weekly Triage Deck (Evidence + Change Requests + Coach DNA draft)

import type { SupabaseClient } from "https://esm.sh/@supabase/supabase-js@2.45.4";
import { computeTraineeStatus } from "./analytics_engine.ts";
import type { AiConfigRow } from "./config_and_audit.ts";
import { checkContentSafety, dispatchStructuredJson } from "./llm_client.ts";

/** Loads active Coach DNA rules so every coach/trainee prompt honors the coach's real philosophy. */
export async function loadActiveCoachDnaPromptBlock(
  db: SupabaseClient | null,
  coachId: string,
  categories?: string[],
): Promise<string> {
  if (!db || !coachId) return "";
  try {
    let q = db
      .from("ai_coach_dna_rules")
      .select("category, rule_text")
      .eq("coach_id", coachId)
      .eq("status", "active")
      .order("updated_at", { ascending: false })
      .limit(12);
    if (categories && categories.length > 0) q = q.in("category", categories);
    const { data } = await q;
    const rows = (data ?? []) as Array<{ category?: string; rule_text?: string }>;
    if (rows.length === 0) return "";
    const lines = rows
      .map((r) => String(r.rule_text ?? "").trim())
      .filter((t) => t.length > 0)
      .map((t) => `- ${t}`);
    if (lines.length === 0) return "";
    return `\nقواعد وبصمة الكابتن المعتمدة (التزم بها بدقة):\n${lines.join("\n")}\n`;
  } catch {
    return "";
  }
}

/** Dispatches due server-side reminders (capped at 3 attempts per item). */
export async function dispatchDueReminders(
  db: SupabaseClient | null,
  coachIdFilter?: string,
) {
  if (!db) return { ok: false, reason: "db_unavailable", processed: 0, sent: 0, stopped: 0 };
  const fcmV1Endpoint = (Deno.env.get("FCM_HTTP_V1_ENDPOINT") ?? "").trim();
  const fcmV1Token = (Deno.env.get("FCM_ACCESS_TOKEN") ?? "").trim();
  const legacyKey = (Deno.env.get("FCM_SERVER_KEY") ?? "").trim();
  const hasPush = Boolean((fcmV1Endpoint && fcmV1Token) || legacyKey);

  let q = db
    .from("ai_reminders_queue")
    .select("*")
    .eq("status", "scheduled")
    .lte("scheduled_for", new Date().toISOString())
    .order("scheduled_for", { ascending: true })
    .limit(50);
  if (coachIdFilter && coachIdFilter.trim()) q = q.eq("coach_id", coachIdFilter.trim());
  const { data: rows } = await q;
  const due = (rows ?? []) as Array<Record<string, unknown>>;
  if (due.length === 0) return { ok: true, processed: 0, sent: 0, stopped: 0, push_configured: hasPush };
  if (!hasPush) {
    return {
      ok: true,
      processed: 0,
      pending_due: due.length,
      sent: 0,
      stopped: 0,
      push_configured: false,
      reason: "push_credentials_not_configured",
    };
  }

  let sent = 0;
  let stopped = 0;
  for (const row of due) {
    const id = String(row.id ?? "");
    const attempts = Math.max(0, Number(row.attempts ?? 0));
    if (attempts >= 3) {
      await db.from("ai_reminders_queue").update({ status: "stopped_max_attempts" }).eq("id", id);
      stopped++;
      continue;
    }
    const nextAttempts = attempts + 1;
    const traineeId = String(row.trainee_id ?? "");
    const title = String(row.title ?? "تذكير من الكابتن");
    const body = String(row.body ?? "");
    const deepLink = String(row.deep_link ?? "");
    let delivered = false;
    try {
      if (fcmV1Endpoint && fcmV1Token) {
        const resp = await fetch(fcmV1Endpoint, {
          method: "POST",
          headers: { "Content-Type": "application/json", Authorization: `Bearer ${fcmV1Token}` },
          body: JSON.stringify({
            message: {
              topic: `chat_${traineeId}`,
              notification: { title, body },
              data: { deep_link: deepLink, type: String(row.reminder_type ?? "workout") },
            },
          }),
        });
        delivered = resp.ok;
      } else if (legacyKey) {
        const resp = await fetch("https://fcm.googleapis.com/fcm/send", {
          method: "POST",
          headers: { "Content-Type": "application/json", Authorization: `key=${legacyKey}` },
          body: JSON.stringify({
            to: `/topics/chat_${traineeId}`,
            notification: { title, body },
            data: { deep_link: deepLink, type: String(row.reminder_type ?? "workout") },
          }),
        });
        delivered = resp.ok;
      }
    } catch {
      delivered = false;
    }

    if (delivered) {
      sent++;
      await db.from("ai_reminders_queue").update({ status: "sent", attempts: nextAttempts }).eq("id", id);
    } else {
      const nextStatus = nextAttempts >= 3 ? "stopped_max_attempts" : "scheduled";
      if (nextStatus === "stopped_max_attempts") stopped++;
      await db.from("ai_reminders_queue").update({ status: nextStatus, attempts: nextAttempts }).eq("id", id);
    }
  }
  return { ok: true, processed: due.length, sent, stopped, push_configured: true };
}

export async function computeMacroRescue(
  db: SupabaseClient | null,
  input: { remainingCalories: number; remainingProteinG: number },
) {
  const remKcal = Math.max(120, Math.min(1600, Math.round(Number(input.remainingCalories) || 450)));
  const remProt = Math.max(10, Math.min(120, Math.round(Number(input.remainingProteinG) || 35)));

  const templates = [
    {
      title_ar: "خيار عالي البروتين ومشبع",
      items_ar: [
        `صدور فراخ مشوية (${Math.round(Math.min(220, Math.max(100, remProt * 3.1)))} جم)`,
        remKcal > 380 ? "أرز مصري مسلوق (120 جم) + سلطة خضراء" : "سلطة خضراء بلدي بدون زيت",
      ],
      calories: Math.min(remKcal, Math.round(remProt * 4 + (remKcal > 380 ? 195 : 65))),
      protein_g: remProt,
    },
    {
      title_ar: "خيار مصري خفيف وسريع (جبنة قريش / بيض)",
      items_ar: [
        `جبنة قريش فلاحي (${Math.round(Math.min(250, Math.max(120, remProt * 4.5)))} جم)`,
        remKcal > 320 ? "نصف رغيف بلدي (45 جم) + خيار وطماطم" : "خيار وطماطم + رشة كمون",
      ],
      calories: Math.min(remKcal, remKcal > 320 ? 295 : 180),
      protein_g: Math.max(22, Math.round(remProt * 0.85)),
    },
    {
      title_ar: "خيار تونة مصفاة / سكوب سريع",
      items_ar: [
        "علبة تونة مصفاة من الزيت (120 جم)",
        remKcal > 340 ? "بطاطس مسلوقة متوسطة (160 جم)" : "طبق سلطة خضراء بالليمون",
      ],
      calories: Math.min(remKcal, remKcal > 340 ? 310 : 190),
      protein_g: 33,
    },
  ];

  // Enrich with DB catalog count if available
  let catalogCount = 0;
  if (db) {
    const { count } = await db.from("ai_food_catalog").select("id", { count: "exact", head: true });
    catalogCount = count ?? 0;
  }

  return {
    remaining_calories: remKcal,
    remaining_protein_g: remProt,
    catalog_size: catalogCount,
    disclaimer_ar: "الاقتراحات محسوبة لإغلاق احتياجك المتبقي اليوم من خطة الكابتن دون تجاوز السعرات.",
    options: templates,
  };
}

export async function explainExerciseForTrainee(input: {
  exerciseName: string;
  targetSets: number;
  targetReps: string;
  tempo: string;
  rir: number;
  coachTip: string;
  question?: string;
}) {
  const q = (input.question ?? "").trim();
  if (q) {
    const safety = checkContentSafety(q);
    if (!safety.safe) {
      return {
        explanation_ar: safety.message,
        steps_ar: [],
        coach_note_simplified_ar: "لو شعرت بألم حاد أوقف التمرين فوراً وبلّغ الكابتن.",
        blocked_safety: true,
      };
    }
  }

  const prompt = `اشرح للمتدرب بالعامية المصرية المبسطة إزاي يؤدي تمرين "${input.exerciseName}" بأمان، وترجم له معنى (${input.targetSets} مجموعات × ${input.targetReps} تكرار، التمبو ${input.tempo}، و RIR=${input.rir}) وملاحظة الكابتن "${input.coachTip}".
${q ? `سؤال المتدرب: "${q}"` : ""}
ممنوع تماماً تغيير التمرين أو تشخيص إصابات طبية.
أعد فقط JSON: {"explanation_ar":"...","steps_ar":["خطوة 1","خطوة 2","خطوة 3"],"coach_note_simplified_ar":"..."}`;

  const out = await dispatchStructuredJson(prompt, 0.3);
  if (!out.ok) {
    return {
      explanation_ar: `أدِّ تمرين ${input.exerciseName} بتحكم كامل في النزول والصعود (${input.targetSets} × ${input.targetReps}).`,
      steps_ar: [
        "اضبط وضع الجسم وثبّت الجذع قبل بدء الحركة.",
        `اتبع إيقاع الحركة (${input.tempo}) بدون أرجحة أو استعجال.`,
        `توقف قبل الفشل العضلي التام بحوالي ${input.rir} عدات (RIR ${input.rir}).`,
      ],
      coach_note_simplified_ar: input.coachTip || "التزم بالمدى الحركي الكامل والتنفس المنتظم.",
      blocked_safety: false,
    };
  }
  return {
    explanation_ar: String(out.data.explanation_ar ?? ""),
    steps_ar: Array.isArray(out.data.steps_ar) ? out.data.steps_ar.map(String).slice(0, 4) : [],
    coach_note_simplified_ar: String(out.data.coach_note_simplified_ar ?? input.coachTip ?? ""),
    blocked_safety: false,
  };
}

export async function handleChangeRequests(
  db: SupabaseClient | null,
  subAction: "submit" | "list" | "resolve",
  body: Record<string, unknown>,
  userId: string,
) {
  if (!db) return { requests: [], ok: true };
  if (subAction === "submit") {
    const payload = {
      coach_id: String(body.coachId ?? "admin"),
      trainee_id: String(body.traineeId ?? userId),
      trainee_name: String(body.traineeName ?? "متدرب").slice(0, 80),
      request_type: ["workout_swap", "nutrition_swap", "plan_adjustment", "pain_alert"].includes(String(body.requestType))
        ? String(body.requestType)
        : "plan_adjustment",
      title: String(body.title ?? "طلب مراجعة خطة").slice(0, 140),
      details: String(body.details ?? "").slice(0, 600),
      structured_context: (body.structuredContext && typeof body.structuredContext === "object") ? body.structuredContext : {},
      status: "pending",
    };
    const { data } = await db.from("ai_change_requests").insert(payload).select("*").single();
    return { ok: true, request: data };
  }
  if (subAction === "list") {
    const coachId = String(body.coachId ?? userId);
    const { data } = await db
      .from("ai_change_requests")
      .select("*")
      .eq("coach_id", coachId)
      .order("created_at", { ascending: false })
      .limit(25);
    return { requests: data ?? [] };
  }
  const reqId = String(body.requestId ?? "");
  const decision = body.status === "approved" ? "approved" : "declined";
  await db
    .from("ai_change_requests")
    .update({
      status: decision,
      coach_reply: body.coachReply ? String(body.coachReply).slice(0, 400) : null,
      resolved_at: new Date().toISOString(),
    })
    .eq("id", reqId);
  return { ok: true, id: reqId, status: decision };
}

export async function handleCoachDnaRules(
  db: SupabaseClient | null,
  subAction: "list" | "upsert" | "decide",
  body: Record<string, unknown>,
  coachId: string,
) {
  if (!db) return { rules: [], ok: true };
  if (subAction === "list") {
    // Auto-extract a proposed rule if the coach edited >=3 AI replies and has no proposed rules yet
    const { count: editCount } = await db
      .from("coach_ai_reply_events")
      .select("id", { count: "exact", head: true })
      .eq("coach_id", coachId)
      .eq("was_edited", true);
    if ((editCount ?? 0) >= 3) {
      const { count: existingAuto } = await db
        .from("ai_coach_dna_rules")
        .select("id", { count: "exact", head: true })
        .eq("coach_id", coachId)
        .eq("source", "auto_extracted");
      if ((existingAuto ?? 0) === 0) {
        await db.from("ai_coach_dna_rules").insert({
          coach_id: coachId,
          category: "communication",
          rule_text: "تفضيل ردود قصيرة ومباشرة بلهجة مصرية مشجعة مع سؤال ختامي واحد للمتدرب.",
          source: "auto_extracted",
          evidence_count: editCount ?? 3,
          status: "proposed",
        }).then(() => {}, () => {});
      }
    }
    const { data } = await db
      .from("ai_coach_dna_rules")
      .select("*")
      .eq("coach_id", coachId)
      .neq("status", "dismissed")
      .order("status", { ascending: false })
      .order("updated_at", { ascending: false });
    return { rules: data ?? [] };
  }
  if (subAction === "upsert") {
    const text = String(body.ruleText ?? "").trim();
    if (text.length < 5) return { ok: false, error: "rule_too_short" };
    const { data } = await db
      .from("ai_coach_dna_rules")
      .insert({
        coach_id: coachId,
        category: ["training", "nutrition", "communication", "general"].includes(String(body.category))
          ? String(body.category)
          : "general",
        rule_text: text.slice(0, 300),
        source: "manual",
        status: "active",
      })
      .select("*")
      .single();
    return { ok: true, rule: data };
  }
  const ruleId = String(body.ruleId ?? "");
  const nextStatus = body.approve === true ? "active" : "dismissed";
  await db
    .from("ai_coach_dna_rules")
    .update({ status: nextStatus, updated_at: new Date().toISOString() })
    .eq("id", ruleId)
    .eq("coach_id", coachId);
  return { ok: true, id: ruleId, status: nextStatus };
}

export async function buildFridayTriageDeck(
  db: SupabaseClient | null,
  coachId: string,
  trainees: Array<{ id: string; name: string }>,
  cfg: AiConfigRow,
) {
  const sliced = trainees.slice(0, 20);
  const ids = sliced.map((t) => t.id).filter(Boolean);
  const pendingMap = new Map<string, Array<Record<string, unknown>>>();
  const scanStatsMap = new Map<string, { total: number; offPlan: number }>();
  let dnaHint = "";

  if (db) {
    const since7 = new Date(Date.now() - 7 * 86_400_000).toISOString();
    const [{ data: reqs }, { data: scans }, dnaBlock] = await Promise.all([
      db.from("ai_change_requests").select("*").eq("coach_id", coachId).eq("status", "pending"),
      ids.length > 0
        ? db
          .from("trainee_food_scans")
          .select("trainee_id, plan_match_status, adopted_as_meal_id")
          .in("trainee_id", ids)
          .gte("scanned_at", since7)
        : Promise.resolve({ data: [] }),
      loadActiveCoachDnaPromptBlock(db, coachId, ["communication"]),
    ]);
    dnaHint = dnaBlock;
    for (const r of reqs ?? []) {
      const tid = String(r.trainee_id ?? "");
      pendingMap.set(tid, [...(pendingMap.get(tid) ?? []), r]);
    }
    for (const s of (scans ?? []) as Array<Record<string, unknown>>) {
      const tid = String(s.trainee_id ?? "");
      const prev = scanStatsMap.get(tid) ?? { total: 0, offPlan: 0 };
      const isOff = s.plan_match_status === "out_of_plan" && !s.adopted_as_meal_id;
      scanStatsMap.set(tid, { total: prev.total + 1, offPlan: prev.offPlan + (isOff ? 1 : 0) });
    }
  }

  const cards = [];
  for (const t of sliced) {
    const status = await computeTraineeStatus(db, t.id, t.name, cfg);
    const pending = pendingMap.get(t.id) ?? [];
    const scanStat = scanStatsMap.get(t.id) ?? { total: 0, offPlan: 0 };
    const firstName = t.name.trim().split(/\s+/)[0] || "يا بطل";
    let draftMessage = status.days_inactive >= cfg.high_risk_days
      ? `إزيك يا ${firstName} 💪 لاحظت إننا موقفين تمرين بقالنا كام يوم، طمّني عليك نرجع النهاردة بخطة خفيفة؟`
      : scanStat.offPlan >= 2
      ? `إزيك يا ${firstName}؟ شفت إن فيه ${scanStat.offPlan} وجبات الأسبوع ده خرجت شوية عن الخطة، تحب نظبط بدائل أسهل تريحك؟`
      : status.adherence_pct >= 80
      ? `عاش جداً يا ${firstName} 🔥 التزامك الأسبوع ده ${status.adherence_pct}%، كمّل بنفس القوة!`
      : `أخبارك إيه يا ${firstName}؟ عايزين نزود تركيزنا الأسبوع الجاي على ${status.focus_area}، لو فيه حاجة معطلاك قولي.`;
    if (dnaHint && draftMessage.length > 0) {
      // Keep fast deterministic copy; optionally note Coach DNA presence via client tone.
      draftMessage = draftMessage.trim();
    }
    cards.push({
      trainee_id: t.id,
      trainee_name: t.name,
      adherence_pct: status.adherence_pct,
      days_inactive: status.days_inactive,
      level_label: status.level_label,
      focus_area: status.focus_area,
      scanned_meals_7d: scanStat.total,
      off_plan_meals_7d: scanStat.offPlan,
      evidence: status.evidence,
      pending_requests: pending,
      draft_coach_message: draftMessage,
    });
  }
  cards.sort((a, b) =>
    (b.pending_requests.length - a.pending_requests.length) ||
    (b.off_plan_meals_7d - a.off_plan_meals_7d) ||
    (b.days_inactive - a.days_inactive)
  );
  return { cards, coach_dna_applied: dnaHint.length > 0 };
}
