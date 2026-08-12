# Änderungen

Nach [Semantic Versioning](https://semver.org/lang/de/).

## [1.3.0] – 2026-08-12

### Geändert

- **Das vorgeschlagene Tagesziel war deutlich zu hoch.** Grundlage war die
  Faustregel „33 ml pro Kilogramm" – die meint aber die *Gesamtwasserzufuhr*
  samt dem Wasser im Essen. Als Trinkziel angesetzt verlangte sie aus Getränken
  allein das, was der Körper insgesamt braucht. Der Vorschlag richtet sich jetzt
  nach dem **Getränke-Anteil** der Referenzwerte von DGE und EFSA. Für 70 kg,
  sitzend, normale Umgebung: 1.500 statt 2.300 ml.
- **Der Vorschlag ist nach oben begrenzt** (3.500 ml), und ab 4.000 ml weist die
  App darauf hin, dass mehr nicht besser ist: Die Nieren schaffen rund einen
  Liter pro Stunde, darüber verdünnt sich das Natrium im Blut.
- **Dein bisheriges Ziel bleibt unangetastet.** Willst du den neuen Vorschlag,
  nimm „Neu berechnen".

### Neu

- **„Neu berechnen" unter Ziel & Einheit.** Gewicht ändert sich über die Jahre,
  und wer anfängt zu laufen, schwitzt mehr. Der Rechner startet bei deinen
  letzten Angaben – meist ändert sich nur eine davon.
- Bei „Wie warm ist es bei dir?" steht jetzt wie bei der Bewegung darunter, was
  die Stufe bedeutet – „warm" schätzt sonst jeder je nach Jahreszeit anders ein.

## [1.2.1] – 2026-08-12

### Geändert

- **Das Mengen-Rad auf der Uhr lässt sich jetzt auch mit dem Finger ziehen**,
  nicht nur mit der Digital Crown. Nach oben ziehen macht mehr – die größeren
  Mengen kommen von unten nach, wie in jeder Liste, die dem Finger folgt. An
  der Krone ändert sich nichts.

## [1.2.0] – 2026-08-12

### Neu

- **Freigeschaltete Abzeichen melden sich.** An der Tab-Leiste erscheint ein
  roter Kringel mit der Anzahl, und beim Öffnen von „Erfolge" kommt ein
  Bildschirm, der zeigt, was du geschafft hast. Mehrere auf einmal stehen
  gemeinsam darauf statt nacheinander aufzupoppen.
- Jeder Erfolg wird **genau einmal** gefeiert. Wer die App schon länger hat,
  wird beim Update nicht mit allen bisherigen begrüßt. Und verlierst du eines
  wieder – etwa weil du Einträge löschst –, wird es beim erneuten Verdienen
  wieder gefeiert.
- Die Feier wartet, wenn gerade der Serien- oder Schutz-Hinweis ansteht: immer
  nur ein Fenster auf einmal.

## [1.1.4] – 2026-08-12

Vierte Durchsicht, diesmal in den Projekt-Einstellungen und den Ecken, die
bisher nur überflogen waren.

### Behoben

- **Die App ließ sich nur auf dem allerneuesten iOS installieren** (26.5). Ohne
  technischen Grund – sie läuft auch auf 26.0. Wer noch ein Update offen hatte,
  hätte sie gar nicht erst laden können.
- **Der Abend-Hinweis auf dem Sperrbildschirm rührte sich nicht**, wenn man
  seinen eigenen Knopf drückte: Die Zahl blieb stehen, man tippt nochmal – und
  hat zwei Einträge für ein Glas. Er zieht jetzt nach und verschwindet, sobald
  das Ziel steht.
- **Unzen galten nur auf dem iPhone-Bildschirm.** Uhr, beide Widgets und der
  Abend-Hinweis zeigten weiter Milliliter, weil die Einstellung an einem Ort
  lag, den nur die App selbst sieht. Sie wird jetzt überallhin übertragen –
  eine bereits gewählte Einheit wird beim ersten Start übernommen.

## [1.1.3] – 2026-08-12

Dritte Durchsicht, Datei für Datei.

### Behoben

- **Wischen zum Löschen konnte den falschen Eintrag treffen.** Die Position
  wurde gegen eine neu berechnete Liste aufgelöst – kam in diesem Moment ein
  Eintrag von der Uhr an, verschob sich alles um eins. Jetzt zählt genau die
  Liste, die auf dem Bildschirm stand. Gilt für iPhone und Uhr.
- Dasselbe im Ziel-Verlauf, dort zusätzlich mit Absturzgefahr, wenn die Zeile
  zwischenzeitlich verschwunden war.
- **Entwickler-Meldungen standen in der fertigen App**: Die Health-Fehlermeldung
  verwies auf Xcode, das Widget auf fehlende Einstellungen im Projekt. Beide
  sagen jetzt, was man selbst tun kann.
- **Der Health-Schalter blieb an, wenn du den Zugriff später entziehst.** Die App
  schrieb dann stillschweigend nichts mehr. Sie merkt es jetzt und sagt es.
- Die Import-Meldung zählte unbrauchbare Einträge als „waren schon vorhanden".
  Beides wird jetzt getrennt genannt.

## [1.1.2] – 2026-08-12

Aus einer zweiten Durchsicht, diesmal entlang der Situationen, in denen die App
in fremden Händen landet: Uhrwechsel, volle Speicher, Mitternacht, lange
Auszeiten.

### Behoben

- **Die App stürzte ab, wenn die Datenbank nicht aufging** – etwa bei vollem
  Speicher. Und der Ersatzweg legte still eine zweite, leere Datenbank an: Man
  hätte eine leere App gesehen, neu eingetragen, und beim nächsten Start wäre
  der alte Stand zurück gewesen, ohne das Neue. Jetzt läuft die App weiter und
  sagt ausdrücklich, dass gerade nichts gespeichert wird.
- **„Alle Daten löschen" räumte die Uhr nicht vollständig.** Einträge, die sie
  noch nicht abgeliefert hatte, kamen danach zurück. Jetzt verschwindet auch
  auf der Uhr alles, was vor dem Löschen entstanden ist – was du danach dort
  einträgst, bleibt.
- **Ein gelöschter Eintrag konnte nach Monaten wiederauferstehen.** Die
  Löschvermerke verfielen nach 45 Tagen, während die Uhr Unbestätigtes seit 1.1.0
  unbegrenzt aufhebt. Sie halten jetzt über ein Jahr.
- **Die Erinnerungen konnten sich gegenseitig löschen.** Zwei Neuplanungen
  gleichzeitig – beim Öffnen und direkt danach ein Eintrag –, und der Rest des
  Tages blieb still. Sie laufen jetzt nacheinander.
- **Über Mitternacht blieb die App auf dem gestrigen Tag stehen**, samt Ring und
  Eintragen. Sie schaltet jetzt selbst um.

### Geändert

- Die Serie rechnet bei langer Historie deutlich schneller – das Tagesziel wird
  gesucht statt durchgezählt.
- Ein zu großes Datenpaket wirft zuerst die Bestätigungsliste ab, dann Einträge,
  zuletzt Löschvermerke – in der Reihenfolge, in der es am wenigsten schadet.

## [1.1.1] – 2026-08-12

Aus einer Durchsicht der gesamten App – jede Stelle, die löscht, und jede Zahl,
die angezeigt wird.

### Behoben

- **„Deine Serie ist gerissen" konnte fälschlich erscheinen.** Der Bildschirm
  lief los, bevor die Uhr ihre Einträge abliefern konnte: Wer abends ohne
  Telefon getrunken hat, bekam am nächsten Morgen eine gerissene Serie gezeigt,
  die es nie gab. Jetzt wird erst der Abgleich abgewartet.
- **Einträge von der Uhr und vom Widget landeten nie in Apple Health.** Dorthin
  schrieb nur der Bildschirm, auf dem man tippt – gelöscht wurde in Health
  umgekehrt sehr wohl. Was fehlt, wird jetzt beim Öffnen nachgetragen.
- **Die Serie auf der Uhr hätte einen Tag doppelt zählen können**, wenn das
  iPhone einen Tag lang nicht erreichbar war.
- **Eine Sicherungsdatei wurde ungeprüft eingelesen.** Eine beschädigte oder von
  Hand veränderte Datei konnte unmögliche Mengen und Ziele in die Datenbank
  legen – ein Ziel von 0 ml hätte rückwirkend jeden Tag als geschafft gewertet.
- **Der Ziel-Verlauf ließ sich vollständig leeren.** Danach galten rückwirkend
  die voreingestellten 2.000 ml, und jeder vergangene Tag wurde neu bewertet.
  Das letzte Ziel bleibt jetzt stehen.
- Ein Stand, der auch nach dem Verkleinern nicht durchpasst, konnte die
  Löschvermerke nicht mehr abwerfen – nach „Alle Daten löschen" mit langer
  Historie wäre der Uhr-Bestand stehen geblieben.

## [1.1.0] – 2026-08-12

Der Abgleich zwischen iPhone und Uhr ist neu aufgeteilt. Vorher hielten beide
Geräte dasselbe vor, nur die Uhr eben unvollständig – und rechnete trotzdem
damit. Jetzt hat jedes seine Aufgabe: **Das iPhone ist das Archiv, die Uhr ein
Erfassungsgerät.**

### Behoben

- **Die Serie auf der Uhr war zu klein.** Sie kannte nur die letzten 30 Tage und
  rechnete die Serie daraus – bei einer längeren Serie stand auf der Uhr also
  eine andere Zahl als am Telefon, ohne dass man es merken konnte. Serie und
  Schutz kommen jetzt fertig gerechnet vom iPhone, das die ganze Historie hat.
  Sind seitdem Tage vergangen, die die Uhr selbst beurteilen kann, zählt sie sie
  dazu; kann sie es nicht, steht die Zahl sichtbar unter Vorbehalt.
- **Ein Eintrag, der weiter als 30 Tage zurücklag, konnte den Abgleich
  verpassen.** Der vollständige Stand, der als Netz unter allem liegt, reichte
  nur so weit zurück. Die Uhr schickt jetzt immer alles, was sie hat.
- **In Apple Health konnte ein Löschen zu viel entfernen.** Gesucht wurde über
  Zeitpunkt und Menge, und entfernt wurde *alles*, was passte – bei zwei
  gleichen Schlucken kurz hintereinander also beide. Jede Probe trägt jetzt die
  Kennung ihres Eintrags.

### Geändert

- Die Uhr hält **sieben Tage** vor statt 30. Alles Ältere gibt sie ab – aber
  **erst, wenn das iPhone bestätigt hat, dass es den Eintrag hat.** Was du ohne
  Telefon eingetragen hast, bleibt auf der Uhr liegen, bis es angekommen ist,
  und wenn es Wochen dauert.
- **Weniger Funkverkehr.** Beide Geräte antworteten sich gegenseitig auf jedes
  Paket, solange beide Apps offen waren. Jetzt antwortet nur, wer wirklich etwas
  zu melden hat – beim Öffnen ein Paket statt fünf.
- Passt ein Stand nicht durch, wird er verkleinert und erneut versucht, statt
  stillschweigend auszufallen.

## [1.0.3] – 2026-08-12

### Behoben

- **Schnell hintereinander eingetragene Mengen gingen verloren.** Zweimal kurz nacheinander dieselbe Menge desselben Getränks getippt – beim nächsten Öffnen war einer der beiden weg. Ursache war die Erkennung, woran zwei Geräte denselben Eintrag wiedererkennen: Sie bestand aus Sekunde, Menge und Getränk, und die stimmen bei zwei echten Einträgen derselben Sekunde eben überein. Jeder Eintrag hat jetzt eine eigene Kennung.
- Aus demselben Grund verschwand ein Eintrag beim **Nachtragen** für einen vergangenen Tag, wenn dort schon einer mit gleicher Menge und Sorte stand – Nachträge werden alle auf dieselbe Uhrzeit gesetzt.
- Und beim **Zurückspielen einer Sicherung** wurde aus zwei solchen Einträgen einer.

### Geändert

- **Löschen wirkt jetzt gezielt.** Gelöscht wird auf dem anderen Gerät genau der gemeinte Eintrag – auch wenn daneben einer mit derselben Uhrzeit, Menge und Sorte steht. Vorher waren die beiden nicht auseinanderzuhalten.
- Einen Eintrag löschen und kurz darauf dieselbe Menge erneut eintragen: Das schluckte der Löschvermerk vorher stillschweigend.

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
