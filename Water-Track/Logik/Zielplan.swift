import Foundation

/// Beantwortet die Frage: "Welches Ziel galt an diesem Tag?"
///
/// Wird aus allen gespeicherten `Zielwert`en gebaut. Ist noch keiner da
/// (frische Installation), gilt überall der Standard.
struct Zielplan {

    static let standard = 2000

    /// Alle Änderungen, aufsteigend nach Datum sortiert.
    private let punkte: [(ab: Date, ziel: Int)]

    init(_ werte: [Zielwert]) {
        punkte = werte
            .map { (ab: Calendar.current.startOfDay(for: $0.abDatum), ziel: $0.zielML) }
            .sorted { $0.ab < $1.ab }
    }

    /// Das Ziel für einen bestimmten Tag.
    ///
    /// Für Tage *vor* der ersten Änderung nehmen wir das erste bekannte Ziel –
    /// sonst würden alte Einträge plötzlich am Standardwert gemessen.
    func ziel(am tag: Date) -> Int {
        let stichtag = Calendar.current.startOfDay(for: tag)
        var ergebnis = punkte.first?.ziel ?? Zielplan.standard
        for punkt in punkte where punkt.ab <= stichtag {
            ergebnis = punkt.ziel
        }
        return ergebnis
    }

    /// Das Ziel, das heute gilt.
    var heute: Int { ziel(am: Date()) }
}
