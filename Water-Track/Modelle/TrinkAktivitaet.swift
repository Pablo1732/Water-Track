import ActivityKit
import Foundation

/// Warum die Live Activity gerade angezeigt wird.
enum Anlass: String, Codable, Hashable {
    /// Später Abend und noch ein ordentliches Stück offen.
    case weitZurueck
    /// Kurz vor Feierabend, es fehlt nur noch wenig.
    case fastGeschafft

    var titel: String {
        switch self {
        case .weitZurueck:   "Da fehlt noch was"
        case .fastGeschafft: "Fast geschafft!"
        }
    }
}

/// Die Beschreibung der Live Activity auf dem Sperrbildschirm.
///
/// `ActivityAttributes` besteht aus zwei Teilen: Dinge, die sich nie ändern
/// (hier: wann sie gestartet wurde) und dem `ContentState`, der aktualisiert
/// werden kann, ohne die Activity neu zu starten.
///
/// Dieser Typ wird von App **und** Widget benutzt – beide müssen exakt
/// dieselbe Definition sehen, sonst finden sie sich nicht.
struct TrinkAktivitaet: ActivityAttributes {

    public struct ContentState: Codable, Hashable {
        var getrunkenML: Double
        var zielML: Int
        var anlass: Anlass

        /// Die Mengen für die Knöpfe. Reisen im Zustand mit, weil die Anzeige
        /// auf dem Sperrbildschirm keine Datenbank befragen kann – sie zeichnet
        /// nur, was ihr die App mitgibt.
        var schnellmengen: [Int] = [250, 500]

        /// Erste Wahl für den Hauptknopf, zweite für den daneben.
        func schnellmenge(_ platz: Int) -> Int {
            guard schnellmengen.indices.contains(platz) else {
                return platz == 0 ? 250 : 500
            }
            return schnellmengen[platz]
        }

        var fehlendML: Int { max(zielML - Int(getrunkenML), 0) }

        var fortschritt: Double {
            guard zielML > 0 else { return 0 }
            return min(getrunkenML / Double(zielML), 1.0)
        }
    }

    var startZeit: Date
}
