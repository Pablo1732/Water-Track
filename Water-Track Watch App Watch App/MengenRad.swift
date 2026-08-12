import SwiftUI

/// Die Menge auf einem Rad einstellen.
///
/// Die Krone hängt unmittelbar am Wert: Eine kleine Drehung rückt eine Stufe
/// weiter, eine schnelle läuft zügig durch. Das Tempo dafür kommt von watchOS
/// selbst – die Krone beschleunigt von Haus aus, wenn man schneller dreht.
///
/// Genau das war der Fehler an den Vorgängerfassungen: Erst habe ich die
/// Systembeschleunigung durch eine niedrige Empfindlichkeit ausgebremst und
/// dann versucht, sie durch eigenes Nachrechnen der Drehgeschwindigkeit zu
/// ersetzen. Beides zusammen ergab ein Rad, das bei langsamem Drehen gar nicht
/// reagierte. Die Physik gehört dem System; hier steht nur noch, welcher Wert
/// dabei herauskommen darf.
///
/// Die Nachbarmengen über und unter der gewählten bleiben – sie zeigen, wohin
/// die nächste Raste führt.
struct MengenRad: View {

    let typ: Getraenk

    /// Milliliter oder Unzen – kommt von der Ansicht, die das Rad aufmacht.
    let einheit: Einheit

    /// Der eingestellte Wert wandert nach draußen, damit die Uhr-App sich
    /// merken kann, wo du zuletzt standest – auch wenn du nichts einträgst.
    @Binding var mengeML: Int

    let eintragen: (Int) -> Void

    /// Die eingestellte Menge, direkt an der Krone. Sie zählt in Millilitern,
    /// nicht in Rasten – das System rechnet die Drehung selbst um.
    @State private var wert = 200.0

    @FocusState private var amRad: Bool

    private var menge: Int { Kronenwahl.naechster(zu: Int(wert.rounded())) }

    private var untererNachbar: Int? {
        let wert = menge - Kronenwahl.schritt
        return wert >= Kronenwahl.minimum ? wert : nil
    }

    private var obererNachbar: Int? {
        let wert = menge + Kronenwahl.schritt
        return wert <= Kronenwahl.maximum ? wert : nil
    }

    var body: some View {
        VStack(spacing: 4) {
            rad

            Button {
                eintragen(menge)
            } label: {
                Label(typ.name, systemImage: "plus")
                    .font(.footnote.weight(.semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .frame(maxWidth: .infinity, minHeight: 34)
            }
            .buttonStyle(.borderedProminent)
            .tint(typ.farbe)
        }
        .padding(.horizontal, 4)
        // Ohne Fokus gehört die Krone dem Blättern, nicht der Menge.
        .focusable()
        .focused($amRad)
        .digitalCrownRotation(
            $wert,
            from: Double(Kronenwahl.minimum),
            through: Double(Kronenwahl.maximum),
            by: Double(Kronenwahl.schritt),
            // Höchste Stufe: Schon die kleinste Drehung rückt eine Stufe
            // weiter. Auf den niedrigeren Stufen muss erst ein Stück Weg
            // zusammenkommen, bevor überhaupt etwas passiert – beim
            // vorsichtigen Zielen fühlt sich das an, als wäre die Krone tot.
            // Nach oben bremst nichts: Die Krone beschleunigt von sich aus,
            // je schneller man dreht.
            sensitivity: .high,
            isContinuous: false,
            isHapticFeedbackEnabled: true
        )
        .onAppear {
            wert = Double(Kronenwahl.naechster(zu: mengeML))
            amRad = true
        }
        .onChange(of: menge) { _, neu in mengeML = neu }
    }

    /// Das Rad: die gewählte Menge groß in der Mitte, die Nachbarn blass
    /// darüber und darunter. Sie zeigen, wohin die nächste Raste führt.
    private var rad: some View {
        VStack(spacing: 1) {
            nachbar(untererNachbar)

            Text(einheit.text(Double(menge)))
                .font(.title3.weight(.bold))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .contentTransition(.numericText())

            nachbar(obererNachbar)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .background(typ.farbe.opacity(0.12), in: RoundedRectangle(cornerRadius: 14))
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .stroke(typ.farbe, lineWidth: 2)
        )
    }

    private func nachbar(_ wert: Int?) -> some View {
        Text(wert.map { einheit.text(Double($0)) } ?? " ")
            .font(.caption2)
            .foregroundStyle(.secondary)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
    }

}

#Preview {
    MengenRad(typ: .wasser, einheit: .ml, mengeML: .constant(250)) { _ in }
}
