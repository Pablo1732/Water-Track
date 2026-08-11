import Foundation
import SwiftData

/// Ein Tagesziel, das ab einem bestimmten Datum gilt.
///
/// Warum nicht einfach eine Zahl? Weil ein geändertes Ziel sonst rückwirkend
/// alle alten Tage neu bewerten würde – und eine Serie kaputt machen könnte,
/// die du dir ehrlich verdient hast. Stattdessen merken wir uns jede Änderung
/// mit Datum. Jeder Tag wird an dem Ziel gemessen, das damals galt.
@Model
final class Zielwert {

    /// Ab wann dieses Ziel gilt (immer Mitternacht).
    var abDatum: Date = Date()

    var zielML: Int = 2000

    init(abDatum: Date, zielML: Int) {
        self.abDatum = Calendar.current.startOfDay(for: abDatum)
        self.zielML = zielML
    }
}
