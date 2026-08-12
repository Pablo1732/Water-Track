//
//  AppIntent.swift
//  Water-Track-Widget
//
//  Created by Pablo on 11.08.26.
//

import ActivityKit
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
        await abendHinweisNachziehen(context: context)
        return .result()
    }

    /// Zieht den Abend-Hinweis auf dem Sperrbildschirm nach.
    ///
    /// Sein Knopf führt genau hierher – und ohne diese Zeilen bliebe die
    /// Anzeige darüber stehen, wo sie war. Man tippt, nichts rührt sich, man
    /// tippt nochmal: zwei Einträge für ein Glas. Die App selbst kommt hier
    /// nicht zum Zug, sie läuft in diesem Moment gar nicht.
    private func abendHinweisNachziehen(context: ModelContext) async {
        let tagesbeginn = Calendar.current.startOfDay(for: Date())
        let heutige = (try? context.fetch(
            FetchDescriptor<Eintrag>(predicate: #Predicate { $0.zeitpunkt >= tagesbeginn })
        )) ?? []
        let getrunken = heutige.reduce(0.0) { $0 + $1.wirksameML }

        let ziele = (try? context.fetch(FetchDescriptor<Zielwert>())) ?? []
        let ziel = Zielplan(ziele).heute

        for aktivitaet in Activity<TrinkAktivitaet>.activities {
            var stand = aktivitaet.content.state
            stand.getrunkenML = getrunken
            stand.zielML = ziel

            // Ziel geschafft? Dann hat der Hinweis seinen Zweck erfüllt und
            // gehört weg – sonst stünde er den Abend über als Vorwurf da.
            if getrunken >= Double(ziel) {
                await aktivitaet.end(nil, dismissalPolicy: .immediate)
            } else {
                await aktivitaet.update(ActivityContent(state: stand, staleDate: nil))
            }
        }
    }
}
