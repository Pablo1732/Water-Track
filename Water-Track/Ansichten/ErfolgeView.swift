import SwiftUI
import SwiftData

/// Dritter Tab: die Abzeichen.
struct ErfolgeView: View {

    @Query private var alleEintraege: [Eintrag]
    @Query private var zielwerte: [Zielwert]

    var body: some View {
        // Einmal rechnen, dann durchreichen. Als berechnete Eigenschaft lief
        // das dreimal pro Bildaufbau – und jeder Durchgang wertet intern
        // zweimal die komplette Serienhistorie aus.
        let erfolge = Erfolge.alle(eintraege: alleEintraege, plan: Zielplan(zielwerte))
        let freigeschaltet = erfolge.filter(\.freigeschaltet).count

        return NavigationStack {
            List {
                Section {
                    HStack {
                        Image(systemName: "trophy.fill")
                            .font(.largeTitle)
                            .foregroundStyle(.yellow)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("\(freigeschaltet) von \(erfolge.count)")
                                .font(.title2.bold())
                            Text("Abzeichen freigeschaltet")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.vertical, 6)
                }

                Section {
                    ForEach(erfolge) { erfolg in
                        zeile(erfolg)
                    }
                }
            }
            .navigationTitle("Erfolge")
            .scrollEdgeEffectStyle(.soft, for: .bottom)
            .listSectionSpacing(.compact)
        }
    }

    private func zeile(_ erfolg: Erfolg) -> some View {
        HStack(alignment: .top, spacing: 14) {
            ZStack {
                Circle()
                    .fill(erfolg.freigeschaltet ? erfolg.farbe.opacity(0.18) : Color.gray.opacity(0.12))
                    .frame(width: 40, height: 40)
                Image(systemName: erfolg.symbol)
                    .font(.body)
                    // Nicht freigeschaltete Abzeichen bleiben grau –
                    // man soll sehen, dass da noch was zu holen ist.
                    .foregroundStyle(erfolg.freigeschaltet ? erfolg.farbe : .gray.opacity(0.5))
            }

            VStack(alignment: .leading, spacing: 5) {
                // Titel und Stand auf einer Höhe – sonst rutscht der Stand
                // bei zweizeiligen Beschreibungen irgendwo in die Mitte.
                HStack(alignment: .firstTextBaseline) {
                    Text(erfolg.titel)
                        .font(.body.weight(.medium))
                        .foregroundStyle(erfolg.freigeschaltet ? .primary : .secondary)

                    Spacer(minLength: 8)

                    if erfolg.freigeschaltet {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                    } else {
                        Text(erfolg.stand)
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                }

                Text(erfolg.beschreibung)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                if !erfolg.freigeschaltet {
                    ProgressView(value: erfolg.fortschritt)
                        .tint(erfolg.farbe)
                        .padding(.top, 1)
                }
            }
        }
        .padding(.vertical, 5)
    }
}

#Preview {
    ErfolgeView()
        .modelContainer(for: [Eintrag.self, Zielwert.self], inMemory: true)
}
