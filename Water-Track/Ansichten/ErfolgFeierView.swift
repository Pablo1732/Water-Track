import SwiftUI

/// Wird gezeigt, sobald ein Abzeichen freigeschaltet wurde – einmalig.
///
/// Das Gegenstück zum Bildschirm nach einer gerissenen Serie: Dort federt die
/// App etwas ab, hier gönnt sie einen Moment. Beides funktioniert nur, weil es
/// selten kommt – deshalb wird jeder Erfolg genau einmal gefeiert und danach
/// als gesehen vermerkt.
///
/// **Mehrere auf einmal sind der Normalfall, nicht die Ausnahme:** Wer nach
/// zwei Wochen Pause einen Tag nachträgt, schaltet leicht "Zehn Tage" und
/// "Zehn Liter" zusammen frei. Deshalb zeigt der Bildschirm eine Liste statt
/// eines einzelnen Abzeichens – hintereinander aufpoppende Fenster wären eine
/// Zumutung.
struct ErfolgFeierView: View {

    @Environment(\.dismiss) private var dismiss

    let erfolge: [Erfolg]

    /// Der erste ist der Anlass: Er gibt Symbol und Farbe für den Kopf vor.
    private var anlass: Erfolg? { erfolge.first }

    private var titel: String {
        erfolge.count == 1
            ? "Abzeichen freigeschaltet"
            : "\(erfolge.count) Abzeichen freigeschaltet"
    }

    private var untertitel: String {
        erfolge.count == 1
            ? "Das hast du dir verdient. Weiter so – das nächste wartet schon."
            : "Gleich mehrere auf einmal. Das muss man erst mal schaffen."
    }

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 16)

            ZStack {
                Circle()
                    .fill((anlass?.farbe ?? .yellow).opacity(0.15))
                    .frame(width: 130, height: 130)
                Image(systemName: anlass?.symbol ?? "trophy.fill")
                    .font(.system(size: 58, weight: .medium))
                    .foregroundStyle(anlass?.farbe ?? .yellow)
            }
            .padding(.bottom, 22)

            Text(titel)
                .font(.title2.bold())
                .multilineTextAlignment(.center)

            Text(untertitel)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 30)
                .padding(.top, 8)

            // Passt alles auf den Bildschirm, steht die Liste fest und der
            // Block sitzt mittig wie beim Serien-Hinweis. Erst wenn es zu
            // viele werden, wird gescrollt – ein ScrollView allein nähme sich
            // immer die ganze Höhe und risse bei zwei Abzeichen ein Loch in
            // die Mitte.
            ViewThatFits(in: .vertical) {
                liste
                ScrollView { liste }
            }

            Spacer(minLength: 16)

            Button {
                dismiss()
            } label: {
                Text("Danke!")
                    .font(.headline)
                    .frame(maxWidth: .infinity, minHeight: 38)
            }
            .buttonStyle(.borderedProminent)
            .padding(.horizontal, 24)
            .padding(.top, 8)
            .padding(.bottom, 16)
        }
    }

    private var liste: some View {
        VStack(spacing: 10) {
            ForEach(erfolge) { erfolg in
                zeile(erfolg)
            }
        }
        .padding(.horizontal, 22)
        .padding(.top, 24)
    }

    private func zeile(_ erfolg: Erfolg) -> some View {
        HStack(spacing: 12) {
            Image(systemName: erfolg.symbol)
                .font(.title3)
                .foregroundStyle(erfolg.farbe)
                .frame(width: 30)

            VStack(alignment: .leading, spacing: 2) {
                Text(erfolg.titel)
                    .font(.subheadline.weight(.semibold))
                Text(erfolg.beschreibung)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(erfolg.farbe.opacity(0.10), in: RoundedRectangle(cornerRadius: 14))
    }
}

#Preview("Einer") {
    ErfolgFeierView(erfolge: Array(
        Erfolge.alle(eintraege: [], plan: Zielplan([])).prefix(1)
    ))
}

#Preview("Mehrere") {
    ErfolgFeierView(erfolge: Array(
        Erfolge.alle(eintraege: [], plan: Zielplan([])).prefix(4)
    ))
}
