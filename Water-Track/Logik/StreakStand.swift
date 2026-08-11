import Foundation

/// Der komplette Stand deiner Serie, inklusive Streak-Schutz.
///
/// Der Schutz funktioniert wie das Streak-Einfrieren bei Duolingo: Verpasst du
/// einen Tag, wird automatisch ein Schutz verbraucht und die Serie läuft weiter.
/// Sie wächst an dem Tag aber nicht – und sie gilt ab dann nicht mehr als
/// perfekt. Geschenkt wird nichts.
///
/// Wichtig: Nichts davon wird gespeichert. Der ganze Stand wird jedes Mal neu
/// aus deinen Einträgen berechnet. Dadurch kann er nie "kaputt" gehen oder von
/// der Wirklichkeit abweichen – trägst du etwas nach, stimmt alles wieder.
struct StreakStand {

    /// So viele perfekte Tage am Stück brauchst du für einen neuen Schutz.
    static let tageProSchutz = 14

    /// Mehr als so viele kann man nicht horten.
    static let maximalerSchutz = 3

    let aktuell: Int
    let laengste: Int

    /// Wie viele Schutz-Tage du gerade auf Vorrat hast (0 bis 3).
    let schutzVorrat: Int

    /// Tage, an denen ein Schutz eingesprungen ist.
    let geretteteTage: Set<Date>

    /// Noch so viele perfekte Tage bis zum nächsten Schutz.
    let tageBisNaechsterSchutz: Int

    /// Wie oft insgesamt ein Schutz verbraucht wurde.
    let schutzGenutztGesamt: Int

    /// Wie viele Tage der *laufenden* Serie nur durch Schutz gehalten wurden.
    let geretteteInSerie: Int

    /// Der zuletzt gerettete Tag – Grundlage für den Hinweis nach dem Öffnen.
    let letzterGeretteterTag: Date?

    /// Eine Serie ohne einen einzigen geretteten Tag.
    var perfekt: Bool { geretteteInSerie == 0 }

    var schutzVoll: Bool { schutzVorrat >= StreakStand.maximalerSchutz }

    static let leer = StreakStand(
        aktuell: 0, laengste: 0, schutzVorrat: 0,
        geretteteTage: [], tageBisNaechsterSchutz: tageProSchutz,
        schutzGenutztGesamt: 0, geretteteInSerie: 0, letzterGeretteterTag: nil
    )
}
