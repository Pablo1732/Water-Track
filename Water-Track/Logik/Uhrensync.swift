import Foundation
import SwiftData
import WatchConnectivity

/// Der Abgleich zwischen iPhone und Apple Watch.
///
/// **Warum nicht die App Group?** Die wirkt nur *innerhalb* eines Geräts.
/// Uhr und Telefon sind zwei getrennte Computer mit je eigener Datenbank.
///
/// **Der wichtigste Gedanke:** Wir übertragen niemals Zählerstände wie
/// "heute 1.500 ml", sondern immer **einzelne Einträge mit ihrem echten
/// Zeitpunkt**. Kommt dein 21-Uhr-Glas erst am nächsten Morgen an, wird es
/// trotzdem dem Vortag zugerechnet – die Serie repariert sich rückwirkend von
/// selbst, weil sie ohnehin bei jedem Blick neu aus den Einträgen berechnet
/// wird. Genau daran scheitern andere Apps.
///
/// **Warum es jetzt zuverlässig ist.** Vorher hing alles an einzelnen
/// Nachrichten: Ging eine unter oder lief eine App eine Weile nicht, fehlte
/// der Eintrag dauerhaft, und die Summen liefen auseinander. Jetzt laufen
/// zwei Wege parallel:
///
/// 1. **Sofort:** Jede Änderung geht als eigene Nachricht raus. Das ist der
///    schnelle Weg – das andere Gerät sieht sie binnen Sekunden.
/// 2. **Immer:** Zusätzlich hinterlegt jedes Gerät seinen *vollständigen*
///    Stand. Davon hebt das System immer nur den letzten auf und stellt ihn
///    zu, sobald die Gegenstelle das nächste Mal läuft. Eine verpasste
///    Nachricht ist damit bedeutungslos – der nächste Stand enthält ohnehin
///    alles.
///
/// **Warum nichts verloren geht.** Beim Zusammenführen wird nur *ergänzt*.
/// Etwas verschwindet ausschließlich, wenn ausdrücklich vermerkt ist, dass es
/// gelöscht wurde (siehe Grabsteine). Ein Gerät, das einen Eintrag noch nicht
/// kennt, kann ihn dadurch nie beim anderen wegräumen – auch dann nicht, wenn
/// es tagelang aus war.
@MainActor
final class Uhrensync: NSObject {

    static let shared = Uhrensync()

    /// Schlüssel für das Datenpaket.
    private enum Feld {
        static let eintraege = "eintraege"
        static let zeitpunkt = "zeitpunkt"
        static let mengeML   = "mengeML"
        static let typ       = "typ"
        /// Die eigene Kennung des Eintrags – daran erkennen beide Geräte ihn
        /// wieder, und daran hängt auch das Löschen.
        static let kennung   = "kennung"
        /// Kennungen gelöschter Einträge.
        static let geloescht = "geloescht"
        /// Zählt hoch, damit zwei gleiche Stände nicht als "unverändert"
        /// gelten und die Zustellung ausbleibt.
        static let folge     = "folge"
        /// Die Tagesziele. Schickt nur das iPhone, siehe `standMelden`.
        static let ziele     = "ziele"
        static let abDatum   = "abDatum"
        static let zielML    = "zielML"
        /// Kennungen, die das iPhone gespeichert hat. Nur damit darf die Uhr
        /// etwas vergessen – siehe `altesVergessen`.
        static let bestaetigt = "bestaetigt"
        /// Wann zuletzt "Alle Daten löschen" gedrückt wurde. Schickt nur das
        /// iPhone – siehe `zuruecksetzenMerken`.
        static let zuruecksetzen = "zuruecksetzen"
        /// Milliliter oder Unzen. Eingestellt wird das am iPhone; ohne diese
        /// Zeile zeigte die Uhr weiter Milliliter, während am Telefon Unzen
        /// stehen.
        static let einheit    = "einheit"
        /// Die fertig gerechnete Serie. Schickt nur das iPhone.
        static let serie      = "serie"
        static let serieTage  = "serieTage"
        static let serieSchutz = "serieSchutz"
        static let serieBisTag = "serieBisTag"
    }

    // MARK: - Wer was vorhält
    //
    // Das iPhone ist das Archiv: Dort liegt jeder Eintrag, den es je gab, und
    // nur dort wird aus der ganzen Historie gerechnet.
    //
    // Die Uhr ist ein Erfassungsgerät. Sie braucht heute für den Ring, sieben
    // Tage für den Wochenschnitt, drei für das übliche Getränk – mehr nicht.
    // Alles Ältere darf sie vergessen, **sobald das iPhone bestätigt hat, dass
    // es den Eintrag hat**. Vorher niemals, egal wie alt.
    //
    // Zahlen, für die die ganze Historie nötig wäre – Serie und Schutz –,
    // rechnet die Uhr nicht selbst, sondern bekommt sie fertig. Vorher rechnete
    // sie aus ihrem Ausschnitt und zeigte das Ergebnis wie eine sichere Zahl an.

    /// So viele Tage hält die Uhr vor, so weit schickt das iPhone Einträge.
    static let uhrTage = 7

    /// Ab diesem Alter darf die Uhr einen bestätigten Eintrag vergessen.
    ///
    /// Zwei Tage mehr als `uhrTage`, damit ein Eintrag nicht abwechselnd
    /// vergessen und wieder zugestellt wird, bloß weil beide Geräte ihre
    /// Grenze Sekunden auseinander ziehen.
    private static let uhrVergessenTage = uhrTage + 2

    /// So weit zurück bestätigt das iPhone, was es gespeichert hat.
    ///
    /// Großzügig gewählt: Was hier fehlt, behält die Uhr – lieber ein alter
    /// Eintrag zu viel auf der Uhr als einer, den niemand mehr hat.
    private static let bestaetigungTage = 60

    /// Wo die Grabsteine liegen, siehe unten.
    private static let grabsteinSchluessel = "geloeschteKennungen"

    /// Wie lange ein Grabstein liegen bleibt.
    ///
    /// **Muss länger sein, als die Uhr etwas mit sich herumtragen kann.** Sie
    /// behält unbestätigte Einträge unbegrenzt – verfiele der Grabstein
    /// vorher, käme ein längst gelöschter Eintrag von einer lange nicht
    /// benutzten Uhr wieder zurück. Früher standen hier 45 Tage, weil die Uhr
    /// selbst nur 30 vorhielt; das gilt seit 1.1.0 nicht mehr.
    private static let grabsteinAlter: TimeInterval = 400 * 24 * 60 * 60

    /// Nach oben begrenzt, damit die Liste nicht endlos mitwächst. Die
    /// neuesten bleiben – die ältesten sind überall angekommen.
    private static let grabsteineHoechstens = 3000

    private static let folgeSchluessel = "standFolge"

    private var sitzung: WCSession? {
        WCSession.isSupported() ? WCSession.default : nil
    }

    /// Muss beim Start einmal aufgerufen werden – auf beiden Geräten.
    func starten() {
        guard let sitzung else { return }
        sitzung.delegate = self
        sitzung.activate()
    }

    // MARK: - Abgleichen

    /// Beim Öffnen und bei jedem Aufwachen aufzurufen.
    ///
    /// **Der wichtigste Aufruf überhaupt.** Das System meldet einen
    /// eingegangenen Stand nur, solange die App läuft. Trifft er ein, während
    /// sie geschlossen ist, liegt er zwar bereit – aber die Meldung darüber
    /// wird beim nächsten Start *nicht* nachgeholt. Wer nur auf die Meldung
    /// wartet, verpasst also genau die Fälle, für die der Abgleich gedacht
    /// ist: Uhr aus der Tasche, App auf, Stand von gestern.
    ///
    /// Deshalb wird der hinterlegte Stand hier aktiv abgeholt, statt auf ihn
    /// zu warten.
    func abgleichen() {
        // Vor allem anderen: Jeder Eintrag braucht eine Kennung. Ohne die
        // hielte das Aufräumen gleich darunter sämtliche Einträge ohne für
        // ein und denselben und ließe genau einen übrig.
        kennungenNachtragen()

        // Dann aufräumen, und zwar unabhängig davon, ob eine Verbindung
        // steht: Wer bereits Doppelte in der Datenbank hat, soll sie beim
        // nächsten Öffnen loswerden – nicht erst, wenn zufällig ein Paket
        // hereinkommt.
        doppelteEntfernen()

        guard let sitzung else {
            // Kein WatchConnectivity auf diesem Gerät – auf einen Abgleich
            // wartet hier niemand mehr.
            ersteRundeErledigt = true
            return
        }
        guard sitzung.activationState == .activated else { return }

        let bereitliegend = sitzung.receivedApplicationContext
        if !bereitliegend.isEmpty {
            zusammenfuehren(bereitliegend)
        }
        standMelden()
        ersteRundeErledigt = true
    }

    /// Ob seit dem Start einmal abgeglichen wurde.
    ///
    /// Wichtig für alles, was aus den Daten einen Schluss zieht, den man nicht
    /// zurücknehmen kann – allen voran der Bildschirm „Deine Serie ist
    /// gerissen". Der lief bisher los, bevor die Uhr ihre Einträge von gestern
    /// abliefern konnte: Wer abends ohne Telefon getrunken hat, bekam morgens
    /// eine gerissene Serie gezeigt, die es nie gab.
    private(set) var ersteRundeErledigt = false

    /// Hält fest, dass gerade alles gelöscht wurde – und ab wann.
    ///
    /// **Warum das nicht die Grabsteine erledigen:** Die decken nur ab, was das
    /// iPhone kannte. Ein Eintrag, den die Uhr noch gar nicht abgeliefert hat,
    /// steht in keinem davon und käme nach dem Löschen zurück. Für den Nutzer
    /// sähe das schlicht kaputt aus – er hat gerade "alles löschen" bestätigt.
    ///
    /// Der Zeitstempel statt eines Ja/Nein: Die Uhr wirft nur weg, was davor
    /// entstanden ist. Was sie danach aufnimmt, bleibt ihr.
    func zuruecksetzenMerken() {
        Datenspeicher.gemeinsameEinstellungen
            .set(Date().timeIntervalSince1970, forKey: Self.zuruecksetzenSchluessel)
    }

    private static let zuruecksetzenSchluessel = "zuruecksetzenStempel"

    /// Wartet auf den ersten Abgleich – aber nicht ewig.
    ///
    /// Ohne Frist bliebe der Aufrufer hängen, wenn gar keine Uhr gekoppelt ist
    /// oder die Verbindung nicht zustande kommt.
    func ersteRundeAbwarten(hoechstens sekunden: Double = 3) async {
        let frist = Date().addingTimeInterval(sekunden)
        while !ersteRundeErledigt, Date() < frist {
            try? await Task.sleep(for: .milliseconds(50))
        }
    }

    // MARK: - Melden

    /// Hinterlegt den eigenen vollständigen Stand.
    ///
    /// Der Anker der ganzen Übertragung: Egal was unterwegs verloren geht oder
    /// wie lange eine Seite aus war – sobald sie wieder läuft, bekommt sie
    /// diesen Stand und kann sich vollständig angleichen.
    ///
    /// Liest die Datenbank selbst, damit auch dann gemeldet werden kann, wenn
    /// gerade keine Ansicht offen ist – etwa direkt nach dem Verbinden.
    func standMelden() {
        guard let sitzung, sitzung.activationState == .activated else { return }

        let context = ModelContext(Datenspeicher.container)
        let alle = (try? context.fetch(FetchDescriptor<Eintrag>())) ?? []

        // Neueste Löschvermerke zuerst: Muss das Paket später kleiner werden,
        // fällt das Älteste weg – und das ist drüben mit der größten
        // Wahrscheinlichkeit längst angekommen.
        var paket: [String: Any] = [
            Feld.geloescht: grabsteine()
                .sorted { $0.value > $1.value }
                .map(\.key)
        ]

        #if os(watchOS)
        // Die Uhr schickt **alles**, was sie hat. Sie hält ohnehin nur wenige
        // Tage vor – und was sie darüber hinaus noch mit sich trägt, ist genau
        // das, was drüben noch fehlt. Ein Zeitfenster wäre hier der Fehler:
        // Ein Eintrag von einer Wanderung vor zwei Wochen, ohne Telefon
        // aufgenommen, fiele heraus und käme nie an.
        paket[Feld.eintraege] = alle.map(alsDatensatz)
        #else
        let grenze = Calendar.current.date(
            byAdding: .day, value: -Self.uhrTage, to: Date()
        ) ?? .distantPast
        paket[Feld.eintraege] = alle.filter { $0.zeitpunkt >= grenze }.map(alsDatensatz)

        // Die Erlaubnis zu vergessen. Kein Quittungsverfahren, sondern eine
        // Tatsache: "diese habe ich". Geht das Paket verloren, steht im
        // nächsten dasselbe drin.
        let bestaetigungsGrenze = Calendar.current.date(
            byAdding: .day, value: -Self.bestaetigungTage, to: Date()
        ) ?? .distantPast
        paket[Feld.bestaetigt] = alle
            .filter { $0.zeitpunkt >= bestaetigungsGrenze && !$0.kennung.isEmpty }
            .map { $0.kennung }

        // Die Tagesziele schickt nur das iPhone – dort werden sie gesetzt,
        // die Uhr hat gar keine Einstellung dafür. Ohne das rechnet sie
        // dauerhaft mit den voreingestellten 2.000 ml, egal was am Telefon
        // steht: Ring und Prozente wären auf der Uhr schlicht falsch.
        paket[Feld.ziele] = zielDatensaetze(context: context, abTag: grenze)

        // Und die fertige Serie, die die Uhr selbst nicht rechnen kann.
        let summen = Statistik.summenProTag(alle)
        let plan = Zielplan((try? context.fetch(FetchDescriptor<Zielwert>())) ?? [])
        let stand = Statistik.streakStand(summen: summen, plan: plan)
        // Ohne den heutigen Tag: `aktuell` zählt ihn mit, sobald das Ziel
        // steht. Die Uhr zählt ab `serieBisTag` selbst weiter – bekäme sie
        // heute schon mitgeliefert, zählte sie ihn ein zweites Mal, sobald das
        // iPhone einen Tag lang nicht mehr gemeldet hat.
        let heuteBeginn = Calendar.current.startOfDay(for: Date())
        let heuteGeschafft = (summen[heuteBeginn] ?? 0) >= Double(plan.ziel(am: heuteBeginn))

        // Die Anzeige-Einheit. Sie liegt am Telefon in den App-eigenen
        // Einstellungen, die die Uhr nicht sieht.
        paket[Feld.einheit] = UserDefaults.standard.string(forKey: Schluessel.einheit)
            ?? Einheit.ml.rawValue

        // Reist ab jetzt in jedem Stand mit, damit die Uhr es auch dann
        // erfährt, wenn sie beim Löschen aus war.
        if let stempel = Datenspeicher.gemeinsameEinstellungen
            .object(forKey: Self.zuruecksetzenSchluessel) as? Double {
            paket[Feld.zuruecksetzen] = stempel
        }

        paket[Feld.serie] = [
            Feld.serieTage: stand.aktuell - (heuteGeschafft ? 1 : 0),
            Feld.serieSchutz: stand.schutzGenutztGesamt,
            // Bis hierher ist alles eingerechnet – ab diesem Tag zählt die Uhr
            // selbst weiter, siehe `Statistik.serieLautPhone`.
            Feld.serieBisTag: heuteBeginn.timeIntervalSince1970
        ] as [String: Any]
        #endif

        // Beim Öffnen ruft mehr als eine Stelle den Abgleich – App, Ansicht,
        // Rückmeldung der Verbindung. Ohne diese Sperre gingen fünf inhaltlich
        // gleiche Pakete binnen einer Sekunde raus, jedes mit vollem Auslesen
        // der Datenbank. Ändert sich in dieser Zeit wirklich etwas, sieht der
        // Vergleich das und lässt es durch.
        let inhalt = signatur(paket)
        if inhalt == letzterInhalt, Date().timeIntervalSince(letzteMeldung) < 3 { return }
        letzterInhalt = inhalt
        letzteMeldung = Date()

        // Der Zähler sorgt dafür, dass sich das Paket immer unterscheidet.
        // Ohne ihn verwirft das System einen Stand, der demselben entspricht,
        // den es zuletzt gesehen hat – und eine Gegenstelle, die ihn nie
        // bekommen hat, wartet vergeblich.
        let speicher = Datenspeicher.gemeinsameEinstellungen
        let folge = speicher.integer(forKey: Self.folgeSchluessel) + 1
        speicher.set(folge, forKey: Self.folgeSchluessel)
        paket[Feld.folge] = folge

        hinterlegen(paket, ueber: sitzung)
    }

    /// Woran erkannt wird, dass sich seit der letzten Meldung nichts geändert
    /// hat. Absichtlich nur im Arbeitsspeicher: Nach einem Neustart soll wieder
    /// gemeldet werden, egal was vorher war.
    private var letzterInhalt = ""
    private var letzteMeldung = Date.distantPast

    /// Der Inhalt eines Pakets als vergleichbarer Text – ohne den Folgezähler,
    /// der sich ja immer unterscheidet.
    ///
    /// Alles wird sortiert: Die Reihenfolge in einem Wörterbuch liegt in Swift
    /// nicht fest, zwei inhaltsgleiche Pakete sähen sonst verschieden aus.
    private func signatur(_ paket: [String: Any]) -> String {
        let eintraege = (paket[Feld.eintraege] as? [[String: Any]] ?? []).map {
            "\($0[Feld.kennung] ?? "")/\($0[Feld.mengeML] ?? "")/\($0[Feld.zeitpunkt] ?? "")/\($0[Feld.typ] ?? "")"
        }
        let ziele = (paket[Feld.ziele] as? [[String: Any]] ?? []).map {
            "\($0[Feld.abDatum] ?? "")=\($0[Feld.zielML] ?? "")"
        }
        var teile = [
            "e:" + eintraege.sorted().joined(separator: ","),
            "g:" + (paket[Feld.geloescht] as? [String] ?? []).sorted().joined(separator: ","),
            "b:" + (paket[Feld.bestaetigt] as? [String] ?? []).sorted().joined(separator: ","),
            "z:" + ziele.sorted().joined(separator: ",")
        ]
        if let gemeldet = paket[Feld.serie] as? [String: Any] {
            teile.append("s:\(gemeldet[Feld.serieTage] ?? "")/\(gemeldet[Feld.serieSchutz] ?? "")/\(gemeldet[Feld.serieBisTag] ?? "")")
        }
        teile.append("h:\(paket[Feld.einheit] ?? "")")
        teile.append("r:\(paket[Feld.zuruecksetzen] ?? "")")
        return teile.joined(separator: "|")
    }

    /// Legt den Stand ab – und macht ihn kleiner, wenn er nicht durchpasst.
    ///
    /// Das System weist ein zu großes Paket zurück. Ohne diese Schleife ginge
    /// der Stand dann **gar nicht** raus, und zwar stillschweigend: Der Anker,
    /// auf dem die ganze Zuverlässigkeit ruht, fiele unbemerkt aus.
    ///
    /// **Gekürzt wird ausschließlich bei „zu groß".** Jeder andere Fehler –
    /// keine Uhr gekoppelt, App drüben nicht installiert, Sitzung noch nicht
    /// bereit – hat mit der Größe nichts zu tun. Darauf hin zu kürzen würde
    /// nichts verbessern und im Ernstfall einen halben Stand verschicken, der
    /// jedes Mal woanders abschneidet.
    private func hinterlegen(_ paket: [String: Any], ueber sitzung: WCSession) {
        var versuch = paket
        var eintraege = paket[Feld.eintraege] as? [[String: Any]] ?? []
        var geloescht = paket[Feld.geloescht] as? [String] ?? []
        var bestaetigt = paket[Feld.bestaetigt] as? [String] ?? []

        while true {
            do {
                try sitzung.updateApplicationContext(versuch)
                return
            } catch {
                let zuGross = (error as? WCError)?.code == .payloadTooLarge
                guard zuGross, eintraege.count + geloescht.count + bestaetigt.count > 3 else {
                    #if DEBUG
                    print("Uhrensync: Stand konnte nicht hinterlegt werden – \(error)")
                    #endif
                    return
                }

                // Erst die Einträge, dann die Löschvermerke: Ein fehlender
                // Eintrag kommt im nächsten Stand nach, ein fehlender
                // Löschvermerk lässt drüben so lange etwas stehen, das weg
                // soll. Beide Listen sind neueste zuerst sortiert, gekürzt
                // wird also am alten Ende.
                // Die Bestätigungsliste zuerst: Fällt davon etwas weg, behält
                // die Uhr nur ein paar Einträge länger als nötig – das ist von
                // allem hier die harmloseste Einbuße.
                if bestaetigt.count > 1 {
                    bestaetigt = Array(bestaetigt.suffix(bestaetigt.count / 2))
                    versuch[Feld.bestaetigt] = bestaetigt
                } else if eintraege.count > 1 {
                    eintraege = Array(eintraege.suffix(eintraege.count / 2))
                    versuch[Feld.eintraege] = eintraege
                } else {
                    geloescht = Array(geloescht.prefix(max(geloescht.count / 2, 1)))
                    versuch[Feld.geloescht] = geloescht
                }
            }
        }
    }

    #if os(iOS)
    /// Die Ziele, die die Uhr für ihr Fenster braucht.
    ///
    /// Alle ab dem Stichtag – **und das letzte davor**. Ohne dieses eine fehlt
    /// der Uhr die Grundlage für die Tage im Fenster, und sie fiele auf die
    /// voreingestellten 2.000 ml zurück, obwohl längst ein anderes Ziel gilt.
    private func zielDatensaetze(context: ModelContext, abTag: Date) -> [[String: Any]] {
        let alle = ((try? context.fetch(FetchDescriptor<Zielwert>())) ?? [])
            .sorted { $0.abDatum < $1.abDatum }

        var noetig = alle.filter { $0.abDatum >= abTag }
        if let davor = alle.last(where: { $0.abDatum < abTag }) {
            noetig.insert(davor, at: 0)
        }

        return noetig.map {
            [
                Feld.abDatum: $0.abDatum.timeIntervalSince1970,
                Feld.zielML: $0.zielML
            ] as [String: Any]
        }
    }
    #endif

    /// Schickt einen neuen Eintrag sofort ans andere Gerät.
    ///
    /// Zwei Wege gleichzeitig: `sendMessage`, wenn die Gegenseite gerade
    /// erreichbar ist – sind beide Apps offen, kommt der Eintrag damit binnen
    /// Sekundenbruchteilen an, statt über die Hintergrund-Warteschlange des
    /// Systems zu laufen, die auch mal eine Minute braucht. Und, bewusst ohne
    /// Erfolgsprüfung, `transferUserInfo` als Netz darunter: Ist die
    /// Gegenseite gerade nicht erreichbar oder geht die Nachricht unterwegs
    /// verloren, holt der nächste Stand es so oder so nach.
    func senden(_ eintrag: Eintrag) {
        guard let sitzung, sitzung.activationState == .activated else {
            standMelden()
            return
        }

        let paket: [String: Any] = [Feld.eintraege: [alsDatensatz(eintrag)]]

        if sitzung.isReachable {
            sitzung.sendMessage(paket, replyHandler: nil, errorHandler: nil)
        }

        sitzung.transferUserInfo(paket)
        standMelden()
    }

    /// Meldet gelöschte Einträge ans andere Gerät.
    ///
    /// Verschickt werden nur die Kennungen – "diese hier sind weg". Mehr
    /// braucht die Gegenseite nicht, um genau die richtigen zu entfernen.
    ///
    /// **Vor** dem Löschen aufzurufen: Aus einem bereits gelöschten Eintrag
    /// lässt sich nichts mehr zuverlässig auslesen. Von beiden Geräten aus –
    /// auch was auf der Uhr aus der Liste gewischt wird, muss am Telefon
    /// verschwinden.
    func loeschungSenden(_ eintraege: [Eintrag]) {
        // Ohne Kennung wird nichts gemeldet: Eine leere träfe drüben alles,
        // was ebenfalls keine hat. Bis hierher kommt das ohnehin nur, wenn
        // `kennungenNachtragen` noch nicht gelaufen ist.
        let kennungen = eintraege.map { $0.kennung }.filter { !$0.isEmpty }
        guard !kennungen.isEmpty else { return }

        // Erst der Grabstein, dann die Nachricht: Trifft in der Zwischenzeit
        // ein Paket ein, das den Eintrag noch enthält, darf er nicht wieder
        // auferstehen.
        grabsteineSetzen(kennungen)

        if let sitzung, sitzung.activationState == .activated {
            let paket: [String: Any] = [Feld.geloescht: kennungen]
            if sitzung.isReachable {
                sitzung.sendMessage(paket, replyHandler: nil, errorHandler: nil)
            }
            sitzung.transferUserInfo(paket)
        }
        // Der Grabstein reist ab jetzt in jedem Stand mit. Selbst wenn die
        // Nachricht oben nie ankommt, erfährt die Gegenseite davon.
        standMelden()
    }

    // MARK: - Empfangen

    /// Führt ein empfangenes Paket mit dem eigenen Stand zusammen.
    ///
    /// Ergänzt, was fehlt, und entfernt, was drüben als gelöscht vermerkt ist.
    /// Mehr nicht – insbesondere wird nichts weggeräumt, bloß weil es im Paket
    /// fehlt. Das ist der Grund, warum hier keine Daten verloren gehen können.
    @discardableResult
    private func zusammenfuehren(_ paket: [String: Any]) -> Bool {
        let context = ModelContext(Datenspeicher.container)
        let vorhandene = (try? context.fetch(FetchDescriptor<Eintrag>())) ?? []

        var geaendert = false

        // 1. Fremde Löschungen übernehmen – auch als eigene Grabsteine, damit
        //    sie beim nächsten Stand weitergereicht werden und ein späteres
        //    Paket den Eintrag nicht wiederbelebt.
        //
        //    Die leere Kennung fliegt dabei raus. Käme sie je in einem Paket
        //    an, träfe sie **jeden** hiesigen Eintrag, der noch keine hat –
        //    eine einzige Löschung auf der Uhr würde den halben Bestand am
        //    Telefon mitreißen. Nichts löschen ist hier immer das kleinere
        //    Übel als zu viel.
        let fremdGeloescht = (paket[Feld.geloescht] as? [String] ?? [])
            .filter { !$0.isEmpty }
        if !fremdGeloescht.isEmpty {
            grabsteineSetzen(fremdGeloescht)
            let gesucht = Set(fremdGeloescht)

            #if os(iOS)
            // Vor dem Löschen festhalten – danach fehlen die Angaben, mit
            // denen sich der Eintrag in Health wiederfinden lässt.
            var fuerHealth: [(kennung: String, menge: Double, zeitpunkt: Date)] = []
            #endif

            for eintrag in vorhandene
            where !eintrag.kennung.isEmpty && gesucht.contains(eintrag.kennung) {
                #if os(iOS)
                fuerHealth.append((eintrag.kennung, eintrag.wirksameML, eintrag.zeitpunkt))
                #endif
                context.delete(eintrag)
                geaendert = true
            }

            #if os(iOS)
            // Auch was auf der Uhr gelöscht wurde, verschwindet aus Health –
            // sonst hinge es davon ab, auf welchem Gerät man gewischt hat.
            if !fuerHealth.isEmpty {
                Task {
                    for satz in fuerHealth {
                        await Gesundheit.loeschen(
                            kennung: satz.kennung,
                            wirksameML: satz.menge,
                            zeitpunkt: satz.zeitpunkt
                        )
                    }
                }
            }
            #endif
        }

        // 2. Fehlende Einträge anlegen – außer sie sind hier gelöscht worden.
        let liste = paket[Feld.eintraege] as? [[String: Any]] ?? []
        if !liste.isEmpty {
            var bekannt = Set(vorhandene.map { $0.kennung })
            let geloescht = Set(grabsteine().keys)

            for datensatz in liste {
                guard let gelesen = lesen(datensatz) else { continue }

                guard !bekannt.contains(gelesen.kennung),
                      !geloescht.contains(gelesen.kennung) else { continue }

                bekannt.insert(gelesen.kennung)
                context.insert(Eintrag(
                    zeitpunkt: gelesen.zeitpunkt,
                    mengeML: gelesen.mengeML,
                    typ: Getraenk(rawValue: gelesen.typRaw) ?? .wasser,
                    kennung: gelesen.kennung
                ))
                geaendert = true

                #if os(iOS)
                // Es kam wirklich ein Eintrag von der Uhr. Nur dann ist ein
                // Hinweis auf den Abgleich später überhaupt angebracht.
                //
                // Ausdrücklich nur auf dem iPhone: Drüben würde derselbe Satz
                // bedeuten "das Telefon liefert" – eine andere Aussage, die
                // niemand liest. Ein Merker, der je nach Gerät etwas anderes
                // heißt, führt früher oder später in die Irre.
                Datenspeicher.uhrLiefertDatenMerken()
                #endif
            }
        }

        // 3. Die Tagesziele, falls das Paket welche mitbringt.
        if let zieleListe = paket[Feld.ziele] as? [[String: Any]] {
            geaendert = zieleAbgleichen(zieleListe, context: context) || geaendert
        }

        #if os(watchOS)
        // 3b. Die Anzeige-Einheit. Landet in den gemeinsamen Einstellungen,
        //     damit auch das Uhr-Widget sie sieht.
        if let einheit = paket[Feld.einheit] as? String,
           Einheit(rawValue: einheit) != nil {
            Datenspeicher.gemeinsameEinstellungen.set(einheit, forKey: Schluessel.einheit)
        }

        // 4. Hat das iPhone alles gelöscht? Dann hier ebenfalls – aber nur,
        //    was es vor dem Löschen schon gab.
        if let stempel = paket[Feld.zuruecksetzen] as? Double {
            geaendert = mitloeschen(bis: stempel, context: context) || geaendert
        }

        // 5. Die fertige Serie übernehmen.
        if let gemeldet = paket[Feld.serie] as? [String: Any],
           let tage = gemeldet[Feld.serieTage] as? Int,
           let schutz = gemeldet[Feld.serieSchutz] as? Int,
           let bis = gemeldet[Feld.serieBisTag] as? Double {
            Datenspeicher.uhrSerieMerken(
                tage: tage,
                schutzGenutzt: schutz,
                abgeschlossenBis: Date(timeIntervalSince1970: bis)
            )
        }

        // 6. Und erst ganz zum Schluss vergessen, was drüben sicher liegt.
        if let bestaetigt = paket[Feld.bestaetigt] as? [String] {
            geaendert = altesVergessen(Set(bestaetigt), context: context) || geaendert
        }
        #endif

        // Hat die Gegenseite etwas nicht, das hier liegt? Nur dann lohnt eine
        // Antwort. Ohne diese Frage antwortet jede Seite auf jedes Paket, die
        // andere darauf wieder – und weil der Folgezähler jedes Paket
        // unterscheidbar macht, läuft das im Kreis, solange beide Apps offen
        // sind. Das kostet Strom und schreibt ununterbrochen in die Datenbank.
        let ihre = Set(liste.compactMap { lesen($0)?.kennung })
        let fehltDrueben = !eigeneKennungen(context: context).subtracting(ihre).isEmpty

        guard geaendert else { return fehltDrueben }
        // SwiftData reicht die Änderung von selbst an alle Ansichten weiter,
        // die auf derselben Datenbank sitzen – nichts weiter zu tun.
        try? context.save()
        doppelteEntfernen(context)
        Datenspeicher.widgetAktualisieren()

        // Hier hat sich etwas geändert – dann können sich auch die Zahlen
        // geändert haben, die das andere Gerät von hier bekommt.
        return true
    }

    /// Die Kennungen, die in ein Paket von hier hineingehören.
    ///
    /// Auf der Uhr alles, auf dem iPhone das Fenster, das die Uhr braucht –
    /// dieselbe Auswahl wie in `standMelden`. Sonst gälte ein Eintrag, den
    /// dieses Gerät gar nicht verschickt, dauerhaft als "drüben fehlt noch
    /// etwas", und die Geräte reichten sich endlos Pakete zu.
    private func eigeneKennungen(context: ModelContext) -> Set<String> {
        let alle = (try? context.fetch(FetchDescriptor<Eintrag>())) ?? []
        #if os(watchOS)
        return Set(alle.map { $0.kennung })
        #else
        let grenze = Calendar.current.date(
            byAdding: .day, value: -Self.uhrTage, to: Date()
        ) ?? .distantPast
        return Set(alle.filter { $0.zeitpunkt >= grenze }.map { $0.kennung })
        #endif
    }

    #if os(watchOS)
    /// Wirft auf der Uhr weg, was alt **und** drüben angekommen ist.
    ///
    /// Das ist kein Löschen: Es entsteht kein Grabstein, das iPhone erfährt
    /// nichts davon, sein Archiv bleibt unberührt. Die Uhr hört nur auf, etwas
    /// vorzuhalten, das sie nicht mehr braucht.
    ///
    /// **Die eine Bedingung, an der alles hängt:** Weg darf nur, was in der
    /// Bestätigungsliste des iPhones steht. Ein Eintrag, den die Uhr ohne
    /// Telefon aufgenommen hat, bleibt liegen – Wochen, wenn es sein muss –,
    /// bis das iPhone ihn bestätigt. Deshalb steht diese Prüfung auch nicht
    /// unter einem Zeitfenster: Alter allein ist nie ein Grund.
    ///
    /// Eine leere Liste bedeutet "keine Auskunft", nicht "habe nichts". Sonst
    /// räumte ein unvollständiges Paket der Uhr den Speicher leer.
    /// Räumt die Uhr mit leer, wenn am iPhone alles gelöscht wurde.
    ///
    /// Nur, was vor dem Löschen entstanden ist – ein Schluck, den man danach
    /// auf der Uhr einträgt, bleibt. Und nur einmal: Derselbe Stempel wird
    /// gemerkt, sonst liefe das bei jedem Paket erneut.
    ///
    /// Ohne Grabstein, denn es ist keine einzelne Löschung: Das iPhone hat
    /// seinen Bestand ohnehin schon weggeräumt.
    private func mitloeschen(bis stempel: Double, context: ModelContext) -> Bool {
        let speicher = Datenspeicher.gemeinsameEinstellungen
        let bekannt = speicher.object(forKey: Self.zuruecksetzenSchluessel) as? Double ?? 0
        guard stempel > bekannt else { return false }
        speicher.set(stempel, forKey: Self.zuruecksetzenSchluessel)

        let grenze = Date(timeIntervalSince1970: stempel)
        let alte = ((try? context.fetch(FetchDescriptor<Eintrag>())) ?? [])
            .filter { $0.zeitpunkt < grenze }
        guard !alte.isEmpty else { return false }

        for eintrag in alte {
            context.delete(eintrag)
        }
        return true
    }

    private func altesVergessen(_ bestaetigt: Set<String>, context: ModelContext) -> Bool {
        guard !bestaetigt.isEmpty else { return false }

        let grenze = Calendar.current.date(
            byAdding: .day, value: -Self.uhrVergessenTage, to: Date()
        ) ?? .distantPast

        let ueberfluessig = ((try? context.fetch(FetchDescriptor<Eintrag>())) ?? [])
            .filter { $0.zeitpunkt < grenze && bestaetigt.contains($0.kennung) }
        guard !ueberfluessig.isEmpty else { return false }

        for eintrag in ueberfluessig {
            context.delete(eintrag)
        }
        return true
    }
    #endif

    /// Gibt Einträgen ohne Kennung eine.
    ///
    /// Betrifft nur, was vor der Einführung der Kennung entstanden ist. Beide
    /// Geräte vergeben dabei unabhängig voneinander verschiedene Kennungen für
    /// denselben Eintrag – der steht danach also womöglich doppelt da. Das ist
    /// die bewusst gewählte schlechtere Seite: Ein sichtbares Doppel lässt sich
    /// wegwischen, ein stillschweigend gelöschter Eintrag nicht.
    ///
    /// Läuft einmal und findet danach nichts mehr.
    private func kennungenNachtragen() {
        let context = ModelContext(Datenspeicher.container)
        let ohne = ((try? context.fetch(FetchDescriptor<Eintrag>())) ?? [])
            .filter { $0.kennung.isEmpty }
        guard !ohne.isEmpty else { return }

        for eintrag in ohne {
            eintrag.kennung = UUID().uuidString
        }
        try? context.save()
    }

    /// Räumt Einträge weg, die es zweimal gibt.
    ///
    /// Ein Sicherheitsnetz, kein Ersatz für sauberes Speichern: Zwei Einträge
    /// mit derselben Kennung gibt es nur, wenn beim Zusammenführen etwas
    /// zweimal angelegt wurde. Dann gehört das Doppel weg, bevor es der Bilanz
    /// schadet.
    ///
    /// **Früher galten zwei Einträge derselben Sekunde als Doppel** – mit der
    /// Begründung, so etwas könne kein Mensch erzeugen. Doch, kann er: zweimal
    /// schnell auf 250 ml getippt, oder zwei Gläser für gestern nachgetragen.
    /// Weggeräumt wurde damit ein echter Eintrag. Seit jeder seine eigene
    /// Kennung hat, trifft es nur noch wirkliche Kopien.
    ///
    /// Absichtlich **ohne** Grabstein: Beide Kopien tragen dieselbe Kennung,
    /// ein Grabstein würde also auch das Original treffen und den Eintrag
    /// ganz verschwinden lassen. Jedes Gerät räumt bei sich selbst auf.
    func doppelteEntfernen() {
        doppelteEntfernen(ModelContext(Datenspeicher.container))
    }

    private func doppelteEntfernen(_ context: ModelContext) {
        let alle = (try? context.fetch(FetchDescriptor<Eintrag>())) ?? []

        var gesehen: Set<String> = []
        var entfernt = 0

        // Nach Zeit sortiert, damit immer der zuerst angelegte bleibt.
        //
        // Einträge ohne Kennung bleiben unangetastet. Sie sähen einander sonst
        // alle zum Verwechseln ähnlich – leer ist gleich leer – und von einem
        // ganzen Bestand bliebe ein einziger übrig. Das Nachtragen der
        // Kennungen erledigt `kennungenNachtragen`, hier wird nur gewartet.
        for eintrag in alle.sorted(by: { $0.zeitpunkt < $1.zeitpunkt })
        where !eintrag.kennung.isEmpty {
            if gesehen.contains(eintrag.kennung) {
                context.delete(eintrag)
                entfernt += 1
            } else {
                gesehen.insert(eintrag.kennung)
            }
        }

        guard entfernt > 0 else { return }
        try? context.save()
    }

    /// Übernimmt die Tagesziele des iPhones – vollständig, inklusive Entfernen.
    ///
    /// Anders als bei den Einträgen wird hier abgeglichen statt nur ergänzt:
    /// Ziele entstehen ausschließlich am Telefon, die Uhr hat also keine
    /// eigenen, die verloren gehen könnten. Löscht man dort einen Eintrag aus
    /// dem Ziel-Verlauf, muss er auch hier verschwinden – sonst rechnete die
    /// Uhr weiter mit einem Ziel, das es nicht mehr gibt.
    private func zieleAbgleichen(_ liste: [[String: Any]], context: ModelContext) -> Bool {
        let kalender = Calendar.current

        var vomPhone: [Date: Int] = [:]
        for datensatz in liste {
            guard let sekunden = datensatz[Feld.abDatum] as? Double,
                  let ziel = datensatz[Feld.zielML] as? Int else { continue }
            vomPhone[kalender.startOfDay(for: Date(timeIntervalSince1970: sekunden))] = ziel
        }

        // Ein leeres Paket räumt nichts weg – das wäre ein frisch
        // eingerichtetes Telefon, dessen Daten noch nicht zurückgespielt sind.
        guard !vomPhone.isEmpty else { return false }

        var geaendert = false
        var erledigt: Set<Date> = []

        for vorhanden in (try? context.fetch(FetchDescriptor<Zielwert>())) ?? [] {
            let tag = kalender.startOfDay(for: vorhanden.abDatum)

            guard let ziel = vomPhone[tag] else {
                context.delete(vorhanden)
                geaendert = true
                continue
            }

            // Doppelte für denselben Tag zusammenstreichen, sonst entscheidet
            // der Zufall, welches gilt.
            if erledigt.contains(tag) {
                context.delete(vorhanden)
                geaendert = true
                continue
            }
            erledigt.insert(tag)

            if vorhanden.zielML != ziel {
                vorhanden.zielML = ziel
                geaendert = true
            }
        }

        for (tag, ziel) in vomPhone where !erledigt.contains(tag) {
            context.insert(Zielwert(abDatum: tag, zielML: ziel))
            geaendert = true
        }

        return geaendert
    }

    // MARK: - Grabsteine
    //
    // Ein gelöschter Eintrag ist nicht einfach weg – das andere Gerät kennt ihn
    // noch und schickt ihn womöglich gerade. Ohne Gegenmaßnahme käme er damit
    // zurück, und Löschen fühlte sich kaputt an. Also merken wir uns, was
    // gelöscht wurde, weisen genau diese Einträge beim Empfang ab und geben die
    // Liste bei jedem Stand weiter, bis sie nach Wochen verfällt.

    private func grabsteine() -> [String: Double] {
        Datenspeicher.gemeinsameEinstellungen
            .dictionary(forKey: Self.grabsteinSchluessel) as? [String: Double] ?? [:]
    }

    private func grabsteineSetzen(_ kennungen: [String]) {
        var liste = grabsteine()
        let jetzt = Date().timeIntervalSince1970
        for kennung in kennungen where liste[kennung] == nil {
            liste[kennung] = jetzt
        }

        // Alte verfallen lassen, sonst wächst die Liste ewig weiter – und
        // zusätzlich nach Anzahl begrenzen. Wer jahrelang täglich etwas
        // löscht, käme sonst auf Zehntausende, und die reisen in jedem Paket
        // mit.
        let grenze = jetzt - Self.grabsteinAlter
        let bleibt = liste
            .filter { $0.value >= grenze }
            .sorted { $0.value > $1.value }
            .prefix(Self.grabsteineHoechstens)
            .map { (schluessel: $0.key, zeit: $0.value) }

        Datenspeicher.gemeinsameEinstellungen.set(
            Dictionary(uniqueKeysWithValues: bleibt.map { ($0.schluessel, $0.zeit) }),
            forKey: Self.grabsteinSchluessel
        )
    }

    // MARK: - Umwandeln

    private func alsDatensatz(_ eintrag: Eintrag) -> [String: Any] {
        [
            Feld.zeitpunkt: eintrag.zeitpunkt.timeIntervalSince1970,
            Feld.mengeML: eintrag.mengeML,
            Feld.typ: eintrag.typRaw,
            Feld.kennung: eintrag.kennung
        ]
    }

    private func lesen(
        _ datensatz: [String: Any]
    ) -> (zeitpunkt: Date, mengeML: Int, typRaw: String, kennung: String)? {
        guard let sekunden = datensatz[Feld.zeitpunkt] as? Double,
              let menge = datensatz[Feld.mengeML] as? Int,
              let typRaw = datensatz[Feld.typ] as? String,
              let kennung = datensatz[Feld.kennung] as? String,
              !kennung.isEmpty else { return nil }
        return (Date(timeIntervalSince1970: sekunden), menge, typRaw, kennung)
    }
}

// MARK: - Rückmeldungen des Systems

extension Uhrensync: WCSessionDelegate {

    nonisolated func session(_ session: WCSession,
                             activationDidCompleteWith activationState: WCSessionActivationState,
                             error: Error?) {
        guard activationState == .activated else { return }
        // Sobald die Verbindung steht: erst holen, was bereitliegt, dann den
        // eigenen Stand hinterlegen. Damit gleicht sich ein Gerät auch dann
        // ab, wenn es seit Tagen nicht offen war und niemand etwas eingibt.
        Task { @MainActor in self.abgleichen() }
    }

    nonisolated func sessionReachabilityDidChange(_ session: WCSession) {
        guard session.isReachable else { return }
        Task { @MainActor in self.abgleichen() }
    }

    nonisolated func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any]) {
        Task { @MainActor in self.zusammenfuehren(userInfo) }
    }

    /// Der Sofortweg von `sendMessage` – ohne Antwort, es soll nur ankommen.
    nonisolated func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        Task { @MainActor in self.zusammenfuehren(message) }
    }

    nonisolated func session(_ session: WCSession,
                             didReceiveApplicationContext applicationContext: [String: Any]) {
        Task { @MainActor in
            // Der eigene Stand zurück, aber nur wenn es etwas zu sagen gibt:
            // Was hier liegt und drüben fehlt, ist damit sofort unterwegs,
            // statt auf die nächste Änderung zu warten. Hat die Gegenseite
            // schon alles, bleibt es still – sonst antworten sich beide
            // gegenseitig, solange die Apps offen sind.
            if self.zusammenfuehren(applicationContext) {
                self.standMelden()
            }
        }
    }

    #if os(iOS)
    // Diese beiden verlangt iOS, wenn mehrere Uhren gekoppelt sein können.
    nonisolated func sessionDidBecomeInactive(_ session: WCSession) { }

    nonisolated func sessionDidDeactivate(_ session: WCSession) {
        // Für die nächste Uhr sofort wieder bereit sein.
        session.activate()
    }
    #endif
}
