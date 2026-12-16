# Push-Benachrichtigungen

Zwei Kanäle:

1. **Admin (n8n):** n8n-Workflow → `notify-admins` → FCM → alle Admin-Geräte
2. **Termin-Bearbeitung (App):** Admin speichert Termin → optional Broadcast-Dialog → `notify-event-change` → FCM → betroffene Nutzer

## Architektur

1. **Flutter (alle Nutzer):** FCM-Token pro Gerät/Installation in `profile_push_devices` (Upsert).
2. **n8n:** HTTP-POST an `notify-admins` mit Webhook-Secret.
3. **Edge Function `notify-admins`:** Alle Zeilen für Admins (`profiles.role = Admin`), **jedes Gerät** bekommt eine FCM-Nachricht.
4. **Edge Function `notify-event-change`:** Authentifizierter Admin ruft nach Termin-Bearbeitung auf; Zielgruppe wird serverseitig aus Profil-Daten gematcht.

SQL-Referenz: [`PUSH_NOTIFICATIONS.sql`](PUSH_NOTIFICATIONS.sql)  
Migration: [`supabase/migrations/`](../supabase/migrations/)

## 1. Firebase einrichten (einmalig)

1. [Firebase Console](https://console.firebase.google.com) → Projekt anlegen (z. B. `chronoapp`).
2. **Android:** App `com.domspatzen.chronoapp` → `google-services.json` nach `android/app/`.
3. **iOS:** Bundle-ID aus Xcode → `GoogleService-Info.plist` nach `ios/Runner/`.
4. **Cloud Messaging** aktivieren; iOS: APNs-Authentifizierungsschlüssel (.p8) in Firebase hochladen.
5. **Dienstkonto:** Projekteinstellungen → Dienstkonten → neuen privaten Schlüssel (JSON) — **nur** als Supabase Secret, nie ins Git.

### iOS Push ohne Mac (Xcode Cloud)

Im Repo bereits eingerichtet:

| Datei | `aps-environment` | Build |
|-------|-------------------|--------|
| [`ios/Runner/RunnerDebug.entitlements`](../ios/Runner/RunnerDebug.entitlements) | `development` | Debug |
| [`ios/Runner/RunnerRelease.entitlements`](../ios/Runner/RunnerRelease.entitlements) | `production` | Release, Profile, Xcode Cloud Archive |

Zusätzlich **ohne Xcode am Mac**:

1. [Apple Developer](https://developer.apple.com/account) → Identifiers → `com.domspatzen.chronoapp` → **Push Notifications** aktivieren.
2. APNs-**Authentifizierungsschlüssel** (.p8) in Firebase → Cloud Messaging → Apple hochladen (nicht nur „Development Certificate“).
3. Xcode Cloud / **TestFlight**-Build installieren — [`ios/ci_scripts/ci_post_clone.sh`](../ios/ci_scripts/ci_post_clone.sh) unverändert.

`Info.plist` enthält bereits `UIBackgroundModes` → `remote-notification`.

#### TestFlight vs. „Development“-APNs-Key

| Begriff | Bedeutung |
|---------|-----------|
| **APNs Auth Key (.p8)** in Apple Developer | Ein Schlüssel gilt für **Sandbox und Production** — in Firebase unter „APNs Authentication Key“ hochladen. |
| **TestFlight / App Store Build** | App braucht `aps-environment` = **`production`** → [`RunnerRelease.entitlements`](../ios/Runner/RunnerRelease.entitlements) (Xcode Cloud Archive = Release). |
| **Nur Xcode-Debug direkt aufs Gerät** | `development` → [`RunnerDebug.entitlements`](../ios/Runner/RunnerDebug.entitlements) |

**Wichtig:** TestFlight nutzt **production**-Entitlements in der App, auch wenn du in Apple einen Key „für Development“ erstellt hast. Der .p8-Key in Firebase muss trotzdem hinterlegt sein.

`THIRD_PARTY_AUTH_ERROR` auf iOS = APNs in Firebase fehlt/falsch oder .p8/Key-ID/Team-ID stimmen nicht.

### FlutterFire

```bash
dart pub global activate flutterfire_cli
flutterfire configure --project=<dein-firebase-project-id>
```

Ersetzt [`lib/firebase_options.dart`](../lib/firebase_options.dart). Ohne diesen Schritt startet Firebase nicht korrekt.

## 2. Supabase: Migration

```bash
supabase db push
# oder Migration aus supabase/migrations manuell im Dashboard ausführen
```

Tabelle: `profile_push_devices` (Migration `*_profile_push_devices.sql`). Legacy-Spalten `profiles.fcm_token` werden von der App nicht mehr beschrieben.

Admin-Rolle setzen (falls noch nicht):

```sql
UPDATE profiles SET role = 'Admin' WHERE id = '<user-uuid>';
```

## 3. `N8N_WEBHOOK_SECRET` erzeugen & lokal speichern

Du erfindest den Wert selbst (kein Firebase, kein n8n-Vorgabe-Token).

**PowerShell (empfohlen, Windows):**

```powershell
-join ((1..64) | ForEach-Object { '{0:x2}' -f (Get-Random -Max 256) })
```

Alternativ mit OpenSSL, falls installiert: `openssl rand -hex 32`

**Lokal auf diesem PC (gitignored):**

1. Datei [`config/push_secrets.local.env`](../config/push_secrets.local.env) (Vorlage: [`push_secrets.local.env.example`](../config/push_secrets.local.env.example))
2. Zeile eintragen: `N8N_WEBHOOK_SECRET=<dein-generierter-string>`
3. Datei wird **nicht** committed (steht in `.gitignore`)

**Wichtig:** Dieselbe Zeichenkette muss **zusätzlich** in Supabase und in n8n stehen (siehe unten). Die lokale `.env` ist nur deine Referenz für curl/n8n — die Edge Function liest Supabase Secrets, nicht diese Datei.

## 4. Supabase Secrets & Deploy

```bash
supabase link --project-ref chrbvfaknykaycwumuba

supabase secrets set N8N_WEBHOOK_SECRET="<derselbe-wert-wie-in-push_secrets.local.env>"

# Komplette Firebase Service-Account-JSON als eine Zeile
supabase secrets set FIREBASE_SERVICE_ACCOUNT_JSON='{"type":"service_account",...}'

supabase functions deploy notify-admins --no-verify-jwt
supabase functions deploy notify-event-change
```

`SUPABASE_SERVICE_ROLE_KEY` wird von Supabase in Edge Functions automatisch injiziert.

### Service Account: IAM-Rollen

Für FCM HTTP v1 reicht oft **Firebase-Administrator** nicht aus, wenn die API deaktiviert ist.

1. [Firebase Cloud Messaging API aktivieren](https://console.cloud.google.com/apis/library/fcm.googleapis.com?project=chronoapp-e0ccf)
2. IAM → Dienstaccount aus der JSON → zusätzlich **Firebase Cloud Messaging Admin** (`roles/firebasemessaging.admin`)

Bei `PERMISSION_DENIED` / `cloudmessaging.messages.create` in `failures`: API + diese Rolle prüfen (nicht nur „Ersteller von Dienstkonto-Tokens“).

## 5. n8n HTTP Request Node

| Feld | Wert |
|------|------|
| Method | POST |
| URL | `https://chrbvfaknykaycwumuba.supabase.co/functions/v1/notify-admins` |
| Header `Content-Type` | `application/json` |
| Header `x-webhook-secret` | gleicher Wert wie `N8N_WEBHOOK_SECRET` |

Body (Beispiel):

```json
{
  "title": "Kalender-Import fertig",
  "body": "Der n8n-Workflow wurde erfolgreich abgeschlossen.",
  "data": {
    "type": "calendar_import_complete"
  }
}
```

`data`-Werte müssen Strings sein (FCM-Anforderung).

## 6. Test (curl)

```bash
curl -X POST "https://chrbvfaknykaycwumuba.supabase.co/functions/v1/notify-admins" \
  -H "Content-Type: application/json" \
  -H "x-webhook-secret: <N8N_WEBHOOK_SECRET>" \
  -d '{"title":"Test","body":"Push-Test von curl"}'
```

Erwartete Antwort: `{"sent":1,"failed":0,"device_count":1,"admin_count":1,...}` (`sent` = erfolgreiche FCM-Sends, kann > Admins sein bei mehreren Geräten).

## 7. App-Verifikation

1. Als **beliebiger Nutzer** anmelden, App auf **physischem Gerät** (Emulator oft ohne Push) — Token in `profile_push_devices`?
2. Als **Admin** Termin bearbeiten → Dialog „Änderung mitteilen?“ → „Ja, benachrichtigen“ → Push auf betroffenen Geräten.
3. n8n/curl-Test für `notify-admins` → Push auf Admin-Geräten.

### Termin-Broadcast (`notify-event-change`)

- **Aufruf:** Flutter `EventBroadcastService` nach Speichern im Termin-Editor (JWT des Admins).
- **Zielgruppe:** Chor, Stimmen, Schulzweig, Klasse, Ernährung (bei Essen) — Matching gegen `profiles`.
- **Zwei Nachrichten bei Zielgruppen-Wechsel:**
  - Alte Zielgruppe (nur noch alt, nicht neu): „Termin entfernt: …“
  - Neue Zielgruppe: „Termin geändert: …“ mit Feldänderungen
- **FCM data:** `{ "type": "event_change", "event_id": "…" }`

Deploy (zusätzlich zu Abschnitt 4):

```bash
supabase functions deploy notify-event-change
```

`verify_jwt = true` — nur authentifizierte Admins.

## 10. Live Activities (Stundenplan und Ablaufplan: `live-activity`)

**Ablauf:** Der pg_cron-Job `live-activity-tick` ruft jede Minute `public.live_activity_tick()` auf. Die Funktion berechnet den heutigen Stundenplan je Kohorte (Klasse, Zweig, Sprache, Kunst/Musik) mit `public._live_activity_lessons()`, inklusive Ferien/Feiertagen, Ausfällen und Verschiebungen, und vergleicht ihn mit `live_activity_cohorts`. Nur wenn eine Grenze erreicht ist oder sich der laufende Tagesplan ändert, ruft sie die Edge Function `live-activity` (`mode=tick`) mit den betroffenen Kohorten und deren Stunden auf. Im Leerlauf schreibt der Takt nichts in die Datenbank.

**Ablaufplan (Konzerte, Reisen):** Events vom Typ `event` mit `event_schedules` laufen im selben Takt (`public._live_activity_plans()`, Schlüssel `event:<event_id>:<tag>`). `start` am ersten Punkt, `update` an jedem Punkt, `end` nach dem letzten (auch über Mitternacht). Ein Punkt ohne Endzeit läuft bis zum nächsten, der letzte 45 Min. Zielgruppe sind Chor/Stimmen des Events; mit `schedule_filter = 'mine'` sieht ein Gerät nur seine Punkte. Events ohne Ablaufplan (Proben) bekommen keine Activity.

**Tokens:** Die App meldet den Update-Token je Activity (`activity_uuid` = `attributes.id`) in `live_activity_tokens`, weil Stundenplan und Konzert am selben Tag gleichzeitig laufen können. Einträge älter als 3 Tage räumt der Takt ab.

**Neu senden (Initial Push):** Setzt man für eine laufende Kohorte `started = false, last_boundary = NULL`, schickt der nächste Takt erneut `start`.

**Grenzen:** Der Takt schaut eine Minute voraus; die Edge Function wartet bis 3 s vor der Grenze (`LEAD_MS`) und pusht dann. `start` 15 Min vor der ersten eigenen Stunde, `update` an jedem Stundenbeginn und -ende, `end` nach der letzten Stunde.

**Versand:**
- iOS: `start` per Push-to-Start (mit `alert`, `attributes.id` und `input-push-token`), `update`/`end` über den Token der laufenden Activity. Die App meldet diesen Token nativ aus `AppDelegate` an `live-activity` (`mode=token`), auch wenn iOS sie nur im Hintergrund weckt. Push-to-Start bekommen nur Geräte mit `profile_push_devices.live_activity_push_start = true`; das setzt die App-Version mit dieser nativen Rückmeldung selbst.
- Android: reine Datennachricht ohne sichtbare Benachrichtigung; die App aktualisiert ihre laufende Live-Activity-Benachrichtigung selbst.

**Countdown/Progress:** iOS nativ (`ProgressView(timerInterval:)`); Android Countdown per Chronometer.

### Deploy

Reihenfolge einhalten: Edge Function, dann Migration, dann App-Release (die App schreibt `live_activity_push_start`).

```bash
supabase functions deploy live-activity --no-verify-jwt
supabase db push
```

### Secrets

```bash
supabase secrets set SCHEDULE_LIVE_ACTIVITY_CRON_SECRET="<generierter-hex-string>"
supabase secrets set FIREBASE_SERVICE_ACCOUNT_JSON='{"type":"service_account",...}'
```

**Vault (identischer Wert):**

```sql
SELECT vault.create_secret(
  '<derselbe-hex-string>',
  'schedule_live_activity_cron_secret',
  'Cron secret für live-activity Edge Function'
);
```

Ohne Vault-Secret schlägt `live_activity_tick()` fehl, sobald etwas zu senden ist (sichtbar in `cron.job_run_details`), und holt den Versand nach, sobald das Secret da ist.

### Diagnose

```sql
-- Zustand je Kohorte (klasse|zweig|sprache|kunst)
SELECT * FROM live_activity_cohorts ORDER BY cohort;

-- Heutiger Stundenplan einer Kohorte
SELECT * FROM public._live_activity_lessons(current_date, '11a', 'NTG', NULL, NULL);

-- Letzte Läufe des Takts
SELECT status, return_message, start_time FROM cron.job_run_details
WHERE jobid = (SELECT jobid FROM cron.job WHERE jobname = 'live-activity-tick')
ORDER BY start_time DESC LIMIT 10;
```

### Test (curl)

```bash
curl -X POST "https://chrbvfaknykaycwumuba.supabase.co/functions/v1/live-activity" \
  -H "Content-Type: application/json" \
  -H "x-cron-secret: <SECRET>" \
  -d '{"mode":"tick","day":"2026-12-03","items":[{"cohort":"11a|NTG||","action":"update","lessons":[{"id":"x","title":"Mathematik","location":"R12","start":"2026-12-03T07:00:00Z","end":"2026-12-03T07:45:00Z"}]}]}'
```

### iOS

- Widget Extension `ChronoWidgetExtension` (App Group `group.com.domspatzen.chronoapp`)
- Push-to-Start-Token in `profile_push_devices`, Update-Tokens je Activity in `live_activity_tokens`
- Oberfläche: `ChronoWidgetExtensionLiveActivity.swift` (`kind` `timetable` oder `schedule`)
- APNs Auth Key (.p8) in Firebase

### Android

- `ChronoLiveActivityManager` + `res/layout/live_activity.xml`

## 8. Troubleshooting

| Symptom | Ursache / Fix |
|---------|----------------|
| `sent: 0`, `skipped: N` (notify-admins) | Keine Admins mit Token — App als Admin öffnen, Berechtigung erlauben |
| `sent: 0` (notify-event-change) | Keine betroffenen Nutzer mit Token oder Zielgruppe leer — Profil-Zuordnung prüfen |
| 403 Forbidden (notify-event-change) | Aufrufer ist kein Admin |
| 401 Unauthorized | `x-webhook-secret` falsch oder Secret nicht gesetzt |
| FCM 401 / 403 | `FIREBASE_SERVICE_ACCOUNT_JSON` ungültig oder falsches Firebase-Projekt |
| `PERMISSION_DENIED` + `cloudmessaging.messages.create` | FCM API in Google Cloud aktivieren + Rolle **Firebase Cloud Messaging Admin** |
| `failures` + Emulator | Push nur auf **physischem** iPhone/Android testen |
| `THIRD_PARTY_AUTH_ERROR` (iOS) | APNs **Authentication Key** (.p8) in Firebase; TestFlight = `production`-Entitlements |
| iOS keine Push | App-ID Push aktiv; neuer Build nach Entitlements; kein Simulator |
| Push ohne Ton | iPhone: Stumm-Schalter/Fokus; Einstellungen → Chrono → Töne; FCM sendet `sound: default` (Edge Function) |
| Android API 33+ | `POST_NOTIFICATIONS` in Manifest; Nutzer muss erlauben |
| Token verschwindet | Edge Function löscht ungültige Tokens (`UNREGISTERED`) — App neu öffnen |
| Live Activity startet nicht extern | `cron.job_run_details` des Jobs `live-activity-tick` prüfen (Vault-Secret?); `live_activity_cohorts` zeigt den Zustand je Kohorte |
| Stundenplan falsche Startzeit | `_live_activity_lessons()` nutzt Klasse/Zweig/Sprache/Kunst des Profils — Profil in App prüfen |
| iOS Progressbar steht | Neuer Build mit `ProgressView(timerInterval:)` in Widget Extension nötig |

## 9. Sicherheit

- `service_role` und Firebase-JSON nur in Supabase Secrets.
- `notify-admins`: Webhook nur über `x-webhook-secret` (`verify_jwt = false` für n8n).
- `notify-event-change`: JWT-Pflicht + Admin-Rollen-Check in der Function.
- RLS auf `profile_push_devices`: Nutzer sehen/ändern nur eigene Geräte (`user_id = auth.uid()`).

## Mehrere Geräte pro Nutzer

Tabelle `profile_push_devices`: ein Eintrag pro **Installation** (`device_id` in SharedPreferences).

- iPhone + iPad = zwei Zeilen → beide erhalten Push.
- Logout löscht nur das **aktuelle** Gerät.
- Logout ohne Netz oder abgelaufene Sitzung: Die Zeile bleibt zunächst stehen. Die App macht den FCM-Token ungültig, sobald sie wieder Netz hat; die Zeile verschwindet beim nächsten Versand (`UNREGISTERED`).
- Ein `fcm_token` gehört immer nur einem Konto: Der Trigger `profile_push_devices_single_token_owner` entfernt beim Speichern andere Zeilen mit demselben Token.
- Ungültige FCM-Tokens: Edge Function löscht die betroffene Zeile (`UNREGISTERED`).
