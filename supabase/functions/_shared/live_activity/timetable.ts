/**
 * Inhalt der Stundenplan-Live-Activity, berechnet aus den Stunden, die
 * live_activity_tick() (Datenbank) pro Kohorte mitschickt. Die Datenbank ist
 * damit die einzige Quelle fuer Serien, Ferien, Ausfaelle und Faecherwahl.
 */

export type Lesson = {
  id: string;
  title: string;
  location: string;
  start: string;
  end: string;
};

export type ContentState = Record<string, string | number | boolean>;

export const APP_GROUP_ID = "group.com.domspatzen.chronoapp";

const PRE_START_MS = 15 * 60_000;
const ACCENT_COLOR = "#124E30";

type Segment = {
  id: string;
  type: "lesson";
  title: string;
  shortTitle: string;
  subtitle: string;
  startMs: number;
  endMs: number;
  accentColor: string;
};

function toSegments(lessons: Lesson[]): Segment[] {
  return lessons
    .map((lesson) => ({
      id: lesson.id,
      type: "lesson" as const,
      title: lesson.title,
      shortTitle: lesson.title.trim().slice(0, 3),
      subtitle: lesson.location ?? "",
      startMs: Date.parse(lesson.start),
      endMs: Date.parse(lesson.end),
      accentColor: ACCENT_COLOR,
    }))
    .filter((s) => Number.isFinite(s.startMs) && s.endMs > s.startMs)
    .sort((a, b) => a.startMs - b.startMs || a.endMs - b.endMs);
}

/**
 * Zustand zum Zeitpunkt [now] oder null, wenn die Activity dann nicht laufen
 * soll (vor dem Vorlauf oder nach der letzten Stunde).
 */
export function timetableContentState(
  dayDate: string,
  lessons: Lesson[],
  now: Date,
): ContentState | null {
  const segments = toSegments(lessons);
  if (segments.length === 0) return null;

  const nowMs = now.getTime();
  const activityStartMs = segments[0].startMs - PRE_START_MS;
  const dayEndMs = Math.max(...segments.map((s) => s.endMs));
  if (nowMs < activityStartMs || nowMs >= dayEndMs) return null;

  for (let i = 0; i < segments.length; i++) {
    const current = segments[i];
    const isPreStart = nowMs < current.startMs;
    if (!isPreStart && nowMs >= current.endMs) continue;

    const next = segments[i + 1];
    return {
      appGroupId: APP_GROUP_ID,
      kind: "timetable",
      dayDate,
      segmentsJson: JSON.stringify(segments),
      activityStartMs,
      dayEndMs,
      remainingLessons: segments.length - i - (isPreStart ? 0 : 1),
      currentIndex: i,
      currentTitle: current.title,
      currentSubtitle: current.subtitle,
      hasNext: next != null,
      nextTitle: next?.title ?? "",
      nextSubtitle: next?.subtitle ?? "",
      segmentStartMs: isPreStart
        ? (i > 0 ? segments[i - 1].endMs : activityStartMs)
        : current.startMs,
      segmentEndMs: isPreStart ? current.startMs : current.endMs,
      accentColor: current.accentColor,
      isMeal: false,
      imageUrl: "",
      eventId: dayDate,
      isPreStart,
    };
  }
  return null;
}

/** Inhalt fuer das Ende einer Activity. */
export function endedContentState(dayDate: string): ContentState {
  return {
    appGroupId: APP_GROUP_ID,
    kind: "timetable",
    dayDate,
    segmentsJson: "[]",
    activityStartMs: 0,
    dayEndMs: 0,
    remainingLessons: 0,
    currentIndex: 0,
    currentTitle: "Stundenplan",
    currentSubtitle: "",
    hasNext: false,
    nextTitle: "",
    nextSubtitle: "",
    segmentStartMs: 0,
    segmentEndMs: 0,
    accentColor: ACCENT_COLOR,
    isMeal: false,
    imageUrl: "",
    eventId: dayDate,
    isPreStart: false,
  };
}
