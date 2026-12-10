<div align="center">

# Chrono

**Dein persönlicher All-in-One-Kalender · Your Personal All-in-One Calendar**

[![Flutter](https://img.shields.io/badge/Flutter-3.x-02569B?style=for-the-badge&logo=flutter&logoColor=white)](https://flutter.dev)
[![Dart](https://img.shields.io/badge/Dart-3.x-0175C2?style=for-the-badge&logo=dart&logoColor=white)](https://dart.dev)


</div>

---

Wer bei den Regensburger Domspatzen ist, kennt das Problem: Chorplan hier, Stundenplan da, der Speiseplan irgendwo auf einem Aushang, Konzerttermine in einer anderen Mail – und man verliert den Überblick.

Chrono soll das ändern.

Keine fünf verschiedenen Nachrichten mehr. Kein ständiges Suchen. Alles an einem Ort, auf dich persönlich zugeschnitten.

---

## Was Chrono können soll

Wenn alles fertig ist, bündelt Chrono folgendes:

- **Chorpläne** – Proben, Termine, was auch immer der Chor von dir braucht
- **Stundenplan** – Schule direkt integriert, kein manuelles Eintragen
- **Konzerte & Events** – Auftritte und besondere Termine auf einen Blick
- **Speiseplan** – Was gibt's heute zum Mittag Essen?
- **Vertretungsplan** – Ausfälle und Änderungen, bevor du in den falschen Raum läufst

Und das Wichtigste: Du siehst nur, was für *dich* relevant ist.

---

## Stand der Dinge

Schon da:

- Kalender mit Chor-, Stimmen- und Essensfiltern sowie Terminserien
- Stundenplan mit Live Activity (iOS) und Home-Screen-Widgets
- Hausaufgaben und Schulaufgaben bzw. Leistungsnachweise
- Benutzer-Accounts mit Google- und Apple-Login, inklusive Eltern-Kopplung
- Push-Benachrichtigungen
- Offline-Modus über PowerSync
- Hell- und Dunkelmodus

---

## Roadmap

Was noch kommt:

- Speiseplan-Anbindung
- Vertretungsplan

---

## Lokal aufsetzen

Du brauchst Flutter mit Dart SDK ab 3.11 (siehe `pubspec.yaml`).

```bash
git clone https://github.com/RiceJuice/chrono.git
cd chrono
flutter pub get
flutter run
```

Optionale Überschreibungen (z. B. `POWERSYNC_URL` oder Google-Client-IDs) laufen über
`--dart-define-from-file=config/dart_defines.local.json`; Vorlage ist
`config/dart_defines.example.json`.

Für die Supabase-CLI (Migrationen) gibt es Hilfsskripte unter `scripts/`;
die Zugangsdaten kommen nach `config/supabase.local.env`
(Vorlage: `config/supabase.local.env.example`).

---

## Technisches

Gebaut mit Flutter. Läuft auf Android und iOS.

---
