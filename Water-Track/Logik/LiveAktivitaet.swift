import ActivityKit
import Foundation

/// Startet, aktualisiert und beendet die Live Activity auf dem Sperrbildschirm.
///
/// **Wichtige Einschränkung von iOS:** Eine Live Activity kann nur gestartet
/// werden, während die App im Vordergrund läuft – oder per Push von einem
/// eigenen Server. Genau deshalb kommt um 20:30 zuerst eine Mitteilung:
/// tippst du sie an, öffnet sich die App und die Live Activity startet.
@MainActor
enum LiveAktivitaet {

    /// Ab diesem Anteil des Ziels, der noch fehlt, gilt es als "weit zurück".
    static let weitZurueckAnteil = 0.30

    static var unterstuetzt: Bool {
        ActivityAuthorizationInfo().areActivitiesEnabled
    }

    private static var laufende: Activity<TrinkAktivitaet>? {
        Activity<TrinkAktivitaet>.activities.first
    }

    /// Prüft die Lage und startet, aktualisiert oder beendet entsprechend.
    static func pruefen(
        aktiv: Bool,
        getrunkenML: Double,
        zielML: Int,
        startWeitZurueck: Int,
        startFastGeschafft: Int,
        schnellmengen: [Int] = []
    ) async {
        guard aktiv, unterstuetzt, zielML > 0 else {
            await beenden()
            return
        }

        let jetzt = Trinkplan.minutenSeitMitternacht()
        let fehlend = Double(zielML) - getrunkenML

        // Ziel erreicht? Dann hat der Hinweis seinen Zweck erfüllt.
        guard fehlend > 0 else {
            await beenden()
            return
        }

        let vielOffen = fehlend > Double(zielML) * weitZurueckAnteil

        let anlass: Anlass?
        if vielOffen {
            anlass = jetzt >= startWeitZurueck ? .weitZurueck : nil
        } else {
            anlass = jetzt >= startFastGeschafft ? .fastGeschafft : nil
        }

        guard let anlass else {
            await beenden()
            return
        }

        let stand = TrinkAktivitaet.ContentState(
            getrunkenML: getrunkenML,
            zielML: zielML,
            anlass: anlass,
            // Leer heißt: keine Daten übergeben – dann bleiben die
            // Standardmengen aus dem Zustand stehen.
            schnellmengen: schnellmengen.isEmpty ? [250, 500] : schnellmengen
        )
        let inhalt = ActivityContent(state: stand, staleDate: naechsteMitternacht)

        if let laufende {
            await laufende.update(inhalt)
        } else {
            _ = try? Activity.request(
                attributes: TrinkAktivitaet(startZeit: .now),
                content: inhalt,
                pushType: nil
            )
        }
    }

    static func beenden() async {
        for aktivitaet in Activity<TrinkAktivitaet>.activities {
            await aktivitaet.end(nil, dismissalPolicy: .immediate)
        }
    }

    private static var naechsteMitternacht: Date {
        Calendar.current.startOfDay(for: Date().addingTimeInterval(24 * 60 * 60))
    }
}
