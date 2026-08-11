import Foundation
import HealthKit

/// Schreibt getrunkene Mengen in Apple Health.
///
/// Achtung: Damit das funktioniert, muss in Xcode unter
/// "Signing & Capabilities" die Capability **HealthKit** hinzugefügt sein.
/// Fehlt sie, schlägt die Berechtigungsanfrage einfach fehl – die App
/// stürzt nicht ab, der Schalter geht nur nicht an.
enum Gesundheit {

    private static let speicher = HKHealthStore()

    static var verfuegbar: Bool { HKHealthStore.isHealthDataAvailable() }

    private static var wasserTyp: HKQuantityType { HKQuantityType(.dietaryWater) }

    /// Fragt um Erlaubnis, Wasser nach Health schreiben zu dürfen.
    static func berechtigungAnfragen() async -> Bool {
        guard verfuegbar else { return false }
        do {
            try await speicher.requestAuthorization(toShare: [wasserTyp], read: [])
            return speicher.authorizationStatus(for: wasserTyp) == .sharingAuthorized
        } catch {
            return false
        }
    }

    static var darfSchreiben: Bool {
        verfuegbar && speicher.authorizationStatus(for: wasserTyp) == .sharingAuthorized
    }

    /// Trägt einen Schluck in Health ein.
    ///
    /// Wir schreiben die *wirksame* Menge, nicht die rohe – in Health soll
    /// stehen, was tatsächlich zur Flüssigkeitsaufnahme beigetragen hat.
    static func schreiben(wirksameML: Double, zeitpunkt: Date) async {
        guard darfSchreiben, wirksameML > 0 else { return }

        let menge = HKQuantity(unit: .literUnit(with: .milli), doubleValue: wirksameML)
        let probe = HKQuantitySample(
            type: wasserTyp,
            quantity: menge,
            start: zeitpunkt,
            end: zeitpunkt
        )
        try? await speicher.save(probe)
    }

    /// Nimmt einen Eintrag in Health wieder zurück.
    ///
    /// Health erlaubt jeder App, ihre **eigenen** Einträge zu löschen – fremde
    /// bleiben unantastbar. Genau darauf stützt sich die Suche: Sie ist auf
    /// diese App eingegrenzt, sodass hier nichts verschwinden kann, was ein
    /// anderes Programm oder du selbst von Hand eingetragen hast.
    ///
    /// Gesucht wird über den Zeitpunkt, auf die Sekunde genau. Zwei eigene
    /// Einträge in derselben Sekunde mit derselben Menge gibt es praktisch
    /// nicht – und selbst dann verschwände nur ein Doppel, das ohnehin
    /// zusammengehört.
    static func loeschen(wirksameML: Double, zeitpunkt: Date) async {
        guard darfSchreiben, wirksameML > 0 else { return }

        // Eine Sekunde Spielraum: Health rundet Zeitstempel nicht, aber ein
        // exakter Vergleich auf den Bruchteil wäre unnötig zerbrechlich.
        let zeitraum = HKQuery.predicateForSamples(
            withStart: zeitpunkt.addingTimeInterval(-1),
            end: zeitpunkt.addingTimeInterval(1)
        )
        let nurVonUns = HKQuery.predicateForObjects(from: HKSource.default())
        let zusammen = NSCompoundPredicate(andPredicateWithSubpredicates: [zeitraum, nurVonUns])

        let abfrage = HKSampleQueryDescriptor(
            predicates: [.quantitySample(type: wasserTyp, predicate: zusammen)],
            sortDescriptors: []
        )

        guard let gefunden = try? await abfrage.result(for: speicher) else { return }

        // Nur was auch der Menge nach passt – sonst räumt ein Löschen um
        // 8:00 Uhr auch einen zweiten Schluck derselben Sekunde weg.
        let einheit = HKUnit.literUnit(with: .milli)
        let passend = gefunden.filter {
            abs($0.quantity.doubleValue(for: einheit) - wirksameML) < 0.5
        }

        guard !passend.isEmpty else { return }
        try? await speicher.delete(passend)
    }
}
