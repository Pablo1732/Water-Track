import Foundation
import SwiftData

/// Ein einzelner getrunkener Schluck: wann, wie viel, was.
///
/// `@Model` ist SwiftData – Apples eingebaute Datenbank. Alles was hier drin
/// steht, wird automatisch auf dem Handy gespeichert und beim Start geladen.
/// Wir müssen selbst nichts speichern.
@Model
final class Eintrag {

    var zeitpunkt: Date = Date()

    /// Die tatsächlich getrunkene Menge in Millilitern.
    var mengeML: Int = 0

    /// Das Getränk – als Text gespeichert, weil Datenbanken mit Text
    /// zuverlässiger umgehen als mit unseren eigenen Typen.
    var typRaw: String = Getraenk.wasser.rawValue

    init(zeitpunkt: Date = .now, mengeML: Int, typ: Getraenk) {
        self.zeitpunkt = zeitpunkt
        self.mengeML = mengeML
        self.typRaw = typ.rawValue
    }

    /// Bequemer Zugriff: liest/schreibt `typRaw`, gibt aber ein `Getraenk` zurück.
    var typ: Getraenk {
        get { Getraenk(rawValue: typRaw) ?? .wasser }
        set { typRaw = newValue.rawValue }
    }

    /// Was davon wirklich für das Tagesziel zählt (Menge × Hydration).
    var wirksameML: Double {
        Double(mengeML) * typ.hydration
    }
}
