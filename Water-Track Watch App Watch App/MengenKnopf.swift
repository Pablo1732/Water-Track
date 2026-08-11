import SwiftUI

/// Ein Schnellknopf, der nach dem Tippen kurz bestätigt.
///
/// Auf dem kleinen Bildschirm tippt man leicht zweimal, wenn nichts
/// zurückkommt – und hat dann unbemerkt das Doppelte in der Bilanz. Solange
/// der Haken steht, nimmt der Knopf nichts mehr an.
///
/// Die halbe Sekunde ist bewusst knapp: Wer zwei Gläser hintereinander
/// einträgt, soll nicht warten müssen. Sie reicht, um ein Zittern abzufangen,
/// aber nicht, um im Weg zu stehen.
struct MengenKnopf: View {

    let menge: Int
    let farbe: Color
    let eintragen: () -> Void

    @State private var bestaetigt = false

    var body: some View {
        Button {
            // Zweiter Griff zur Sicherheit: `disabled` allein verhindert
            // nicht, dass ein bereits erkannter Tipp noch durchkommt.
            guard !bestaetigt else { return }
            eintragen()
            bestaetigt = true
        } label: {
            Group {
                if bestaetigt {
                    Image(systemName: "checkmark")
                        .font(.caption.weight(.bold))
                } else {
                    Text("\(menge)")
                        .font(.caption.weight(.semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 28)
        }
        .buttonStyle(.bordered)
        .tint(farbe)
        .disabled(bestaetigt)
        .animation(.snappy(duration: 0.12), value: bestaetigt)
        .task(id: bestaetigt) {
            guard bestaetigt else { return }
            try? await Task.sleep(for: .milliseconds(500))
            guard !Task.isCancelled else { return }
            bestaetigt = false
        }
        .accessibilityLabel("\(menge) ml eintragen")
    }
}

#Preview {
    HStack {
        MengenKnopf(menge: 200, farbe: .blue) { }
        MengenKnopf(menge: 330, farbe: .blue) { }
    }
}
