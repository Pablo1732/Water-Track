# Arbeitsanweisungen

Für alle, die an Water-Track arbeiten – Mensch wie KI. Wer neu dazukommt, liest
das hier zuerst und fängt damit nicht bei null an.

## Sprache

- **Alles Deutsch**: Bezeichner, Kommentare, Oberfläche, Commits.
- Kommentare erklären **warum**, nie *was*. Kein Kommentar ist besser als ein überflüssiger.
- Erklärungen an Pablo: deutsch, ohne Fachjargon. Er programmiert nicht selbst, entscheidet aber alles.

## Antworten

- Präzise auf den Punkt. Keine Ausschmückung, keine Wiederholung der Aufgabe.
- Nichts behaupten, was nicht gezeigt wurde. Im Simulator nachweisen, sonst offen sagen: „konnte ich nicht testen".
- Eigene Fehler benennen, nicht kaschieren.
- Bei Layout-Wünschen: bauen, Screenshot, zeigen. Pablo entscheidet nach Bild, nicht nach Beschreibung.

## Orientierung

| Wo | Was |
|---|---|
| `Water-Track/Logik/Uhrensync.swift` | Abgleich iPhone ↔ Uhr. Herzstück, vorsichtig anfassen |
| `Water-Track/Logik/Statistik.swift` | Serie, Schutz, Summen, häufigste Menge/Getränk |
| `Water-Track/Logik/Datenspeicher.swift` | SwiftData-Container, App Group, geteilte Merker |
| `Water-Track/Modelle/Einstellungen.swift` | Alle Schlüssel und Konstanten (`Kronenwahl`, `Menge`, `Uhrenziel`) |
| `Water-Track/Ansichten/` | iPhone-Oberfläche |
| `Water-Track Watch App Watch App/` | Uhr-App (`ContentView`, `MengenRad`, `MengenKnopf`) |
| `Werkzeuge/` | App-Symbol erzeugen. Wird nicht mitkompiliert |

Dateien in `Water-Track/` landen automatisch im iPhone-Ziel (synchronisierte
Ordner). Für Uhr und Widgets müssen sie in der Projektdatei **einzeln**
freigegeben sein – neue gemeinsame Logik deshalb in eine Datei legen, die dort
schon aufgeführt ist (etwa `Statistik.swift`), statt eine neue anzulegen.

## Entscheidungen, die stehen

Nicht ohne Not umwerfen – jede davon war ein Umweg:

- **Abgleich führt zusammen, „iPhone gewinnt" wurde verworfen.** Strikte Quelle löscht Uhr-Einträge, die noch unterwegs sind. Entfernt wird nur, was per Grabstein als gelöscht vermerkt ist.
- **Serie/Schutz/Erfolge werden nie gespeichert**, sondern immer neu gerechnet. Deshalb repariert sich die Vergangenheit, wenn Einträge nachkommen.
- **Mengen-Rad: 10-ml-Schritte.** 15 wäre feiner, aber dann liegen 200/250/500 nicht auf dem Raster.
- **Krone: `sensitivity: .high`, Wert direkt gebunden.** Eigene Tempo-Rechnung und Apples `Picker` waren beide schlechter.
- **Kein iCloud.** Braucht ein bezahltes Developer-Programm; veröffentlicht wird über einen fremden Account (Einzelperson, kann keine Rechte übertragen).

## Fallen (teuer gelernt)

- **SwiftData: nach `insert`/`delete` sofort `try? context.save()`.** Sonst sieht der Abgleich den Eintrag nicht, hält ihn für neu und legt ihn ein zweites Mal an.
- **Blätter mit Inhalt: `.sheet(item:)`**, nie `isPresented` + getrennter Zustand. Sonst baut SwiftUI das Blatt mit dem Stand von davor.
- **Nicht pro Bildaufbau neu rechnen.** Serie/Statistik einmal im `body` ausrechnen und durchreichen, nicht als berechnete Eigenschaft.
- **watchOS-Layout**: Maße selbst rechnen (`GeometryReader`), nicht dem Rahmenwerk überlassen – der Bildschirm ist kaum höher als breit.
- **Verläufe**: `.drawsBeforeStartLocation` / `.drawsAfterEndLocation` nicht vergessen, sonst bleiben Ecken unbemalt.
- Testwerkzeuge immer hinter `#if DEBUG`.
- In SQL-Tests rechnet `strftime('%s','now',…)` in UTC, nicht lokal.

## Bauen & Prüfen

```bash
# Alle vier Ziele – nach jeder Änderung, Debug UND Release
xcodebuild -project Water-Track.xcodeproj -scheme "Water-Track" \
  -destination 'generic/platform=iOS Simulator' build
xcodebuild -project Water-Track.xcodeproj -scheme "Water-Track-WidgetExtension" \
  -destination 'generic/platform=iOS Simulator' build
xcodebuild -project Water-Track.xcodeproj -scheme "Water-Track Watch App Watch App" \
  -destination 'generic/platform=watchOS Simulator' build
xcodebuild -project Water-Track.xcodeproj -scheme "Water-Track Watch WidgetExtension" \
  -destination 'generic/platform=watchOS Simulator' build

xcrun simctl list devices available   # Geräte-Kennungen finden
```

Ziel: null Fehler, null Warnungen. Sichtbares danach im Simulator prüfen
(`mcp__Claude_Code_iOS_Simulator__control`: `launch`, `screenshot`, `tap`,
`touch_path`).

Zustände für Tests lassen sich direkt in der Datenbank herstellen:
`xcrun simctl get_app_container <kennung> pablo1732.Water-Track groups`
→ `WaterTrack.store`, Tabelle `ZEINTRAG`, Zeitstempel = Unixzeit − 978307200.
Einstellungen dagegen sind im Simulator kaum zu setzen – der Systemdienst
überschreibt sie. Stattdessen die App den Zustand selbst herstellen lassen.

## Nicht automatisiert testbar

Krone drehen · Abgleich zwischen echten Geräten · HealthKit · Tab-Leiste
(nimmt keine synthetischen Tipps) · Widget-Knöpfe · alles unter einer Sekunde
(z. B. der Bestätigungshaken).

## Stand

Fassung 1.0.0, veröffentlicht als privates GitHub-Release. Vollständig: App,
Uhr-App, beide Widgets, Live Activity, Symbol, Privacy-Manifest,
Datenschutzerklärung.

Offen: Veröffentlichung im App Store (läuft über den Account eines Bekannten –
der muss App Groups, HealthKit und Signierung einrichten), Datenschutzerklärung
öffentlich hinterlegen, Privacy-Angaben in App Store Connect.

## Diese Datei

Ändern sich Vorlieben, Regeln oder kommen neue Fallen dazu: **Aktualisierung von
sich aus vorschlagen**, kurz begründen. Neue Punkte in den passenden Abschnitt,
nicht anhängen. Knapp halten – was nicht mehr gilt, fliegt raus.
