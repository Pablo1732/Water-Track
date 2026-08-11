import Foundation

/// Findet heraus, welche Mengen du am häufigsten einträgst.
///
/// Der Kniff ist das Zusammenfassen: Wer mal 350 ml und mal 360 ml einträgt,
/// meint dasselbe Glas. Zwei fast gleiche Vorschläge nebeneinander wären
/// nutzlos. Also gruppieren wir nah beieinander liegende Mengen und zeigen
/// pro Gruppe nur einen Knopf.
enum Mengenvorschlaege {

    /// Wie weit zwei Mengen auseinanderliegen dürfen, um als "dasselbe" zu gelten.
    /// 10 % bezogen auf die kleinere Menge: 350 und 360 werden zusammengefasst
    /// (Abstand 2,9 %), 200 und 250 nicht (25 %).
    static let toleranz = 0.10

    /// Ab so vielen Einträgen lohnt sich ein Vorschlag überhaupt.
    static let mindestEintraege = 5

    /// Wie viele Vorschläge maximal angezeigt werden.
    static let maximal = 3

    /// Die häufigsten Mengen für ein bestimmtes Getränk.
    ///
    /// Gibt eine leere Liste zurück, wenn es zu wenig Daten gibt – dann zeigt
    /// der Bildschirm einfach nur die festen Presets.
    static func haeufigste(eintraege: [Eintrag], typ: Getraenk) -> [Int] {
        let passende = eintraege.filter { $0.typ == typ }
        guard passende.count >= mindestEintraege else { return [] }

        // 1. Zählen: welche Menge kam wie oft vor?
        var anzahlProMenge: [Int: Int] = [:]
        for eintrag in passende {
            anzahlProMenge[eintrag.mengeML, default: 0] += 1
        }

        // 2. Aufsteigend sortieren, damit Nachbarn auch nebeneinander liegen.
        let sortiert = anzahlProMenge.keys.sorted()

        // 3. Gruppieren. Verglichen wird immer mit der *kleinsten* Menge der
        //    laufenden Gruppe – sonst würde sich eine Gruppe über 350, 380,
        //    410, 440 ... immer weiter fortschleppen.
        var gruppen: [[Int]] = []
        for menge in sortiert {
            if let laufende = gruppen.last, let kleinste = laufende.first,
               Double(menge - kleinste) <= toleranz * Double(kleinste) {
                gruppen[gruppen.count - 1].append(menge)
            } else {
                gruppen.append([menge])
            }
        }

        // 4. Jede Gruppe bekommt: Gesamtanzahl und einen Stellvertreter.
        //    Stellvertreter ist die häufigste Menge der Gruppe – eine Zahl,
        //    die du wirklich benutzt, kein krummer Durchschnitt.
        let ausgewertet = gruppen.map { gruppe -> (menge: Int, anzahl: Int) in
            let gesamt = gruppe.reduce(0) { $0 + (anzahlProMenge[$1] ?? 0) }
            let stellvertreter = gruppe.max {
                let a = anzahlProMenge[$0] ?? 0
                let b = anzahlProMenge[$1] ?? 0
                // Bei Gleichstand gewinnt die kleinere Menge.
                return a != b ? a < b : $0 > $1
            } ?? gruppe[0]
            return (menge: stellvertreter, anzahl: gesamt)
        }

        // 5. Die häufigsten zuerst, dann abschneiden.
        return ausgewertet
            .sorted { $0.anzahl > $1.anzahl }
            .prefix(maximal)
            .map(\.menge)
    }

}
