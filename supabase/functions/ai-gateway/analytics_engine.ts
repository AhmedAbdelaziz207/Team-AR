// 100% Deterministic SQL/TS analytics (Features 7, 8, 9, 10, 15).
// Hard rule: NEVER ask an LLM to calculate adherence %, deltas, or run free-form SQL.

import type { SupabaseClient } from "https://esm.sh/@supabase/supabase-js@2.45.4";
import type { AiConfigRow } from "./config_and_audit.ts";

function isoDaysAgo(days: number): string {
  return new Date(Date.now() - days * 86_400_000).toISOString();
}

export async function computeTraineeStatus(
  db: SupabaseClient | null,
  traineeId: string,
  traineeName: string,
  cfg: AiConfigRow,
) {
  let completedWorkouts = 0;
  let plannedWorkouts = 16;
  let lastLogAt: string | null = null;

  if (db) {
    const since = isoDaysAgo(28);
    const { data: logs } = await db
      .from("exercise_logs")
      .select("created_at")
      .eq("trainee_id", traineeId)
      .gte("created_at", since)
      .order("created_at", { ascending: false });
    const distinctDays = new Set<string>();
    for (const row of logs ?? []) {
      const ts = String(row.created_at ?? "");
      if (!ts) continue;
      if (!lastLogAt) lastLogAt = ts;
      distinctDays.add(ts.slice(0, 10));
    }
    completedWorkouts = distinctDays.size;

    const { data: workouts } = await db
      .from("workouts")
      .select("id")
      .eq("trainee_id", traineeId);
    if ((workouts ?? []).length > 0) plannedWorkouts = Math.max((workouts ?? []).length * 4, 4);
  }

  const adherencePct = Math.min(100, Math.round((completedWorkouts / Math.max(plannedWorkouts, 1)) * 100));
  const daysInactive = lastLogAt
    ? Math.max(0, Math.floor((Date.now() - new Date(lastLogAt).getTime()) / 86_400_000))
    : 99;
  const levelLabel = adherencePct >= 80 ? "متقدم ومستقر" : adherencePct >= 50 ? "متوسط" : "مبتدئ / يحتاج دعم";
  const focusArea = daysInactive >= cfg.high_risk_days
    ? "الاستمرارية والعودة للتمرين"
    : adherencePct < 60
    ? "الالتزام بأيام التمرين الأسبوعية"
    : "تطوير الأوزان وجودة الاستشفاء";

  return {
    trainee_id: traineeId,
    trainee_name: traineeName,
    level_label: levelLabel,
    adherence_pct: adherencePct,
    completed_workouts: completedWorkouts,
    planned_workouts: plannedWorkouts,
    days_inactive: daysInactive,
    focus_area: focusArea,
    definition_note: "الالتزام = تمارين مكتملة ÷ مخططة في آخر 4 أسابيع",
    period_label: "آخر 4 أسابيع",
  };
}

export async function computePriorityAlerts(
  db: SupabaseClient | null,
  trainees: Array<{ id: string; name: string }>,
  cfg: AiConfigRow,
) {
  const alerts: Array<Record<string, unknown>> = [];
  for (const t of trainees.slice(0, 25)) {
    const status = await computeTraineeStatus(db, t.id, t.name, cfg);
    if (status.days_inactive >= cfg.high_risk_days) {
      alerts.push({
        trainee_id: t.id,
        trainee_name: t.name,
        severity: "high",
        days_inactive: status.days_inactive,
        reason: `متوقف عن تسجيل التمارين منذ ${status.days_inactive >= 99 ? "فترة" : `${status.days_inactive} أيام`}`,
      });
    } else if (status.days_inactive >= cfg.medium_risk_days || status.adherence_pct < 50) {
      alerts.push({
        trainee_id: t.id,
        trainee_name: t.name,
        severity: "medium",
        days_inactive: status.days_inactive,
        reason: status.days_inactive >= cfg.medium_risk_days
          ? `غياب ${status.days_inactive} أيام عن آخر تمرين`
          : `نسبة الالتزام ${status.adherence_pct}% في آخر 4 أسابيع`,
      });
    }
  }
  alerts.sort((a, b) => (a.severity === "high" ? -1 : 1) - (b.severity === "high" ? -1 : 1));
  return alerts.slice(0, 10);
}

export async function computeWeekComparison(
  db: SupabaseClient | null,
  traineeId: string,
) {
  if (!db) {
    return {
      has_enough_data: false,
      message: "مش كفاية بيانات للمقارنة حالياً",
      current_workouts: 0,
      previous_workouts: 0,
      current_meals: 0,
      previous_meals: 0,
      insight_line: "سجّل تمارينك ووجباتك لمدة أسبوع كامل لبدء المقارنة.",
    };
  }
  const d7 = isoDaysAgo(7);
  const d14 = isoDaysAgo(14);
  const [{ data: currW }, { data: prevW }, { data: currM }, { data: prevM }] = await Promise.all([
    db.from("exercise_logs").select("created_at").eq("trainee_id", traineeId).gte("created_at", d7),
    db.from("exercise_logs").select("created_at").eq("trainee_id", traineeId).gte("created_at", d14).lt("created_at", d7),
    db.from("trainee_meal_logs").select("logged_at").eq("trainee_id", traineeId).eq("is_consumed", true).gte("logged_at", d7),
    db.from("trainee_meal_logs").select("logged_at").eq("trainee_id", traineeId).eq("is_consumed", true).gte("logged_at", d14).lt("logged_at", d7),
  ]);
  const cw = new Set((currW ?? []).map((r) => String(r.created_at).slice(0, 10))).size;
  const pw = new Set((prevW ?? []).map((r) => String(r.created_at).slice(0, 10))).size;
  const cm = (currM ?? []).length;
  const pm = (prevM ?? []).length;
  const hasEnough = (cw + pw + cm + pm) >= 2;
  if (!hasEnough) {
    return {
      has_enough_data: false,
      message: "مش كفاية بيانات للمقارنة (أقل من أسبوع نشاط)",
      current_workouts: cw,
      previous_workouts: pw,
      current_meals: cm,
      previous_meals: pm,
      insight_line: "أكمل أسبوعاً من التسجيل لعرض الفرق بدقة.",
    };
  }
  const diffW = cw - pw;
  const insight = diffW > 0
    ? `تقدّم ممتاز: +${diffW} أيام تمرين عن الأسبوع الماضي.`
    : diffW < 0
    ? `انخفاض بسيط: ${diffW} أيام تمرين عن الأسبوع الماضي.`
    : "ثبات جيد في عدد أيام التمرين مقارنة بالأسبوع الماضي.";
  return {
    has_enough_data: true,
    message: "",
    current_workouts: cw,
    previous_workouts: pw,
    current_meals: cm,
    previous_meals: pm,
    insight_line: insight,
  };
}

/** Whitelisted read-only metrics tools (Feature 15 — ZERO free-form SQL). */
export async function executeMetricTool(
  db: SupabaseClient | null,
  tool: string,
  coachStats: Record<string, unknown>,
) {
  const now = new Date();
  const monthStart = new Date(now.getFullYear(), now.getMonth(), 1).toISOString().slice(0, 10);
  const today = now.toISOString().slice(0, 10);
  const safeNum = (v: unknown) => Number(v ?? 0) || 0;

  switch (tool) {
    case "count_new_trainees":
      return {
        tool,
        value: String(safeNum(coachStats.new_trainees)),
        label_ar: "متدربون جدد",
        source: "قائمة المتدربين الموثقة",
        period: `من ${monthStart} حتى ${today}`,
      };
    case "count_active_trainees":
      return {
        tool,
        value: String(safeNum(coachStats.active_trainees)),
        label_ar: "متدربون نشطون",
        source: "سجل الاشتراكات",
        period: `حتى ${today}`,
      };
    case "revenue_this_month":
      return {
        tool,
        value: `${safeNum(coachStats.revenue_this_month).toFixed(0)} ج.م`,
        label_ar: "إجمالي اشتراكات الشهر",
        source: "سجل المدفوعات",
        period: `من ${monthStart} حتى ${today}`,
      };
    case "expiring_soon_trainees":
      return {
        tool,
        value: String(safeNum(coachStats.expiring_soon)),
        label_ar: "اشتراكات قريبة الانتهاء",
        source: "متابعة الاشتراكات",
        period: "خلال الأيام القادمة",
      };
    case "inactive_trainees": {
      let count = safeNum(coachStats.inactive_trainees);
      if (db && count === 0) {
        const { count: c } = await db
          .from("ai_reminders_queue")
          .select("id", { count: "exact", head: true })
          .eq("reminder_type", "inactivity")
          .eq("status", "scheduled");
        count = c ?? 0;
      }
      return {
        tool,
        value: String(count),
        label_ar: "متدربون متوقفون مؤقتاً",
        source: "سجل التمارين",
        period: "آخر 7 أيام",
      };
    }
    case "pending_checkins":
      return {
        tool,
        value: String(safeNum(coachStats.pending_checkins)),
        label_ar: "متابعات (Check-in) معلّقة",
        source: "نظام المتابعة",
        period: `حتى ${today}`,
      };
    default:
      return null;
  }
}
