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
  eventActivityId,
  type LiveActivityAction,
  liveActivityMessage,
  pluginActivityUuid,
  timetableActivityId,
} from "../_shared/live_activity/message.ts";
import {
  endedScheduleState,
  type EventInfo,
  eventMatchesProfile,
  scheduleContentState,
  type SchedulePoint,
} from "../_shared/live_activity/schedule.ts";
import {
  type ContentState,
  endedContentState,
  type Lesson,
  timetableContentState,
} from "../_shared/live_activity/timetable.ts";

type TickItem = {
  cohort: string;
  /** "timetable" (Stundenplan je Kohorte) oder "event" (Ablaufplan). */
  kind?: string;
  day?: string;
  action: LiveActivityAction;
  lessons: Lesson[] | SchedulePoint[];
  info?: EventInfo | null;
};

type Profile = {
  class_name: string | null;
  schooltrack: string | null;
  language_subject: string | null;
  arts_subject: string | null;
  school_completed_at: string | null;
  choir: string | null;
  voice: string | null;
};

type DeviceRow = {
  id: string;
  device_id: string;
  schedule_filter: string | null;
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

/** Platzhalter in live_activity_tokens: per Push gestartet, Token fehlt noch. */
const PENDING_TOKEN = "";

/**
 * Aktion und Update-Token fuer ein Geraet. iOS-Geraete mit Push-to-Start, die
 * fuer diese Activity noch nie einen Start bekommen haben (App neu installiert
 * oder aktualisiert, nachdem die Activity schon lief), bekommen statt des
 * Updates einen Start, sonst sehen sie bis zum naechsten Tag nichts.
 */
function deliveryFor(
  device: DeviceRow,
  action: LiveActivityAction,
  stored: string | undefined,
  legacyToken: string | null,
): { action: LiveActivityAction; updateToken: string | null } {
  if (device.platform !== "ios") return { action, updateToken: null };
  if (!device.live_activity_push_start) {
    // Alte App-Versionen melden den Token ohne Activity-Zuordnung.
    return { action, updateToken: stored || legacyToken };
  }
  if (action === "update" && stored === undefined) {
    return { action: "start", updateToken: null };
  }
  // Laeuft die Activity schon (z. B. lokal von der App gestartet), nur
  // aktualisieren statt eine zweite zu starten.
  if (action === "start" && stored) {
    return { action: "update", updateToken: stored };
  }
  return { action, updateToken: stored || null };
}

function startedUuid(
  device: DeviceRow,
  action: LiveActivityAction,
  uuid: string,
): string | null {
  return device.platform === "ios" && action === "start" ? uuid : null;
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
      "id, device_id, schedule_filter, platform, fcm_token, push_to_start_token, live_activity_push_token, live_activity_push_start, profiles!inner(class_name, schooltrack, language_subject, arts_subject, school_completed_at, choir, voice)",
    )
    .not("fcm_token", "is", null);
  if (error) throw new Error(error.message);

  const devices: Array<{ device: DeviceRow; profile: Profile }> = [];
  for (const device of (data ?? []) as unknown as DeviceRow[]) {
    const profile = Array.isArray(device.profiles)
      ? device.profiles[0]
      : device.profiles;
    if (profile) devices.push({ device, profile });
  }

  // Update-Tokens pro Geraet und Activity (attributes.id der App).
  const activityIds = items.map((item) =>
    item.kind === "event" && item.info
      ? eventActivityId(item.info.event_id)
      : timetableActivityId(item.day ?? day)
  );
  const uuids = await Promise.all(
    activityIds.map(async (id) => (await pluginActivityUuid(id)).toLowerCase()),
  );
  const tokens = new Map<string, string>();
  const { data: tokenRows, error: tokenError } = await supabase
    .from("live_activity_tokens")
    .select("device_id, activity_uuid, token")
    .in("activity_uuid", uuids);
  if (tokenError) throw new Error(tokenError.message);
  for (const row of tokenRows ?? []) {
    tokens.set(
      `${row.device_id}|${String(row.activity_uuid).toLowerCase()}`,
      row.token,
    );
  }

  const jobs: Array<{
    device: DeviceRow;
    message: Record<string, unknown>;
    startedUuid: string | null;
  }> = [];
  let skipped = 0;
  for (const [index, item] of items.entries()) {
    const activityId = activityIds[index];
    const uuid = uuids[index];
    const itemDay = item.day ?? day;

    if (item.kind === "event" && item.info) {
      const info = item.info;
      for (const { device, profile } of devices) {
        if (!eventMatchesProfile(info, profile)) continue;
        const live = item.action === "end" ? null : scheduleContentState(
          info,
          item.lessons as SchedulePoint[],
          profile,
          device.schedule_filter ?? "all",
          now,
        );
        // Mit Filter "mine" kann fuer ein Geraet gerade nichts sichtbar sein.
        if (!live && item.action === "start") {
          skipped++;
          continue;
        }
        const state = live ?? endedScheduleState(info);
        const { action, updateToken } = deliveryFor(
          device,
          live ? item.action : "end",
          tokens.get(`${device.device_id}|${uuid}`),
          null,
        );
        const message = await liveActivityMessage(device, {
          action,
          activityId,
          type: "schedule_live_activity",
          state,
          now,
          alert: {
            title: info.title,
            body: live ? `Jetzt: ${state.currentTitle}` : info.title,
          },
          updateToken,
        });
        if (message) {
          jobs.push({
            device,
            message,
            startedUuid: startedUuid(device, action, uuid),
          });
        } else skipped++;
      }
      continue;
    }

    const live = item.action === "end"
      ? null
      : timetableContentState(itemDay, item.lessons as Lesson[], now);
    // Ohne laufenden Zustand (z. B. Tagesende knapp ueberschritten) beenden.
    const action: LiveActivityAction = live ? item.action : "end";
    const state = live ?? endedContentState(itemDay);
    const alert = startAlert(state);
    for (const { device, profile } of devices) {
      if (profile.school_completed_at || cohortKey(profile) !== item.cohort) {
        continue;
      }
      const delivery = deliveryFor(
        device,
        action,
        tokens.get(`${device.device_id}|${uuid}`),
        device.live_activity_push_token,
      );
      const message = await liveActivityMessage(device, {
        action: delivery.action,
        activityId,
        type: "timetable_live_activity",
        state,
        now,
        alert,
        updateToken: delivery.updateToken,
      });
      if (message) {
        jobs.push({
          device,
          message,
          startedUuid: startedUuid(device, delivery.action, uuid),
        });
      } else skipped++;
    }
  }

  const results = await mapWithConcurrency(
    jobs,
    async ({ device, message, startedUuid }) => ({
      device,
      startedUuid,
      result: await sendFcmMessage(serviceAccount, message),
    }),
  );

  // Gestartete iOS-Activities vormerken, bis die App ihren Token meldet, damit
  // der naechste Takt nicht noch einmal startet. Ein bereits gemeldeter Token
  // bleibt unangetastet.
  const startedRows = results
    .filter(({ result, startedUuid }) => result.ok && startedUuid)
    .map(({ device, startedUuid }) => ({
      device_id: device.device_id,
      activity_uuid: startedUuid,
      token: PENDING_TOKEN,
    }));
  if (startedRows.length > 0) {
    const { error: pendingError } = await supabase
      .from("live_activity_tokens")
      .upsert(startedRows, { ignoreDuplicates: true });
    if (pendingError) console.error(`live_activity: ${pendingError.message}`);
  }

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
  body: { device_id?: unknown; token?: unknown; activity_uuid?: unknown },
): Promise<Response> {
  const deviceId = String(body.device_id ?? "");
  const token = String(body.token ?? "");
  const activityUuid = String(body.activity_uuid ?? "");
  if (!UUID_RE.test(deviceId) || !TOKEN_RE.test(token)) {
    return json({ error: "device_id and token required" }, 400);
  }

  const now = new Date().toISOString();
  const { error } = UUID_RE.test(activityUuid)
    ? await supabase.from("live_activity_tokens").upsert({
      device_id: deviceId,
      activity_uuid: activityUuid.toLowerCase(),
      token,
      updated_at: now,
    })
    // Aeltere App-Versionen ohne Activity-Zuordnung.
    : await supabase
      .from("profile_push_devices")
      .update({ live_activity_push_token: token, updated_at: now })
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
