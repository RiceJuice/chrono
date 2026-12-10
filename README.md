<div align="center">

<img src="assets/icon/app_icon.png" alt="Chrono App-Icon" width="112" />

# Chrono

**Dein persönlicher All-in-One-Kalender für den Schul- und Choralltag.**

Schule, Chor und persönliche Organisation – vereint in einer App.

[![Flutter](https://img.shields.io/badge/Flutter-02569B?style=flat-square&logo=flutter&logoColor=white)](https://flutter.dev)
[![Dart](https://img.shields.io/badge/Dart-3.11.3%2B-0175C2?style=flat-square&logo=dart&logoColor=white)](https://dart.dev)
[![Supabase](https://img.shields.io/badge/Supabase-3FCF8E?style=flat-square&logo=supabase&logoColor=white)](https://supabase.com)
[![PowerSync](https://img.shields.io/badge/PowerSync-Offline--Sync-555555?style=flat-square)](https://www.powersync.com)
[![Plattformen](https://img.shields.io/badge/Plattformen-iOS%20%7C%20Android-555555?style=flat-square)](#plattformen)

[Über Chrono](#über-chrono) · [Funktionen](#funktionen) · [Roadmap](#roadmap) · [Entwicklung](#lokale-entwicklung) · [Technologie](#technologie)

</div>

---

## Über Chrono

Chrono ist eine mobile Anwendung, die für den Schul- und Choralltag der Regensburger Domspatzen entwickelt wird. Sie vereint organisatorische Informationen, die bislang über unterschiedliche Pläne, Nachrichten und Aushänge verteilt sind, in einer zentralen Oberfläche.

Ziel ist es, Schülerinnen und Schülern einen personalisierten Überblick über Chorproben, Konzerte, Unterricht und schulische Aufgaben zu bieten. Relevante Informationen sollen schnell verfügbar sein, ohne zwischen verschiedenen Quellen wechseln zu müssen.

## Funktionen

Die folgenden Funktionen sind laut aktuellem Projektstand bereits umgesetzt.

| Bereich | Funktionsumfang |
| --- | --- |
| Kalender & Chor | Chorproben, Konzerttermine und weitere Veranstaltungen; Filter nach Chor, Stimme und Essen sowie wiederkehrende Termine |
| Stundenplan | Persönlicher Stundenplan mit Home-Screen-Widgets und Live Activities unter iOS |
| Schulorganisation | Verwaltung von Hausaufgaben, Schulaufgaben und weiteren Leistungsnachweisen |
| Benutzerkonten | Anmeldung mit Google oder Apple sowie Verknüpfung von Eltern- und Schülerkonten |
| Benachrichtigungen | Push-Benachrichtigungen für relevante Informationen |
| Offline-Nutzung | Lokale Datenhaltung und Synchronisation über PowerSync |
| Erscheinungsbild | Heller und dunkler Darstellungsmodus |

## Roadmap

Chrono befindet sich in aktiver Entwicklung. Folgende Integrationen sind geplant:

- [ ] **Speiseplan:** Anbindung des Speiseplans für einen zentralen Überblick über die Mahlzeiten.
- [ ] **Vertretungsplan:** Integration von Unterrichtsausfällen, Vertretungen und kurzfristigen Änderungen.

Die Roadmap beschreibt geplante Funktionen und stellt keine Zusage für einen bestimmten Veröffentlichungstermin dar.

## Plattformen

Chrono wird für **iOS und Android** entwickelt. Plattformabhängige Funktionen, insbesondere Live Activities, können sich zwischen den Betriebssystemen unterscheiden.

## Technologie

| Technologie | Einsatz |
| --- | --- |
| [Flutter](https://flutter.dev) & [Dart](https://dart.dev) | Plattformübergreifende App-Entwicklung |
| [Supabase](https://supabase.com) & PostgreSQL | Backend, Datenbank und Authentifizierung |
| [PowerSync](https://www.powersync.com) & SQLite | Lokale Datenhaltung und Datensynchronisation |
| [Riverpod](https://riverpod.dev) | Zustandsverwaltung |
| [go_router](https://pub.dev/packages/go_router) | Navigation |
| [Firebase Cloud Messaging](https://firebase.google.com/docs/cloud-messaging) | Push-Benachrichtigungen |

Die vollständigen Abhängigkeiten und SDK-Anforderungen sind in der [`pubspec.yaml`](pubspec.yaml) definiert.

## Lokale Entwicklung

### Voraussetzungen

- [Git](https://git-scm.com/)
- [Flutter SDK](https://docs.flutter.dev/get-started/install) mit Dart gemäß `^3.11.3` (Dart ≥ 3.11.3 und < 4.0.0)
- Android SDK und ein Android-Gerät oder Emulator für die Android-Entwicklung
- macOS mit Xcode für den regulären lokalen iOS-Build

Die Entwicklungsumgebung lässt sich mit `flutter doctor` überprüfen.

### 1. Repository klonen und Abhängigkeiten installieren

```bash
git clone https://github.com/RiceJuice/chrono.git
cd chrono
flutter pub get
```

### 2. Optionale lokale Konfiguration

Die Vorlage [`config/dart_defines.example.json`](config/dart_defines.example.json) enthält Konfigurationsfelder für Supabase und die Google-Anmeldung. Für lokale Überschreibungen kann sie nach `config/dart_defines.local.json` kopiert und angepasst werden.

**macOS / Linux**

```bash
cp config/dart_defines.example.json config/dart_defines.local.json
```

**Windows (PowerShell)**

```powershell
Copy-Item config/dart_defines.example.json config/dart_defines.local.json
```

Je nach Entwicklungsumgebung können weitere Einstellungen wie `POWERSYNC_URL` erforderlich sein.

### 3. Anwendung starten

```bash
flutter devices
flutter run
```

Mit lokaler Konfiguration:

```bash
flutter run --dart-define-from-file=config/dart_defines.local.json
```

Für die Nutzung von Backend-Funktionen ist eine entsprechend konfigurierte und autorisierte Backend-Umgebung erforderlich.

### 4. Supabase-CLI und Datenbankmigrationen

Hilfsskripte für die Supabase-CLI und Datenbankmigrationen befinden sich unter [`scripts/`](scripts/). Die Vorlage [`config/supabase.local.env.example`](config/supabase.local.env.example) dient zur Einrichtung der lokalen Zugangsdaten in `config/supabase.local.env`.

Lokale Konfigurationsdateien und Zugangsdaten dürfen nicht eingecheckt werden. Serverseitige Geheimnisse, insbesondere Datenbankpasswörter und Service-Role-Schlüssel, gehören nicht in die Client-App.

### Codequalität

```bash
flutter analyze
flutter test
```

## Mitwirken

Fehlerberichte, Verbesserungsvorschläge und technische Beiträge können über [GitHub Issues](https://github.com/RiceJuice/chrono/issues) und Pull Requests eingebracht werden.

Für Änderungen empfiehlt sich ein eigener Branch mit einer nachvollziehbaren Beschreibung und den relevanten Prüfungen.

---

<div align="center">

**Chrono** · Schul- und Chororganisation an einem Ort

</div>
