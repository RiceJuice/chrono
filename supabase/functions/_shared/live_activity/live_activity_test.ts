import { assertEquals } from "jsr:@std/assert@1";
import { endedContentState, timetableContentState } from "./timetable.ts";
import {
  liveActivityMessage,
  type LiveActivityPush,
  pluginActivityUuid,
} from "./message.ts";
import {
  eventMatchesProfile,
  scheduleContentState,
  type SchedulePoint,
} from "./schedule.ts";

const day = "2026-12-03";
const lessons = [
  {
    id: "a",
    title: "Physik",
    location: "R1",
    start: "2026-12-03T07:00:00Z",
    end: "2026-12-03T07:45:00Z",
  },
  {
    id: "b",
    title: "Religion",
    location: "",
    start: "2026-12-03T07:45:00Z",
    end: "2026-12-03T08:30:00Z",
  },
  {
    id: "c",
    title: "Englisch",
    location: "R12",
    start: "2026-12-03T09:35:00Z",
    end: "2026-12-03T10:20:00Z",
  },
];

Deno.test("vor dem Vorlauf und nach der letzten Stunde laeuft nichts", () => {
  assertEquals(
    timetableContentState(day, lessons, new Date("2026-12-03T06:44:59Z")),
    null,
  );
  assertEquals(
    timetableContentState(day, lessons, new Date("2026-12-03T10:20:00Z")),
    null,
  );
  assertEquals(
    timetableContentState(day, [], new Date("2026-12-03T07:10:00Z")),
    null,
  );
});

Deno.test("Vorlauf zeigt Countdown bis zur ersten Stunde", () => {
  const state = timetableContentState(
    day,
    lessons,
    new Date("2026-12-03T06:45:00Z"),
  )!;
  assertEquals(state.isPreStart, true);
  assertEquals(state.currentTitle, "Physik");
  assertEquals(state.currentSubtitle, "R1");
  assertEquals(state.segmentStartMs, Date.parse("2026-12-03T06:45:00Z"));
  assertEquals(state.segmentEndMs, Date.parse("2026-12-03T07:00:00Z"));
  assertEquals(state.remainingLessons, 3);
  assertEquals(state.appGroupId, "group.com.domspatzen.chronoapp");
});

Deno.test("Stundenwechsel und Pause", () => {
  const second = timetableContentState(
    day,
    lessons,
    new Date("2026-12-03T07:45:00Z"),
  )!;
  assertEquals(second.isPreStart, false);
  assertEquals(second.currentTitle, "Religion");
  assertEquals(second.nextTitle, "Englisch");
  assertEquals(second.remainingLessons, 1);

  const pause = timetableContentState(
    day,
    lessons,
    new Date("2026-12-03T08:30:00Z"),
  )!;
  assertEquals(pause.isPreStart, true);
  assertEquals(pause.currentTitle, "Englisch");
  assertEquals(pause.segmentStartMs, Date.parse("2026-12-03T08:30:00Z"));
  assertEquals(pause.segmentEndMs, Date.parse("2026-12-03T09:35:00Z"));
  assertEquals(pause.hasNext, false);
});

Deno.test("UUID wie im live_activities-Plugin (RFC 4122 v5)", async () => {
  assertEquals(
    await pluginActivityUuid("timetable_2026-12-03"),
    "F848506D-7A3B-5594-927C-25D058B7240D",
  );
});

const ios = {
  platform: "ios",
  fcm_token: "fcm",
  push_to_start_token: "ab12",
  live_activity_push_start: true,
};
const now = new Date("2026-12-03T06:45:00Z");
const alert = { title: "Stundenplan", body: "Physik um 08:00" };

function push(overrides: Partial<LiveActivityPush>): LiveActivityPush {
  return {
    action: "update",
    activityId: "timetable_2026-12-03",
    type: "timetable_live_activity",
    state: timetableContentState(day, lessons, now)!,
    now,
    alert,
    updateToken: "cd34",
    ...overrides,
  };
}

type ApnsMessage = {
  apns: {
    live_activity_token: string;
    payload: { aps: Record<string, unknown> };
  };
};

Deno.test("iOS Push-to-Start mit alert, attributes und input-push-token", async () => {
  const message = await liveActivityMessage(
    ios,
    push({ action: "start" }),
  ) as ApnsMessage;
  assertEquals(message.apns.live_activity_token, "ab12");
  const aps = message.apns.payload.aps;
  assertEquals(aps.event, "start");
  assertEquals(aps.alert, alert);
  assertEquals(aps["attributes-type"], "LiveActivitiesAppAttributes");
  assertEquals(aps.attributes, { id: "F848506D-7A3B-5594-927C-25D058B7240D" });
  assertEquals(aps["input-push-token"], 1);
  assertEquals(aps.timestamp, Math.floor(now.getTime() / 1000));
});

Deno.test("iOS Update/Ende nutzen den Token der Activity, ohne Token wird uebersprungen", async () => {
  const end = await liveActivityMessage(
    ios,
    push({ action: "end", state: endedContentState(day) }),
  ) as ApnsMessage;
  assertEquals(end.apns.live_activity_token, "cd34");
  assertEquals(
    end.apns.payload.aps["dismissal-date"],
    Math.floor(now.getTime() / 1000),
  );
  assertEquals(end.apns.payload.aps.alert, undefined);

  assertEquals(
    await liveActivityMessage(ios, push({ updateToken: null })),
    null,
  );
  assertEquals(
    await liveActivityMessage(
      { ...ios, live_activity_push_start: false },
      push({ action: "start" }),
    ),
    null,
  );
  assertEquals(
    await liveActivityMessage(
      { ...ios, push_to_start_token: " " },
      push({ action: "start" }),
    ),
    null,
  );
});

Deno.test("Android bekommt eine reine Datennachricht ohne notification", async () => {
  const android = {
    platform: "android",
    fcm_token: "fcm-a",
    push_to_start_token: null,
    live_activity_push_start: false,
  };
  const start = await liveActivityMessage(
    android,
    push({
      action: "start",
      type: "schedule_live_activity",
      activityId: "event_x",
    }),
  ) as Record<string, unknown> & { data: Record<string, string> };
  assertEquals(start.notification, undefined);
  assertEquals(start.data.event, "update");
  assertEquals(start.data.type, "schedule_live_activity");
  assertEquals(start.data["activity-id"], "event_x");
  assertEquals(JSON.parse(start.data["content-state"]).currentTitle, "Physik");

  const end = await liveActivityMessage(android, push({ action: "end" })) as {
    data: Record<string, string>;
  };
  assertEquals(end.data.event, "end");
});

const info = {
  event_id: "e1",
  title: "Konzert Dom",
  location: "Dom",
  choir: ["Giehl"],
  voices: [],
};
const points: SchedulePoint[] = [
  {
    id: "p1",
    title: "Abfahrt",
    location: "Schule",
    start: "2027-01-16T15:00:00Z",
    end: "2027-01-16T16:30:00Z",
    raw_end: null,
    choir: ["Giehl"],
    voices: [],
  },
  {
    id: "p2",
    title: "Einsingen Sopran",
    location: "Dom",
    start: "2027-01-16T16:30:00Z",
    end: "2027-01-16T18:00:00Z",
    raw_end: null,
    choir: ["Giehl"],
    voices: ["Sopran"],
  },
  {
    id: "p3",
    title: "Konzert",
    location: "Dom",
    start: "2027-01-16T18:00:00Z",
    end: "2027-01-16T20:00:00Z",
    raw_end: "2027-01-16T20:00:00Z",
    choir: [],
    voices: [],
  },
];
const bass = { choir: "Giehl", voice: "Bass" };

Deno.test("Ablaufplan: Zielgruppe nach Chor", () => {
  assertEquals(eventMatchesProfile(info, bass), true);
  assertEquals(
    eventMatchesProfile(info, { choir: "DKM", voice: "Bass" }),
    false,
  );
});

Deno.test("Ablaufplan: aktueller und naechster Punkt", () => {
  const state = scheduleContentState(
    info,
    points,
    bass,
    "all",
    new Date("2027-01-16T16:30:00Z"),
  )!;
  assertEquals(state.kind, "schedule");
  assertEquals(state.eventId, "e1");
  assertEquals(state.currentTitle, "Einsingen Sopran");
  assertEquals(state.nextTitle, "Konzert");
  assertEquals(state.segmentEndMs, Date.parse("2027-01-16T18:00:00Z"));
  assertEquals(
    scheduleContentState(
      info,
      points,
      bass,
      "all",
      new Date("2027-01-16T14:59:00Z"),
    ),
    null,
  );
  assertEquals(
    scheduleContentState(
      info,
      points,
      bass,
      "all",
      new Date("2027-01-16T20:00:00Z"),
    ),
    null,
  );
});

Deno.test("Ablaufplan mit Filter mine: fremde Stimme ausgeblendet", () => {
  const state = scheduleContentState(
    info,
    points,
    bass,
    "mine",
    new Date("2027-01-16T16:00:00Z"),
  )!;
  assertEquals(state.currentTitle, "Abfahrt");
  // Ohne den Sopran-Punkt laeuft die Abfahrt bis zum Konzert.
  assertEquals(state.segmentEndMs, Date.parse("2027-01-16T18:00:00Z"));
  assertEquals(state.nextTitle, "Konzert");
});

Deno.test("letzter Ablaufpunkt ohne Endzeit zeigt keinen Countdown", () => {
  const info = {
    event_id: "e1",
    title: "Tour",
    location: "",
    choir: [],
    voices: [],
    day_end: "2026-12-05T23:00:00Z",
  };
  const points: SchedulePoint[] = [{
    id: "p1",
    title: "Abendfreizeit",
    location: "",
    start: "2026-12-05T18:15:00Z",
    end: "2026-12-05T23:00:00Z",
    raw_end: null,
    choir: [],
    voices: [],
  }];
  const profile = { choir: null, voice: null };
  const state = scheduleContentState(
    info,
    points,
    profile,
    "all",
    new Date("2026-12-05T20:00:00Z"),
  )!;
  assertEquals(state.segmentEndMs, state.segmentStartMs);
  assertEquals(
    scheduleContentState(
      info,
      points,
      profile,
      "all",
      new Date("2026-12-05T23:00:00Z"),
    ),
    null,
  );
});
