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

    /// Unter diesem Namen hängt die Kennung des Eintrags an der Health-Probe.
    ///
    /// Health vergibt eigene Kennungen, die wir uns nirgends merken könnten –
    /// also hängen wir unsere an und finden die Probe später zweifelsfrei
    /// wieder. Ohne das bliebe nur die Suche nach Zeit und Menge, und die
    /// trifft bei zwei gleichen Schlucken kurz hintereinander beide.
    private static let kennungSchluessel = "WaterTrackKennung"

    /// Trägt einen Schluck in Health ein.
    ///
    /// Wir schreiben die *wirksame* Menge, nicht die rohe – in Health soll
    /// stehen, was tatsächlich zur Flüssigkeitsaufnahme beigetragen hat.
    static func schreiben(wirksameML: Double, zeitpunkt: Date, kennung: String) async {
        guard darfSchreiben, wirksameML > 0 else { return }

        let menge = HKQuantity(unit: .literUnit(with: .milli), doubleValue: wirksameML)
        let probe = HKQuantitySample(
            type: wasserTyp,
            quantity: menge,
            start: zeitpunkt,
            end: zeitpunkt,
            metadata: kennung.isEmpty ? nil : [kennungSchluessel: kennung]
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
    /// Gefunden wird die Probe über die Kennung des Eintrags – dieselbe, an der
    /// auch iPhone und Uhr ihn wiedererkennen. Sie steht in den Zusatzangaben
    /// der Probe, siehe `kennungSchluessel`.
    static func loeschen(kennung: String, wirksameML: Double, zeitpunkt: Date) async {
        guard darfSchreiben, wirksameML > 0 else { return }

        let nurVonUns = HKQuery.predicateForObjects(from: HKSource.default())

        if !kennung.isEmpty {
            let mitKennung = HKQuery.predicateForObjects(
                withMetadataKey: kennungSchluessel, allowedValues: [kennung]
            )
            let abfrage = HKSampleQueryDescriptor(
                predicates: [.quantitySample(
                    type: wasserTyp,
                    predicate: NSCompoundPredicate(
                        andPredicateWithSubpredicates: [nurVonUns, mitKennung]
                    )
                )],
                sortDescriptors: []
            )
            if let gefunden = try? await abfrage.result(for: speicher), !gefunden.isEmpty {
                try? await speicher.delete(gefunden)
                return
            }
        }

        // Kein Treffer über die Kennung: eine Probe von früher, als noch keine
        // mitgeschrieben wurde. Dann bleibt nur die Suche über Zeit und Menge.
        //
        // **Und dabei genau eine löschen**, die zeitlich am nächsten liegende.
        // Zwei Schlucke derselben Menge im selben Moment sind hier nicht
        // auseinanderzuhalten – dann verschwindet einer von beiden, und der
        // andere bleibt. Alle zu löschen, die passen, wäre der bequemere Weg
        // und würde einen Eintrag mitreißen, den niemand angerührt hat.
        let zeitraum = HKQuery.predicateForSamples(
            withStart: zeitpunkt.addingTimeInterval(-1),
            end: zeitpunkt.addingTimeInterval(1)
        )
        let abfrage = HKSampleQueryDescriptor(
            predicates: [.quantitySample(
                type: wasserTyp,
                predicate: NSCompoundPredicate(
                    andPredicateWithSubpredicates: [zeitraum, nurVonUns]
                )
            )],
            sortDescriptors: []
        )

        guard let gefunden = try? await abfrage.result(for: speicher) else { return }

        let einheit = HKUnit.literUnit(with: .milli)
        let passend = gefunden
            .filter { abs($0.quantity.doubleValue(for: einheit) - wirksameML) < 0.5 }
            // Proben mit Kennung gehören einem anderen Eintrag, der noch da
            // ist – die sind ausdrücklich nicht gemeint.
            .filter { $0.metadata?[kennungSchluessel] == nil }
            .min { links, rechts in
                abs(links.startDate.timeIntervalSince(zeitpunkt))
                    < abs(rechts.startDate.timeIntervalSince(zeitpunkt))
            }

        guard let passend else { return }
        try? await speicher.delete([passend])
    }
}
