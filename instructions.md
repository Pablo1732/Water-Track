# Arbeitsanweisungen

Für alle, die an Water-Track arbeiten – Mensch wie KI. Knapp gehalten.

## Sprache

- **Alles Deutsch**: Bezeichner, Kommentare, Oberfläche, Commits.
- Kommentare erklären **warum**, nie *was*. Kein Kommentar ist besser als ein überflüssiger.
- Erklärungen an Pablo: deutsch, ohne Fachjargon. Er programmiert nicht selbst.

## Antworten

- Präzise auf den Punkt. Keine Ausschmückung, keine Wiederholung der Aufgabe.
- Nichts behaupten, was nicht gezeigt wurde. Im Simulator nachweisen (Screenshot), sonst offen sagen: „konnte ich nicht testen".
- Eigene Fehler benennen, nicht kaschieren.

## Projekt

- **4 Ziele**: iOS-App, iOS-Widget, Watch-App, Watch-Widget. Nach jeder Änderung **alle vier** bauen.
- SwiftData in einer App Group (`group.pablo1732.Water-Track`), geteilt zwischen App und Widgets.
- Abgleich iPhone ↔ Uhr über WatchConnectivity (`Uhrensync`): zusammenführen, nie blind überschreiben. Gelöschtes über Grabsteine.
- **Serie, Schutz und Erfolge werden nie gespeichert**, sondern bei jedem Blick neu aus den Einträgen gerechnet. Deshalb repariert sich alles, sobald fehlende Einträge nachkommen. Nicht antasten.
- Kein iCloud (braucht bezahltes Developer-Programm). Veröffentlichung läuft über einen fremden Account.
- Testwerkzeuge immer hinter `#if DEBUG`.

## Fallen (teuer gelernt)

- **SwiftData: nach `insert`/`delete` sofort `try? context.save()`.** Sonst sieht der Abgleich den Eintrag nicht, hält ihn für neu und legt ihn ein zweites Mal an.
- **Blätter mit Inhalt: `.sheet(item:)`**, nie `isPresented` + getrennter Zustand. Sonst baut SwiftUI das Blatt mit dem Stand von davor.
- **Nicht pro Bildaufbau neu rechnen.** Serie/Statistik einmal im `body` ausrechnen und durchreichen, nicht als berechnete Eigenschaft (lief sonst zehntausendfach).
- **Digital Crown**: Systemphysik nutzen (`digitalCrownRotation` direkt am Wert). Eigene Tempo-Rechnung war zweimal schlechter.
- **watchOS-Layout**: Maße selbst rechnen (`GeometryReader`), nicht dem Rahmenwerk überlassen – der Bildschirm ist kaum höher als breit.
- Zeitzonen: In SQL-Tests `strftime('%s','now',…)` rechnet UTC.

## Vor der Abgabe

1. Alle 4 Ziele bauen, **Debug und Release**, null Warnungen.
2. Sichtbare Änderungen im Simulator prüfen (`mcp__Claude_Code_iOS_Simulator__control`).
3. Nicht Testbares klar benennen: Krone, echter Geräte-Abgleich, HealthKit.

## Nicht automatisiert testbar

Krone drehen · Abgleich zwischen echten Geräten · HealthKit · Tab-Leiste (nimmt keine synthetischen Tipps) · Widget-Knöpfe im Simulator.

## Diese Datei

Ändern sich Vorlieben, Regeln oder kommen neue Fallen dazu: **Aktualisierung von sich aus vorschlagen**, kurz begründen. Neue Punkte in den passenden Abschnitt, nicht anhängen. Datei knapp halten – was nicht mehr gilt, fliegt raus.
