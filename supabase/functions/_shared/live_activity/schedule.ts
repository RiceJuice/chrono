/**
 * Inhalt der Ablaufplan-Live-Activity (Konzerte, Reisen), berechnet aus den
 * Punkten, die live_activity_tick() pro Event und Tag mitschickt.
 */

import { APP_GROUP_ID, type ContentState } from "./timetable.ts";

export type SchedulePoint = {
  id: string;
  title: string;
  location: string;
  start: string;
  /** Effektives Ende ueber alle Punkte (Endzeit, sonst naechster Punkt). */
  end: string;
  /** Eingetragene Endzeit oder null. */
  raw_end: string | null;
  choir: string[];
  voices: string[];
};

export type EventInfo = {
  event_id: string;
  title: string;
  location: string;
  choir: string[];
  voices: string[];
};

export type ChoirProfile = { choir: string | null; voice: string | null };

function normalize(value: string | null | undefined): string {
  return (value ?? "").trim().toLowerCase();
}

function audienceMatches(
  profile: ChoirProfile,
  choirs: string[],
  voices: string[],
): boolean {
  const wantChoirs = choirs.map(normalize).filter(Boolean);
  const wantVoices = voices.map(normalize).filter(Boolean);
  const choir = normalize(profile.choir);
  const voice = normalize(profile.voice);
  if (wantChoirs.length > 0 && !wantChoirs.includes(choir)) return false;
  if (
    wantVoices.length > 0 &&
    (!voice || voice === "unknown" || !wantVoices.includes(voice))
  ) {
    return false;
  }
  return true;
}

/** Ob das Event fuer das Profil gedacht ist (Chor und Stimme). */
export function eventMatchesProfile(
  info: EventInfo,
  profile: ChoirProfile,
): boolean {
  return audienceMatches(profile, info.choir, info.voices);
}

/**
 * Zustand zum Zeitpunkt [now] oder null, wenn nichts (mehr) laeuft. Mit dem
 * Filter "mine" zaehlen nur Punkte fuer den eigenen Chor und die eigene Stimme.
 */
export function scheduleContentState(
  info: EventInfo,
  points: SchedulePoint[],
  profile: ChoirProfile,
  filter: string,
  now: Date,
): ContentState | null {
  const visible = filter === "mine"
    ? points.filter((p) => audienceMatches(profile, p.choir, p.voices))
    : points;
  const sorted = [...visible].sort((a, b) =>
    Date.parse(a.start) - Date.parse(b.start)
  );
  const nowMs = now.getTime();

  for (let i = 0; i < sorted.length; i++) {
    const current = sorted[i];
    const next = sorted[i + 1];
    const startMs = Date.parse(current.start);
    // Ende innerhalb der sichtbaren Punkte neu bestimmen (Filter "mine").
    const endMs = current.raw_end
      ? Date.parse(current.raw_end)
      : next
      ? Date.parse(next.start)
      : startMs + 45 * 60_000;
    if (nowMs >= endMs) continue;
    if (i === 0 && nowMs < startMs) return null;

    return {
      appGroupId: APP_GROUP_ID,
      kind: "schedule",
      eventId: info.event_id,
      currentTitle: current.title,
      currentSubtitle: current.location,
      hasNext: next != null,
      nextTitle: next?.title ?? "",
      nextSubtitle: next?.location ?? "",
      segmentStartMs: startMs,
      segmentEndMs: endMs,
    };
  }
  return null;
}

/** Inhalt fuer das Ende einer Ablaufplan-Activity. */
export function endedScheduleState(info: EventInfo): ContentState {
  return {
    appGroupId: APP_GROUP_ID,
    kind: "schedule",
    eventId: info.event_id,
    currentTitle: info.title,
    currentSubtitle: "",
    hasNext: false,
    nextTitle: "",
    nextSubtitle: "",
    segmentStartMs: 0,
    segmentEndMs: 0,
  };
}
