import SwiftUI
import SwiftData

/// Wird einmalig beim allerersten Start gezeigt.
///
/// Bewusst kurz: drei Fragen, das vorgeschlagene Ziel live sichtbar, und ein
/// deutlicher Weg daran vorbei. Niemand soll sich durch ein Formular kämpfen
/// müssen, bevor er das erste Glas eintragen darf.
struct SetupView: View {

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    @AppStorage(Schluessel.setupErledigt) private var setupErledigt = false
    @AppStorage(Schluessel.einheit, store: Datenspeicher.gemeinsameEinstellungen)       private var einheitRaw = Einheit.ml.rawValue

    @State private var gewicht = 70.0
    @State private var aktivitaet = Zielrechner.Aktivitaet.wenig
    @State private var klima = Zielrechner.Klima.normal

    private var einheit: Einheit { Einheit(rawValue: einheitRaw) ?? .ml }

    private var vorschlag: Int {
        Zielrechner.empfehlung(gewichtKg: gewicht, aktivitaet: aktivitaet, klima: klima)
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(spacing: 10) {
                        Image(systemName: "drop.fill")
                            .font(.system(size: 44))
                            .foregroundStyle(.blue)
                        Text("Willkommen")
                            .font(.title2.bold())
                        Text("Drei kurze Fragen, dann kennt die App dein Tagesziel. Ändern kannst du es später jederzeit.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, 4)
                    .padding(.bottom, 8)
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
                }

                ZielFelder(
                    gewicht: $gewicht,
                    aktivitaet: $aktivitaet,
                    klima: $klima,
                    einheit: einheit
                )

                Section("Anzeige") {
                    Picker("Einheit", selection: $einheitRaw) {
                        ForEach(Einheit.allCases) { e in
                            Text(e.name).tag(e.rawValue)
                        }
                    }
                }

                Section {
                    ZielVorschlag(vorschlag: vorschlag, einheit: einheit)
                        .listRowSeparator(.hidden)

                    Button {
                        uebernehmen()
                    } label: {
                        Text("Los geht's")
                            .font(.headline)
                            .frame(maxWidth: .infinity, minHeight: 34)
                    }
                    .buttonStyle(.borderedProminent)
                } footer: {
                    Text(ZielVorschlag.herkunft)
                }
            }
            .navigationTitle("Einrichtung")
            .listSectionSpacing(.compact)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    // Muss immer sichtbar sein – niemand wird zum Ausfüllen gezwungen.
                    Button("Überspringen") {
                        setupErledigt = true
                        dismiss()
                    }
                }
            }
        }
        .interactiveDismissDisabled()
    }

    private func uebernehmen() {
        let heute = Calendar.current.startOfDay(for: Date())
        context.insert(Zielwert(abDatum: heute, zielML: vorschlag))
        // Ausdrücklich sichern: An diesem einen Wert hängt jede spätere
        // Bewertung eines Tages.
        try? context.save()

        Zielangaben.merken(gewichtKg: gewicht, aktivitaet: aktivitaet, klima: klima)
        setupErledigt = true
        Datenspeicher.widgetAktualisieren()
        // Damit die Uhr von Anfang an mit dem richtigen Ziel rechnet.
        Uhrensync.shared.standMelden()
        dismiss()
    }
}

#Preview {
    SetupView()
        .modelContainer(for: [Eintrag.self, Zielwert.self], inMemory: true)
}
