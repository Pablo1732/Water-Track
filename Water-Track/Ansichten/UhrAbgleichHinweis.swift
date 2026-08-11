import SwiftUI

/// Der Hinweis, dass eine Serie womöglich nur wegen fehlender Einträge
/// gelitten hat.
///
/// Steht auf beiden Serien-Bildschirmen, weil beide dieselbe Ursache haben
/// können: Kommt ein Eintrag von der Uhr nicht an, gilt der Tag als verpasst –
/// dann reißt entweder die Serie oder ein Schutz springt ein, den man in
/// Wahrheit nicht gebraucht hätte. Beides lässt sich zurückholen, indem man
/// die Geräte einmal zusammenbringt.
///
/// Wird nur gezeigt, wenn über den Abgleich wirklich schon einmal etwas
/// hereinkam – wer die Uhr nie benutzt, soll damit nicht behelligt werden.
struct UhrAbgleichHinweis: View {

    /// Was genau zurückkommt, wenn die Einträge nachgereicht werden.
    let ruecknahme: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Trackst du auch auf deiner Uhr?", systemImage: "applewatch")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.cyan)

            Text("Dann kann es sein, dass nicht alles hier angekommen ist. Öffne Water-Track einmal auf beiden Geräten gleichzeitig – Fehlendes wird dann nachgetragen, und \(ruecknahme)")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(Color.cyan.opacity(0.10), in: RoundedRectangle(cornerRadius: 14))
    }
}

#Preview {
    VStack(spacing: 16) {
        UhrAbgleichHinweis(ruecknahme: "deine Serie steht wieder.")
        UhrAbgleichHinweis(ruecknahme: "du bekommst deinen Schutz zurück.")
    }
    .padding()
}
