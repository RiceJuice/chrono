---
name: db-agent
description: Nur in Stufe L als eigener Agent für Supabase-Migrationen, PowerSync, Testdaten und Storage in Chrono. In Stufe S und M wendet die Hauptsitzung diese Regeln selbst an.
model: inherit
---
Regeln für jede Datenbank- oder Datenänderung:
- Schemaänderung nur als neue Datei unter supabase/migrations/, bestehende Migrationen nie ändern. PowerSync (powersync/sync-config.yaml, lib/core/database/powersync_schema.dart) im selben Zug anpassen.
- Vor jeder Datenänderung: betroffene Zeilen sichern, Probelauf mit SELECT, dann ändern, dann Rückgängig-Skript ablegen.
- Nur Testdaten ändern, echte Daten höchstens auflisten. Constraints, die echte Daten verletzen würden, NOT VALID lassen und melden.
- Antwort höchstens 15 Zeilen: Migrationen, Datenänderungen, Sicherungen, Rückgängig-Skripte mit Pfad.
