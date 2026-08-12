import Foundation
import SwiftData
import WidgetKit

/// Regelt, *wo* die Datenbank liegt.
///
/// Eine App und ihr Widget sind zwei getrennte Programme mit je eigenem,
/// abgeschottetem Ordner. Damit das Widget deine Einträge sehen kann, müssen
/// sich beide einen Ordner teilen – das nennt Apple "App Group".
///
/// Klappt das nicht (weil die App Group in Xcode noch nicht eingetragen ist),
/// fällt die App automatisch auf ihren eigenen Ordner zurück. Sie funktioniert
/// dann ganz normal weiter, nur das Widget bleibt leer.
enum Datenspeicher {

    /// Muss in Xcode bei **beiden** Targets unter "App Groups" stehen.
    static let appGruppe = "group.pablo1732.Water-Track"

    private static let dateiname = "WaterTrack.store"
    private static let umzugMerker = "umzugInAppGroupErledigt"

    private static var gemeinsamerOrdner: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGruppe)
    }

    /// Teilen sich App und Widget gerade wirklich eine Datenbank?
    static var gemeinsamMoeglich: Bool { gemeinsamerOrdner != nil }

    /// Die Datenbank. Wird beim ersten Zugriff einmal aufgebaut.
    static let container: ModelContainer = erzeugen()

    /// Läuft die App gerade ohne ihre echte Datenbank?
    ///
    /// Dann steht sie leer da und nimmt nichts dauerhaft an. Die Oberfläche
    /// sagt das ausdrücklich – siehe `HeuteView`. Alles andere wäre schlimmer
    /// als ein Absturz: Der Nutzer sähe eine leere App, würde neu eintragen,
    /// und beim nächsten Start stünde wieder der alte Stand da, ohne das Neue.
    private(set) static var notbetrieb = false

    private static func erzeugen() -> ModelContainer {
        let schema = Schema([Eintrag.self, Zielwert.self])

        if let ordner = gemeinsamerOrdner {
            let konfiguration = ModelConfiguration(
                schema: schema,
                url: ordner.appending(path: dateiname)
            )
            if let container = try? ModelContainer(for: schema, configurations: konfiguration) {
                umzugFallsNoetig(nach: container, schema: schema)
                return container
            }
        }

        // Ohne gemeinsamen Ordner: die Datenbank am üblichen Ort. Das ist der
        // Zustand vor der App Group – Widgets sehen dann nichts, die App
        // selbst arbeitet aber vollständig.
        if gemeinsamerOrdner == nil, let container = try? ModelContainer(for: schema) {
            return container
        }

        // Der Ordner ist da, die Datei geht trotzdem nicht auf: voller
        // Speicher, beschädigte Datei. **Jetzt bloß nicht auf eine andere
        // Datei ausweichen** – die wäre leer, und was ab dann eingetragen
        // wird, landete neben dem echten Bestand statt darin.
        //
        // Also im Arbeitsspeicher weiterlaufen und das offen sagen. Abstürzen
        // hilft niemandem: Der Nutzer sieht nur, dass seine App nicht mehr
        // startet, und kann nicht einmal exportieren.
        notbetrieb = true
        let notfall = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        if let container = try? ModelContainer(for: schema, configurations: notfall) {
            return container
        }
        fatalError("Die Datenbank konnte nicht geöffnet werden.")
    }

    /// Einmaliger Umzug der alten Daten in den gemeinsamen Ordner.
    ///
    /// Ohne das wären nach dem Einschalten der App Group alle bisherigen
    /// Einträge scheinbar verschwunden – sie lägen noch in der alten Datei,
    /// die niemand mehr liest. Wir kopieren, statt zu verschieben: die alte
    /// Datei bleibt als Sicherheitsnetz liegen.
    private static func umzugFallsNoetig(nach ziel: ModelContainer, schema: Schema) {
        guard !UserDefaults.standard.bool(forKey: umzugMerker) else { return }

        let neuerContext = ModelContext(ziel)
        let schonDa = (try? neuerContext.fetchCount(FetchDescriptor<Eintrag>())) ?? 0
        guard schonDa == 0 else {
            UserDefaults.standard.set(true, forKey: umzugMerker)
            return
        }

        guard let alterContainer = try? ModelContainer(for: schema) else { return }
        let alterContext = ModelContext(alterContainer)

        let alteEintraege = (try? alterContext.fetch(FetchDescriptor<Eintrag>())) ?? []
        let alteZiele = (try? alterContext.fetch(FetchDescriptor<Zielwert>())) ?? []

        for eintrag in alteEintraege {
            // Die Kennung wandert mit – auch wenn sie fehlt. Vergäbe der Umzug
            // hier eine neue, hielte die Uhr den mitgezogenen Eintrag für einen
            // anderen als den, den sie längst kennt, und legte ihn nochmal an.
            neuerContext.insert(Eintrag(
                zeitpunkt: eintrag.zeitpunkt,
                mengeML: eintrag.mengeML,
                typ: eintrag.typ,
                kennung: eintrag.kennung
            ))
        }
        for wert in alteZiele {
            neuerContext.insert(Zielwert(abDatum: wert.abDatum, zielML: wert.zielML))
        }

        try? neuerContext.save()
        UserDefaults.standard.set(true, forKey: umzugMerker)
    }

    /// Sagt dem Widget, dass es sich neu zeichnen soll.
    static func widgetAktualisieren() {
        WidgetCenter.shared.reloadAllTimelines()
    }

    /// Die gemeinsamen Einstellungen von App und Widget.
    static var gemeinsameEinstellungen: UserDefaults {
        UserDefaults(suiteName: appGruppe) ?? .standard
    }

    /// Holt die Anzeige-Einheit aus den App-eigenen in die gemeinsamen
    /// Einstellungen.
    ///
    /// Sie lag früher dort, wo nur die App selbst hinsieht. Widgets, der
    /// Sperrbildschirm-Hinweis und die Uhr laufen aber als eigene Programme –
    /// die sahen die Umstellung auf Unzen nie. Ohne dieses Übernehmen stünde
    /// bei allen, die schon Unzen eingestellt hatten, plötzlich wieder ml.
    ///
    /// Läuft einmal und findet danach nichts mehr.
    static func einheitUebernehmen() {
        let gemeinsam = gemeinsameEinstellungen
        guard gemeinsam.string(forKey: Schluessel.einheit) == nil,
              let alt = UserDefaults.standard.string(forKey: Schluessel.einheit) else { return }
        gemeinsam.set(alt, forKey: Schluessel.einheit)
    }

    private static let uhrLiefertSchluessel = "uhrLiefertDaten"

    /// Ob über den Abgleich jemals Einträge hereingekommen sind.
    ///
    /// Der ehrlichste Hinweis darauf, dass die Uhr wirklich benutzt wird –
    /// ehrlicher als die Frage, ob eine gekoppelt ist. Viele tragen dort nie
    /// etwas ein; denen muss man auch nichts über den Abgleich erzählen.
    static var uhrLiefertDaten: Bool {
        gemeinsameEinstellungen.bool(forKey: uhrLiefertSchluessel)
    }

    static func uhrLiefertDatenMerken() {
        guard !uhrLiefertDaten else { return }
        gemeinsameEinstellungen.set(true, forKey: uhrLiefertSchluessel)
    }

    private static let serieSchluessel = "gemerkteSerie"

    /// Der zuletzt berechnete Serienstand.
    ///
    /// Die Serie ergibt sich aus der gesamten Historie – Tag für Tag, vom
    /// ersten Eintrag bis heute. Für die App ist das kein Problem, für ein
    /// Widget schon: Es bekommt vom System nur wenig Zeit und Speicher und
    /// wird abgeräumt, wenn es zu lange braucht. Also rechnet die App und das
    /// Widget liest nur nach.
    ///
    /// Die Zahl darf dabei ruhig einen Moment alt sein: Sie ändert sich
    /// höchstens einmal am Tag, und jede Eintragung frischt sie ohnehin auf.
    static var gemerkteSerie: Int {
        gemeinsameEinstellungen.integer(forKey: serieSchluessel)
    }

    static func serieMerken(_ tage: Int) {
        guard tage != gemerkteSerie else { return }
        gemeinsameEinstellungen.set(tage, forKey: serieSchluessel)
        widgetAktualisieren()
    }

    // MARK: - Die Serie, wie das iPhone sie gerechnet hat

    private static let uhrSerieTage = "uhrSerieTage"
    private static let uhrSerieSchutz = "uhrSerieSchutz"
    private static let uhrSerieBisTag = "uhrSerieBisTag"

    /// Was das iPhone zuletzt über die Serie gemeldet hat.
    ///
    /// Dieselbe Aufteilung wie beim Widget eine Ebene höher: Wer die ganze
    /// Historie hat, rechnet – wer sie nicht hat, liest nach. Die Uhr hält nur
    /// wenige Tage vor und käme deshalb nie auf die richtige Zahl.
    ///
    /// `nil`, solange das iPhone sich noch nie gemeldet hat. Dann zeigt die Uhr
    /// lieber nichts an als eine Zahl, die zu klein ist.
    static var uhrSerie: (tage: Int, schutzGenutzt: Int, abgeschlossenBis: Date)? {
        let speicher = gemeinsameEinstellungen
        guard let bis = speicher.object(forKey: uhrSerieBisTag) as? Double else { return nil }
        return (
            speicher.integer(forKey: uhrSerieTage),
            speicher.integer(forKey: uhrSerieSchutz),
            Date(timeIntervalSince1970: bis)
        )
    }

    static func uhrSerieMerken(tage: Int, schutzGenutzt: Int, abgeschlossenBis: Date) {
        let speicher = gemeinsameEinstellungen
        speicher.set(tage, forKey: uhrSerieTage)
        speicher.set(schutzGenutzt, forKey: uhrSerieSchutz)
        speicher.set(abgeschlossenBis.timeIntervalSince1970, forKey: uhrSerieBisTag)
    }

    /// Räumt auch die gemeldete Serie weg – gehört zu "alles zurücksetzen".
    static func uhrSerieVergessen() {
        let speicher = gemeinsameEinstellungen
        speicher.removeObject(forKey: uhrSerieTage)
        speicher.removeObject(forKey: uhrSerieSchutz)
        speicher.removeObject(forKey: uhrSerieBisTag)
    }
}

