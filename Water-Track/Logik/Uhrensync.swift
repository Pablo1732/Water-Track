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
    }

    /// Wie weit ein Stand zurückreicht.
    private static let bestandTage = 30

    /// Wo die Grabsteine liegen, siehe unten.
    private static let grabsteinSchluessel = "geloeschteKennungen"

    /// Wie lange ein Grabstein liegen bleibt. Danach ist die Löschung überall
    /// angekommen und der Eintrag fällt ohnehin aus dem Zeitfenster.
    private static let grabsteinAlter: TimeInterval = 45 * 24 * 60 * 60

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

        guard let sitzung, sitzung.activationState == .activated else { return }

        let bereitliegend = sitzung.receivedApplicationContext
        if !bereitliegend.isEmpty {
            zusammenfuehren(bereitliegend)
        }
        standMelden()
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

        let grenze = Calendar.current.date(
            byAdding: .day, value: -Self.bestandTage, to: Date()
        ) ?? .distantPast

        let context = ModelContext(Datenspeicher.container)
        let eintraege = ((try? context.fetch(FetchDescriptor<Eintrag>())) ?? [])
            .filter { $0.zeitpunkt >= grenze }

        // Der Zähler sorgt dafür, dass sich das Paket immer unterscheidet.
        // Ohne ihn verwirft das System einen Stand, der demselben entspricht,
        // den es zuletzt gesehen hat – und eine Gegenstelle, die ihn nie
        // bekommen hat, wartet vergeblich.
        let speicher = Datenspeicher.gemeinsameEinstellungen
        let folge = speicher.integer(forKey: Self.folgeSchluessel) + 1
        speicher.set(folge, forKey: Self.folgeSchluessel)

        var paket: [String: Any] = [
            Feld.eintraege: eintraege.map(alsDatensatz),
            Feld.geloescht: Array(grabsteine().keys),
            Feld.folge: folge
        ]

        #if os(iOS)
        // Die Tagesziele schickt nur das iPhone – dort werden sie gesetzt,
        // die Uhr hat gar keine Einstellung dafür. Ohne das rechnet sie
        // dauerhaft mit den voreingestellten 2.000 ml, egal was am Telefon
        // steht: Ring, Prozente und Serie wären auf der Uhr schlicht falsch.
        let ziele = (try? context.fetch(FetchDescriptor<Zielwert>())) ?? []
        paket[Feld.ziele] = ziele.map {
            [
                Feld.abDatum: $0.abDatum.timeIntervalSince1970,
                Feld.zielML: $0.zielML
            ] as [String: Any]
        }
        #endif

        do {
            try sitzung.updateApplicationContext(paket)
        } catch {
            #if DEBUG
            print("Uhrensync: Stand konnte nicht hinterlegt werden – \(error)")
            #endif
        }
    }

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
    private func zusammenfuehren(_ paket: [String: Any]) {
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
            var fuerHealth: [(menge: Double, zeitpunkt: Date)] = []
            #endif

            for eintrag in vorhandene
            where !eintrag.kennung.isEmpty && gesucht.contains(eintrag.kennung) {
                #if os(iOS)
                fuerHealth.append((eintrag.wirksameML, eintrag.zeitpunkt))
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
                            wirksameML: satz.menge, zeitpunkt: satz.zeitpunkt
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

        guard geaendert else { return }
        // SwiftData reicht die Änderung von selbst an alle Ansichten weiter,
        // die auf derselben Datenbank sitzen – nichts weiter zu tun.
        try? context.save()
        doppelteEntfernen(context)
        Datenspeicher.widgetAktualisieren()
    }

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

        // Alte verfallen lassen, sonst wächst die Liste ewig weiter.
        let grenze = jetzt - Self.grabsteinAlter
        Datenspeicher.gemeinsameEinstellungen
            .set(liste.filter { $0.value >= grenze }, forKey: Self.grabsteinSchluessel)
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
            self.zusammenfuehren(applicationContext)
            // Der eigene Stand zurück: Was hier liegt und drüben fehlt, ist
            // damit sofort unterwegs, statt auf die nächste Änderung zu warten.
            self.standMelden()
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
