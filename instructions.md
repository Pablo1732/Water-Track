# Arbeitsanweisungen

Was sich aus dem Code ablesen lässt, steht hier nicht. Nur das, worauf Pablo
Wert legt, und die Entscheidungen, die schon gefallen sind.

## Sprache

- **Alles Deutsch**: Bezeichner, Kommentare, Oberfläche, Commits.
- Kommentare erklären **warum**, nie *was*. Kein Kommentar ist besser als ein überflüssiger.
- Erklärungen an Pablo: deutsch, ohne Fachjargon. Er programmiert nicht selbst, entscheidet aber alles.

## Was Pablo wichtig ist

- **Keine Bugs.** Lieber einmal mehr nachsehen als etwas abgeben, das „müsste passen".
- **Nichts behaupten, was nicht gezeigt wurde.** Sichtbares im Simulator bauen, Screenshot zeigen. Was nicht geprüft werden konnte, ausdrücklich sagen.
- **Er entscheidet nach Bild, nicht nach Beschreibung.** Bei Layout-Fragen also zeigen statt erklären.
- **Antworten präzise und knapp.** Keine Ausschmückung, keine Wiederholung der Aufgabe, kein Eigenlob.
- **Eigene Fehler offen benennen.** Er merkt es ohnehin, und Vertuschen kostet ihn Zeit.
- **Zuverlässigkeit vor Eleganz**, besonders beim Abgleich und bei den Daten. Nichts darf verloren gehen.
- **Natives Verhalten bevorzugt.** Was das System kann, nicht nachbauen.
- **Er ändert Details gern in kleinen Schritten.** Nicht ungefragt größer umbauen als gefragt; wenn nebenbei ein echter Fehler auffällt, ansprechen und beheben.
- Nach jeder Änderung **alle vier Ziele** bauen, Debug und Release, null Warnungen.
- Testwerkzeuge immer hinter `#if DEBUG`.

## Entscheidungen, die stehen

Nicht ohne Not umwerfen – jede davon war ein Umweg:

- **Der Abgleich führt zusammen, „iPhone gewinnt" wurde verworfen.** Eine strikte Quelle löscht Uhr-Einträge, die noch unterwegs sind. Entfernt wird nur, was ausdrücklich als gelöscht vermerkt ist.
- **Serie, Schutz und Erfolge werden nie gespeichert**, sondern immer neu aus den Einträgen gerechnet. Nur deshalb repariert sich die Vergangenheit, wenn Einträge verspätet ankommen.
- **Mengen-Rad in 10-ml-Schritten.** Feiner wäre möglich, aber dann liegen 200, 250 und 500 nicht mehr auf dem Raster.
- **Digital Crown: Systemphysik nutzen.** Eigene Tempo-Rechnung und Apples fertiges Rad waren beide schlechter.
- **Kein iCloud.** Braucht ein bezahltes Developer-Programm; veröffentlicht wird über den Account eines Bekannten, der keine Rechte übertragen kann.

## Fallen (teuer gelernt)

- **SwiftData: nach `insert`/`delete` sofort `try? context.save()`.** Sonst sieht der Abgleich den Eintrag nicht, hält ihn für neu und legt ihn ein zweites Mal an.
- **Blätter mit Inhalt: `.sheet(item:)`**, nie `isPresented` plus getrennter Zustand. Sonst baut SwiftUI das Blatt mit dem Stand von davor.
- **Nicht pro Bildaufbau neu rechnen.** Serie und Statistik einmal im `body` ausrechnen und durchreichen.
- **watchOS-Layout selbst ausrechnen.** Der Bildschirm ist kaum höher als breit; dem Rahmenwerk überlassen führt zu Überlappungen.
- Gemeinsame Logik gehört in eine Datei, die für Uhr und Widgets schon freigegeben ist – neue Dateien landen sonst nur im iPhone-Ziel.

## Nicht automatisiert testbar

Krone drehen · Abgleich zwischen echten Geräten · HealthKit · Tab-Leiste
(nimmt keine synthetischen Tipps) · Widget-Knöpfe · alles unter einer Sekunde.
Solche Sachen prüft Pablo selbst – er braucht dafür eine klare Anleitung, was
er tun und worauf er achten soll.

## Diese Datei

Ändern sich Vorlieben, Regeln oder kommen neue Fallen dazu: **Aktualisierung von
sich aus vorschlagen**, kurz begründen. Neue Punkte in den passenden Abschnitt,
nicht anhängen. Knapp halten – was nicht mehr gilt, fliegt raus.
