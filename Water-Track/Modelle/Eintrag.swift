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

    /// Die Kennung, an der iPhone und Uhr denselben Eintrag wiedererkennen.
    ///
    /// **Warum eigens dafür ein Feld?** Vorher galten zwei Einträge als
    /// derselbe, wenn Sekunde, Menge und Sorte übereinstimmten. Das tun aber
    /// auch zwei echte: zweimal schnell auf 250 ml getippt, oder zwei Gläser
    /// für gestern nachgetragen – beide landen auf derselben Sekunde. Der
    /// zweite wurde dann als vermeintliches Doppel weggeräumt.
    ///
    /// Sie wird einmal beim Anlegen vergeben und danach nie wieder geändert.
    /// Beide Geräte reichen sie unverändert weiter – so meint "diese Kennung
    /// ist gelöscht" auf beiden Seiten zweifelsfrei denselben Eintrag.
    ///
    /// Leer ist sie nur bei Einträgen, die vor ihrer Einführung entstanden
    /// sind; die bekommen beim nächsten Start eine, siehe `Uhrensync`.
    var kennung: String = ""

    init(zeitpunkt: Date = .now, mengeML: Int, typ: Getraenk, kennung: String = UUID().uuidString) {
        self.zeitpunkt = zeitpunkt
        self.mengeML = mengeML
        self.typRaw = typ.rawValue
        self.kennung = kennung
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
