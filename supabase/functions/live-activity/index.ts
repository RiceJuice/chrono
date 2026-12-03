/**
 * Stundenplan-Live-Activities.
 *
 * mode "tick":  von live_activity_tick() (pg_cron, Minuten-Takt) nur dann
 *               aufgerufen, wenn eine Stundengrenze erreicht ist oder sich der
 *               laufende Tagesplan geaendert hat. Geschuetzt per x-cron-secret.
 * mode "token": iOS meldet den Update-Token einer per Push gestarteten
 *               Activity (nativ in AppDelegate, ohne Login-Session). Die
 *               zufaellige Installations-ID des Geraets dient als Schluessel.
 */

import {
  createClient,
  type SupabaseClient,
} from "npm:@supabase/supabase-js@2.49.1";
import {
  isUnregisteredTokenError,
  parseServiceAccountJson,
  sendFcmMessage,
} from "../_shared/fcm_v1.ts";
import {
  type LiveActivityAction,
  liveActivityMessage,
} from "../_shared/live_activity/message.ts";
import {
  type ContentState,
  endedContentState,
  type Lesson,
  timetableContentState,
} from "../_shared/live_activity/timetable.ts";

type TickItem = {
  cohort: string;
  action: LiveActivityAction;
  lessons: Lesson[];
};

type Profile = {
  class_name: string | null;
  schooltrack: string | null;
  language_subject: string | null;
  arts_subject: string | null;
  school_completed_at: string | null;
};

type DeviceRow = {
  id: string;
  platform: string;
  fcm_token: string;
  push_to_start_token: string | null;
  live_activity_push_token: string | null;
  live_activity_push_start: boolean;
  profiles: Profile | Profile[] | null;
};

const CONCURRENCY = 12;
/**
 * Vorlauf vor der Stundengrenze: Apple und Firebase brauchen 1 bis 3 Sekunden
 * bis zum Geraet, der Push soll genau zur Grenze ankommen.
 */
const LEAD_MS = 3000;
/** Laengste Wartezeit; der Takt ruft eine Minute vor der Grenze auf. */
const MAX_WAIT_MS = 90_000;

declare const EdgeRuntime:
  | { waitUntil(promise: Promise<unknown>): void }
  | undefined;
const DAY_RE = /^\d{4}-\d{2}-\d{2}$/;
const UUID_RE =
  /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const TOKEN_RE = /^[0-9a-f]{32,512}$/i;

function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json" },
  });
}

/** Gleicher Schluessel wie in live_activity_tick(): klasse|zweig|sprache|kunst. */
function cohortKey(profile: Profile): string {
  return [
    profile.class_name,
    profile.schooltrack,
    profile.language_subject,
    profile.arts_subject,
  ].map((value) => value ?? "").join("|");
}

const berlinTime = new Intl.DateTimeFormat("de-DE", {
  timeZone: "Europe/Berlin",
  hour: "2-digit",
  minute: "2-digit",
});

function startAlert(state: ContentState): { title: string; body: string } {
  const title = String(state.currentTitle);
  if (!state.isPreStart) {
    return { title: "Stundenplan", body: `Jetzt: ${title}` };
  }
  const start = berlinTime.format(new Date(Number(state.segmentEndMs)));
  return { title: "Stundenplan", body: `${title} um ${start}` };
}

async function mapWithConcurrency<T, R>(
  items: T[],
  fn: (item: T) => Promise<R>,
): Promise<R[]> {
  const results: R[] = new Array(items.length);
  let next = 0;
  const worker = async () => {
    while (next < items.length) {
      const index = next++;
      results[index] = await fn(items[index]);
    }
  };
  await Promise.all(
    Array.from({ length: Math.min(CONCURRENCY, items.length) }, worker),
  );
  return results;
}

type Tick = { day: string; items: TickItem[]; atMs: number };

function parseTick(
  body: { day?: unknown; at?: unknown; items?: unknown },
): Tick | null {
  const day = String(body.day ?? "");
  if (!DAY_RE.test(day) || !Array.isArray(body.items)) return null;
  return {
    day,
    items: body.items as TickItem[],
    atMs: Date.parse(String(body.at ?? "")) || 0,
  };
}

/** Wartet bis kurz vor die Grenze, damit der Push genau dann ankommt. */
async function waitForBoundary(atMs: number): Promise<void> {
  const wait = atMs - LEAD_MS - Date.now();
  if (wait > 0) {
    await new Promise((resolve) =>
      setTimeout(resolve, Math.min(wait, MAX_WAIT_MS))
    );
  }
}

async function handleTick(
  supabase: SupabaseClient,
  { day, items, atMs }: Tick,
) {
  await waitForBoundary(atMs);
  const serviceAccount = parseServiceAccountJson(
    Deno.env.get("FIREBASE_SERVICE_ACCOUNT_JSON") ?? "",
  );
  // Inhalt immer fuer die Grenze selbst berechnen, auch wenn der Push
  // LEAD_MS davor rausgeht, sonst zeigt die Activity noch die alte Stunde.
  const now = new Date(Math.max(Date.now(), atMs));

  const { data, error } = await supabase
    .from("profile_push_devices")
    .select(
      "id, platform, fcm_token, push_to_start_token, live_activity_push_token, live_activity_push_start, profiles!inner(class_name, schooltrack, language_subject, arts_subject, school_completed_at)",
    )
    .not("fcm_token", "is", null);
  if (error) throw new Error(error.message);

  const devicesByCohort = new Map<string, DeviceRow[]>();
  for (const device of (data ?? []) as unknown as DeviceRow[]) {
    const profile = Array.isArray(device.profiles)
      ? device.profiles[0]
      : device.profiles;
    if (!profile || profile.school_completed_at) continue;
    const key = cohortKey(profile);
    const list = devicesByCohort.get(key);
    if (list) list.push(device);
    else devicesByCohort.set(key, [device]);
  }

  const jobs: Array<{ device: DeviceRow; message: Record<string, unknown> }> =
    [];
  let skipped = 0;
  for (const item of items) {
    const devices = devicesByCohort.get(item.cohort) ?? [];
    const live = item.action === "end"
      ? null
      : timetableContentState(day, item.lessons ?? [], now);
    // Ohne laufenden Zustand (z. B. Tagesende knapp ueberschritten) beenden.
    const action: LiveActivityAction = live ? item.action : "end";
    const state = live ?? endedContentState(day);
    const alert = startAlert(state);
    for (const device of devices) {
      const message = await liveActivityMessage(
        device,
        action,
        day,
        state,
        now,
        alert,
      );
      if (message) jobs.push({ device, message });
      else skipped++;
    }
  }

  const results = await mapWithConcurrency(
    jobs,
    async ({ device, message }) => ({
      device,
      result: await sendFcmMessage(serviceAccount, message),
    }),
  );

  const unregistered = results
    .filter(({ result }) =>
      !result.ok && isUnregisteredTokenError(result.errorCode)
    )
    .map(({ device }) => device.id);
  if (unregistered.length > 0) {
    await supabase.from("profile_push_devices").delete().in("id", unregistered);
  }

  const failures = results.filter(({ result }) => !result.ok);
  for (const { device, result } of failures) {
    console.error(
      `live_activity: FCM ${device.id} ${result.errorCode} ${result.errorMessage}`,
    );
  }

  const summary = {
    day,
    items: items.map((item) => `${item.cohort}=${item.action}`),
    sent: results.length - failures.length,
    failed: failures.length,
    skipped,
  };
  console.log(JSON.stringify({ tag: "live_activity_tick", ...summary }));
  return summary;
}

async function handleToken(
  supabase: SupabaseClient,
  body: { device_id?: unknown; token?: unknown },
): Promise<Response> {
  const deviceId = String(body.device_id ?? "");
  const token = String(body.token ?? "");
  if (!UUID_RE.test(deviceId) || !TOKEN_RE.test(token)) {
    return json({ error: "device_id and token required" }, 400);
  }

  const { error } = await supabase
    .from("profile_push_devices")
    .update({
      live_activity_push_token: token,
      updated_at: new Date().toISOString(),
    })
    .eq("device_id", deviceId)
    .eq("platform", "ios");
  if (error) throw new Error(error.message);
  return json({ ok: true });
}

Deno.serve(async (req) => {
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405);

  let body: Record<string, unknown>;
  try {
    body = await req.json();
  } catch {
    return json({ error: "Invalid JSON body" }, 400);
  }

  const supabase = createClient(
    Deno.env.get("SUPABASE_URL") ?? "",
    Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "",
  );

  try {
    if (body.mode === "token") {
      return await handleToken(supabase, body);
    }
    if (body.mode === "tick") {
      const secret = Deno.env.get("SCHEDULE_LIVE_ACTIVITY_CRON_SECRET");
      if (!secret || req.headers.get("x-cron-secret") !== secret) {
        return json({ error: "Unauthorized" }, 401);
      }
      const tick = parseTick(body);
      if (!tick) return json({ error: "day and items required" }, 400);
      // Antwort sofort, die Wartezeit bis zur Grenze laeuft im Hintergrund.
      const run = handleTick(supabase, tick).catch((e) =>
        console.error(
          JSON.stringify({ tag: "live_activity_tick", error: String(e) }),
        )
      );
      if (typeof EdgeRuntime !== "undefined") {
        EdgeRuntime.waitUntil(run);
        return json({ accepted: true, items: tick.items.length });
      }
      return json(await run);
    }
    return json({ error: "Invalid mode" }, 400);
  } catch (e) {
    const detail = e instanceof Error ? e.message : String(e);
    console.error(JSON.stringify({ tag: "live_activity", error: detail }));
    return json({ error: "Unhandled error" }, 500);
  }
});
