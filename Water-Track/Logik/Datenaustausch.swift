import Foundation
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

/// Das Format, in dem exportiert wird. Eine simple JSON-Datei –
/// lesbar, klein, und man kann sie überallhin sichern.
struct Sicherung: Codable {
    struct EintragDaten: Codable {
        let zeitpunkt: Date
        let mengeML: Int
        let typ: String
        /// Die eigene Kennung des Eintrags. Fehlt in Sicherungen der
        /// Fassung 1 – dann bleibt es beim Erkennen über den Zeitpunkt.
        var kennung: String?
    }
    struct ZielDaten: Codable {
        let abDatum: Date
        let zielML: Int
    }

    /// 2, seit jeder Eintrag seine eigene Kennung mitbringt. Ältere Dateien
    /// werden weiterhin gelesen, siehe `importieren`.
    var version = 2
    var erstellt = Date()
    var eintraege: [EintragDaten] = []
    var ziele: [ZielDaten] = []
}

/// Packt die Datenbank in eine Datei und wieder zurück.
enum Datenaustausch {

    static func exportieren(eintraege: [Eintrag], ziele: [Zielwert]) -> Data? {
        var sicherung = Sicherung()
        sicherung.eintraege = eintraege.map {
            .init(zeitpunkt: $0.zeitpunkt, mengeML: $0.mengeML, typ: $0.typRaw,
                  kennung: $0.kennung)
        }
        sicherung.ziele = ziele.map {
            .init(abDatum: $0.abDatum, zielML: $0.zielML)
        }

        let kodierer = JSONEncoder()
        kodierer.dateEncodingStrategy = .iso8601
        kodierer.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try? kodierer.encode(sicherung)
    }

    /// Liest eine Datei ein und legt fehlende Einträge an.
    ///
    /// Doppelte werden übersprungen: Maßgeblich ist die Kennung des Eintrags.
    /// So kann man dieselbe Sicherung zweimal einlesen, ohne alles doppelt zu
    /// haben – und zwei echte Einträge derselben Sekunde bleiben trotzdem
    /// beide erhalten. Sicherungen der Fassung 1 haben noch keine Kennung;
    /// die bekommen eine aus ihrem Inhalt, siehe `ersatzKennung`.
    @discardableResult
    static func importieren(
        daten: Data,
        vorhandeneEintraege: [Eintrag],
        vorhandeneZiele: [Zielwert],
        context: ModelContext
    ) -> (neu: Int, uebersprungen: Int, unbrauchbar: Int)? {

        let dekodierer = JSONDecoder()
        dekodierer.dateDecodingStrategy = .iso8601
        guard let sicherung = try? dekodierer.decode(Sicherung.self, from: daten) else { return nil }

        // Absichtlich als Klammer-Schreibweise statt "map(kennung)":
        // Gibt man den Funktionsnamen direkt weiter, verliert Swift die
        // Information, in welchem Zusammenhang sie laufen darf, und warnt.
        // Der kleine Umweg über die geschweiften Klammern behält ihn bei.
        var bekannt = Set(vorhandeneEintraege.map { $0.kennung })
        var neu = 0
        var uebersprungen = 0
        var unbrauchbar = 0

        // Zählt mit, wie oft ein Ersatz-Schlüssel in dieser Datei schon
        // vorkam. Zwei echte Einträge derselben Sekunde ergeben denselben
        // Ersatz – ohne den Zähler bliebe von ihnen einer auf der Strecke,
        // und genau das soll nie wieder passieren.
        var haeufigkeit: [String: Int] = [:]

        for datensatz in sicherung.eintraege {
            // Was hier hereinkommt, hat niemand von uns getippt: Die Datei
            // kann aus einer anderen Fassung stammen, unterwegs beschädigt
            // oder von Hand verändert worden sein. Ein einziger Eintrag über
            // 500.000 ml verzöge Ring, Statistik und sämtliche Erfolge
            // dauerhaft – und niemand fände je die Ursache.
            guard Menge.istGueltig(datensatz.mengeML),
                  datensatz.zeitpunkt <= Date().addingTimeInterval(60) else {
                unbrauchbar += 1
                continue
            }

            var schluessel = datensatz.kennung ?? ersatzKennung(datensatz)
            if datensatz.kennung == nil {
                let nummer = (haeufigkeit[schluessel] ?? 0) + 1
                haeufigkeit[schluessel] = nummer
                if nummer > 1 { schluessel += "|\(nummer)" }
            }

            if bekannt.contains(schluessel) {
                uebersprungen += 1
                continue
            }
            bekannt.insert(schluessel)

            context.insert(Eintrag(
                zeitpunkt: datensatz.zeitpunkt,
                mengeML: datensatz.mengeML,
                typ: Getraenk(rawValue: datensatz.typ) ?? .wasser,
                kennung: schluessel
            ))
            neu += 1
        }

        // Ziele: pro Datum nur eines. Vorhandene bleiben unangetastet.
        //
        // Die Liste wächst dabei mit: Enthält die Sicherung zwei Ziele für
        // denselben Tag, käme sonst beides in die Datenbank. Welches dann
        // gilt, wäre Zufall – und ein Tag hat nun mal nur ein Ziel.
        var bekannteZielTage = Set(vorhandeneZiele.map { Calendar.current.startOfDay(for: $0.abDatum) })
        for ziel in sicherung.ziele {
            let tag = Calendar.current.startOfDay(for: ziel.abDatum)
            // Aus demselben Grund wie oben geprüft – und hier wiegt es
            // schwerer: An einem Ziel von 0 ml wäre jeder Tag der Vergangenheit
            // rückwirkend "geschafft", samt Serie und Erfolgen.
            guard Zielplan.gueltig(ziel.zielML) else {
                unbrauchbar += 1
                continue
            }
            guard !bekannteZielTage.contains(tag) else { continue }
            bekannteZielTage.insert(tag)
            context.insert(Zielwert(abDatum: tag, zielML: ziel.zielML))
        }

        // Ausdrücklich sichern statt auf das automatische Speichern zu
        // vertrauen: Hier hängt ein ganzer Datenbestand dran.
        try? context.save()

        return (neu, uebersprungen, unbrauchbar)
    }

    /// Eine Kennung für Einträge aus einer Sicherung der Fassung 1.
    ///
    /// Aus dem Inhalt gebildet statt gewürfelt: Dieselbe Datei zweimal
    /// eingelesen ergibt so zweimal dieselbe Kennung, und der zweite Durchgang
    /// legt nichts erneut an.
    private static func ersatzKennung(_ datensatz: Sicherung.EintragDaten) -> String {
        let sekunde = Int(datensatz.zeitpunkt.timeIntervalSince1970)
        return "sicherung-1|\(sekunde)|\(datensatz.mengeML)|\(datensatz.typ)"
    }
}

/// Verpackt die JSON-Daten so, dass SwiftUI sie als Datei anbieten kann.
struct SicherungsDatei: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }

    var daten: Data

    init(daten: Data) { self.daten = daten }

    init(configuration: ReadConfiguration) throws {
        daten = configuration.file.regularFileContents ?? Data()
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: daten)
    }
}
