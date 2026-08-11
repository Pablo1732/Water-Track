import Foundation

/// Schlägt ein Tagesziel vor.
///
/// Grundlage ist die gängige Faustregel von rund 33 ml pro Kilogramm
/// Körpergewicht, plus Zuschläge für Sport und Hitze. Das ist eine Schätzung,
/// keine medizinische Empfehlung – deshalb lässt sich der Wert hinterher
/// jederzeit von Hand ändern.
enum Zielrechner {

    enum Aktivitaet: String, CaseIterable, Identifiable {
        case wenig, mittel, viel

        var id: String { rawValue }

        var name: String {
            switch self {
            case .wenig:  "Wenig"
            case .mittel: "Mittel"
            case .viel:   "Viel"
            }
        }

        var beschreibung: String {
            switch self {
            case .wenig:  "Überwiegend sitzend"
            case .mittel: "Ein paar Mal die Woche Sport"
            case .viel:   "Täglich Sport oder körperliche Arbeit"
            }
        }

        var zuschlagML: Double {
            switch self {
            case .wenig:  0
            case .mittel: 350
            case .viel:   700
            }
        }
    }

    enum Klima: String, CaseIterable, Identifiable {
        case normal, warm, sehrWarm

        var id: String { rawValue }

        var name: String {
            switch self {
            case .normal:   "Normal"
            case .warm:     "Warm"
            case .sehrWarm: "Sehr warm"
            }
        }

        var zuschlagML: Double {
            switch self {
            case .normal:   0
            case .warm:     250
            case .sehrWarm: 500
            }
        }
    }

    /// Das Ergebnis wird auf volle 100 ml gerundet und bleibt in einem
    /// vernünftigen Rahmen – auch wenn jemand 200 kg einträgt.
    static func empfehlung(gewichtKg: Double, aktivitaet: Aktivitaet, klima: Klima) -> Int {
        let roh = gewichtKg * 33 + aktivitaet.zuschlagML + klima.zuschlagML
        let gerundet = (roh / 100).rounded() * 100
        return min(max(Int(gerundet), 1000), 5000)
    }
}
