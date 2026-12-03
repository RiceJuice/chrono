import { assertEquals } from "jsr:@std/assert@1";
import { endedContentState, timetableContentState } from "./timetable.ts";
import { liveActivityMessage, pluginActivityUuid } from "./message.ts";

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
  live_activity_push_token: "cd34",
  live_activity_push_start: true,
};
const now = new Date("2026-12-03T06:45:00Z");
const alert = { title: "Stundenplan", body: "Physik um 08:00" };

Deno.test("iOS Push-to-Start mit alert, attributes und input-push-token", async () => {
  const state = timetableContentState(day, lessons, now)!;
  const message = await liveActivityMessage(
    ios,
    "start",
    day,
    state,
    now,
    alert,
  ) as {
    apns: {
      live_activity_token: string;
      payload: { aps: Record<string, unknown> };
    };
  };
  assertEquals(message.apns.live_activity_token, "ab12");
  const aps = message.apns.payload.aps;
  assertEquals(aps.event, "start");
  assertEquals(aps.alert, alert);
  assertEquals(aps["attributes-type"], "LiveActivitiesAppAttributes");
  assertEquals(aps.attributes, { id: "F848506D-7A3B-5594-927C-25D058B7240D" });
  assertEquals(aps["input-push-token"], 1);
  assertEquals(aps.timestamp, Math.floor(now.getTime() / 1000));
});

Deno.test("iOS Update/Ende nutzen den Activity-Token, ohne Token wird uebersprungen", async () => {
  const state = endedContentState(day);
  const end = await liveActivityMessage(ios, "end", day, state, now, alert) as {
    apns: {
      live_activity_token: string;
      payload: { aps: Record<string, unknown> };
    };
  };
  assertEquals(end.apns.live_activity_token, "cd34");
  assertEquals(
    end.apns.payload.aps["dismissal-date"],
    Math.floor(now.getTime() / 1000),
  );
  assertEquals(end.apns.payload.aps.alert, undefined);

  assertEquals(
    await liveActivityMessage(
      { ...ios, live_activity_push_token: null },
      "update",
      day,
      state,
      now,
      alert,
    ),
    null,
  );
  assertEquals(
    await liveActivityMessage(
      { ...ios, live_activity_push_start: false },
      "start",
      day,
      state,
      now,
      alert,
    ),
    null,
  );
  assertEquals(
    await liveActivityMessage(
      { ...ios, push_to_start_token: " " },
      "start",
      day,
      state,
      now,
      alert,
    ),
    null,
  );
});

Deno.test("Android bekommt eine reine Datennachricht ohne notification", async () => {
  const state = timetableContentState(day, lessons, now)!;
  const android = {
    platform: "android",
    fcm_token: "fcm-a",
    push_to_start_token: null,
    live_activity_push_token: null,
    live_activity_push_start: false,
  };
  const start = await liveActivityMessage(
    android,
    "start",
    day,
    state,
    now,
    alert,
  ) as Record<string, unknown> & {
    data: Record<string, string>;
  };
  assertEquals(start.notification, undefined);
  assertEquals(start.data.event, "update");
  assertEquals(start.data["activity-id"], "timetable_2026-12-03");
  assertEquals(JSON.parse(start.data["content-state"]).currentTitle, "Physik");

  const end = await liveActivityMessage(
    android,
    "end",
    day,
    endedContentState(day),
    now,
    alert,
  ) as {
    data: Record<string, string>;
  };
  assertEquals(end.data.event, "end");
});
