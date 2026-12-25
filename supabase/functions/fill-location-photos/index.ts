import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "npm:@supabase/supabase-js@2";

// Fuellt calendar_events.image_paths fuer Orte ohne Bild mit Google-Places-Fotos.
// Nur fuer Admins: Authorization muss das Sitzungs-Token eines Admin-Kontos sein.
// verify_jwt allein reicht nicht, weil auch der oeffentliche anon-Key ein
// gueltiges JWT ist.
// Standard: dry_run = true -> zeigt nur, was passieren wuerde, schreibt nichts.
//
// Body (alles optional):
// {
//   "dry_run": true,          // false = wirklich hochladen und eintragen
//   "limit": 10,              // max. Anzahl Orte pro Aufruf
//   "max_photos": 3,          // Fotos pro Ort
//   "only": ["Verona (IT)"],  // optional: nur diese Orte
//   "region_hint": "Regensburg" // wird an kurze Ortsangaben ohne Komma angehaengt
// }

const GOOGLE_KEY = Deno.env.get("GOOGLE_PLACES_API_KEY");
const BUCKET = "calendar_images";

const supabase = createClient(
  Deno.env.get("SUPABASE_URL")!,
  Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
  { auth: { persistSession: false, autoRefreshToken: false } },
);

// Interne Raeume, die Google nicht kennt (1.01, 3.06, R:Kapelle, Speisesaal ...)
const SKIP_PATTERNS: RegExp[] = [
  /^\d+(\.\d+)?$/,
  /^R:/i,
  /^(speisesaal|chorsaal|wolfgangsaal|dek|aula|turnhalle|probensaal)\b/i,
];

/** Liefert eine Fehlerantwort, wenn der Aufrufer kein angemeldeter Admin ist. */
async function rejectNonAdmin(req: Request): Promise<Response | null> {
  const authHeader = req.headers.get("Authorization");
  if (!authHeader?.startsWith("Bearer ")) {
    return Response.json({ error: "Unauthorized" }, { status: 401 });
  }

  const { data, error } = await supabase.auth.getUser(
    authHeader.slice("Bearer ".length),
  );
  if (error || !data.user) {
    return Response.json({ error: "Unauthorized" }, { status: 401 });
  }

  const { data: profile, error: profileError } = await supabase
    .from("profiles")
    .select("role")
    .eq("id", data.user.id)
    .maybeSingle();
  if (profileError || profile?.role !== "Admin") {
    return Response.json({ error: "Forbidden" }, { status: 403 });
  }
  return null;
}

function sanitizeName(text: string): string {
  return text
    .replace(/ä/g, "ae").replace(/ö/g, "oe").replace(/ü/g, "ue")
    .replace(/Ä/g, "Ae").replace(/Ö/g, "Oe").replace(/Ü/g, "Ue")
    .replace(/ß/g, "ss")
    .replace(/,/g, "")
    .replace(/\s+/g, "_")
    .replace(/[^a-zA-Z0-9_-]/g, "");
}

function buildQuery(location: string, regionHint: string): string {
  // "Dom" -> "Dom Regensburg"; volle Adressen bleiben unveraendert
  if (!location.includes(",") && regionHint && !location.toLowerCase().includes(regionHint.toLowerCase())) {
    return `${location} ${regionHint}`;
  }
  return location;
}

async function searchPlaces(query: string) {
  const res = await fetch("https://places.googleapis.com/v1/places:searchText", {
    method: "POST",
    headers: {
      "Content-Type": "application/json",
      "X-Goog-Api-Key": GOOGLE_KEY!,
      "X-Goog-FieldMask": "places.id,places.displayName,places.formattedAddress,places.photos",
    },
    body: JSON.stringify({ textQuery: query, languageCode: "de", regionCode: "DE", maxResultCount: 5 }),
  });
  if (!res.ok) throw new Error(`searchText ${res.status}: ${await res.text()}`);
  const data = await res.json();
  return (data.places ?? []) as any[];
}

async function downloadPhoto(photoName: string): Promise<Uint8Array> {
  const url = `https://places.googleapis.com/v1/${photoName}/media?maxHeightPx=1000`;
  const res = await fetch(url, { headers: { "X-Goog-Api-Key": GOOGLE_KEY! } });
  if (!res.ok) throw new Error(`photo ${res.status}`);
  return new Uint8Array(await res.arrayBuffer());
}

Deno.serve(async (req) => {
  const rejection = await rejectNonAdmin(req);
  if (rejection) return rejection;

  if (!GOOGLE_KEY) {
    return Response.json({ error: "Secret GOOGLE_PLACES_API_KEY fehlt" }, { status: 500 });
  }

  const body = await req.json().catch(() => ({}));
  const dryRun: boolean = body.dry_run !== false;
  const limit: number = body.limit ?? 10;
  const maxPhotos: number = body.max_photos ?? 3;
  const only: string[] | undefined = body.only;
  const regionHint: string = body.region_hint ?? "Regensburg";

  // 1) Orte ohne Bild sammeln
  const { data: events, error } = await supabase
    .from("calendar_events")
    .select("location, image_paths")
    .not("location", "is", null)
    .neq("location", "");
  if (error) return Response.json({ error: error.message }, { status: 500 });

  const counts = new Map<string, number>();
  for (const e of events ?? []) {
    const empty = !e.image_paths || e.image_paths.length === 0;
    if (!empty) continue;
    const loc = (e.location as string).trim();
    counts.set(loc, (counts.get(loc) ?? 0) + 1);
  }

  let locations = [...counts.entries()].sort((a, b) => b[1] - a[1]).map(([l]) => l);
  if (only?.length) locations = locations.filter((l) => only.includes(l));

  const skipped: string[] = [];
  const candidates = locations.filter((l) => {
    const skip = SKIP_PATTERNS.some((p) => p.test(l));
    if (skip) skipped.push(l);
    return !skip;
  }).slice(0, limit);

  const results: any[] = [];

  for (const location of candidates) {
    const query = buildQuery(location, regionHint);
    try {
      const places = await searchPlaces(query);
      const first = places[0];
      const photos: { name: string; attribution: string; placeName: string }[] = [];

      for (const p of places) {
        for (const ph of p.photos ?? []) {
          if (photos.length >= maxPhotos) break;
          photos.push({
            name: ph.name,
            attribution: (ph.authorAttributions ?? []).map((a: any) => a.displayName).join(", "),
            placeName: p.displayName?.text ?? location,
          });
        }
        if (photos.length >= maxPhotos) break;
      }

      const entry: any = {
        location,
        events: counts.get(location),
        query,
        google_match: first ? `${first.displayName?.text} – ${first.formattedAddress}` : null,
        photos_found: photos.length,
      };

      if (dryRun || photos.length === 0) {
        results.push(entry);
        continue;
      }

      // 2) Fotos laden, hochladen, in image_index eintragen
      const paths: string[] = [];
      const baseName = sanitizeName(photos[0].placeName) || sanitizeName(location) || "Ort";

      for (let i = 0; i < photos.length; i++) {
        const fileName = `${baseName}_${i + 1}.jpg`;
        const filePath = `${BUCKET}/${fileName}`;

        const { data: existing } = await supabase
          .from("image_index").select("id").eq("file_path", filePath).maybeSingle();

        if (!existing) {
          const bytes = await downloadPhoto(photos[i].name);
          const { error: upErr } = await supabase.storage
            .from(BUCKET)
            .upload(fileName, bytes, { contentType: "image/jpeg", upsert: false });
          if (upErr && !/exists/i.test(upErr.message)) throw new Error(`upload: ${upErr.message}`);

          const { error: idxErr } = await supabase
            .from("image_index").insert({ file_path: filePath, name: fileName });
          if (idxErr) throw new Error(`image_index: ${idxErr.message}`);
        }
        paths.push(filePath);
      }

      // 3) Nur Termine ohne Bild an diesem Ort aktualisieren
      const { error: updErr, count } = await supabase
        .from("calendar_events")
        .update({ image_paths: paths }, { count: "exact" })
        .eq("location", location)
        .or("image_paths.is.null,image_paths.eq.{}");
      if (updErr) throw new Error(`update: ${updErr.message}`);

      results.push({ ...entry, image_paths: paths, events_updated: count, attributions: photos.map((p) => p.attribution) });
    } catch (err) {
      results.push({ location, query, error: String(err) });
    }
  }

  return Response.json({
    dry_run: dryRun,
    locations_without_image: locations.length,
    skipped_internal_rooms: skipped,
    processed: results.length,
    results,
  });
});
