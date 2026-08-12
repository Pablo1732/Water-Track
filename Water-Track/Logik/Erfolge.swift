import SwiftUI

/// Ein Abzeichen, das man freischalten kann.
struct Erfolg: Identifiable {
    let id: String
    let titel: String
    let beschreibung: String
    let symbol: String
    let farbe: Color

    /// Wie weit bin ich? 0.0 bis 1.0
    let fortschritt: Double
    /// Text wie "4 / 7"
    let stand: String

    var freigeschaltet: Bool { fortschritt >= 1.0 }
}

/// Berechnet alle Erfolge aus den vorhandenen Daten.
///
/// Es wird nichts gespeichert – die Abzeichen ergeben sich jedes Mal neu aus
/// den Einträgen. Das heißt auch: löschst du Einträge, gehen Erfolge wieder zu.
enum Erfolge {

    static func alle(eintraege: [Eintrag], plan: Zielplan) -> [Erfolg] {
        let summen = Statistik.summenProTag(eintraege)
        // Den Serienstand einmal holen statt über `laengsteStreak`: Jeder
        // Aufruf läuft die gesamte Historie Tag für Tag durch.
        let laengste = Statistik.streakStand(summen: summen, plan: plan).laengste
        let zielTage = Statistik.erreichteTageGesamt(summen: summen, plan: plan)
        let gesamtLiter = eintraege.reduce(0.0) { $0 + Double($1.mengeML) } / 1000
        let sorten = Set(eintraege.map(\.typ)).count

        // Ein Eintrag vor 8 Uhr morgens.
        let frueh = eintraege.contains { Calendar.current.component(.hour, from: $0.zeitpunkt) < 8 }

        // Ein Tag, an dem das Ziel um mindestens 50 % übertroffen wurde.
        let uebererfuellt = summen.contains { datum, ml in
            ml >= Double(plan.ziel(am: datum)) * 1.5
        }

        return [
            serie("serie-3",   tage: 3,   laengste: laengste, titel: "Guter Start"),
            serie("serie-7",   tage: 7,   laengste: laengste, titel: "Eine Woche"),
            serie("serie-30",  tage: 30,  laengste: laengste, titel: "Ein Monat"),
            serie("serie-100", tage: 100, laengste: laengste, titel: "Hundert"),

            zaehler("ziel-1",   wert: zielTage, grenze: 1,
                    titel: "Erstes Ziel", beschreibung: "Erreiche dein Tagesziel zum ersten Mal",
                    symbol: "checkmark.seal.fill", farbe: .green),
            zaehler("ziel-10",  wert: zielTage, grenze: 10,
                    titel: "Zehn Tage", beschreibung: "Erreiche dein Ziel an 10 Tagen",
                    symbol: "checkmark.seal.fill", farbe: .green),
            zaehler("ziel-50",  wert: zielTage, grenze: 50,
                    titel: "Fünfzig Tage", beschreibung: "Erreiche dein Ziel an 50 Tagen",
                    symbol: "rosette", farbe: .teal),

            zaehler("liter-10",  wert: Int(gesamtLiter), grenze: 10,
                    titel: "Zehn Liter", beschreibung: "Trink insgesamt 10 Liter",
                    symbol: "drop.fill", farbe: .blue),
            zaehler("liter-100", wert: Int(gesamtLiter), grenze: 100,
                    titel: "Hundert Liter", beschreibung: "Trink insgesamt 100 Liter",
                    symbol: "drop.circle.fill", farbe: .cyan),

            zaehler("sorten", wert: sorten, grenze: 5,
                    titel: "Probierfreudig", beschreibung: "Trag 5 verschiedene Getränke ein",
                    symbol: "sparkles", farbe: .purple),

            schalter("frueh", erfuellt: frueh,
                     titel: "Früher Vogel", beschreibung: "Trag etwas vor 8 Uhr ein",
                     symbol: "sunrise.fill", farbe: .orange),
            schalter("ueber", erfuellt: uebererfuellt,
                     titel: "Übererfüllt", beschreibung: "Schaff an einem Tag 150 % deines Ziels",
                     symbol: "flame.fill", farbe: .red)
        ]
    }

    // MARK: - Was davon ist neu?

    /// Die frisch freigeschalteten Erfolge – und pflegt dabei die Merkliste.
    ///
    /// Erfolge werden nirgends gespeichert, sie ergeben sich jedes Mal neu aus
    /// den Einträgen. "Neu" kann deshalb nur heißen: freigeschaltet, aber noch
    /// nicht gezeigt. Gemerkt wird also, was der Nutzer schon gesehen hat.
    static func neue(aus erfolge: [Erfolg]) -> [Erfolg] {
        let offen = Set(erfolge.filter(\.freigeschaltet).map(\.id))
        let speicher = UserDefaults.standard

        guard let gesehen = speicher.stringArray(forKey: Schluessel.erfolgeGesehen) else {
            // Der erste Start mit dieser Fassung. Was längst verdient ist,
            // gilt als gesehen – sonst würde jemand mit einem halben Jahr
            // Historie mit elf Abzeichen auf einmal begrüßt, als hätte er sie
            // gerade eben geschafft.
            speicher.set(Array(offen), forKey: Schluessel.erfolgeGesehen)
            return []
        }

        // Was nicht mehr freigeschaltet ist, fliegt aus der Merkliste.
        // Löscht jemand Einträge, geht ein Abzeichen wieder zu – verdient er
        // es erneut, soll es auch wieder gefeiert werden. Nebenbei hält das
        // die Liste klein und räumt Kennungen weg, die es nicht mehr gibt.
        let bereinigt = Set(gesehen).intersection(offen)
        if bereinigt.count != gesehen.count {
            speicher.set(Array(bereinigt), forKey: Schluessel.erfolgeGesehen)
        }

        // In der Reihenfolge der Liste, nicht der einer Menge: Bei mehreren
        // auf einmal soll oben stehen, was auch in der Übersicht oben steht.
        return erfolge.filter { $0.freigeschaltet && !bereinigt.contains($0.id) }
    }

    /// Hält fest, dass diese Erfolge gezeigt wurden.
    static func gesehenMerken(_ erfolge: [Erfolg]) {
        let speicher = UserDefaults.standard
        let bisher = Set(speicher.stringArray(forKey: Schluessel.erfolgeGesehen) ?? [])
        speicher.set(Array(bisher.union(erfolge.map(\.id))), forKey: Schluessel.erfolgeGesehen)
    }

    // MARK: - Bausteine

    private static func serie(_ id: String, tage: Int, laengste: Int, titel: String) -> Erfolg {
        Erfolg(
            id: id,
            titel: titel,
            beschreibung: "\(Statistik.tageText(tage)) am Stück das Ziel erreichen",
            symbol: "flame.fill",
            farbe: .orange,
            fortschritt: min(Double(laengste) / Double(tage), 1),
            stand: "\(min(laengste, tage)) / \(tage)"
        )
    }

    private static func zaehler(_ id: String, wert: Int, grenze: Int,
                                titel: String, beschreibung: String,
                                symbol: String, farbe: Color) -> Erfolg {
        Erfolg(
            id: id, titel: titel, beschreibung: beschreibung,
            symbol: symbol, farbe: farbe,
            fortschritt: min(Double(wert) / Double(grenze), 1),
            stand: "\(min(wert, grenze)) / \(grenze)"
        )
    }

    private static func schalter(_ id: String, erfuellt: Bool,
                                 titel: String, beschreibung: String,
                                 symbol: String, farbe: Color) -> Erfolg {
        Erfolg(
            id: id, titel: titel, beschreibung: beschreibung,
            symbol: symbol, farbe: farbe,
            fortschritt: erfuellt ? 1 : 0,
            stand: erfuellt ? "Geschafft" : "Offen"
        )
    }
}
