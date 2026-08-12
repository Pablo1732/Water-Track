import SwiftUI

/// Rechnet das Tagesziel noch einmal aus – Jahre nach der Einrichtung.
///
/// Gewicht ändert sich, man fängt an zu laufen, man zieht in eine wärmere
/// Wohnung. Das Ziel bleibt aber für immer auf dem Stand des ersten Tages
/// stehen, wenn man es nicht von Hand nachzieht – und wer weiß schon, welche
/// Zahl dann die richtige wäre.
///
/// Beginnt bei den zuletzt gemachten Angaben, nicht wieder bei 70 kg: Meist
/// hat sich nur eines davon geändert.
struct ZielNeuBerechnenView: View {

    @Environment(\.dismiss) private var dismiss

    let einheit: Einheit

    /// Bekommt das neue Ziel – der Aufrufer trägt es ein.
    let uebernehmen: (Int) -> Void

    @State private var gewicht = Zielangaben.gewichtKg
    @State private var aktivitaet = Zielangaben.aktivitaet
    @State private var klima = Zielangaben.klima

    private var vorschlag: Int {
        Zielrechner.empfehlung(gewichtKg: gewicht, aktivitaet: aktivitaet, klima: klima)
    }

    var body: some View {
        NavigationStack {
            List {
                ZielFelder(
                    gewicht: $gewicht,
                    aktivitaet: $aktivitaet,
                    klima: $klima,
                    einheit: einheit
                )

                Section {
                    ZielVorschlag(vorschlag: vorschlag, einheit: einheit)
                        .listRowSeparator(.hidden)

                    Button {
                        Zielangaben.merken(
                            gewichtKg: gewicht, aktivitaet: aktivitaet, klima: klima
                        )
                        uebernehmen(vorschlag)
                        dismiss()
                    } label: {
                        Text("Ziel übernehmen")
                            .font(.headline)
                            .frame(maxWidth: .infinity, minHeight: 34)
                    }
                    .buttonStyle(.borderedProminent)
                } footer: {
                    Text(ZielVorschlag.herkunft)
                }
            }
            .navigationTitle("Neu berechnen")
            .navigationBarTitleDisplayMode(.inline)
            .listSectionSpacing(.compact)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    // Nur schauen, was herauskäme, und es doch beim Alten
                    // lassen – das muss möglich sein, ohne etwas zu ändern.
                    Button("Abbrechen") { dismiss() }
                }
            }
        }
    }
}

#Preview {
    ZielNeuBerechnenView(einheit: .ml) { _ in }
}
