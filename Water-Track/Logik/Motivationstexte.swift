import Foundation

/// Kurze Sätze für die Mitteilungen.
///
/// Eine Erinnerung, die immer denselben Text hat, blendet man nach drei Tagen
/// aus. Deshalb wechseln hier kurze, konkrete Gründe – so macht es WaterLlama
/// auch. Bewusst zurückhaltend formuliert: "hilft", "unterstützt", keine
/// Heilsversprechen.
enum Motivationstexte {

    static let gruende = [
        "Wasser hilft gegen Mundgeruch.",
        "Genug trinken beugt Kopfschmerzen vor.",
        "Deine Haut mag es, wenn du genug trinkst.",
        "Die Konzentration lässt nach, bevor du Durst spürst.",
        "Wasser hält deine Gelenke geschmeidig.",
        "Müdigkeit am Nachmittag ist oft nur Durst.",
        "Wasser unterstützt deine Nieren bei der Arbeit.",
        "Genug trinken hilft der Verdauung.",
        "Dein Körper kühlt sich über Wasser.",
        "Trockene Augen? Oft fehlt einfach Flüssigkeit.",
        "Wasser transportiert Nährstoffe durch deinen Körper.",
        "Ein Glas jetzt ist leichter als zwei später.",
        "Auch dein Kreislauf braucht Flüssigkeit.",
        "Wer genug trinkt, isst oft weniger aus Langeweile.",
        "Dein Gehirn besteht zu einem Großteil aus Wasser."
    ]

    static let morgens = [
        "Neuer Tag, neues Ziel. Das erste Glas ist das leichteste.",
        "Ein Glas Wasser direkt nach dem Aufstehen bringt den Kreislauf in Gang.",
        "Über Nacht verlierst du Flüssigkeit. Zeit zum Auffüllen.",
        "Fang den Tag mit einem Glas an – der Rest läuft dann fast von allein."
    ]

    /// Wählt einen Grund aus, der sich pro Tag *und* pro Uhrzeit unterscheidet.
    /// Ohne den Tagesanteil würdest du jeden Tag dieselbe Reihenfolge lesen.
    static func grund(tag: Date, position: Int) -> String {
        let tagesnummer = Calendar.current.ordinality(of: .day, in: .era, for: tag) ?? 0
        return gruende[abs(tagesnummer &+ position) % gruende.count]
    }

    static func morgengruss(tag: Date) -> String {
        let tagesnummer = Calendar.current.ordinality(of: .day, in: .era, for: tag) ?? 0
        return morgens[abs(tagesnummer) % morgens.count]
    }
}
