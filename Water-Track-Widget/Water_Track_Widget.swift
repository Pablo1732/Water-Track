//
//  Water_Track_Widget.swift
//  Water-Track-Widget
//
//  Created by Pablo on 11.08.26.
//

import WidgetKit
import SwiftUI
import SwiftData
import AppIntents

// MARK: - Was das Widget anzeigt

/// Ein fertig ausgerechneter Stand, den das Widget nur noch zeichnen muss.
struct WasserStand: TimelineEntry {
    let date: Date
    let getrunkenML: Double
    let zielML: Int
    let streak: Int

    /// Die Mengen für die Knöpfe – deine üblichen, nicht feste Werte. Wer
    /// meist 330 trinkt, will nicht jedes Mal 250 antippen.
    let schnellmengen: [Int]

    /// false = App Group fehlt, das Widget kommt nicht an die Daten.
    let datenErreichbar: Bool

    var fortschritt: Double {
        guard zielML > 0 else { return 0 }
        return min(getrunkenML / Double(zielML), 1.0)
    }

    var geschafft: Bool { getrunkenML >= Double(zielML) }

    /// Erste Wahl für den kleinen Knopf, zweite für den daneben.
    func schnellmenge(_ platz: Int) -> Int {
        guard schnellmengen.indices.contains(platz) else {
            return platz == 0 ? 250 : 500
        }
        return schnellmengen[platz]
    }

    static let beispiel = WasserStand(
        date: .now, getrunkenML: 1400, zielML: 2000, streak: 5,
        schnellmengen: [250, 500], datenErreichbar: true
    )
}

// MARK: - Woher die Daten kommen

struct WasserProvider: TimelineProvider {

    func placeholder(in context: Context) -> WasserStand { .beispiel }

    func getSnapshot(in context: Context, completion: @escaping (WasserStand) -> Void) {
        completion(context.isPreview ? .beispiel : laden())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<WasserStand>) -> Void) {
        // Spätestens um Mitternacht neu laden – dann fängt der Tag bei 0 an.
        let mitternacht = Calendar.current.startOfDay(
            for: Date().addingTimeInterval(24 * 60 * 60)
        )
        completion(Timeline(entries: [laden()], policy: .after(mitternacht)))
    }

    private func laden() -> WasserStand {
        guard Datenspeicher.gemeinsamMoeglich else {
            return WasserStand(
                date: .now, getrunkenML: 0, zielML: Zielplan.standard,
                streak: 0, schnellmengen: [], datenErreichbar: false
            )
        }

        let context = ModelContext(Datenspeicher.container)
        let ziele = (try? context.fetch(FetchDescriptor<Zielwert>())) ?? []

        // Nur den heutigen Tag holen statt der ganzen Datenbank: Ein Widget
        // bekommt vom System wenig Zeit und Speicher – wer hier alles lädt,
        // riskiert, dass es gar nicht erst gezeichnet wird.
        let tagesbeginn = Calendar.current.startOfDay(for: Date())
        let heutige = (try? context.fetch(
            FetchDescriptor<Eintrag>(predicate: #Predicate { $0.zeitpunkt >= tagesbeginn })
        )) ?? []

        // Für die Knöpfe braucht es ein paar Tage Rückblick – auch das
        // eingegrenzt, aus demselben Grund.
        let grenze = Calendar.current.date(
            byAdding: .day, value: -Statistik.getraenkeFenster, to: Date()
        ) ?? .distantPast
        let letzte = (try? context.fetch(
            FetchDescriptor<Eintrag>(predicate: #Predicate { $0.zeitpunkt >= grenze })
        )) ?? []

        return WasserStand(
            date: .now,
            getrunkenML: heutige.reduce(0.0) { $0 + $1.wirksameML },
            zielML: Zielplan(ziele).heute,
            // Kommt fertig von der App, siehe Datenspeicher.gemerkteSerie.
            streak: Datenspeicher.gemerkteSerie,
            schnellmengen: Statistik.haeufigsteMengen(letzte, anzahl: 2),
            datenErreichbar: true
        )
    }
}

// MARK: - Der Ring

struct WidgetRing: View {
    let stand: WasserStand
    var strichbreite: CGFloat = 10
    var zeigeZiel = true

    var body: some View {
        ZStack {
            Circle()
                .inset(by: strichbreite / 2)
                .stroke(Color.blue.opacity(0.2), lineWidth: strichbreite)

            Circle()
                .inset(by: strichbreite / 2)
                .trim(from: 0, to: stand.fortschritt)
                .stroke(
                    LinearGradient(
                        colors: stand.geschafft ? [.green, .mint] : [.cyan, .blue],
                        startPoint: .topLeading, endPoint: .bottomTrailing
                    ),
                    style: StrokeStyle(lineWidth: strichbreite, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))

            VStack(spacing: 0) {
                Text("\(Int(stand.getrunkenML.rounded()))")
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                    .minimumScaleFactor(0.6)
                    .lineLimit(1)
                if zeigeZiel {
                    Text("/ \(stand.zielML)")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(strichbreite + 2)
        }
    }
}

// MARK: - Die Ansicht

struct Water_Track_WidgetEntryView: View {

    @Environment(\.widgetFamily) private var familie
    var entry: WasserStand

    var body: some View {
        if !entry.datenErreichbar {
            hinweis
        } else {
            switch familie {
            // Die Sperrbildschirm-Größe gibt es nur auf dem iPhone, nicht auf dem Mac.
            #if os(iOS)
            case .accessoryCircular:
                WidgetRing(stand: entry, strichbreite: 6, zeigeZiel: false)
            #endif
            case .systemMedium:
                mittel
            default:
                klein
            }
        }
    }

    private var hinweis: some View {
        VStack(spacing: 6) {
            Image(systemName: "drop.fill")
                .foregroundStyle(.blue)
            // Steht auf dem Sperrbildschirm eines fremden Menschen: Was er
            // tun kann, nicht was der Entwickler falsch gemacht hat.
            Text("Keine Daten")
                .font(.caption.bold())
            Text("App einmal öffnen")
                .font(.caption2)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
    }

    private var klein: some View {
        VStack(spacing: 6) {
            WidgetRing(stand: entry)
            knopf(entry.schnellmenge(0))
        }
    }

    private var mittel: some View {
        HStack(spacing: 16) {
            WidgetRing(stand: entry)
                .frame(width: 100)

            VStack(alignment: .leading, spacing: 8) {
                if entry.streak > 0 {
                    Label("\(entry.streak) Tage", systemImage: "flame.fill")
                        .font(.caption.bold())
                        .foregroundStyle(.orange)
                }

                Text(entry.geschafft
                     ? "Ziel geschafft"
                     : "Noch \(Einheit.aktuell.text(Double(max(entry.zielML - Int(entry.getrunkenML), 0))))")
                    .font(.subheadline.weight(.medium))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)

                HStack(spacing: 8) {
                    knopf(entry.schnellmenge(0))
                    knopf(entry.schnellmenge(1))
                }
            }
        }
    }

    /// Ein Knopf, der direkt einträgt – ohne die App zu öffnen.
    private func knopf(_ menge: Int) -> some View {
        Button(intent: TrinkenIntent(mengeML: menge)) {
            Text("+\(menge)")
                .font(.caption.weight(.semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)
        .tint(.blue)
    }
}

// MARK: - Anmeldung beim System

struct Water_Track_Widget: Widget {
    let kind = "Water_Track_Widget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: WasserProvider()) { eintrag in
            Water_Track_WidgetEntryView(entry: eintrag)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("Wasser heute")
        .description("Zeigt deinen Tagesfortschritt und trägt mit einem Tipp ein Glas ein.")
        .supportedFamilies(Self.familien)
    }

    private static var familien: [WidgetFamily] {
        #if os(iOS)
        [.systemSmall, .systemMedium, .accessoryCircular]
        #else
        [.systemSmall, .systemMedium]
        #endif
    }
}

#Preview(as: .systemMedium) {
    Water_Track_Widget()
} timeline: {
    WasserStand.beispiel
    WasserStand(date: .now, getrunkenML: 2100, zielML: 2000, streak: 12,
                schnellmengen: [330, 500], datenErreichbar: true)
}
