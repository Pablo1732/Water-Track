import Foundation

/// Rechnet aus, wie viel du zu einer bestimmten Uhrzeit schon getrunken
/// haben solltest, um gleichmäßig über den Tag auf dein Ziel zu kommen.
///
/// Bewusst simpel: gleichmäßig verteilt zwischen deiner Aufsteh- und
/// Schlafenszeit. Um 8 Uhr sind 0 ml fällig, um 20 Uhr das ganze Ziel,
/// um 14 Uhr die Hälfte. Das reicht völlig, um "du hinkst hinterher"
/// zuverlässig zu erkennen.
enum Trinkplan {

    /// Das Soll zu einem Zeitpunkt, angegeben in Minuten seit Mitternacht.
    static func sollMenge(minuten: Int, zielML: Int, vonStunde: Int, bisStunde: Int) -> Double {
        let start = vonStunde * 60
        let ende = bisStunde * 60
        guard ende > start else { return Double(zielML) }

        if minuten <= start { return 0 }
        if minuten >= ende { return Double(zielML) }

        let anteil = Double(minuten - start) / Double(ende - start)
        return Double(zielML) * anteil
    }

    /// Wie viele Minuten sind seit Mitternacht vergangen?
    static func minutenSeitMitternacht(_ datum: Date = Date()) -> Int {
        let teile = Calendar.current.dateComponents([.hour, .minute], from: datum)
        return (teile.hour ?? 0) * 60 + (teile.minute ?? 0)
    }

    /// Wie weit liegst du gerade hinter dem Soll? Negativ = du bist voraus.
    static func rueckstand(getrunkenML: Double, zielML: Int,
                           vonStunde: Int, bisStunde: Int,
                           zeitpunkt: Date = Date()) -> Double {
        let soll = sollMenge(
            minuten: minutenSeitMitternacht(zeitpunkt),
            zielML: zielML, vonStunde: vonStunde, bisStunde: bisStunde
        )
        return soll - getrunkenML
    }
}

/// Wie oft und wie streng erinnert werden soll.
enum Erinnerungsstaerke: String, CaseIterable, Identifiable {
    case selten, normal, haeufig

    var id: String { rawValue }

    var name: String {
        switch self {
        case .selten:  "Selten"
        case .normal:  "Normal"
        case .haeufig: "Häufig"
        }
    }

    var beschreibung: String {
        switch self {
        case .selten:  "Alle 3 Stunden prüfen, nur bei deutlichem Rückstand"
        case .normal:  "Alle 2 Stunden prüfen"
        case .haeufig: "Jede Stunde prüfen, schon bei kleinem Rückstand"
        }
    }

    /// Abstand zwischen zwei Kontrollpunkten.
    var abstandMinuten: Int {
        switch self {
        case .selten:  180
        case .normal:  120
        case .haeufig: 60
        }
    }

    /// Ab welchem Rückstand gemeldet wird – als Anteil des Tagesziels.
    var schwelleAnteil: Double {
        switch self {
        case .selten:  0.30
        case .normal:  0.20
        case .haeufig: 0.12
        }
    }
}
