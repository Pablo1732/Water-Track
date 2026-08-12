# Änderungen

Nach [Semantic Versioning](https://semver.org/lang/de/).

## [1.0.2] – 2026-08-12

### Geändert

- **Mengen-Vorschläge kommen früher**: schon ab 4 passenden Einträgen statt ab 5.
- **Der Abgleich zwischen iPhone und Uhr geht sofort**, solange beide Apps offen sind. Bisher lief jeder Eintrag über die Hintergrund-Warteschlange des Systems, die auch mal eine Minute braucht. Die Warteschlange bleibt als Netz darunter.

### Behoben

- Die Mengen-Knöpfe rückten beim Eintragen unter dem Finger weg: Jeder neue Eintrag verschob die Häufigkeiten sofort und damit die Reihenfolge der Vorschläge. Die Reihenfolge steht jetzt fest, solange die Seite offen ist, und wird erst beim nächsten Öffnen neu berechnet – auf dem iPhone wie auf der Uhr.
- Die Uhr holte sich ankommende Einträge erst, wenn man ihre App von Hand öffnete. Sie wacht jetzt selbst dafür auf, während das Zifferblatt zu bleibt.

## [1.0.1] – 2026-08-12

### Geändert

- **„Alle Daten löschen" setzt die App jetzt vollständig zurück**: Einträge, Tagesziel, sämtliche Einstellungen, geplante Erinnerungen und der Abend-Hinweis. Danach beginnt die App wieder mit der Einrichtung. Vorher blieben Einstellungen und Ziel stehen.

### Behoben

- Nach „Alle Daten löschen" erschien der Bildschirm „Deine Serie ist gerissen". Die Serie stand danach zwar auf null, war aber nicht gerissen, sondern absichtlich weggeräumt. Zurückgesetzt wird jetzt vor dem Löschen – sonst meldet die Datenbank die Änderung an die Ansicht, bevor der gemerkte Serienstand weg ist, und der Hinweis kommt trotzdem.

## [1.0.0] – 2026-08-12

Erste Fassung.

### iPhone

- Tagesziel aus Gewicht, Bewegung und Klima; Verlauf bleibt erhalten, damit vergangene Tage an ihrem damaligen Ziel gemessen werden
- Ring mit Tagesfortschritt, seitlich durch die Vergangenheit blätterbar; Tipp zeigt kurz die Restmenge
- Schnellmengen und freie Eingabe, Vorschläge aus den eigenen Gewohnheiten
- Neun Getränkearten mit unterschiedlicher Anrechnung
- Serie mit Streak-Schutz: alle 14 perfekten Tage einer, höchstens 3 auf Vorrat
- Hinweisbildschirme, wenn ein Schutz einspringt oder eine Serie reißt – mit Tipp zum Abgleich, falls Uhr-Einträge fehlen
- Statistik über 7/30/90 Tage, 11 Erfolge
- Erinnerungen, die sich am tatsächlichen Rückstand orientieren statt an festen Intervallen
- Live Activity am Abend
- Apple Health: schreibt Wasseraufnahme und entfernt sie beim Löschen wieder
- Export und Import als Datei

### Apple Watch

- Eigene App mit Ring, Schnellmengen und Mengen-Rad an der Digital Crown
- Getränk und Menge richten sich nach den letzten Tagen
- Komplikation für den Smart Stack, führt direkt ins Mengen-Rad

### Abgleich

- iPhone und Uhr gleichen zusammenführend ab: ergänzt wird immer, entfernt nur, was ausdrücklich als gelöscht vermerkt ist
- Jede Änderung geht sofort raus; zusätzlich hinterlegt jedes Gerät seinen vollständigen Stand, sodass ein verlorenes Paket nichts bedeutet
- Löschungen wirken in beide Richtungen, auch verspätet
- Tagesziele folgen dem iPhone

### Datenschutz

- Keine Erhebung, keine Übertragung an Dritte, kein Konto
- Privacy-Manifest enthalten
