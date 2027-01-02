import { serve } from "https://deno.land/std@0.168.0/http/server.ts";
import {
  DEFAULT_STYLE,
  fetchRecentCoachMessages,
  fetchRecentConversation,
  fetchTraineeSnapshot,
  getActiveCoachDnaRules,
  getCoachStyleProfile,
  hasWelcomeBeenSent,
  recordReplySelection,
  recordWelcomeSent,
  saveCoachStyleProfile,
} from "./coach_memory.ts";
import { poolHealthSnapshot } from "./key_pool.ts";
import {
  buildLearnStylePrompt,
  buildReplySuggestionsPrompt,
  buildWelcomePrompt,
} from "./prompts.ts";
import { dispatchTextJson, hasAnyTextProvider } from "./text_dispatcher.ts";
import { sanitizeForPrompt, verifyCoachAppToken } from "./security_guard.ts";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type, x-app-token",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

function json(payload: unknown, status = 200): Response {
  return new Response(JSON.stringify(payload), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });
}

function fallbackWelcome(trainee: Record<string, unknown>): string {
  const firstName = String(trainee.name ?? "").trim().split(/\s+/)[0] || "يا بطل";
  const goal = String(trainee.goal ?? "").trim();
  if (goal) {
    return `منور يا ${firstName} 💪 مبسوط إننا هنبدأ رحلة «${goal}» مع بعض. طمّني عليك، بتحب تتمرن الصبح ولا بالليل عشان نظبط الجدول على يومك؟`;
  }
  return `منور يا ${firstName} 💪 أهلاً بيك معايا. طمّني إيه هدفك الأول الفترة دي ومواعيدك المناسبة للتمرين عشان نبدأ صح؟`;
}

serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405);

  try {
    const body = await req.json();
    const action = String(body?.action ?? "health").trim().toLowerCase();
    const coachId = String(body?.coachId ?? "").trim();
    const traineeId = String(body?.traineeId ?? "").trim();

    if (action === "health") {
      return json({
        status: hasAnyTextProvider() ? "ready" : "unconfigured",
        pools: poolHealthSnapshot(),
      });
    }

    const tokenCheck = await verifyCoachAppToken(req, coachId);
    if (!tokenCheck.ok) {
      return json({ error: tokenCheck.error }, tokenCheck.status);
    }

    if (action === "record_reply_feedback") {
      await recordReplySelection({
        coachId,
        traineeId,
        suggestedText: String(body?.suggestedText ?? ""),
        finalSentText: body?.finalSentText ? String(body.finalSentText) : undefined,
      });
      return json({ ok: true });
    }

    if (action === "learn_style") {
      if (!coachId) return json({ error: "Missing coachId" }, 400);
      const clientSamples = Array.isArray(body?.sampleMessages)
        ? body.sampleMessages.map(String).filter((s: string) => s.trim().length >= 6)
        : [];
      const dbSamples = clientSamples.length >= 6 ? clientSamples : await fetchRecentCoachMessages(coachId, 35);
      if (dbSamples.length < 4) {
        return json({ ok: true, skipped: true, reason: "insufficient_samples", count: dbSamples.length });
      }
      const outcome = await dispatchTextJson(buildLearnStylePrompt(dbSamples), 0.25);
      if (!outcome.ok) return json({ ok: false, reason: "upstream_unavailable" }, 502);

      const d = outcome.data;
      const profile = {
        coach_id: coachId,
        dialect_ar: String(d.dialect_ar ?? DEFAULT_STYLE.dialect_ar).slice(0, 80),
        tone_summary_ar: String(d.tone_summary_ar ?? DEFAULT_STYLE.tone_summary_ar).slice(0, 220),
        greeting_style: String(d.greeting_style ?? DEFAULT_STYLE.greeting_style).slice(0, 100),
        emoji_usage: String(d.emoji_usage ?? DEFAULT_STYLE.emoji_usage).slice(0, 100),
        avg_words: Math.min(45, Math.max(8, Math.round(Number(d.avg_words ?? 18) || 18))),
        signature_phrases: Array.isArray(d.signature_phrases) ? d.signature_phrases.map(String).slice(0, 8) : [],
        sample_messages: dbSamples.slice(0, 10),
        sample_count: dbSamples.length,
      };
      await saveCoachStyleProfile(profile);
      return json({ ok: true, sample_count: dbSamples.length });
    }

    if (action === "welcome") {
      const trainee = (body?.trainee && typeof body.trainee === "object")
        ? body.trainee as Record<string, unknown>
        : {};
      if (traineeId && await hasWelcomeBeenSent(traineeId)) {
        return json({ ok: true, already_sent: true, message: "" });
      }
      const [style, dnaRules] = coachId
        ? await Promise.all([getCoachStyleProfile(coachId), getActiveCoachDnaRules(coachId)])
        : [DEFAULT_STYLE, []];
      const outcome = await dispatchTextJson(buildWelcomePrompt(style, trainee, dnaRules), 0.72);
      const rawMsg = outcome.ok ? String(outcome.data.message ?? "").trim() : "";
      const finalMsg = rawMsg.length >= 12 ? rawMsg : fallbackWelcome(trainee);
      if (traineeId && coachId) await recordWelcomeSent(traineeId, coachId, finalMsg);
      return json({ ok: true, already_sent: false, message: finalMsg });
    }

    if (action === "reply_suggestions") {
      if (!coachId || !traineeId) return json({ error: "Missing coachId or traineeId" }, 400);
      const trainee = (body?.trainee && typeof body.trainee === "object")
        ? body.trainee as Record<string, unknown>
        : {};
      const clientConvo = Array.isArray(body?.conversation)
        ? body.conversation
          .filter((m: unknown) => m && typeof m === "object")
          .map((m: Record<string, unknown>) => ({
            role: (m.role === "coach" ? "coach" : "trainee") as "coach" | "trainee",
            text: sanitizeForPrompt(m.text ?? "", 500),
          }))
          .filter((m: { text: string }) => m.text.length > 0)
        : [];

      const [style, dbConvo, snapshot, dnaRules] = await Promise.all([
        getCoachStyleProfile(coachId),
        clientConvo.length >= 2 ? Promise.resolve(clientConvo) : fetchRecentConversation(coachId, traineeId, 10),
        fetchTraineeSnapshot(traineeId),
        getActiveCoachDnaRules(coachId),
      ]);

      const outcome = await dispatchTextJson(
        buildReplySuggestionsPrompt(style, trainee, dbConvo, snapshot, dnaRules),
        0.58,
      );
      if (!outcome.ok) return json({ ok: false, replies: [] }, 502);

      const rawReplies = Array.isArray(outcome.data.replies) ? outcome.data.replies : [];
      const replies = rawReplies
        .filter((r: unknown) => r && typeof r === "object")
        .map((r: Record<string, unknown>) => ({
          tone: String(r.tone ?? "رد").trim().slice(0, 20),
          text: String(r.text ?? "").trim().slice(0, 500),
        }))
        .filter((r: { text: string }) => r.text.length >= 4)
        .slice(0, 3);

      return json({ ok: true, replies });
    }

    return json({ error: "Unknown action" }, 400);
  } catch (err) {
    return json({ error: err instanceof Error ? err.message : "Unknown error" }, 500);
  }
});
