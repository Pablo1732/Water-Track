import Foundation

/// Die Namen der "Schubladen", in denen Einstellungen gespeichert werden.
/// Als Konstanten, damit man sich beim Tippen nicht vertun kann.
enum Schluessel {
    static let einheit           = "einheit"
    static let letzterTyp        = "letzterTyp"
    static let presets           = "presets"
    static let vorschlaegeAn     = "vorschlaegeAn"
    static let erinnerungenAn    = "erinnerungenAn"
    static let erinnerungVon     = "erinnerungVon"
    static let erinnerungBis     = "erinnerungBis"
    static let erinnerungStaerke = "erinnerungStaerke"
    static let healthAn          = "healthAn"
    static let setupErledigt     = "setupErledigt"
    static let liveAktivitaetAn  = "liveAktivitaetAn"
    static let liveStartWeit     = "liveStartWeit"
    static let liveStartFast     = "liveStartFast"
    static let schutzQuittiert   = "schutzQuittiert"

    /// Die zuletzt gesehene Serienlänge. Fällt sie auf null, ist die Serie
    /// gerissen – nur so lässt sich das überhaupt bemerken.
    static let letzteSerie       = "letzteSerie"

    /// Welche Erfolge dem Nutzer schon gezeigt wurden. Ohne das wäre jeder
    /// freigeschaltete Erfolg bei jedem Öffnen wieder "neu".
    static let erfolgeGesehen    = "erfolgeGesehen"

    // Die Angaben, aus denen das Ziel berechnet wurde. Gemerkt, damit ein
    // späteres Neuberechnen dort anfängt, wo man zuletzt stand – siehe
    // Zielangaben.
    static let zielGewicht       = "zielGewicht"
    static let zielAktivitaet    = "zielAktivitaet"
    static let zielKlima         = "zielKlima"

    // Die Mengenwahl mit der Digital Crown auf der Uhr merkt sich, was
    // zuletzt eingestellt war – und wann. Siehe Kronenwahl.
    static let kroneMenge        = "kroneMenge"
    static let kroneZeit         = "kroneZeit"

    /// Wann das Getränk zuletzt von Hand gewählt wurde. Siehe
    /// Kronenwahl.getraenkGedaechtnis.
    static let typZeit           = "typZeit"

    /// Alles, was die App sich merkt – für den Werksreset.
    ///
    /// Muss mitwachsen, wenn oben etwas dazukommt. Sonst überlebt eine
    /// Einstellung das Löschen und die App startet mit halb gesetzten Werten.
    static let alle = [
        einheit, letzterTyp, presets, vorschlaegeAn,
        erinnerungenAn, erinnerungVon, erinnerungBis, erinnerungStaerke,
        healthAn, setupErledigt,
        liveAktivitaetAn, liveStartWeit, liveStartFast,
        schutzQuittiert, letzteSerie, erfolgeGesehen,
        zielGewicht, zielAktivitaet, zielKlima,
        kroneMenge, kroneZeit, typZeit
    ]

    /// Setzt die App auf den Zustand direkt nach der Installation.
    ///
    /// Entfernt statt auf Standardwerte zu setzen: Ein entfernter Schlüssel
    /// liefert überall wieder den Vorgabewert, der in der jeweiligen Ansicht
    /// steht – so bleibt es an einer Stelle definiert.
    static func zuruecksetzen() {
        for schluessel in alle {
            UserDefaults.standard.removeObject(forKey: schluessel)
        }
    }
}

/// Regeln für das Mengen-Rad auf der Uhr.
///
/// Eigener Ort statt verstreuter Zahlen im Bildschirm: die Schrittweite
/// taucht an drei Stellen auf (Start­wert runden, Rad, Anzeige), und die
/// müssen zwingend zusammenpassen.
enum Kronenwahl {

    /// So fein lässt sich drehen. Alle Werte sind Vielfache davon.
    ///
    /// Zehn und nicht feiner, damit die geläufigen Mengen wirklich auf dem
    /// Rad liegen: 200, 250, 330, 500, 750. Bei 15 wäre aus der 200 eine 195
    /// geworden – neben einem 200er-Knopf sieht das nach Fehler aus.
    static let schritt = 10

    static let minimum = 10

    /// Mehr als zwei Liter auf einmal trägt niemand ein – und jeder weitere
    /// Wert macht das Rad länger, durch das man drehen muss.
    static let maximum = 2000

    /// Wie lange eine von Hand getroffene Getränkewahl stehen bleibt.
    ///
    /// Danach fällt die Uhr auf das übliche Getränk zurück. Der Gedanke: Die
    /// Umstellung auf Kaffee gilt für diesen einen Eintrag, nicht für den Rest
    /// des Tages. Wer nachmittags auf die Uhr schaut, soll wieder das
    /// vorfinden, was er sonst trinkt – ohne daran zu denken.
    static let getraenkGedaechtnis: TimeInterval = 3 * 60

    /// Wie lange die zuletzt eingestellte Menge "frisch" bleibt.
    ///
    /// Macht man das Rad innerhalb dieser Zeit erneut auf, steht wieder
    /// dieselbe Menge da – man hat sich ja gerade eben entschieden und
    /// will meist nur nachbessern. Danach gilt wieder die übliche Menge.
    static let gedaechtnis: TimeInterval = 3 * 60

    // MARK: - Was am Rad üblich ist
    //
    // Die Vorauswahl richtet sich nach den Mengen, die *hier* eingetragen
    // wurden – nicht nach allen Einträgen. Wer über die Schnellknöpfe meist
    // 200 nimmt und das Rad nur für seine 750er-Flasche aufmacht, soll dort
    // die 750 vorfinden. Ein gemeinsamer Durchschnitt träfe beides nicht.

    private static let historieSchluessel = "radHistorie"
    private static let historieMenge = "menge"
    private static let historieZeit = "zeit"

    /// Über wie viele Tage zurück geschaut wird.
    static let historieTage = 3

    /// Wirft die Historie weg – gehört zum Werksreset.
    static func historieLeeren() {
        Datenspeicher.gemeinsameEinstellungen.removeObject(forKey: historieSchluessel)
    }

    /// Hält eine über das Rad eingetragene Menge fest.
    static func merken(_ ml: Int) {
        let speicher = Datenspeicher.gemeinsameEinstellungen
        let jetzt = Date().timeIntervalSince1970
        let grenze = jetzt - Double(historieTage) * 24 * 60 * 60

        var liste = (speicher.array(forKey: historieSchluessel) as? [[String: Any]] ?? [])
            .filter { ($0[historieZeit] as? Double ?? 0) >= grenze }

        liste.append([historieMenge: ml, historieZeit: jetzt])

        // Nach oben begrenzen, sonst wächst die Liste bei fleißiger Nutzung
        // unbegrenzt weiter.
        speicher.set(Array(liste.suffix(200)), forKey: historieSchluessel)
    }

    /// Die Menge, die zuletzt am häufigsten über das Rad kam.
    ///
    /// `nil`, solange es dafür keine Anhaltspunkte gibt – dann entscheidet
    /// der Aufrufer, was stattdessen dasteht.
    static var uebliche: Int? {
        let speicher = Datenspeicher.gemeinsameEinstellungen
        let grenze = Date().timeIntervalSince1970 - Double(historieTage) * 24 * 60 * 60

        var wieOft: [Int: Int] = [:]
        for satz in speicher.array(forKey: historieSchluessel) as? [[String: Any]] ?? [] {
            guard let ml = satz[historieMenge] as? Int,
                  (satz[historieZeit] as? Double ?? 0) >= grenze else { continue }
            wieOft[ml, default: 0] += 1
        }

        // Bei Gleichstand die kleinere Menge – irgendeine feste Regel braucht
        // es, sonst wechselt die Vorauswahl bei jedem Aufmachen.
        return wieOft
            .sorted { $0.value != $1.value ? $0.value > $1.value : $0.key < $1.key }
            .first?.key
    }

    /// Alle Mengen, die im Rad stehen.
    static let werte: [Int] = Array(stride(from: minimum, through: maximum, by: schritt))

    // Tempo: Das übernimmt watchOS. Die Krone beschleunigt von sich aus, wenn
    // man schneller dreht – dafür braucht es keine eigene Rechnung. Ein
    // früherer Versuch, die Drehgeschwindigkeit selbst zu messen und daraus
    // größere Schritte abzuleiten, hat das nur verschlechtert: Zusammen mit
    // der dafür nötigen niedrigen Empfindlichkeit reagierte langsames Drehen
    // überhaupt nicht mehr.

    /// Die wählbare Menge, die einem Wunschwert am nächsten kommt.
    ///
    /// Nötig, weil das Rad nur seine eigenen Werte kennt: Eine gemerkte oder
    /// vorgeschlagene Menge muss auf einen davon fallen, sonst stünde das Rad
    /// auf keinem Eintrag und spränge beim Aufmachen irgendwohin.
    static func naechster(zu ml: Int) -> Int {
        werte.min { abs($0 - ml) < abs($1 - ml) } ?? minimum
    }
}

/// Die Stellen der Uhr-App, die sich von außen ansteuern lassen.
///
/// Das Widget kann selbst nichts eintragen, was eine Auswahl braucht – es
/// lebt nur für den Moment des Zeichnens. Also schickt sein Knopf die App an
/// die richtige Stelle, statt die Arbeit selbst zu tun.
enum Uhrenziel {
    static let schema = "watertrack"

    /// Direkt ins Mengen-Rad.
    static let rad = "rad"

    static let radAdresse = URL(string: "\(schema)://\(rad)")
}

/// Uhrzeiten werden als Minuten seit Mitternacht gespeichert –
/// @AppStorage kann kein Date, und mit Zahlen rechnet es sich einfacher.
enum Uhrzeit {
    static let standardWeitZurueck = 20 * 60 + 30   // 20:30
    static let standardFastGeschafft = 21 * 60 + 15 // 21:15

    static func text(_ minuten: Int) -> String {
        String(format: "%d:%02d", minuten / 60, minuten % 60)
    }

    /// Auswahlmöglichkeiten im Viertelstunden-Takt zwischen zwei Uhrzeiten.
    static func auswahl(vonStunde: Int, bisStunde: Int) -> [Int] {
        stride(from: vonStunde * 60, through: bisStunde * 60, by: 15).map { $0 }
    }
}

/// Millilitern oder Unzen anzeigen.
enum Einheit: String, CaseIterable, Identifiable {
    case ml, oz

    var id: String { rawValue }

    /// Die eingestellte Einheit.
    ///
    /// Liegt in den **gemeinsamen** Einstellungen, nicht in den App-eigenen:
    /// Widgets, Sperrbildschirm-Hinweis und die Uhr laufen jeweils als eigenes
    /// Programm und sehen nur diese. Stand sie woanders, zeigte die App Unzen
    /// und alles drumherum weiter Milliliter.
    static var aktuell: Einheit {
        Einheit(rawValue: Datenspeicher.gemeinsameEinstellungen
            .string(forKey: Schluessel.einheit) ?? "") ?? .ml
    }

    /// Wie viele ml eine Einheit hat (für die Umrechnung).
    static let mlProOz = 29.5735

    var name: String {
        switch self {
        case .ml: "Milliliter"
        case .oz: "Unzen (fl oz)"
        }
    }

    var kuerzel: String {
        switch self {
        case .ml: "ml"
        case .oz: "oz"
        }
    }

    /// Wandelt Milliliter in fertigen Anzeigetext um, z. B. "1.250 ml" oder "42,3 oz".
    func text(_ ml: Double, mitEinheit: Bool = true) -> String {
        let zahl: String
        switch self {
        case .ml:
            zahl = Int(ml.rounded()).formatted()
        case .oz:
            zahl = (ml / Einheit.mlProOz).formatted(.number.precision(.fractionLength(1)))
        }
        return mitEinheit ? "\(zahl) \(kuerzel)" : zahl
    }

    /// Rechnet eine vom Nutzer eingetippte Zahl in Milliliter um.
    func nachML(_ eingabe: Double) -> Int {
        switch self {
        case .ml: Int(eingabe.rounded())
        case .oz: Int((eingabe * Einheit.mlProOz).rounded())
        }
    }
}

/// Was als Menge für einen einzelnen Eintrag zulässig ist.
///
/// Ohne Obergrenze macht ein Tippfehler die App dauerhaft unbrauchbar: Aus
/// "250" wird "25000", und dieser eine Eintrag verzerrt Ring, Statistik und
/// sämtliche Erfolge – auffallen würde er erst Wochen später.
enum Menge {

    static let minimum = 1

    /// Fünf Liter auf einen Schluck trinkt niemand. Wer wirklich mehr
    /// eintragen will, macht zwei Einträge.
    static let maximum = 5000

    static func istGueltig(_ ml: Int) -> Bool {
        (minimum...maximum).contains(ml)
    }

    /// Hinweistext für die Eingabefelder.
    static var hinweis: String {
        "Zwischen \(minimum) und \(maximum.formatted()) ml."
    }
}

/// Die festen Mengen-Knöpfe auf dem Heute-Bildschirm.
///
/// @AppStorage kann keine Listen speichern, deshalb legen wir sie als Text
/// ab ("200,330,500") und rechnen hier hin und her.
enum Presets {
    static let standard = [200, 330, 500, 750]

    static func lesen(_ text: String) -> [Int] {
        let werte = text
            .split(separator: ",")
            .compactMap { Int($0.trimmingCharacters(in: .whitespaces)) }
            .filter { $0 > 0 }
        return werte.isEmpty ? standard : Array(Set(werte)).sorted()
    }

    static func schreiben(_ werte: [Int]) -> String {
        Array(Set(werte)).sorted().map(String.init).joined(separator: ",")
    }
}
