import Foundation

/// Schlägt ein Tagesziel für **Getränke** vor.
///
/// # Woher die Zahlen kommen
///
/// Der wichtigste Punkt zuerst, weil genau hier der Fehler steckte: Die
/// bekannte Faustregel „30–35 ml pro Kilogramm" meint die
/// **Gesamtwasserzufuhr** – Getränke *plus* das Wasser in fester Nahrung
/// *plus* das, was beim Verstoffwechseln entsteht. Wer sie als Trinkziel
/// ansetzt, verlangt aus Getränken allein das, was der Körper insgesamt
/// braucht. Genau das tat diese App bis Fassung 1.2.1.
///
/// Die Referenzwerte der DGE (D-A-CH) für Erwachsene:
///
/// | Alter   | gesamt   | davon Getränke | feste Nahrung |
/// |---------|----------|----------------|---------------|
/// | 19–25   | 2.700 ml | 1.470 ml       | 890 ml        |
/// | 25–51   | 2.600 ml | 1.410 ml       | 860 ml        |
/// | 51–65   | 2.250 ml | 1.230 ml       | 740 ml        |
///
/// Getränke machen darin nur gut **die Hälfte** aus. Aufs Körpergewicht
/// bezogen sind das rund **20 ml/kg aus Getränken**, nicht 33.
///
/// Die EFSA nennt als angemessene Gesamtzufuhr 2,0 l (Frauen) und 2,5 l
/// (Männer) – ausdrücklich für mäßige Temperatur und mäßige Bewegung – bei
/// einem Getränkeanteil von etwa 80 %, also 1,6 bis 2,0 l aus Getränken.
///
/// Das amerikanische Institute of Medicine liegt mit 2,7 l und 3,7 l deutlich
/// höher. Diese Werte sind aber **der Median der beobachteten Zufuhr** einer
/// Bevölkerung und kein Bedarf – sie werden regelmäßig falsch als Sollwert
/// zitiert. Deshalb sind sie hier nicht die Grundlage.
///
/// Gewählt ist ein Wert zwischen DGE und EFSA: **22 ml je Kilogramm** aus
/// Getränken. Für 70 kg sind das 1.540 ml – etwas über der DGE-Angabe von
/// 1.410 ml, etwas unter den 1.600 ml aus der EFSA-Zahl für Frauen.
///
/// # Warum nach oben begrenzt wird
///
/// Mehr ist nicht besser. Die Nieren eines gesunden Erwachsenen scheiden etwa
/// 0,8 bis 1,0 Liter pro Stunde aus; wer dauerhaft darüber trinkt, verdünnt
/// das Natrium im Blut (Hyponatriämie). Beschrieben ist das vor allem bei
/// Ausdauersportlern, die über Stunden große Mengen reines Wasser trinken.
/// Eine App, die zum Trinken anhält, darf deshalb kein Ziel vorschlagen, das
/// zum Nachschütten ohne Durst zwingt.
enum Zielrechner {

    /// Milliliter aus Getränken je Kilogramm Körpergewicht.
    static let mlProKg = 22.0

    /// So viel schlägt der Rechner mindestens und höchstens vor.
    ///
    /// Unten die Größenordnung der DGE für ältere Erwachsene, oben bewusst
    /// deutlich unter dem, was die Nieren stündlich schaffen.
    static let vorschlagsBereich = 1200...3500

    /// Ab hier weist die App darauf hin, dass mehr nicht besser ist.
    ///
    /// Kein Verbot – wer viel schwitzt, braucht wirklich mehr. Aber ein Ziel
    /// jenseits davon sollte eine bewusste Entscheidung sein und nicht aus
    /// einem verrutschten Regler stammen.
    static let hinweisAb = 4000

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

        /// Aufschlag in Millilitern.
        ///
        /// Beim Sport gehen je nach Belastung und Wetter 0,3 bis 2,4 Liter
        /// pro Stunde über den Schweiß verloren (ACSM). Über die Woche
        /// gemittelt bleiben die Aufschläge hier bewusst zurückhaltend.
        var zuschlagML: Double {
            switch self {
            case .wenig:  0
            case .mittel: 300
            case .viel:   650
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

        /// Steht unter der Auswahl, damit klar ist, was gemeint ist – „warm"
        /// schätzt sonst jeder je nach Jahreszeit anders ein.
        var beschreibung: String {
            switch self {
            case .normal:   "Bis etwa 22 °C, normale Raumluft"
            case .warm:     "Sommerlich warm oder trockene Heizungsluft"
            case .sehrWarm: "Über 30 °C, Hitze über den ganzen Tag"
            }
        }

        /// Die Referenzwerte gelten ausdrücklich für mäßige Temperaturen; DGE
        /// und EFSA nennen Hitze als Grund für mehr, ohne eine Zahl zu setzen.
        /// Die Aufschläge sind deshalb Schätzungen im Rahmen dessen, was an
        /// zusätzlichem Schweißverlust beschrieben ist.
        var zuschlagML: Double {
            switch self {
            case .normal:   0
            case .warm:     250
            case .sehrWarm: 500
            }
        }
    }

    /// Das Ergebnis wird auf volle 100 ml gerundet und bleibt im
    /// `vorschlagsBereich`.
    static func empfehlung(gewichtKg: Double, aktivitaet: Aktivitaet, klima: Klima) -> Int {
        let roh = gewichtKg * mlProKg + aktivitaet.zuschlagML + klima.zuschlagML
        let gerundet = (roh / 100).rounded() * 100
        return min(
            max(Int(gerundet), vorschlagsBereich.lowerBound),
            vorschlagsBereich.upperBound
        )
    }
}

/// Womit das Tagesziel zuletzt berechnet wurde.
///
/// Gewicht ändert sich über die Jahre, und wer anfängt zu laufen, schwitzt
/// mehr. Beim Neuberechnen sollen deshalb die alten Angaben dastehen und nicht
/// wieder 70 kg – man ändert dann nur das eine, was sich geändert hat.
enum Zielangaben {

    static var gewichtKg: Double {
        let wert = UserDefaults.standard.double(forKey: Schluessel.zielGewicht)
        return wert > 0 ? wert : 70
    }

    static var aktivitaet: Zielrechner.Aktivitaet {
        Zielrechner.Aktivitaet(
            rawValue: UserDefaults.standard.string(forKey: Schluessel.zielAktivitaet) ?? ""
        ) ?? .wenig
    }

    static var klima: Zielrechner.Klima {
        Zielrechner.Klima(
            rawValue: UserDefaults.standard.string(forKey: Schluessel.zielKlima) ?? ""
        ) ?? .normal
    }

    static func merken(gewichtKg: Double,
                       aktivitaet: Zielrechner.Aktivitaet,
                       klima: Zielrechner.Klima) {
        let speicher = UserDefaults.standard
        speicher.set(gewichtKg, forKey: Schluessel.zielGewicht)
        speicher.set(aktivitaet.rawValue, forKey: Schluessel.zielAktivitaet)
        speicher.set(klima.rawValue, forKey: Schluessel.zielKlima)
    }
}
