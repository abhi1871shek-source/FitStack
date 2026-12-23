import { createClient } from "jsr:@supabase/supabase-js@2";
import {
  ApplicationServer,
  importVapidKeys,
  PushMessageError,
  Urgency,
} from "jsr:@negrel/webpush@0.5.0";

interface PushSubscriptionRow {
  id: string;
  user_id: string;
  endpoint: string;
  p256dh: string;
  auth: string;
  timezone: string | null;
  last_seen_at: string | null;
}

interface HabitRow {
  id: string;
  user_id: string;
  title: string;
  scheduled_time: string | null;
  scheduled_hour: number | null;
  scheduled_minute: number | null;
  reminder_minutes_before: number | null;
  is_recurring: boolean | null;
  due_date: string | null;
  created_at: string;
}

function decodeBase64Url(input: string): Uint8Array {
  const padded = input + "=".repeat((4 - (input.length % 4)) % 4);
  const base64 = padded.replace(/-/g, "+").replace(/_/g, "/");
  const binary = atob(base64);
  const bytes = new Uint8Array(binary.length);
  for (let i = 0; i < binary.length; i++) {
    bytes[i] = binary.charCodeAt(i);
  }
  return bytes;
}

function encodeBase64Url(bytes: Uint8Array): string {
  let binary = "";
  for (let i = 0; i < bytes.length; i++) {
    binary += String.fromCharCode(bytes[i]);
  }
  return btoa(binary).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

async function loadVapidKeysFromEnv(
  publicKeyRaw: string,
  privateKeyRaw: string,
): Promise<CryptoKeyPair> {
  // Support either JWK JSON or standard raw base64url VAPID strings (from web-push).
  if (publicKeyRaw.trim().startsWith("{") && privateKeyRaw.trim().startsWith("{")) {
    return await importVapidKeys({
      publicKey: JSON.parse(publicKeyRaw),
      privateKey: JSON.parse(privateKeyRaw),
    });
  }

  const pubBytes = decodeBase64Url(publicKeyRaw.trim());
  if (pubBytes.length !== 65 || pubBytes[0] !== 0x04) {
    throw new Error(
      `Invalid VAPID_PUBLIC_KEY format: expected 65-byte uncompressed P-256 point, got ${pubBytes.length} bytes`,
    );
  }

  const x = encodeBase64Url(pubBytes.slice(1, 33));
  const y = encodeBase64Url(pubBytes.slice(33, 65));
  const d = privateKeyRaw.trim();

  return await importVapidKeys({
    publicKey: { kty: "EC", crv: "P-256", x, y, ext: true },
    privateKey: { kty: "EC", crv: "P-256", x, y, d, ext: true },
  });
}

function resolveValidTimezone(tz: string | null | undefined): string {
  const candidate = (tz ?? "").trim();
  if (!candidate) return "Asia/Kolkata";
  try {
    Intl.DateTimeFormat(undefined, { timeZone: candidate });
    return candidate;
  } catch {
    return "Asia/Kolkata";
  }
}

function getLocalClock(
  date: Date,
  timeZone: string,
): { localDate: string; hour: number; minute: number; minuteOfDay: number } {
  const fmt = new Intl.DateTimeFormat("en-CA", {
    timeZone,
    year: "numeric",
    month: "2-digit",
    day: "2-digit",
    hour: "2-digit",
    minute: "2-digit",
    hourCycle: "h23",
  });
  const parts = fmt.formatToParts(date);
  const get = (type: string) => parts.find((p) => p.type === type)?.value ?? "";
  const year = get("year");
  const month = get("month");
  const day = get("day");
  const hour = Number(get("hour")) % 24;
  const minute = Number(get("minute")) % 60;

  return {
    localDate: `${year}-${month}-${day}`,
    hour,
    minute,
    minuteOfDay: hour * 60 + minute,
  };
}

function getLocalDateStr(isoTimestamp: string, timeZone: string): string {
  const parsed = new Date(isoTimestamp);
  if (Number.isNaN(parsed.getTime())) {
    return isoTimestamp.split("T")[0];
  }
  return getLocalClock(parsed, timeZone).localDate;
}

function addDaysIso(isoDate: string, deltaDays: number): string {
  const [y, m, d] = isoDate.split("-").map(Number);
  const utc = new Date(Date.UTC(y, m - 1, d + deltaDays));
  const yy = String(utc.getUTCFullYear()).padStart(4, "0");
  const mm = String(utc.getUTCMonth() + 1).padStart(2, "0");
  const dd = String(utc.getUTCDate()).padStart(2, "0");
  return `${yy}-${mm}-${dd}`;
}

Deno.serve(async (req: Request) => {
  const cronSecret = Deno.env.get("CRON_SECRET")?.trim();
  const providedSecret = req.headers.get("x-cron-secret")?.trim();

  if (!cronSecret || !providedSecret || providedSecret !== cronSecret) {
    return new Response(JSON.stringify({ error: "Unauthorized" }), {
      status: 401,
      headers: { "Content-Type": "application/json" },
    });
  }

  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  const vapidPublicKey = Deno.env.get("VAPID_PUBLIC_KEY");
  const vapidPrivateKey = Deno.env.get("VAPID_PRIVATE_KEY");
  const vapidSubject = Deno.env.get("VAPID_SUBJECT") || "mailto:support@fitstack.app";

  if (!supabaseUrl || !serviceRoleKey || !vapidPublicKey || !vapidPrivateKey) {
    console.error("[send-habit-reminders] Missing required environment secrets.");
    return new Response(
      JSON.stringify({ error: "Server configuration incomplete" }),
      { status: 500, headers: { "Content-Type": "application/json" } },
    );
  }

  try {
    const supabase = createClient(supabaseUrl, serviceRoleKey, {
      auth: { persistSession: false, autoRefreshToken: false },
    });

    const vapidKeys = await loadVapidKeysFromEnv(vapidPublicKey, vapidPrivateKey);
    const appServer = await ApplicationServer.new({
      contactInformation: vapidSubject,
      vapidKeys,
    });

    // 1. Fetch all push subscriptions ordered by most recently seen first.
    const { data: subsData, error: subsError } = await supabase
      .from("push_subscriptions")
      .select("id, user_id, endpoint, p256dh, auth, timezone, last_seen_at, created_at")
      .order("last_seen_at", { ascending: false, nullsFirst: false })
      .order("created_at", { ascending: false });

    if (subsError) {
      console.error("[send-habit-reminders] Failed to fetch push_subscriptions:", subsError);
      return new Response(JSON.stringify({ error: "Failed to load subscriptions" }), {
        status: 500,
        headers: { "Content-Type": "application/json" },
      });
    }

    const allSubs = (subsData ?? []) as PushSubscriptionRow[];
    if (allSubs.length === 0) {
      return new Response(JSON.stringify({ ok: true, users: 0, sent: 0 }), {
        status: 200,
        headers: { "Content-Type": "application/json" },
      });
    }

    // Group subscriptions by user_id, taking one timezone per user (most recently seen row).
    const usersMap = new Map<
      string,
      { timezone: string; subscriptions: PushSubscriptionRow[] }
    >();

    for (const sub of allSubs) {
      const existing = usersMap.get(sub.user_id);
      if (!existing) {
        usersMap.set(sub.user_id, {
          timezone: resolveValidTimezone(sub.timezone),
          subscriptions: [sub],
        });
      } else {
        existing.subscriptions.push(sub);
      }
    }

    const now = new Date();
    let totalHabitsSent = 0;
    let totalPushesSent = 0;
    let totalSubsDeleted = 0;

    for (const [userId, userInfo] of usersMap.entries()) {
      const { timezone, subscriptions } = userInfo;
      const clock = getLocalClock(now, timezone);

      // 2. Fetch scheduled habits for this user.
      const { data: habitsData, error: habitsError } = await supabase
        .from("habits")
        .select(
          "id, user_id, title, scheduled_time, scheduled_hour, scheduled_minute, reminder_minutes_before, is_recurring, due_date, created_at",
        )
        .eq("user_id", userId)
        .not("scheduled_hour", "is", null)
        .not("scheduled_minute", "is", null)
        .not("reminder_minutes_before", "is", null);

      if (habitsError) {
        console.error(
          `[send-habit-reminders] Error fetching habits for user ${userId}:`,
          habitsError,
        );
        continue;
      }

      const habits = (habitsData ?? []) as HabitRow[];
      if (habits.length === 0) continue;

      // Determine candidate habits whose reminder fell in the last 2 minutes in user's local time.
      const candidates: Array<{
        habit: HabitRow;
        reminderDate: string;
        habitOccurrenceDate: string;
      }> = [];

      for (const habit of habits) {
        const hour = habit.scheduled_hour;
        const minute = habit.scheduled_minute;
        const offset = habit.reminder_minutes_before;
        if (hour === null || minute === null || offset === null || offset <= 0) {
          continue;
        }

        const scheduledMin = hour * 60 + minute;
        const rawReminderMin = scheduledMin - offset;
        const wrappedReminderMin = ((rawReminderMin % 1440) + 1440) % 1440;
        const diffMin = ((clock.minuteOfDay - wrappedReminderMin) + 1440) % 1440;

        // Send if reminder time is within the last 2 minutes [0, 2]
        if (diffMin < 0 || diffMin > 2) {
          continue;
        }

        // Midnight edge:
        // If current local minute wrapped past 00:00 (nowMin < wrappedReminderMin),
        // the reminder occurred on yesterday's local calendar date.
        const reminderDate =
          clock.minuteOfDay < wrappedReminderMin
            ? addDaysIso(clock.localDate, -1)
            : clock.localDate;

        // If the reminder itself wrapped before midnight for an early-morning habit (rawReminderMin < 0),
        // the habit occurrence is on the following calendar day (reminderDate + 1).
        const habitOccurrenceDate =
          rawReminderMin < 0 ? addDaysIso(reminderDate, 1) : reminderDate;

        const effectiveDate = habit.due_date ?? getLocalDateStr(habit.created_at, timezone);
        const isRecurring = habit.is_recurring ?? true;

        if (!isRecurring) {
          // One-time task: match due_date (falling back to created_at local date if due_date is null).
          if (effectiveDate !== habitOccurrenceDate) {
            continue;
          }
        } else {
          // Recurring habit: only valid on or after its start date (due_date or created_at local date).
          if (habitOccurrenceDate < effectiveDate) {
            continue;
          }
        }

        candidates.push({ habit, reminderDate, habitOccurrenceDate });
      }

      if (candidates.length === 0) continue;

      // 3. Fail-safe completion check against habit_logs (never silently skip on error).
      const uniqueOccurrenceDates = [
        ...new Set(candidates.map((c) => c.habitOccurrenceDate)),
      ];

      const { data: logsData, error: logsError } = await supabase
        .from("habit_logs")
        .select("habit_id, log_date")
        .eq("user_id", userId)
        .in("log_date", uniqueOccurrenceDates);

      if (logsError) {
        console.error(
          `[send-habit-reminders] habit_logs check failed for user ${userId}; skipping batch to avoid reminding completed habits:`,
          logsError,
        );
        continue;
      }

      const completedKeys = new Set<string>();
      for (const row of logsData ?? []) {
        completedKeys.add(`${row.habit_id}_${row.log_date}`);
      }

      for (const candidate of candidates) {
        const { habit, reminderDate, habitOccurrenceDate } = candidate;

        if (completedKeys.has(`${habit.id}_${habitOccurrenceDate}`)) {
          continue;
        }

        // 4. Atomic claim in habit_reminder_dispatches using UNIQUE(habit_id, reminder_date)
        const { data: claimedRows, error: claimError } = await supabase
          .from("habit_reminder_dispatches")
          .upsert(
            {
              user_id: userId,
              habit_id: habit.id,
              reminder_date: reminderDate,
            },
            { onConflict: "habit_id,reminder_date", ignoreDuplicates: true },
          )
          .select("id");

        if (claimError) {
          console.error(
            `[send-habit-reminders] Failed to claim dispatch for habit ${habit.id}:`,
            claimError,
          );
          continue;
        }

        // Already dispatched in this or an overlapping cron run.
        if (!claimedRows || claimedRows.length === 0) {
          continue;
        }

        const claimedId = claimedRows[0].id as string;

        const offsetMinutes = habit.reminder_minutes_before ?? 10;
        const unitLabel = offsetMinutes === 1 ? "minute" : "minutes";
        const bodyText = habit.scheduled_time
          ? `Starts in ${offsetMinutes} ${unitLabel} · ${habit.scheduled_time}`
          : `Starts in ${offsetMinutes} ${unitLabel}`;
        const payload = JSON.stringify({
          title: habit.title,
          body: bodyText,
          icon: "/icons/Icon-192.png?v=3",
          badge: "/icons/Icon-192.png?v=3",
          tag: `fitstack_habit_${habit.id}`,
          data: { url: "/" },
        });

        let successCount = 0;

        for (const sub of subscriptions) {
          try {
            const pushSub = appServer.subscribe({
              endpoint: sub.endpoint,
              keys: {
                p256dh: sub.p256dh,
                auth: sub.auth,
              },
            });
            await pushSub.pushTextMessage(payload, {
              urgency: Urgency.High,
              ttl: 3600,
            });
            successCount++;
            totalPushesSent++;
          } catch (err) {
            if (
              err instanceof PushMessageError &&
              (err.response.status === 404 || err.response.status === 410)
            ) {
              console.warn(
                `[send-habit-reminders] Removing expired subscription ${sub.id} (HTTP ${err.response.status})`,
              );
              const { error: delError } = await supabase
                .from("push_subscriptions")
                .delete()
                .eq("id", sub.id);
              if (delError) {
                console.error(
                  `[send-habit-reminders] Failed deleting expired subscription ${sub.id}:`,
                  delError,
                );
              } else {
                totalSubsDeleted++;
              }
            } else {
              console.error(
                `[send-habit-reminders] Push delivery failed for subscription ${sub.id}:`,
                err,
              );
            }
          }
        }

        if (successCount > 0) {
          totalHabitsSent++;
        } else {
          // No subscription succeeded; roll back dispatch claim so next minute in window can retry if transient.
          const { error: rollbackErr } = await supabase
            .from("habit_reminder_dispatches")
            .delete()
            .eq("id", claimedId);
          if (rollbackErr) {
            console.error(
              `[send-habit-reminders] Failed rolling back dispatch claim ${claimedId}:`,
              rollbackErr,
            );
          }
        }
      }
    }

    return new Response(
      JSON.stringify({
        ok: true,
        users: usersMap.size,
        habitsSent: totalHabitsSent,
        pushesSent: totalPushesSent,
        expiredDeleted: totalSubsDeleted,
      }),
      { status: 200, headers: { "Content-Type": "application/json" } },
    );
  } catch (err) {
    console.error("[send-habit-reminders] Unhandled error:", err);
    return new Response(JSON.stringify({ error: "Internal server error" }), {
      status: 500,
      headers: { "Content-Type": "application/json" },
    });
  }
});
