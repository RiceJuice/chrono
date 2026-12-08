# B05: Verstöße gegen „Termine immer mit Uhrzeit“

Stand 08.12.2026, Projekt `chrbvfaknykaycwumuba`. Zeiten Europe/Berlin.
Migration `supabase/migrations/20261208104743_calendar_events_require_times.sql`.

## Regeln (nur `type` `event` und `choir`, alle `NOT VALID`)

| Nr. | Constraint | Regel |
| --- | --- | --- |
| 1 | `calendar_events_timed_end_required` | `end_time` nicht NULL |
| 2 | `calendar_events_timed_min_duration` | `end_time >= start_time + 30 min` (Ausnahme: Absage-Zeile eines Serientermins, siehe unten) |
| 3 | `calendar_events_timed_not_midnight` | Start nicht 00:00 |

Ausnahme in Regel 2: Die App sagt einen einzelnen Serientermin ab, indem sie
eine `calendar_events`-Zeile mit `series_id`, `recurrence_id`, leerem Namen
und `end_time = start_time` schreibt. Es gibt 80 Chorserien (`choir`). Ohne
die Ausnahme würde jede solche Absage mit 23514 abgelehnt. Weil die App
Upload-Fehler bei `calendar_events` nie verwirft, bliebe dann die
Upload-Warteschlange des Geräts hängen. Derzeit gibt es keine solche Zeile.

## Ergebnis

- `VALIDATE CONSTRAINT` für alle drei versucht, alle drei scheitern (23514).
  Sie bleiben `NOT VALID`; neue und geänderte Zeilen werden geprüft.
- 121 Zeilen verletzen mindestens eine Regel: Regel 1: 113, Regel 2: 3,
  Regel 3: 35.
- 114 davon sind Importe mit UUID v5 (Sep bis Dez 2026), 7 haben UUID v4
  (2 × „Verabschiedung“ 23.12.2025, 5 Einträge im Juni 2026).
- **Nichts geändert.** Keine Zeile ist eindeutig als Studien-Testdaten
  erkennbar. Die v4-Einträge im Juni 2026 (Platzhalter um 00:00 wie
  „Übernachtung“, „Kinderchortag BSB“, „Abiverleihung“, „Chorprobe DKM/Schola“)
  liegen zwar im Studienzeitraum, sind aber nicht sicher als Testdaten
  einzuordnen, deshalb bleiben sie unverändert.
- Folge für die Produktion: Wird eine dieser Zeilen in der App bearbeitet,
  muss die Bearbeitung die Regel erfüllen (z. B. ein Ende setzen). Sonst
  lehnt die Datenbank den Upload ab und die Upload-Warteschlange dieses
  Geräts hängt. Gleiches gilt für einen erneuten Import mit „Uhrzeit offen“.

## Zählung der übrigen Typen (nur gezählt, nicht eingeschränkt)

| Typ | Zeilen | ohne Ende | Start 00:00 | Dauer < 30 min |
| --- | --- | --- | --- | --- |
| lesson | 14 | 0 | 0 | 0 |
| meal | 211 | 0 | 0 | 113 |
| break | 19 | 10 | 19 | 0 |

## Liste

| id | type | Name | Start | Ende | UUID | Regel |
| --- | --- | --- | --- | --- | --- | --- |
| `083f8123-238a-422c-ad27-e3afd759d09d` | choir | Verabschiedung | 23.12.2025 12:00 | 23.12.2025 12:05 | v4 | 2 |
| `ebf78916-730b-4ce5-bf66-798788f552fa` | choir | Verabschiedung | 23.12.2025 12:00 | 23.12.2025 12:05 | v4 | 2 |
| `12b8abd5-93a7-4570-a4b5-0561bea05bc7` | event | Übernachtung | 06.06.2026 00:00 | 06.06.2026 01:00 | v4 | 3 |
| `54e78fe4-5b21-471a-ac58-416a5ef6bef5` | event | Kinderchortag BSB | 12.06.2026 00:00 | 12.06.2026 01:00 | v4 | 3 |
| `3334048c-8e4b-41ad-a590-b03a153ea466` | choir | Chorprobe DKM | 19.06.2026 00:00 | 19.06.2026 17:00 | v4 | 3 |
| `e36384be-7108-4f72-a84a-96be233dab9d` | choir | Chorprobe Schola | 19.06.2026 00:00 | 19.06.2026 17:00 | v4 | 3 |
| `a271b929-f01b-445b-86b6-6c0c34fa6e5b` | event | Abiverleihung | 26.06.2026 00:00 | 26.06.2026 01:00 | v4 | 3 |
| `99c8eedc-dea5-52a5-be7f-1bcd5fbe28e6` | event | Elternfrühschoppen (Uhrzeit offen) | 19.09.2026 00:00 | – | v5 | 1, 3 |
| `a40b5f2e-1816-52ef-9367-ccbec0c0ca6b` | event | Elternfrühschoppen (Uhrzeit offen) | 19.09.2026 00:00 | – | v5 | 1, 3 |
| `bf759277-9218-5beb-ac31-440f84c951d0` | event | Elternfrühschoppen (Uhrzeit offen) | 19.09.2026 00:00 | – | v5 | 1, 3 |
| `d0f8dc24-18ad-54dc-89e1-58cba7f15279` | event | Elternfrühschoppen (Uhrzeit offen) | 19.09.2026 00:00 | – | v5 | 1, 3 |
| `6ebb2ae0-f605-5981-a5fa-a4f0ee7ded77` | event | SpaSa (Uhrzeit offen) | 19.09.2026 00:00 | – | v5 | 1, 3 |
| `88117d6c-d62d-5582-b549-4854def9b8a6` | event | SpaSa (Uhrzeit offen) | 19.09.2026 00:00 | – | v5 | 1, 3 |
| `d9936c6e-fec9-5a5a-b4fb-554128312f3e` | event | SpaSa (Uhrzeit offen) | 19.09.2026 00:00 | – | v5 | 1, 3 |
| `f5163909-624c-5c46-a8f3-b2b84d262e05` | event | SpaSa (Uhrzeit offen) | 19.09.2026 00:00 | – | v5 | 1, 3 |
| `94bfbc16-8545-5cf7-9bab-29cd5484fe8d` | event | Messe im Dom | 20.09.2026 10:00 | – | v5 | 1 |
| `14c3e64f-d24e-5589-913a-4519f648cd4c` | event | Probenfrei | 26.09.2026 00:00 | – | v5 | 1, 3 |
| `b056fbcb-8208-514e-ba1b-8c94553e2abf` | event | Probenfrei | 26.09.2026 00:00 | – | v5 | 1, 3 |
| `d33aff78-1e81-53a0-9b1b-e90d80c074c0` | event | Probenfrei | 26.09.2026 00:00 | – | v5 | 1, 3 |
| `dfb78597-7d59-526c-85ab-b37f16928921` | event | Probenfrei | 26.09.2026 00:00 | – | v5 | 1, 3 |
| `22524a07-76e0-5d47-8bf0-4d5b7b7ed9b4` | event | Messe im Dom | 27.09.2026 10:00 | – | v5 | 1 |
| `485908b0-5c5e-57de-b446-efdb89db092e` | event | Messe im Dom | 04.10.2026 10:00 | – | v5 | 1 |
| `7c08a177-c18f-5c0b-974b-5087faa9cda7` | event | Probenende | 09.10.2026 17:00 | – | v5 | 1 |
| `b606558e-c0d2-544e-9826-373f77e6ca98` | event | Probenende | 09.10.2026 17:00 | – | v5 | 1 |
| `dac07442-1b2b-521d-833b-dba75176db12` | event | Probenende | 09.10.2026 17:00 | – | v5 | 1 |
| `91c45b0b-ada6-58bc-85dc-6038c99f7d94` | event | Probenfrei | 10.10.2026 00:00 | – | v5 | 1, 3 |
| `7ca4fcb4-a5ac-5876-93c3-dedaf84c3752` | event | Pueri Cantores R (Uhrzeit offen) | 10.10.2026 00:00 | – | v5 | 1, 3 |
| `6f82ba4f-a386-587a-8d00-939ed291ddc5` | event | SpaSa | 10.10.2026 15:00 | – | v5 | 1 |
| `61584c78-1844-52f2-b645-e5be16cbfe38` | event | Gößweinstein | 10.10.2026 19:00 | – | v5 | 1 |
| `00e6b66e-c5b9-51c7-85e4-9cb059d35ce2` | event | R:Kapelle | 10.10.2026 20:00 | – | v5 | 1 |
| `6d03be56-b76e-5dc1-a5cd-9fadd686b620` | event | Messe im Dom | 11.10.2026 10:00 | – | v5 | 1 |
| `c86b68fd-52e1-5f91-be9f-2ec3ba7ae042` | event | Schönsee | 11.10.2026 16:00 | – | v5 | 1 |
| `c76558f5-d0a3-5a0f-ae71-52f138519d8f` | event | Uniworld – R:Kapelle | 12.10.2026 20:00 | – | v5 | 1 |
| `812a5d55-2dee-5788-af99-b0852439b68f` | event | Probenfrei | 17.10.2026 00:00 | – | v5 | 1, 3 |
| `ac35455b-ac79-5671-8134-ba1891741007` | event | Probenfrei | 17.10.2026 00:00 | – | v5 | 1, 3 |
| `dcbbf38a-c03b-59ca-bcb8-5f038bac1612` | event | SpaSa (Uhrzeit offen) | 17.10.2026 00:00 | – | v5 | 1, 3 |
| `93b2ca9d-89fb-5860-bab8-4b91c5f28977` | event | Messe im Dom | 17.10.2026 09:30 | – | v5 | 1 |
| `d5d41322-615b-5b62-90a7-80fcd41b37d0` | event | SpaSa | 17.10.2026 13:00 | – | v5 | 1 |
| `be2176bc-cc4f-5e9f-89eb-9aa111a02493` | event | Messe im Dom | 18.10.2026 10:00 | – | v5 | 1 |
| `a0b7574a-4e4d-549b-b031-6bfc8b11dc96` | event | Stuttgart | 23.10.2026 19:00 | – | v5 | 1 |
| `88f52bfc-9b77-5026-9a8a-c9fc991e02a7` | event | Ketsch | 24.10.2026 19:30 | – | v5 | 1 |
| `4d8c765d-64eb-5147-8354-7ff2706a7f69` | event | Ellwangen | 25.10.2026 16:00 | – | v5 | 1 |
| `e53926be-fea4-598e-9db8-07479dfbf09d` | event | Bern (CH) | 26.10.2026 18:00 | – | v5 | 1 |
| `3fe224bf-0348-5573-ae02-d480d1c4ff30` | event | Kreuzlingen (CH) | 27.10.2026 19:30 | – | v5 | 1 |
| `eb81957c-1d79-529e-94b1-0cbe6aef2378` | event | Verona (IT) (Uhrzeit offen) | 28.10.2026 00:00 | – | v5 | 1, 3 |
| `9dd798b1-e27d-5407-974c-1850d3cb9d03` | event | Verona (IT) (Uhrzeit offen) | 29.10.2026 00:00 | – | v5 | 1, 3 |
| `84754d23-0c84-5f32-8be8-30d342208ffc` | event | Brixen (IT) | 30.10.2026 19:00 | – | v5 | 1 |
| `4077c39f-8f47-5632-b8e6-6f0c1704986a` | event | Haag (AT) | 31.10.2026 18:00 | – | v5 | 1 |
| `cba175df-bf5e-5fbe-a279-b96ec9bb6b9a` | choir | Probe TB Schola – Volkstrauertag | 12.11.2026 17:00 | 12.11.2026 17:20 | v5 | 2 |
| `5ad26f55-4749-5d2b-afc7-35238f09087e` | event | Aufnahmefeier – 5. Klasse | 13.11.2026 16:00 | – | v5 | 1 |
| `32ca50f4-8b24-5723-8669-17a224f616e3` | event | Aufnahmefeier – 5./QE | 13.11.2026 16:00 | – | v5 | 1 |
| `452a75ed-53ff-5e6a-a9d7-e92ed889acda` | event | Aufnahmefeier – 5./QE | 13.11.2026 16:00 | – | v5 | 1 |
| `2d54b4de-3c57-5087-b1df-ca9f6cfad884` | event | Aufnahmefeier – SATB | 13.11.2026 16:00 | – | v5 | 1 |
| `be4e8d77-ec76-505b-9e32-de9526f1d01f` | event | Probenfrei | 14.11.2026 00:00 | – | v5 | 1, 3 |
| `2fb4c28d-fea6-554c-9097-7ff321aa1427` | event | Probenfrei | 15.11.2026 00:00 | – | v5 | 1, 3 |
| `851f4991-adb4-559b-a7cf-9db6b12e939f` | event | Probenfrei | 15.11.2026 00:00 | – | v5 | 1, 3 |
| `bc3b954c-1909-571c-8ecb-ad03576c040d` | event | Probenfrei | 15.11.2026 00:00 | – | v5 | 1, 3 |
| `cf18ef3a-e134-504a-b10e-aa1bdd1dcd09` | event | Probenfrei | 15.11.2026 00:00 | – | v5 | 1, 3 |
| `ed99c6fc-f70f-5e10-aade-c7606d85596a` | event | TB Schola – Volkstrauertag | 15.11.2026 11:45 | – | v5 | 1 |
| `ae0e8db1-e72a-5414-9252-d9d402398562` | event | Mittagessen | 18.11.2026 11:45 | – | v5 | 1 |
| `c7ac0ca2-7330-50c1-b983-9327bce82e26` | event | Mittagessen | 18.11.2026 11:45 | – | v5 | 1 |
| `727f6056-a3fc-599e-9c56-dd6fc672a358` | event | Mittagessen | 18.11.2026 12:30 | – | v5 | 1 |
| `897cfc6c-100e-5f3f-af90-ecda1502de6c` | event | Mittagessen | 18.11.2026 12:30 | – | v5 | 1 |
| `cbe9f8b9-aec4-5d8f-8870-1c64f242431d` | event | Probenfrei | 21.11.2026 00:00 | – | v5 | 1, 3 |
| `91abbd7a-cd5c-5d32-8deb-9c93fc8935a8` | event | Probenfrei | 22.11.2026 00:00 | – | v5 | 1, 3 |
| `e94d2334-f71e-5ffa-bd42-8c74743062c8` | event | Probenfrei | 22.11.2026 00:00 | – | v5 | 1, 3 |
| `ff602c18-0946-57fd-864c-d4b2f38f2f0d` | event | Probenfrei | 22.11.2026 00:00 | – | v5 | 1, 3 |
| `d3720ccb-1a64-5da7-8991-845a90c7691e` | event | Eröffnung Christkindlmarkt Neupfarrplatz | 23.11.2026 18:00 | – | v5 | 1 |
| `df1b9dd7-8ec2-5936-8da0-b25a2b8e64ba` | event | Elternkonzert | 27.11.2026 20:00 | – | v5 | 1 |
| `61fd07ee-afdf-53ff-bd56-7c3053ef43b5` | event | Konzert GCCL | 27.11.2026 20:00 | – | v5 | 1 |
| `b17c8730-f66c-5cf8-8f60-87c65139ecee` | event | Vesper | 28.11.2026 15:00 | – | v5 | 1 |
| `d89188e2-69bf-5461-9d80-21bd7b5d7d7f` | event | Konzert Audimax | 28.11.2026 18:00 | – | v5 | 1 |
| `d4cb158b-35a4-5e2c-817a-e843d0a1c35e` | event | Konzert Prockl | 28.11.2026 20:00 | – | v5 | 1 |
| `77ec4eb3-62bb-5340-8bca-40863d9a8e39` | event | Messe A | 29.11.2026 10:00 | – | v5 | 1 |
| `6a7146e5-c45d-5491-9819-6f5a67feaead` | event | Konzert Sulzberg | 29.11.2026 16:00 | – | v5 | 1 |
| `80fa5474-6bb2-50f0-b7cd-4832358d216e` | event | Konzert Waldsassen | 29.11.2026 16:00 | – | v5 | 1 |
| `317d318c-4600-5c4c-8049-23e1354d46ed` | event | München Ludwig Beck | 01.12.2026 17:00 | – | v5 | 1 |
| `119a0dd4-1758-5d40-b733-f5d239fc238e` | event | Probe POB W-Saal | 02.12.2026 14:30 | – | v5 | 1 |
| `c5b41c1f-7e96-5a4b-b046-09b18dd853ca` | event | Konzert „Alpenländische Weihnacht“ – Hamburg / Kiel / Osterholz / Düsseldorf (Tag 1) | 03.12.2026 13:00 | – | v5 | 1 |
| `97bbb6b1-cb3c-52fb-ba86-c48f1ad5242f` | event | Zarella Show (Tag 1) | 03.12.2026 20:15 | – | v5 | 1 |
| `ad2d0e5a-24eb-5536-a72a-fc640b5585ae` | event | Zarella Show (Tag 2) | 04.12.2026 09:00 | – | v5 | 1 |
| `5ca71e81-3b16-50e9-b5de-252a1f45450b` | event | Konzert „Alpenländische Weihnacht“ – Hamburg / Kiel / Osterholz / Düsseldorf (Tag 2) | 04.12.2026 19:30 | – | v5 | 1 |
| `f5b398f4-b099-5e83-b32f-0e78fcea8595` | event | Konzert Audimax | 04.12.2026 19:30 | – | v5 | 1 |
| `246422c0-a102-5620-840d-ae34bc92c536` | event | Konzert „Alpenländische Weihnacht“ – Hamburg / Kiel / Osterholz / Düsseldorf (Tag 3) | 05.12.2026 18:00 | – | v5 | 1 |
| `67ad8ca2-392e-51e4-852e-26d8430465e9` | event | Konzert Audimax | 05.12.2026 18:00 | – | v5 | 1 |
| `d4770793-8d3c-5fae-a1d3-213613252cb9` | event | Konzert Prockl | 05.12.2026 20:00 | – | v5 | 1 |
| `2df14b4c-ebad-5a79-b9dc-54135d85d943` | event | Konzert Bamberg | 06.12.2026 16:00 | – | v5 | 1 |
| `37090709-3d69-5840-bb65-73ac671efb46` | event | Konzert Rottenegg | 06.12.2026 16:30 | – | v5 | 1 |
| `6d06c858-0fe7-5834-a317-be88c849e2ed` | event | Konzert „Alpenländische Weihnacht“ – Hamburg / Kiel / Osterholz / Düsseldorf (Tag 4) | 06.12.2026 17:00 | – | v5 | 1 |
| `3e6e075b-7275-5046-a892-1cb7954e5c90` | event | Konzert „Alpenländische Weihnacht“ – Hamburg / Kiel / Osterholz / Düsseldorf (Tag 5) | 07.12.2026 20:00 | – | v5 | 1 |
| `b581e70c-a567-56fa-94ac-5592e92296e2` | event | Konzert „Alpenländische Weihnacht“ – Hamburg / Kiel / Osterholz / Düsseldorf (Tag 6) | 08.12.2026 09:00 | – | v5 | 1 |
| `2380809f-2b2e-5d55-80e1-3c7e27a23e4a` | event | Konzert Straubing „Christmas Voices“ | 10.12.2026 19:30 | – | v5 | 1 |
| `25913b96-c6a2-5a5f-be51-57757989a19e` | event | GCCL | 10.12.2026 20:00 | – | v5 | 1 |
| `aae381b0-f4cb-5075-ac2c-b5552c95fc8c` | event | Elternkonzert | 11.12.2026 19:00 | – | v5 | 1 |
| `ade88f54-013f-5138-b023-37bbff5eb048` | event | Konzert „Alpenländische Weihnacht“ – Linz | 11.12.2026 19:30 | – | v5 | 1 |
| `1b2c860c-1d1b-5bfe-b398-3ac70bfed2e8` | event | Messe TB | 13.12.2026 10:00 | – | v5 | 1 |
| `e8ee5e65-cc06-5e48-8554-17b7a554bbe7` | event | Konzert Unterneuhausen | 13.12.2026 15:00 | – | v5 | 1 |
| `f51f81e4-3b77-5bfa-b4d5-6fc448d96d97` | event | Konzert Schwarzach | 13.12.2026 16:00 | – | v5 | 1 |
| `e3e8cefd-98ba-5ba7-9dd0-f5b4207e2f24` | event | Konzert Gersthofen „Christmas Voices“ | 15.12.2026 19:00 | – | v5 | 1 |
| `e27845df-1243-5365-99c4-d911c158884c` | event | Konzert GCCL | 16.12.2026 20:00 | – | v5 | 1 |
| `50ae5ca3-a19c-5879-9acc-fe0a12e9de32` | event | Konzert „Alpenländische Weihnacht“ – Bad Wörishofen | 17.12.2026 19:30 | – | v5 | 1 |
| `19f78c1f-fe26-5fb5-8b5d-63cc4f41269c` | event | Konzert Audimax | 17.12.2026 19:30 | – | v5 | 1 |
| `67fac302-d37a-5bec-8f2e-48e18180d011` | event | Antenne Bayern | 18.12.2026 00:00 | – | v5 | 1, 3 |
| `fa83633f-adc3-5dfc-8248-e743f9baa48d` | event | Konzert Frauenzell | 18.12.2026 18:30 | – | v5 | 1 |
| `47ba3720-40e7-5806-9fb9-7b519db5085d` | event | Konzert „Alpenländische Weihnacht“ – Bad Kissingen (Tag 1) | 18.12.2026 19:30 | – | v5 | 1 |
| `85867106-2c71-54a2-855c-3824d4c05840` | event | Konzert „Alpenländische Weihnacht“ – Bad Kissingen (Tag 2) | 19.12.2026 09:30 | – | v5 | 1 |
| `048a9ee3-5864-5f88-a199-df165300fe55` | event | Konzertreise Bexbach/Montabaur (Tag 1) | 19.12.2026 18:00 | – | v5 | 1 |
| `9d274b59-1fe0-59fc-8b6f-949c9a0e9f0e` | event | Konzert GCCL | 19.12.2026 20:00 | – | v5 | 1 |
| `2662d476-1530-5907-851d-c2e1b29a250c` | event | Messe Schola | 20.12.2026 10:00 | – | v5 | 1 |
| `5d3efd1c-ad4a-5a0d-860f-eb47df76808a` | event | Konzertreise Bexbach/Montabaur (Tag 2) | 20.12.2026 15:30 | – | v5 | 1 |
| `9add195f-dd1a-5961-a233-b87d2f5a54a5` | event | In Verhandlung (Uhrzeit offen) | 21.12.2026 00:00 | – | v5 | 1, 3 |
| `b5bc6adb-ddb5-5e1e-b47e-a04e56aa47c7` | event | Konzertwochenende Dinklage / Wilhelmshaven (Tag 3) | 21.12.2026 08:15 | – | v5 | 1 |
| `7e5ebff7-cb7e-5cf7-b048-0398fe01a59f` | event | Liga-Bank | 22.12.2026 11:45 | – | v5 | 1 |
| `a0d0f0b6-c474-581a-95b0-30f2594dc84d` | event | Konzert Audimax | 22.12.2026 19:00 | – | v5 | 1 |
| `f717653a-1129-5705-a9c2-b910355262a0` | event | Konzert Audimax | 22.12.2026 19:00 | – | v5 | 1 |
| `18cca560-16e1-5439-8a5d-df2ccceab10f` | event | Dom Vesper | 24.12.2026 15:00 | – | v5 | 1 |
| `8fa53a7c-1ca9-572c-824a-a5fb58222c00` | event | Dom Vesper | 24.12.2026 15:00 | – | v5 | 1 |
| `4b30ea8d-b453-579f-aa14-2ad0cd37b18a` | event | Dom ChMette | 24.12.2026 22:00 | – | v5 | 1 |
| `b9383ade-6e40-5672-bb08-05fff5df1a33` | event | Dom ChMette | 24.12.2026 22:00 | – | v5 | 1 |
| `59736f7f-8d67-556c-8d2c-5d2aa3572987` | event | Dom Messe | 25.12.2026 10:00 | – | v5 | 1 |
| `ace734e1-fe8c-5aed-944e-fadc1068e206` | event | Dom Messe | 25.12.2026 10:00 | – | v5 | 1 |
