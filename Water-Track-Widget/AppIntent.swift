//
//  AppIntent.swift
//  Water-Track-Widget
//
//  Created by Pablo on 11.08.26.
//

import AppIntents
import SwiftData

/// Wird ausgeführt, wenn du im Widget auf einen Mengen-Knopf tippst.
///
/// Das Besondere: die App wird dabei *nicht* geöffnet. Das Widget schreibt
/// direkt in die gemeinsame Datenbank und zeichnet sich danach neu.
struct TrinkenIntent: AppIntent {

    static let title: LocalizedStringResource = "Getränk eintragen"
    static let isDiscoverable = false

    @Parameter(title: "Menge in ml")
    var mengeML: Int

    init() {
        mengeML = 250
    }

    init(mengeML: Int) {
        self.mengeML = mengeML
    }

    func perform() async throws -> some IntentResult {
        let context = ModelContext(Datenspeicher.container)

        // Nicht stur Wasser: Wer überwiegend Tee trinkt, bekäme sonst über
        // den Widget-Knopf lauter falsche Einträge – und müsste sie in der
        // App einzeln wieder richtigstellen. Es zählen nur die letzten Tage,
        // deshalb reicht ein kleiner Ausschnitt der Datenbank.
        let grenze = Calendar.current.date(
            byAdding: .day, value: -Statistik.getraenkeFenster, to: Date()
        ) ?? .distantPast
        let letzte = (try? context.fetch(
            FetchDescriptor<Eintrag>(predicate: #Predicate { $0.zeitpunkt >= grenze })
        )) ?? []

        context.insert(Eintrag(
            mengeML: mengeML,
            typ: Statistik.haeufigstesGetraenk(letzte)
        ))
        try? context.save()

        // Das Widget zeigt sonst bis zum nächsten Zeitplan den alten Stand.
        Datenspeicher.widgetAktualisieren()
        return .result()
    }
}
