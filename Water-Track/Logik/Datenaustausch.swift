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
    }
    struct ZielDaten: Codable {
        let abDatum: Date
        let zielML: Int
    }

    var version = 1
    var erstellt = Date()
    var eintraege: [EintragDaten] = []
    var ziele: [ZielDaten] = []
}

/// Packt die Datenbank in eine Datei und wieder zurück.
enum Datenaustausch {

    static func exportieren(eintraege: [Eintrag], ziele: [Zielwert]) -> Data? {
        var sicherung = Sicherung()
        sicherung.eintraege = eintraege.map {
            .init(zeitpunkt: $0.zeitpunkt, mengeML: $0.mengeML, typ: $0.typRaw)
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
    /// Doppelte werden übersprungen: gleicher Zeitpunkt + gleiche Menge +
    /// gleiches Getränk gilt als derselbe Eintrag. So kann man dieselbe
    /// Sicherung zweimal einlesen, ohne alles doppelt zu haben.
    @discardableResult
    static func importieren(
        daten: Data,
        vorhandeneEintraege: [Eintrag],
        vorhandeneZiele: [Zielwert],
        context: ModelContext
    ) -> (neu: Int, uebersprungen: Int)? {

        let dekodierer = JSONDecoder()
        dekodierer.dateDecodingStrategy = .iso8601
        guard let sicherung = try? dekodierer.decode(Sicherung.self, from: daten) else { return nil }

        // Absichtlich als Klammer-Schreibweise statt "map(kennung)":
        // Gibt man den Funktionsnamen direkt weiter, verliert Swift die
        // Information, in welchem Zusammenhang sie laufen darf, und warnt.
        // Der kleine Umweg über die geschweiften Klammern behält ihn bei.
        var bekannt = Set(vorhandeneEintraege.map { kennung($0) })
        var neu = 0
        var uebersprungen = 0

        for datensatz in sicherung.eintraege {
            let schluessel = kennung(zeitpunkt: datensatz.zeitpunkt,
                                     mengeML: datensatz.mengeML,
                                     typ: datensatz.typ)
            if bekannt.contains(schluessel) {
                uebersprungen += 1
                continue
            }
            bekannt.insert(schluessel)
            context.insert(Eintrag(
                zeitpunkt: datensatz.zeitpunkt,
                mengeML: datensatz.mengeML,
                typ: Getraenk(rawValue: datensatz.typ) ?? .wasser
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
            guard !bekannteZielTage.contains(tag) else { continue }
            bekannteZielTage.insert(tag)
            context.insert(Zielwert(abDatum: tag, zielML: ziel.zielML))
        }

        // Ausdrücklich sichern statt auf das automatische Speichern zu
        // vertrauen: Hier hängt ein ganzer Datenbestand dran.
        try? context.save()

        return (neu, uebersprungen)
    }

    private static func kennung(_ eintrag: Eintrag) -> String {
        kennung(zeitpunkt: eintrag.zeitpunkt, mengeML: eintrag.mengeML, typ: eintrag.typRaw)
    }

    private static func kennung(zeitpunkt: Date, mengeML: Int, typ: String) -> String {
        // Auf die Sekunde genau reicht – zwei echte Einträge in derselben
        // Sekunde mit gleicher Menge und Sorte gibt es praktisch nicht.
        "\(Int(zeitpunkt.timeIntervalSince1970))|\(mengeML)|\(typ)"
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
