import type { ContentState } from "./timetable.ts";

export type LiveActivityAction = "start" | "update" | "end";

export type LiveActivityDevice = {
  platform: string;
  fcm_token: string;
  push_to_start_token: string | null;
  /** App meldet den Token einer per Push gestarteten Activity zurueck. */
  live_activity_push_start: boolean;
};

export type LiveActivityPush = {
  action: LiveActivityAction;
  /** customId der App, z. B. timetable_2026-12-03 oder event_<uuid>. */
  activityId: string;
  /** FCM-Datentyp fuer Android, z. B. timetable_live_activity. */
  type: string;
  state: ContentState;
  now: Date;
  alert: { title: string; body: string };
  /** Update-Token genau dieser Activity (nur iOS update/end). */
  updateToken: string | null;
};

/** Gleiche IDs wie liveActivityCustomIdForTimetableDay/-ForEvent in der App. */
export function timetableActivityId(dayDate: string): string {
  return `timetable_${dayDate}`;
}

export function eventActivityId(eventId: string): string {
  return `event_${eventId}`;
}

// Namespace, den das live_activities-Plugin fuer uuid5(customId) verwendet.
const PLUGIN_UUID_NAMESPACE = "6ba7b8109dad11d180b400c04fd430c8";

/**
 * UUID v5 wie im live_activities-Plugin. Als `attributes.id` beim
 * Push-to-Start findet die App die per Push gestartete Activity ueber ihre
 * customId wieder, statt eine zweite zu starten.
 */
export async function pluginActivityUuid(customId: string): Promise<string> {
  const namespace = Uint8Array.from(
    PLUGIN_UUID_NAMESPACE.match(/../g)!.map((h) => parseInt(h, 16)),
  );
  const name = new TextEncoder().encode(customId);
  const input = new Uint8Array(namespace.length + name.length);
  input.set(namespace);
  input.set(name, namespace.length);
  const bytes = new Uint8Array(await crypto.subtle.digest("SHA-1", input))
    .slice(0, 16);
  bytes[6] = (bytes[6] & 0x0f) | 0x50;
  bytes[8] = (bytes[8] & 0x3f) | 0x80;
  const hex = Array.from(bytes, (b) => b.toString(16).padStart(2, "0")).join(
    "",
  );
  return [
    hex.slice(0, 8),
    hex.slice(8, 12),
    hex.slice(12, 16),
    hex.slice(16, 20),
    hex.slice(20),
  ].join("-").toUpperCase();
}

/**
 * FCM-Nachricht fuer ein Geraet oder null, wenn dem Geraet der dafuer noetige
 * Token fehlt.
 *
 * iOS: ActivityKit-Push (Push-to-Start bzw. Update/Ende ueber den Token der
 * laufenden Activity). Android: reine Datennachricht ohne sichtbare
 * Benachrichtigung, die App aktualisiert ihre laufende Benachrichtigung selbst.
 */
export async function liveActivityMessage(
  device: LiveActivityDevice,
  push: LiveActivityPush,
): Promise<Record<string, unknown> | null> {
  const { action, activityId, state, now } = push;

  if (device.platform !== "ios") {
    return {
      token: device.fcm_token,
      android: { priority: "high" },
      data: {
        type: push.type,
        // Das Plugin kennt auf Android nur update (legt bei Bedarf an) und end.
        event: action === "end" ? "end" : "update",
        "activity-id": activityId,
        timestamp: String(now.getTime()),
        "content-state": JSON.stringify(state),
      },
    };
  }

  // Ohne Rueckmeldung des Update-Tokens bliebe eine per Push gestartete
  // Activity stehen, bis die App geoeffnet wird.
  if (action === "start" && !device.live_activity_push_start) return null;
  const liveActivityToken =
    (action === "start" ? device.push_to_start_token : push.updateToken)
      ?.trim();
  if (!liveActivityToken) return null;

  const timestamp = Math.floor(now.getTime() / 1000);
  const aps: Record<string, unknown> = {
    timestamp,
    event: action,
    "content-state": state,
  };
  if (action === "start") {
    // Apple verlangt fuer Push-to-Start ein alert und dekodierbare attributes.
    aps["attributes-type"] = "LiveActivitiesAppAttributes";
    aps.attributes = { id: await pluginActivityUuid(activityId) };
    aps.alert = push.alert;
    // iOS 18+: Update-Token fuer die neue Activity erzeugen.
    aps["input-push-token"] = 1;
  }
  if (action === "end") {
    aps["dismissal-date"] = timestamp;
  }

  return {
    token: device.fcm_token,
    apns: {
      live_activity_token: liveActivityToken,
      headers: { "apns-priority": "10" },
      payload: { aps },
    },
  };
}
