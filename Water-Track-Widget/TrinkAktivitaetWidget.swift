//
//  TrinkAktivitaetWidget.swift
//  Water-Track-Widget
//

import ActivityKit
import WidgetKit
import SwiftUI
import AppIntents

/// Das Aussehen der Live Activity – auf dem Sperrbildschirm und in der
/// Dynamic Island. Beide Varianten sind Pflicht, deshalb ist die Datei
/// länger als sie aussieht.
struct TrinkAktivitaetWidget: Widget {

    var body: some WidgetConfiguration {
        ActivityConfiguration(for: TrinkAktivitaet.self) { kontext in

            // --- Sperrbildschirm / Banner ---
            HStack(spacing: 14) {
                ZStack {
                    Circle()
                        .inset(by: 3.5)
                        .stroke(Color.blue.opacity(0.25), lineWidth: 7)
                    Circle()
                        .inset(by: 3.5)
                        .trim(from: 0, to: kontext.state.fortschritt)
                        .stroke(
                            LinearGradient(colors: [.cyan, .blue],
                                           startPoint: .top, endPoint: .bottom),
                            style: StrokeStyle(lineWidth: 7, lineCap: .round)
                        )
                        .rotationEffect(.degrees(-90))
                    Image(systemName: "drop.fill")
                        .font(.caption)
                        .foregroundStyle(.blue)
                }
                .frame(width: 46, height: 46)

                VStack(alignment: .leading, spacing: 3) {
                    Text(kontext.state.anlass.titel)
                        .font(.headline)
                    Text("Noch \(Einheit.aktuell.text(Double(kontext.state.fehlendML))) bis zu deinem Ziel")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }

                Spacer(minLength: 4)

                Button(intent: TrinkenIntent(mengeML: kontext.state.schnellmenge(0))) {
                    Text("+" + Einheit.aktuell.text(Double(kontext.state.schnellmenge(0)), mitEinheit: false))
                        .font(.caption.weight(.semibold))
                }
                .buttonStyle(.borderedProminent)
                .tint(.blue)
            }
            .padding()
            .activityBackgroundTint(Color.black.opacity(0.35))
            .activitySystemActionForegroundColor(.white)

        } dynamicIsland: { kontext in

            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Label(Einheit.aktuell.text(kontext.state.getrunkenML, mitEinheit: false), systemImage: "drop.fill")
                        .font(.title3.bold())
                        .foregroundStyle(.cyan)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text("Ziel " + Einheit.aktuell.text(Double(kontext.state.zielML), mitEinheit: false))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(spacing: 8) {
                        ProgressView(value: kontext.state.fortschritt)
                            .tint(.cyan)
                        HStack(spacing: 10) {
                            Button(intent: TrinkenIntent(mengeML: kontext.state.schnellmenge(0))) {
                                Text("+" + Einheit.aktuell.text(Double(kontext.state.schnellmenge(0))))
                            }
                            Button(intent: TrinkenIntent(mengeML: kontext.state.schnellmenge(1))) {
                                Text("+" + Einheit.aktuell.text(Double(kontext.state.schnellmenge(1))))
                            }
                        }
                        .font(.caption.weight(.semibold))
                        .buttonStyle(.bordered)
                    }
                }
            } compactLeading: {
                Image(systemName: "drop.fill")
                    .foregroundStyle(.cyan)
            } compactTrailing: {
                Text(Einheit.aktuell.text(Double(kontext.state.fehlendML), mitEinheit: false))
                    .font(.caption2)
            } minimal: {
                Image(systemName: "drop.fill")
                    .foregroundStyle(.cyan)
            }
        }
    }
}
