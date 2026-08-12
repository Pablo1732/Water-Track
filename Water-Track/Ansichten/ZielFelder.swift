import SwiftUI

/// Die drei Fragen, aus denen sich ein Tagesziel ergibt – plus das Ergebnis.
///
/// Gemeinsamer Baustein für die Einrichtung und für das spätere Neuberechnen.
/// Zweimal gebaut liefen die beiden früher oder später auseinander: eine neue
/// Frage hier, ein anderer Aufschlag dort, und niemand merkt es.
struct ZielFelder: View {

    @Binding var gewicht: Double
    @Binding var aktivitaet: Zielrechner.Aktivitaet
    @Binding var klima: Zielrechner.Klima

    let einheit: Einheit

    /// Was am Ende herauskommt – der Aufrufer entscheidet, was er damit tut.
    var vorschlag: Int {
        Zielrechner.empfehlung(gewichtKg: gewicht, aktivitaet: aktivitaet, klima: klima)
    }

    var body: some View {
        Group {
            Section("Dein Gewicht") {
                Stepper(value: $gewicht, in: 30...200, step: 1) {
                    HStack {
                        Text("Gewicht")
                        Spacer()
                        Text("\(Int(gewicht)) kg")
                            .foregroundStyle(.secondary)
                    }
                }
            }

            Section {
                Picker("Bewegung", selection: $aktivitaet) {
                    ForEach(Zielrechner.Aktivitaet.allCases) { stufe in
                        Text(stufe.name).tag(stufe)
                    }
                }
                .pickerStyle(.segmented)
            } header: {
                Text("Wie aktiv bist du?")
            } footer: {
                Text(aktivitaet.beschreibung)
            }

            Section {
                Picker("Umgebung", selection: $klima) {
                    ForEach(Zielrechner.Klima.allCases) { stufe in
                        Text(stufe.name).tag(stufe)
                    }
                }
                .pickerStyle(.segmented)
            } header: {
                Text("Wie warm ist es bei dir?")
            } footer: {
                // Dasselbe Muster wie bei der Bewegung: Was die Stufe bedeutet,
                // steht darunter. "Warm" schätzt sonst jeder je nach
                // Jahreszeit anders ein.
                Text(klima.beschreibung)
            }
        }
    }
}

/// Die große Zahl mit dem Hinweis darunter, woher sie kommt.
struct ZielVorschlag: View {

    let vorschlag: Int
    let einheit: Einheit

    var body: some View {
        VStack(spacing: 6) {
            Text("Dein Tagesziel")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Text(einheit.text(Double(vorschlag)))
                .font(.system(size: 34, weight: .bold, design: .rounded))
                .contentTransition(.numericText())
                .animation(.snappy, value: vorschlag)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 4)
    }

    /// Steht als Fußzeile unter dem Vorschlag.
    ///
    /// Nennt die Grundlage beim Namen. Vorher stand hier „30–35 ml pro
    /// Kilogramm" – das ist die Regel für die *Gesamtzufuhr* samt Essen und
    /// führte zu einem deutlich zu hohen Trinkziel.
    static let herkunft = """
        Geschätzt aus den Referenzwerten von DGE und EFSA für die Zufuhr aus \
        Getränken. Etwa die Hälfte des Wasserbedarfs steckt ohnehin im Essen – \
        deshalb liegt ein Trinkziel deutlich unter der bekannten Faustregel \
        von 30–35 ml pro Kilogramm, die für alles zusammen gilt.

        Eine Schätzung, keine medizinische Empfehlung. Ändern kannst du sie \
        jederzeit.
        """
}
