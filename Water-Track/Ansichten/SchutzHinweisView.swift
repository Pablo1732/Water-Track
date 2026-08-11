import SwiftUI

/// Wird einmalig gezeigt, nachdem ein Streak-Schutz verbraucht wurde.
///
/// Bewusst *nicht* als Rüffel gebaut. Wer beim Öffnen der App angemault wird,
/// öffnet sie beim nächsten Mal seltener – und dann ist die Serie ganz weg.
/// Der Ton ist deshalb: "es ist nichts passiert, aber schau hin" – mit einem
/// klaren Hinweis darauf, was ein weiterer Ausrutscher kosten würde.
struct SchutzHinweisView: View {

    @Environment(\.dismiss) private var dismiss

    let stand: StreakStand
    let geretteterTag: Date

    /// Ob über den Abgleich je Einträge von der Uhr hereinkamen.
    ///
    /// Dann lohnt der Hinweis: Fehlten an dem Tag nur die Uhr-Einträge, war
    /// der Schutz gar nicht nötig – und kommt zurück, sobald sie da sind.
    var mitUhr = false

    private var restText: String {
        switch stand.schutzVorrat {
        case 0:  "Das war dein letzter. Verpasst du noch einen Tag, ist die Serie weg."
        case 1:  "Du hast noch einen übrig."
        default: "Du hast noch \(stand.schutzVorrat) übrig."
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 20)

            ZStack {
                Circle()
                    .fill(.cyan.opacity(0.15))
                    .frame(width: 140, height: 140)
                Image(systemName: "snowflake")
                    .font(.system(size: 64, weight: .medium))
                    .foregroundStyle(.cyan)
            }
            .padding(.bottom, 24)

            Text("Ein Schutz ist eingesprungen")
                .font(.title2.bold())
                .multilineTextAlignment(.center)

            Text("Am \(geretteterTag.formatted(.dateTime.day().month(.wide))) hast du dein Ziel nicht erreicht. Deine Serie läuft trotzdem weiter.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)
                .padding(.top, 8)

            // Die Kernaussage: die Serie lebt, ist aber angekratzt.
            VStack(spacing: 14) {
                zeile(
                    symbol: "flame.fill", farbe: .orange,
                    titel: "Serie gehalten",
                    wert: Statistik.tageText(stand.aktuell)
                )
                Divider()
                zeile(
                    symbol: "snowflake", farbe: .cyan,
                    titel: "Schutz übrig",
                    wert: "\(stand.schutzVorrat) von \(StreakStand.maximalerSchutz)"
                )
                Divider()
                zeile(
                    symbol: "hourglass", farbe: .purple,
                    titel: "Nächster Schutz",
                    wert: "in \(Statistik.tageTextDativ(stand.tageBisNaechsterSchutz))"
                )
            }
            .padding(18)
            .background(Color.gray.opacity(0.1), in: RoundedRectangle(cornerRadius: 18))
            .padding(.horizontal, 24)
            .padding(.top, 28)

            Text(restText)
                .font(.footnote)
                .foregroundStyle(stand.schutzVorrat == 0 ? .red : .secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)
                .padding(.top, 16)

            if mitUhr {
                UhrAbgleichHinweis(ruecknahme: "du bekommst deinen Schutz zurück.")
                    .padding(.horizontal, 24)
                    .padding(.top, 18)
            }

            Spacer(minLength: 20)

            Button {
                dismiss()
            } label: {
                Text("Heute wird besser")
                    .font(.headline)
                    .frame(maxWidth: .infinity, minHeight: 38)
            }
            .buttonStyle(.borderedProminent)
            .padding(.horizontal, 24)
            .padding(.bottom, 16)
        }
    }

    private func zeile(symbol: String, farbe: Color, titel: String, wert: String) -> some View {
        HStack {
            Image(systemName: symbol)
                .foregroundStyle(farbe)
                .frame(width: 26)
            Text(titel)
            Spacer()
            Text(wert)
                .foregroundStyle(.secondary)
        }
    }
}

#Preview {
    SchutzHinweisView(
        stand: StreakStand(
            aktuell: 45, laengste: 45, schutzVorrat: 2,
            geretteteTage: [], tageBisNaechsterSchutz: 12,
            schutzGenutztGesamt: 1, geretteteInSerie: 1,
            letzterGeretteterTag: .now
        ),
        geretteterTag: .now
    )
}
