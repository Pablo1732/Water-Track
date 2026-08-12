//
//  Water_Track_Watch_Widget.swift
//  Water-Track Watch Widget
//
//  Created by Pablo on 11.08.26.
//

import WidgetKit
import SwiftUI
import SwiftData

// MARK: - Der Stand, den das Widget zeichnet

struct UhrStand: TimelineEntry {
    let date: Date
    let getrunkenML: Double
    let zielML: Int

    /// Was gerade üblich ist – steht auf dem Knopf.
    let typ: Getraenk

    var fortschritt: Double {
        guard zielML > 0 else { return 0 }
        return min(getrunkenML / Double(zielML), 1.0)
    }

    var geschafft: Bool { getrunkenML >= Double(zielML) }
    var fehlend: Int { max(zielML - Int(getrunkenML), 0) }

    /// Welche Einheit gilt. Steht in den gemeinsamen Einstellungen, weil das
    /// Widget die des iPhones nicht sieht – dorthin legt die Uhr-App sie beim
    /// Abgleich ab.
    static var einheit: Einheit {
        Einheit(rawValue: Datenspeicher.gemeinsameEinstellungen
            .string(forKey: Schluessel.einheit) ?? "") ?? .ml
    }

    /// Die große Zahl in der Mitte: in Litern, eine Nachkommastelle ("1,4").
    /// In Unzen bleibt es bei der ganzen Zahl – "47,3" wäre dort zu lang.
    var liter: String {
        UhrStand.einheit == .oz
            ? UhrStand.einheit.text(getrunkenML, mitEinheit: false)
            : (getrunkenML / 1000).formatted(.number.precision(.fractionLength(1)))
    }

    /// Menge als Text, der auch auf die kleine Uhr passt.
    ///
    /// Ab vier Stellen in Litern: "1,4 l" braucht halb so viel Platz wie
    /// "1.400 ml" und ist genauso schnell erfasst. Darunter bleibt es bei
    /// Millilitern – "0,4 l" liest sich umständlicher als "400 ml".
    static func text(_ ml: Int) -> String {
        guard einheit == .ml else { return einheit.text(Double(ml)) }
        guard ml >= 1000 else { return "\(ml) ml" }
        let liter = (Double(ml) / 1000).formatted(.number.precision(.fractionLength(1)))
        return "\(liter) l"
    }

    static let beispiel = UhrStand(date: .now, getrunkenML: 1400, zielML: 2000, typ: .wasser)
}

// MARK: - Woher die Daten kommen

struct UhrProvider: TimelineProvider {

    func placeholder(in context: Context) -> UhrStand { .beispiel }

    func getSnapshot(in context: Context, completion: @escaping (UhrStand) -> Void) {
        completion(context.isPreview ? .beispiel : laden())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<UhrStand>) -> Void) {
        // Um Mitternacht neu laden – dann fängt der Tag wieder bei null an.
        let mitternacht = Calendar.current.startOfDay(for: Date().addingTimeInterval(24 * 60 * 60))
        completion(Timeline(entries: [laden()], policy: .after(mitternacht)))
    }

    /// Liest direkt aus der gemeinsamen Datenbank der Uhr – dieselbe, in die
    /// auch die Uhr-App schreibt.
    private func laden() -> UhrStand {
        let context = ModelContext(Datenspeicher.container)
        let eintraege = (try? context.fetch(FetchDescriptor<Eintrag>())) ?? []
        let ziele = (try? context.fetch(FetchDescriptor<Zielwert>())) ?? []

        let heute = eintraege
            .filter { Calendar.current.isDateInToday($0.zeitpunkt) }
            .reduce(0.0) { $0 + $1.wirksameML }

        return UhrStand(
            date: .now,
            getrunkenML: heute,
            zielML: Zielplan(ziele).heute,
            typ: Statistik.haeufigstesGetraenk(eintraege)
        )
    }
}

// MARK: - Aussehen

struct Water_Track_Watch_WidgetEntryView: View {

    @Environment(\.widgetFamily) private var familie
    var entry: UhrStand

    var body: some View {
        switch familie {
        case .accessoryCircular:
            rund
        case .accessoryInline:
            Text("\(Int(entry.getrunkenML)) / \(entry.zielML) ml")
        default:
            eckig
        }
    }

    /// Die runde Form – für Zifferblätter und den Smart Stack.
    ///
    /// Innen stehen Liter, nicht Milliliter: "1,4" passt in den kleinen
    /// Kreis, "1400" wird zu Brei geschrumpft.
    private var rund: some View {
        Gauge(value: entry.fortschritt) {
            Image(systemName: "drop.fill")
        } currentValueLabel: {
            Text(entry.liter)
                .minimumScaleFactor(0.5)
        }
        .gaugeStyle(.accessoryCircular)
        .tint(entry.geschafft ? Gradient(colors: [.green, .mint]) : Gradient(colors: [.cyan, .blue]))
    }

    /// Die rechteckige Form – im Smart Stack die nützlichste, weil sie
    /// gleichzeitig den Stand zeigt und den Weg zum Eintragen öffnet.
    ///
    /// Auf der 41 mm stehen dafür nur rund 160 × 50 Punkte zur Verfügung.
    /// Deshalb hier feste, kleine Maße statt der System-Bausteine: Ein
    /// `Gauge` im `accessoryCircular`-Stil nimmt sich die volle Höhe und
    /// drückt Text und Knopf aus dem Bild.
    private var eckig: some View {
        HStack(spacing: 8) {
            ring
                .frame(width: 42, height: 42)

            VStack(alignment: .leading, spacing: 0) {
                Text(UhrStand.text(Int(entry.getrunkenML)))
                    .font(.system(size: 16, weight: .semibold, design: .rounded))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)

                Text(entry.geschafft
                     ? "geschafft"
                     : "noch \(UhrStand.text(entry.fehlend))")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }

            Spacer(minLength: 0)

            // Ist das Ziel erreicht, verschwindet der Knopf – dann gehört
            // der Platz der Erfolgsmeldung.
            if !entry.geschafft {
                knopf
            }
        }
    }

    /// Führt in die App und dort direkt ins Mengen-Rad.
    ///
    /// Bewusst kein fester Betrag mehr: Ein Knopf mit "+250" trifft fast nie,
    /// und danebengetippt steht eine falsche Menge in der Bilanz. So wählt man
    /// die Menge mit der Krone – zwei Handgriffe statt einem, aber richtig.
    private var knopf: some View {
        Link(destination: Uhrenziel.radAdresse ?? URL(fileURLWithPath: "/")) {
            // Etwas Luft zwischen Plus und Getränk: Ohne Abstand verschmelzen
            // die beiden Zeichen auf der kleinen Uhr zu einem Klecks.
            VStack(spacing: 3) {
                Image(systemName: "plus")
                    .font(.system(size: 13, weight: .bold))
                Image(systemName: entry.typ.symbol)
                    .font(.system(size: 11))
            }
            .foregroundStyle(.white)
            .frame(width: 38, height: 42)
            .background(entry.typ.farbe, in: RoundedRectangle(cornerRadius: 10))
        }
        .accessibilityLabel("\(entry.typ.name) eintragen")
    }

    /// Der Fortschrittsring links.
    private var ring: some View {
        ZStack {
            Circle()
                .stroke(Color.blue.opacity(0.25), lineWidth: 5)

            Circle()
                .trim(from: 0, to: entry.fortschritt)
                .stroke(
                    entry.geschafft ? Color.green : Color.cyan,
                    style: StrokeStyle(lineWidth: 5, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))

            Image(systemName: "drop.fill")
                .font(.system(size: 13))
                .foregroundStyle(entry.geschafft ? .green : .cyan)
        }
        .padding(2)
    }
}

// MARK: - Anmeldung

struct Water_Track_Watch_Widget: Widget {
    let kind = "Water_Track_Watch_Widget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: UhrProvider()) { eintrag in
            Water_Track_Watch_WidgetEntryView(entry: eintrag)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("Wasser heute")
        .description("Zeigt deinen Tagesfortschritt.")
        .supportedFamilies([.accessoryCircular, .accessoryInline, .accessoryRectangular])
    }
}

#Preview(as: .accessoryRectangular) {
    Water_Track_Watch_Widget()
} timeline: {
    UhrStand.beispiel
    UhrStand(date: .now, getrunkenML: 2100, zielML: 2000, typ: .wasser)
}
