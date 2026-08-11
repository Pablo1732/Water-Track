import SwiftUI

/// Die Getränke-Arten, die man eintragen kann.
///
/// Ein "enum" ist eine feste Auswahlliste. `Getraenk.kaffee` ist immer genau
/// eines dieser neun Dinge – man kann sich nicht vertippen.
enum Getraenk: String, CaseIterable, Identifiable, Codable {
    case wasser, kaffee, tee, saft, limo, milch, sport, bier, wein

    var id: String { rawValue }

    var name: String {
        switch self {
        case .wasser: "Wasser"
        case .kaffee: "Kaffee"
        case .tee:    "Tee"
        case .saft:   "Saft"
        case .limo:   "Limo"
        case .milch:  "Milch"
        case .sport:  "Sport"
        case .bier:   "Bier"
        case .wein:   "Wein"
        }
    }

    /// Name eines Apple-Symbols (SF Symbol). Die gibt es fertig im System.
    var symbol: String {
        switch self {
        case .wasser: "drop.fill"
        case .kaffee: "cup.and.saucer.fill"
        case .tee:    "cup.and.heat.waves.fill"
        case .saft:   "takeoutbag.and.cup.and.straw.fill"
        case .limo:   "bubbles.and.sparkles.fill"
        case .milch:  "waterbottle.fill"
        case .sport:  "bolt.fill"
        case .bier:   "mug.fill"
        case .wein:   "wineglass.fill"
        }
    }

    var farbe: Color {
        switch self {
        case .wasser: .blue
        case .kaffee: .brown
        case .tee:    .green
        case .saft:   .orange
        case .limo:   .purple
        case .milch:  .indigo
        case .sport:  .mint
        case .bier:   .yellow
        case .wein:   .pink
        }
    }

    /// Wie gut das Getränk den Körper mit Flüssigkeit versorgt.
    /// 1.0 = zählt voll. 0.6 = von 100 ml zählen nur 60 ml.
    /// Alkohol entzieht dem Körper Wasser, deshalb die niedrigen Werte.
    var hydration: Double {
        switch self {
        case .wasser: 1.00
        case .kaffee: 0.90
        case .tee:    0.95
        case .saft:   0.85
        case .limo:   0.80
        case .milch:  0.90
        case .sport:  0.95
        case .bier:   0.60
        case .wein:   0.20
        }
    }

    /// Die Mengen, die als schnelle Knöpfe angeboten werden (in ml).
    var standardMengen: [Int] {
        switch self {
        case .wasser: [200, 330, 500, 750]
        case .kaffee: [125, 200, 250]
        case .tee:    [200, 250, 400]
        case .saft:   [200, 250, 330]
        case .limo:   [250, 330, 500]
        case .milch:  [200, 250, 500]
        case .sport:  [330, 500, 750]
        case .bier:   [300, 330, 500]
        case .wein:   [100, 200, 250]
        }
    }
}
