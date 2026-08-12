import Foundation

/// Ein Tag mit seiner Gesamtmenge und dem Ziel, das an diesem Tag galt.
struct TagesSumme: Identifiable {
    var id: Date { datum }
    let datum: Date   // immer Mitternacht dieses Tages
    let ml: Double    // wirksame Milliliter
    let ziel: Int     // das damals gültige Tagesziel

    var erreicht: Bool { ml >= Double(ziel) }
}

/// Alle Rechnungen rund um Streaks und Statistik.
///
/// Das ist bewusst von den Ansichten getrennt: hier steht nur Mathe,
/// nichts über Aussehen. So kann man es überall wiederverwenden.
enum Statistik {

    private static var kalender: Calendar { Calendar.current }

    /// "1 Tag" statt "1 Tage" – kleine Sache, macht aber viel aus.
    static func tageText(_ anzahl: Int) -> String {
        anzahl == 1 ? "1 Tag" : "\(anzahl) Tage"
    }

    /// Über wie viele Tage zurück das übliche Getränk bestimmt wird.
    static let getraenkeFenster = 3

    /// Das Getränk, das du in den letzten Tagen am häufigsten eingetragen hast.
    ///
    /// Absichtlich nur ein kurzes Fenster: Wer diese Woche auf Tee umgestellt
    /// hat, will nicht, dass ihn der Kaffee vom letzten Monat überstimmt. Gibt
    /// es in dem Zeitraum nichts, bleibt es bei Wasser – das ist für eine
    /// Trink-App die vernünftigste Annahme.
    ///
    /// Steht hier und nicht bei den Mengenvorschlägen, weil auch das Widget
    /// die Antwort braucht: Sein Knopf trägt den Namen dieses Getränks.
    static func haeufigstesGetraenk(_ eintraege: [Eintrag],
                                    tage: Int = getraenkeFenster) -> Getraenk {
        let grenze = kalender.date(byAdding: .day, value: -tage, to: Date()) ?? .distantPast

        var anzahl: [Getraenk: Int] = [:]
        for eintrag in eintraege where eintrag.zeitpunkt >= grenze {
            anzahl[eintrag.typ, default: 0] += 1
        }

        // Bei Gleichstand muss die Antwort trotzdem eindeutig sein: Ein
        // Wörterbuch hat keine feste Reihenfolge, sonst wechselte die
        // Vorauswahl bei jedem Neuzeichnen zwischen zwei gleich häufigen
        // Sorten. Wasser gewinnt zuerst, danach entscheidet der Name –
        // beliebig, aber immer gleich.
        let sieger = anzahl.max { links, rechts in
            if links.value != rechts.value { return links.value < rechts.value }
            if links.key != rechts.key, rechts.key == .wasser { return true }
            if links.key != rechts.key, links.key == .wasser { return false }
            return links.key.rawValue > rechts.key.rawValue
        }
        return sieger?.key ?? .wasser
    }

    /// Die Mengen, die du zuletzt am häufigsten eingetragen hast.
    ///
    /// Absichtlich schlichter als die Vorschläge auf dem Heute-Bildschirm:
    /// Dort werden ähnliche Mengen wie 350 und 360 zusammengefasst, hier
    /// zählt die nackte Häufigkeit. Das genügt für einen Knopf und läuft
    /// auch im Widget, wo Zeit und Speicher knapp sind.
    ///
    /// Bei Gleichstand entscheidet die kleinere Menge – irgendeine feste
    /// Regel braucht es, sonst wechselt der Knopf bei jedem Neuzeichnen.
    static func haeufigsteMengen(_ eintraege: [Eintrag],
                                 anzahl: Int,
                                 tage: Int = getraenkeFenster) -> [Int] {
        let grenze = kalender.date(byAdding: .day, value: -tage, to: Date()) ?? .distantPast

        var wieOft: [Int: Int] = [:]
        for eintrag in eintraege where eintrag.zeitpunkt >= grenze {
            wieOft[eintrag.mengeML, default: 0] += 1
        }

        return wieOft
            .sorted { $0.value != $1.value ? $0.value > $1.value : $0.key < $1.key }
            .prefix(anzahl)
            .map(\.key)
    }

    /// Für Sätze wie "in 12 Tagen" – im Deutschen braucht der Dativ ein n.
    static func tageTextDativ(_ anzahl: Int) -> String {
        anzahl == 1 ? "1 Tag" : "\(anzahl) Tagen"
    }

    /// Fasst alle Einträge zu Tagessummen zusammen.
    /// Ergebnis z. B.: [10.08. → 1850.0, 09.08. → 2100.0]
    static func summenProTag(_ eintraege: [Eintrag]) -> [Date: Double] {
        var ergebnis: [Date: Double] = [:]
        for eintrag in eintraege {
            let tag = kalender.startOfDay(for: eintrag.zeitpunkt)
            ergebnis[tag, default: 0] += eintrag.wirksameML
        }
        return ergebnis
    }

    /// Wurde an diesem Tag das damals gültige Ziel erreicht?
    private static func erreicht(_ tag: Date, summen: [Date: Double], plan: Zielplan) -> Bool {
        (summen[tag] ?? 0) >= Double(plan.ziel(am: tag))
    }

    /// Alles rund um die Serie, in einem Rutsch berechnet.
    static func streakStand(summen: [Date: Double], plan: Zielplan) -> StreakStand {
        guard let ersterTag = summen.keys.min() else { return .leer }
        let heute = kalender.startOfDay(for: Date())

        var streak = 0
        var beste = 0
        var schutz = 0
        var perfektSeitBonus = 0
        var gerettet: Set<Date> = []
        var genutztGesamt = 0
        // Zählt nur die Rettungen innerhalb der *laufenden* Serie und wird
        // deshalb bei jedem echten Abriss zurückgesetzt.
        var gerettetInSerie = 0

        // Alle abgeschlossenen Tage der Reihe nach durchgehen.
        var tag = ersterTag
        while tag < heute {
            if erreicht(tag, summen: summen, plan: plan) {
                streak += 1
                perfektSeitBonus += 1
                if perfektSeitBonus >= StreakStand.tageProSchutz {
                    perfektSeitBonus = 0
                    if schutz < StreakStand.maximalerSchutz { schutz += 1 }
                }
            } else if schutz > 0 {
                // Verpasst – aber ein Schutz fängt den Tag ab. Die Serie
                // reißt nicht, wächst an diesem Tag aber auch nicht.
                schutz -= 1
                perfektSeitBonus = 0
                gerettet.insert(tag)
                genutztGesamt += 1
                gerettetInSerie += 1
            } else {
                streak = 0
                perfektSeitBonus = 0
                gerettetInSerie = 0
            }
            beste = max(beste, streak)
            guard let naechster = kalender.date(byAdding: .day, value: 1, to: tag) else { break }
            tag = naechster
        }

        // Heute zählt nur mit, wenn das Ziel schon erreicht ist – der Tag
        // läuft ja noch. Verpasst wird er erst um Mitternacht.
        if erreicht(heute, summen: summen, plan: plan) {
            streak += 1
            beste = max(beste, streak)
        }

        return StreakStand(
            aktuell: streak,
            laengste: beste,
            schutzVorrat: schutz,
            geretteteTage: gerettet,
            tageBisNaechsterSchutz: StreakStand.tageProSchutz - perfektSeitBonus,
            schutzGenutztGesamt: genutztGesamt,
            geretteteInSerie: streak > 0 ? gerettetInSerie : 0,
            letzterGeretteterTag: gerettet.max()
        )
    }

    /// Wie viele Tage am Stück wurde das Ziel erreicht (bis heute)?
    static func aktuelleStreak(summen: [Date: Double], plan: Zielplan) -> Int {
        streakStand(summen: summen, plan: plan).aktuell
    }

    /// Die längste Serie, die es jemals gab.
    static func laengsteStreak(summen: [Date: Double], plan: Zielplan) -> Int {
        streakStand(summen: summen, plan: plan).laengste
    }

    #if os(watchOS)
    /// Die Serie, so weit die Uhr sie verantworten kann.
    ///
    /// Sie hält nur wenige Tage vor und kann die Serie deshalb nicht selbst
    /// rechnen – die Zahl käme immer zu klein heraus. Grundlage ist der Stand,
    /// den das iPhone gemeldet hat; die Tage danach zählt die Uhr aus ihren
    /// eigenen Einträgen dazu.
    ///
    /// `sicher` ist falsch, sobald seitdem ein Tag ohne erreichtes Ziel liegt:
    /// Ob dort ein Schutz eingesprungen ist, weiß nur das iPhone. Dann steht
    /// die Zahl unter Vorbehalt, statt eine Genauigkeit vorzutäuschen.
    ///
    /// `nil`, solange sich das iPhone noch nie gemeldet hat.
    static func serieLautPhone(summen: [Date: Double],
                               plan: Zielplan) -> (tage: Int, schutzGenutzt: Int, sicher: Bool)? {
        guard let gemeldet = Datenspeicher.uhrSerie else { return nil }

        var tage = gemeldet.tage
        var sicher = true
        let heute = kalender.startOfDay(for: Date())
        var tag = kalender.startOfDay(for: gemeldet.abgeschlossenBis)

        // Die abgeschlossenen Tage, über die das iPhone noch nichts wusste.
        while tag < heute {
            guard erreicht(tag, summen: summen, plan: plan) else {
                sicher = false
                break
            }
            tage += 1
            guard let naechster = kalender.date(byAdding: .day, value: 1, to: tag) else { break }
            tag = naechster
        }

        // Und heute, genau wie am Telefon: Der Tag zählt mit, sobald das Ziel
        // steht. Nur wenn davor schon eine Lücke klafft, bleibt er weg – auf
        // eine unsichere Zahl noch etwas draufzurechnen macht sie nicht besser.
        if sicher, erreicht(heute, summen: summen, plan: plan) {
            tage += 1
        }

        return (tage, gemeldet.schutzGenutzt, sicher)
    }
    #endif

    /// Wie oft wurde das Ziel insgesamt erreicht?
    static func erreichteTageGesamt(summen: [Date: Double], plan: Zielplan) -> Int {
        summen.keys.filter { erreicht($0, summen: summen, plan: plan) }.count
    }

    /// Die letzten `anzahl` Tage inklusive heute – lückenlos.
    /// Tage ohne Eintrag kommen mit 0 vor, sonst hätte das Diagramm Löcher.
    static func letzteTage(_ anzahl: Int, summen: [Date: Double], plan: Zielplan) -> [TagesSumme] {
        let heute = kalender.startOfDay(for: Date())
        return (0..<anzahl).reversed().compactMap { versatz in
            guard let tag = kalender.date(byAdding: .day, value: -versatz, to: heute) else { return nil }
            return TagesSumme(datum: tag, ml: summen[tag] ?? 0, ziel: plan.ziel(am: tag))
        }
    }

    /// Wie viel wurde je Getränkeart getrunken (echte ml, nicht wirksame)?
    /// Nur Getränke, die auch vorkommen – absteigend sortiert.
    static func nachGetraenk(_ eintraege: [Eintrag]) -> [(getraenk: Getraenk, ml: Int)] {
        var summen: [Getraenk: Int] = [:]
        for eintrag in eintraege {
            summen[eintrag.typ, default: 0] += eintrag.mengeML
        }
        return summen
            .map { (getraenk: $0.key, ml: $0.value) }
            .sorted { $0.ml > $1.ml }
    }
}
