import SwiftUI

/// Wird einmalig gezeigt, wenn eine Serie gerissen ist.
///
/// Bewusst kein Trauerbildschirm. Wer beim Öffnen vorgeführt bekommt, was er
/// verloren hat, öffnet die App beim nächsten Mal seltener – und trinkt
/// deswegen keinen Schluck mehr. Der Ton ist deshalb: Das war stark, und der
/// nächste Tag fängt gleich wieder an.
///
/// Der Hinweis unten ist der eigentliche Grund für diesen Bildschirm: Eine
/// Serie kann auch reißen, weil Einträge von der Uhr nie angekommen sind.
/// Dann ist nichts verloren – man muss die beiden Geräte nur einmal
/// zusammenbringen, und die Serie steht wieder.
struct SerieVerlorenView: View {

    @Environment(\.dismiss) private var dismiss

    /// Wie lang die Serie war, bevor sie riss.
    let tage: Int

    /// Ob über die Uhr jemals Einträge hereinkamen. Nur dann lohnt der
    /// Hinweis auf den Abgleich.
    let mitUhr: Bool

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 16)

            ZStack {
                Circle()
                    .fill(.orange.opacity(0.15))
                    .frame(width: 130, height: 130)
                Image(systemName: "flame")
                    .font(.system(size: 58, weight: .medium))
                    .foregroundStyle(.orange)
            }
            .padding(.bottom, 22)

            Text(tage > 0 ? "\(Statistik.tageText(tage)) am Stück" : "Die Serie ist zu Ende")
                .font(.title2.bold())
                .multilineTextAlignment(.center)

            Text("Deine Serie ist gerissen – aber die Tage zählen trotzdem. Heute fängt die nächste an, und die erste zählt schon ab dem ersten Glas.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 30)
                .padding(.top, 8)

            if mitUhr {
                UhrAbgleichHinweis(ruecknahme: "deine Serie steht wieder.")
                    .padding(.horizontal, 22)
                    .padding(.top, 24)
            }

            Spacer(minLength: 16)

            Button {
                dismiss()
            } label: {
                Text("Weiter geht's")
                    .font(.headline)
                    .frame(maxWidth: .infinity, minHeight: 38)
            }
            .buttonStyle(.borderedProminent)
            .padding(.horizontal, 24)
            .padding(.bottom, 16)
        }
    }

}

#Preview("Mit Uhr") {
    SerieVerlorenView(tage: 12, mitUhr: true)
}

#Preview("Ohne Uhr") {
    SerieVerlorenView(tage: 5, mitUhr: false)
}
