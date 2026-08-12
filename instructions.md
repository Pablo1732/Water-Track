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
- **Die Uhr ist Erfassungsgerät, das iPhone Archiv.** Sie hält wenige Tage vor und bekommt alles, was mehr Historie braucht, fertig gerechnet. Ein zweites vollständiges Archiv auf der Uhr wäre entweder zu groß oder heimlich unvollständig – und rechnete dann falsch.
- **Vergessen auf der Uhr nur gegen Bestätigung.** Weg darf nur, was das iPhone nachweislich hat; Alter allein ist nie ein Grund. Sonst verschwindet, was ohne Telefon aufgenommen wurde.
- **Das Trinkziel fußt auf dem Getränke-Anteil der Referenzwerte (DGE, EFSA), nicht auf „30–35 ml pro kg".** Die Faustregel meint die Gesamtzufuhr samt Wasser aus dem Essen; als Trinkziel angesetzt ergibt sie rund ein Drittel zu viel. Nach oben gedeckelt, weil dauerhaft zu viel Trinken das Natrium im Blut verdünnt.
- **Serie, Schutz und Erfolge werden nie gespeichert**, sondern immer neu aus den Einträgen gerechnet. Nur deshalb repariert sich die Vergangenheit, wenn Einträge verspätet ankommen.
- **Mengen-Rad in 10-ml-Schritten.** Feiner wäre möglich, aber dann liegen 200, 250 und 500 nicht mehr auf dem Raster.
- **Digital Crown: Systemphysik nutzen.** Eigene Tempo-Rechnung und Apples fertiges Rad waren beide schlechter.
- **Kein iCloud.** Braucht ein bezahltes Developer-Programm; veröffentlicht wird über den Account eines Bekannten, der keine Rechte übertragen kann.

## Fallen (teuer gelernt)

- **Identität wird vergeben, nie aus Inhalt errechnet.** Zwei Einträge galten bei gleicher Sekunde, Menge und Sorte als derselbe – laut Kommentar „kann kein Mensch erzeugen". Doch: zwei schnelle Tipper, zwei Nachträge für denselben Tag. Das Aufräumen der Doppelten löschte daraufhin echte Daten. Ein „das kann nicht vorkommen" im Code ist das Warnsignal, nicht die Begründung – erst recht, wenn ein Löschen daran hängt. Wer löscht, muss beweisen, dass es dasselbe ist; im Zweifel behalten. Gilt überall, wo Daten wiedergefunden werden, auch außerhalb der App (Health).
- **Kein Gerät rechnet aus Daten, die es nur ausschnittsweise hat.** Die Uhr hielt 30 Tage vor und rechnete daraus die Serie: eine plausible, falsche Zahl, ohne Vorbehalt angezeigt. Entweder das Gerät hat alles, was die Rechnung braucht, oder es bekommt das fertige Ergebnis. Bei jeder Zahl fragen: woraus gerechnet, und liegt das hier vollständig?
- **SwiftData: nach `insert`/`delete` sofort `try? context.save()`.** Sonst sieht der Abgleich den Eintrag nicht, hält ihn für neu und legt ihn ein zweites Mal an.
- **Blätter mit Inhalt: `.sheet(item:)`**, nie `isPresented` plus getrennter Zustand. Sonst baut SwiftUI das Blatt mit dem Stand von davor.
- **Nicht pro Bildaufbau neu rechnen.** Serie und Statistik einmal im `body` ausrechnen und durchreichen.
- **watchOS-Layout selbst ausrechnen.** Der Bildschirm ist kaum höher als breit; dem Rahmenwerk überlassen führt zu Überlappungen.
- Gemeinsame Logik gehört in eine Datei, die für Uhr und Widgets schon freigegeben ist – neue Dateien landen sonst nur im iPhone-Ziel.

## Nicht automatisiert testbar

Krone drehen · HealthKit · Widget-Knöpfe · Aufwecken der Uhr im Hintergrund ·
alles unter einer Sekunde. Solche Sachen prüft Pablo selbst – er braucht dafür
eine klare Anleitung, was er tun und worauf er achten soll.

**Tipps kommen im Simulator nicht an** (Wischen schon). Was Tippen bräuchte,
stattdessen über die Datenbank prüfen: `WaterTrack.store` im App-Group-Ordner
mit `sqlite3` lesen – oder einen Auslöser hinter `#if DEBUG` einbauen, per
`SIMCTL_CHILD_…` starten und danach wieder entfernen.

**Der Abgleich ist doch automatisiert prüfbar:** iPhone- und Watch-Simulator
sind gekoppelt, WatchConnectivity läuft zwischen ihnen. Beide Datenbanken vorher
und nachher vergleichen. Einstellungen dabei nur über die App ändern – von außen
gesetzte Werte überschreibt das System.

**Nach `simctl install` meldet das Telefon „Watch-App ist nicht installiert"
(7006)** und hinterlegt nichts mehr – sieht aus wie ein Abgleich-Fehler, ist
aber der Simulator. Reihenfolge zum Aufwecken: Watch-Simulator neu starten,
Uhr-App installieren *und starten*, dann erst die iPhone-App aufspielen. Beim
Vergleich außerdem daran denken, dass das 7-Tage-Fenster rollt: Ein Eintrag
kann bei der Uhr liegen und beim Telefon schon aus dem Fenster sein.

## Diese Datei

Ändern sich Vorlieben, Regeln oder kommen neue Fallen dazu: **Aktualisierung von
sich aus vorschlagen**, kurz begründen. Neue Punkte in den passenden Abschnitt,
nicht anhängen. Knapp halten – was nicht mehr gilt, fliegt raus.
