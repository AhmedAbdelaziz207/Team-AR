// Supabase REST memory helpers for Coach AI Copilot (style fingerprint, chats, trainee snapshot, idempotent welcomes).

export interface CoachStyleProfile {
  coach_id: string;
  dialect_ar: string;
  tone_summary_ar: string;
  greeting_style: string;
  emoji_usage: string;
  avg_words: number;
  signature_phrases: string[];
  sample_messages: string[];
  sample_count: number;
}

export const DEFAULT_STYLE: CoachStyleProfile = {
  coach_id: "default",
  dialect_ar: "مصري ودي محفّز",
  tone_summary_ar: "ودود، قريب من المتدرب، عملي ومختصر زي مدرب حقيقي بيتكلم على واتساب.",
  greeting_style: "أهلاً يا بطل / منور يا {name}",
  emoji_usage: "خفيف وطبيعي (💪، 🔥، 👍)",
  avg_words: 20,
  signature_phrases: [],
  sample_messages: [],
  sample_count: 0,
};

function cfg(): { url: string; key: string } | null {
  const url = (Deno.env.get("SUPABASE_URL") ?? "").trim().replace(/\/$/, "");
  const key = (Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? Deno.env.get("SUPABASE_ANON_KEY") ?? "").trim();
  return url && key ? { url, key } : null;
}

function hdr(key: string, prefer?: string): Record<string, string> {
  return {
    apikey: key,
    Authorization: `Bearer ${key}`,
    "Content-Type": "application/json",
    ...(prefer ? { Prefer: prefer } : {}),
  };
}

export async function getCoachStyleProfile(coachId: string): Promise<CoachStyleProfile> {
  const c = cfg();
  if (!c || !coachId) return DEFAULT_STYLE;
  try {
    const r = await fetch(
      `${c.url}/rest/v1/coach_style_profiles?coach_id=eq.${encodeURIComponent(coachId)}&limit=1`,
      { headers: hdr(c.key) },
    );
    if (!r.ok) return { ...DEFAULT_STYLE, coach_id: coachId };
    const rows = await r.json();
    if (!Array.isArray(rows) || rows.length === 0) return { ...DEFAULT_STYLE, coach_id: coachId };
    const row = rows[0] as Record<string, unknown>;
    return {
      coach_id: coachId,
      dialect_ar: String(row.dialect_ar ?? DEFAULT_STYLE.dialect_ar),
      tone_summary_ar: String(row.tone_summary_ar ?? DEFAULT_STYLE.tone_summary_ar),
      greeting_style: String(row.greeting_style ?? DEFAULT_STYLE.greeting_style),
      emoji_usage: String(row.emoji_usage ?? DEFAULT_STYLE.emoji_usage),
      avg_words: Number(row.avg_words ?? 20),
      signature_phrases: Array.isArray(row.signature_phrases) ? row.signature_phrases.map(String) : [],
      sample_messages: Array.isArray(row.sample_messages) ? row.sample_messages.map(String) : [],
      sample_count: Number(row.sample_count ?? 0),
    };
  } catch {
    return { ...DEFAULT_STYLE, coach_id: coachId };
  }
}

export async function saveCoachStyleProfile(profile: CoachStyleProfile): Promise<void> {
  const c = cfg();
  if (!c || !profile.coach_id) return;
  try {
    await fetch(`${c.url}/rest/v1/coach_style_profiles?on_conflict=coach_id`, {
      method: "POST",
      headers: hdr(c.key, "resolution=merge-duplicates,return=minimal"),
      body: JSON.stringify({ ...profile, updated_at: new Date().toISOString() }),
    });
  } catch {
    // Non-fatal
  }
}

export async function fetchRecentCoachMessages(coachId: string, limit = 35): Promise<string[]> {
  const c = cfg();
  if (!c || !coachId) return [];
  try {
    const r = await fetch(
      `${c.url}/rest/v1/chats?sender_id=eq.${encodeURIComponent(coachId)}&select=message&order=created_at.desc&limit=${limit}`,
      { headers: hdr(c.key) },
    );
    if (!r.ok) return [];
    const rows = await r.json();
    if (!Array.isArray(rows)) return [];
    return rows
      .map((row: Record<string, unknown>) => String(row.message ?? "").trim())
      .filter((m) => m.length >= 6 && m.length <= 400 && !m.includes("تم تفعيل حسابك بنجاح"))
      .slice(0, limit);
  } catch {
    return [];
  }
}

export async function fetchRecentConversation(
  coachId: string,
  traineeId: string,
  limit = 10,
): Promise<Array<{ role: "coach" | "trainee"; text: string }>> {
  const c = cfg();
  if (!c || !coachId || !traineeId) return [];
  try {
    const filter = `or=(and(sender_id.eq.${encodeURIComponent(coachId)},receiver_id.eq.${encodeURIComponent(traineeId)}),and(sender_id.eq.${encodeURIComponent(traineeId)},receiver_id.eq.${encodeURIComponent(coachId)}))`;
    const r = await fetch(
      `${c.url}/rest/v1/chats?${filter}&select=sender_id,message,created_at&order=created_at.desc&limit=${limit}`,
      { headers: hdr(c.key) },
    );
    if (!r.ok) return [];
    const rows = await r.json();
    if (!Array.isArray(rows)) return [];
    return rows
      .reverse()
      .map((row: Record<string, unknown>) => ({
        role: (String(row.sender_id ?? "") === coachId ? "coach" : "trainee") as "coach" | "trainee",
        text: String(row.message ?? "").trim(),
      }))
      .filter((m) => m.text.length > 0);
  } catch {
    return [];
  }
}

export async function fetchTraineeSnapshot(traineeId: string): Promise<string> {
  const c = cfg();
  if (!c || !traineeId || traineeId === "guest" || traineeId === "admin") return "";
  try {
    const [scansResp, hydResp] = await Promise.all([
      fetch(
        `${c.url}/rest/v1/trainee_food_scans?trainee_id=eq.${encodeURIComponent(traineeId)}&select=meal_name_ar,total_calories,protein_g,health_verdict,plan_match_status,scanned_at&order=scanned_at.desc&limit=5`,
        { headers: hdr(c.key) },
      ),
      fetch(
        `${c.url}/rest/v1/trainee_hydration_logs?trainee_id=eq.${encodeURIComponent(traineeId)}&select=water_ml,logged_at&order=logged_at.desc&limit=10`,
        { headers: hdr(c.key) },
      ),
    ]);

    const parts: string[] = [];
    if (scansResp.ok) {
      const scans = await scansResp.json();
      if (Array.isArray(scans) && scans.length > 0) {
        const list = scans.map((s: Record<string, unknown>) =>
          `${s.meal_name_ar} (${Math.round(Number(s.total_calories ?? 0))} kcal, P ${Math.round(Number(s.protein_g ?? 0))}g, ${s.plan_match_status})`
        ).join(" | ");
        parts.push(`آخر وجبات مصورة للمتدرب: ${list}`);
      }
    }
    if (hydResp.ok) {
      const hyds = await hydResp.json();
      if (Array.isArray(hyds) && hyds.length > 0) {
        const total = hyds.reduce((sum: number, h: Record<string, unknown>) => sum + Number(h.water_ml ?? 0), 0);
        parts.push(`إجمالي مياه مسجلة مؤخراً: ${Math.round(total)} مل`);
      }
    }
    return parts.join("\n");
  } catch {
    return "";
  }
}

export async function hasWelcomeBeenSent(traineeId: string): Promise<boolean> {
  const c = cfg();
  if (!c || !traineeId) return false;
  try {
    const r = await fetch(
      `${c.url}/rest/v1/coach_welcome_dispatches?trainee_id=eq.${encodeURIComponent(traineeId)}&select=trainee_id&limit=1`,
      { headers: hdr(c.key) },
    );
    if (!r.ok) return false;
    const rows = await r.json();
    return Array.isArray(rows) && rows.length > 0;
  } catch {
    return false;
  }
}

export async function recordWelcomeSent(
  traineeId: string,
  coachId: string,
  messageText: string,
): Promise<void> {
  const c = cfg();
  if (!c || !traineeId || !coachId) return;
  try {
    await fetch(`${c.url}/rest/v1/coach_welcome_dispatches?on_conflict=trainee_id`, {
      method: "POST",
      headers: hdr(c.key, "resolution=ignore-duplicates,return=minimal"),
      body: JSON.stringify({
        trainee_id: traineeId,
        coach_id: coachId,
        message_text: messageText,
        sent_at: new Date().toISOString(),
      }),
    });
  } catch {
    // Non-fatal
  }
}

export async function getActiveCoachDnaRules(coachId: string): Promise<string[]> {
  const c = cfg();
  if (!c || !coachId) return [];
  try {
    const r = await fetch(
      `${c.url}/rest/v1/ai_coach_dna_rules?coach_id=eq.${encodeURIComponent(coachId)}&status=eq.active&select=rule_text&order=updated_at.desc&limit=10`,
      { headers: hdr(c.key) },
    );
    if (!r.ok) return [];
    const rows = await r.json();
    if (!Array.isArray(rows)) return [];
    return rows
      .map((row: Record<string, unknown>) => String(row.rule_text ?? "").trim())
      .filter((t) => t.length > 0);
  } catch {
    return [];
  }
}

export async function recordReplySelection(payload: {
  coachId: string;
  traineeId: string;
  suggestedText: string;
  finalSentText?: string;
}): Promise<void> {
  const c = cfg();
  if (!c || !payload.coachId || !payload.traineeId || !payload.suggestedText) return;
  const finalTxt = (payload.finalSentText ?? payload.suggestedText).trim();
  const wasEdited = finalTxt !== payload.suggestedText.trim();
  try {
    await fetch(`${c.url}/rest/v1/coach_ai_reply_events`, {
      method: "POST",
      headers: hdr(c.key, "return=minimal"),
      body: JSON.stringify({
        coach_id: payload.coachId,
        trainee_id: payload.traineeId,
        suggested_text: payload.suggestedText.slice(0, 600),
        final_sent_text: finalTxt.slice(0, 600),
        was_edited: wasEdited,
      }),
    });
  } catch {
    // Non-fatal
  }
}
