/**
 * Studienversion "Chrono neu" (R12): geplante Live-Activity-Updates fuer
 * Testgeraete unter einer Studienzeit.
 *
 * mode "dispatch": vom Cron-Job study-live-activity-dispatch (jede Minute)
 * aufgerufen, nur wenn etwas faellig ist; geschuetzt per x-cron-secret.
 * Nimmt alle Updates, die in der naechsten Minute faellig sind, aus der
 * Tabelle (loeschen und zurueckgeben, damit kein zweiter Lauf sie sendet),
 * wartet bis kurz vor den Zeitpunkt und sendet sie per FCM an den
 * Update-Token genau dieser Activity.
 *
 * Die App schreibt die Updates selbst (Inhalt fertig, Zeitpunkte in echter
 * Zeit). Diese Funktion rechnet nichts und kennt keine Studienzeit.
 * Produktionstabellen liest sie nur (fcm_token des Geraets).
 */

import {
  createClient,
  type SupabaseClient,
} from "npm:@supabase/supabase-js@2.49.1";
import { parseServiceAccountJson, sendFcmMessage } from "./fcm.ts";

/** Apple und Firebase brauchen 1 bis 3 Sekunden bis zum Geraet. */
const LEAD_MS = 3000;
/** Der Takt laeuft jede Minute; etwas Ueberlappung, damit nichts fehlt. */
const WINDOW_MS = 70_000;
/** Laengste Wartezeit innerhalb eines Aufrufs. */
const MAX_WAIT_MS = 90_000;
/** Aeltere Updates (z. B. nach einem Ausfall) nicht mehr senden. */
const STALE_MS = 10 * 60_000;

type UpdateRow = {
  id: number;
  user_id: string;
  device_id: string;
  activity_id: string;
  event: "update" | "end";
  content_state: Record<string, unknown>;
  deliver_at: string;
};

type TokenRow = {
  user_id: string;
  device_id: string;
  activity_id: string;
  token: string;
};

type DeviceRow = {
  user_id: string;
  device_id: string;
  platform: string;
  fcm_token: string | null;
};

declare const EdgeRuntime:
  | { waitUntil(promise: Promise<unknown>): void }
  | undefined;

function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json" },
  });
}

function sleep(ms: number): Promise<void> {
  return new Promise((resolve) => setTimeout(resolve, ms));
}

/** ActivityKit-Push ueber FCM an genau eine laufende Activity. */
function liveActivityUpdateMessage(
  fcmToken: string,
  liveActivityToken: string,
  row: UpdateRow,
  timestamp: number,
): Record<string, unknown> {
  const aps: Record<string, unknown> = {
    timestamp,
    event: row.event,
    "content-state": row.content_state,
  };
  if (row.event === "end") {
    aps["dismissal-date"] = timestamp;
  }
  return {
    token: fcmToken,
    apns: {
      live_activity_token: liveActivityToken,
      headers: { "apns-priority": "10" },
      payload: { aps },
    },
  };
}

async function handleDispatch(supabase: SupabaseClient) {
  const startedMs = Date.now();
  const until = new Date(startedMs + WINDOW_MS).toISOString();

  const { data, error } = await supabase
    .from("study_live_activity_updates")
    .delete()
    .lte("deliver_at", until)
    .select(
      "id, user_id, device_id, activity_id, event, content_state, deliver_at",
    );
  if (error) throw new Error(error.message);

  const rows = ((data ?? []) as UpdateRow[]).sort((a, b) =>
    Date.parse(a.deliver_at) - Date.parse(b.deliver_at)
  );
  if (rows.length === 0) return { sent: 0, failed: 0, skipped: 0 };

  const userIds = [...new Set(rows.map((row) => row.user_id))];
  const [tokenResult, deviceResult] = await Promise.all([
    supabase
      .from("study_live_activity_tokens")
      .select("user_id, device_id, activity_id, token")
      .in("user_id", userIds),
    supabase
      .from("profile_push_devices")
      .select("user_id, device_id, platform, fcm_token")
      .in("user_id", userIds),
  ]);
  if (tokenResult.error) throw new Error(tokenResult.error.message);
  if (deviceResult.error) throw new Error(deviceResult.error.message);

  const tokens = new Map<string, string>();
  for (const row of (tokenResult.data ?? []) as TokenRow[]) {
    tokens.set(`${row.user_id}|${row.device_id}|${row.activity_id}`, row.token);
  }
  const devices = new Map<string, DeviceRow>();
  for (const row of (deviceResult.data ?? []) as DeviceRow[]) {
    devices.set(`${row.user_id}|${row.device_id}`, row);
  }

  const serviceAccount = parseServiceAccountJson(
    Deno.env.get("FIREBASE_SERVICE_ACCOUNT_JSON") ?? "",
  );

  let sent = 0;
  let failed = 0;
  let skipped = 0;
  for (const row of rows) {
    const atMs = Date.parse(row.deliver_at);
    const token = tokens.get(
      `${row.user_id}|${row.device_id}|${row.activity_id}`,
    );
    const device = devices.get(`${row.user_id}|${row.device_id}`);
    if (
      atMs < startedMs - STALE_MS ||
      !token ||
      !device ||
      device.platform !== "ios" ||
      !device.fcm_token
    ) {
      skipped++;
      continue;
    }

    const wait = atMs - LEAD_MS - Date.now();
    if (wait > 0) await sleep(Math.min(wait, MAX_WAIT_MS));

    // Zeitstempel der Grenze selbst: ActivityKit verwirft aeltere Pushes.
    const timestamp = Math.floor(Math.max(Date.now(), atMs) / 1000);
    const result = await sendFcmMessage(
      serviceAccount,
      liveActivityUpdateMessage(device.fcm_token, token, row, timestamp),
    );
    if (result.ok) {
      sent++;
    } else {
      failed++;
      console.error(
        `study_live_activity: FCM ${row.activity_id} ${result.errorCode} ${result.errorMessage}`,
      );
    }
  }

  const summary = { sent, failed, skipped };
  console.log(JSON.stringify({ tag: "study_live_activity", ...summary }));
  return summary;
}

Deno.serve(async (req) => {
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405);

  let body: Record<string, unknown>;
  try {
    body = await req.json();
  } catch {
    return json({ error: "Invalid JSON body" }, 400);
  }
  if (body.mode !== "dispatch") return json({ error: "Invalid mode" }, 400);

  const secret = Deno.env.get("SCHEDULE_LIVE_ACTIVITY_CRON_SECRET");
  if (!secret || req.headers.get("x-cron-secret") !== secret) {
    return json({ error: "Unauthorized" }, 401);
  }

  const supabase = createClient(
    Deno.env.get("SUPABASE_URL") ?? "",
    Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "",
  );

  // Antwort sofort, das Warten bis zu den Zeitpunkten laeuft im Hintergrund.
  const run = handleDispatch(supabase).catch((e) =>
    console.error(
      JSON.stringify({ tag: "study_live_activity", error: String(e) }),
    )
  );
  if (typeof EdgeRuntime !== "undefined") {
    EdgeRuntime.waitUntil(run);
    return json({ accepted: true });
  }
  return json(await run);
});
