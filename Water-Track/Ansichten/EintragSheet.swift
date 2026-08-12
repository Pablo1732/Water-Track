import SwiftUI

/// Ein kleines Fenster zum Eintragen – einmal für "Andere Menge" (Menge tippen)
/// und einmal fürs Nachtragen (Menge, Getränk und Zeitpunkt frei wählbar).
///
/// Statt zwei fast gleicher Fenster gibt es eines mit einem Schalter.
struct EintragSheet: View {

    @Environment(\.dismiss) private var dismiss
    @AppStorage(Schluessel.einheit, store: Datenspeicher.gemeinsameEinstellungen) private var einheitRaw = Einheit.ml.rawValue

    let titel: String
    /// Zeigt zusätzlich Getränke-Auswahl und Datum/Uhrzeit.
    let mitZeitpunkt: Bool
    let speichern: (Int, Getraenk, Date) -> Void

    @State private var typ: Getraenk
    @State private var eingabe = ""
    @State private var zeitpunkt = Date()

    /// Steuert, ob das Mengenfeld den Tastatur-Fokus hat.
    @FocusState private var mengeImFokus: Bool

    init(titel: String,
         startTyp: Getraenk,
         mitZeitpunkt: Bool,
         speichern: @escaping (Int, Getraenk, Date) -> Void) {
        self.titel = titel
        self.mitZeitpunkt = mitZeitpunkt
        self.speichern = speichern
        _typ = State(initialValue: startTyp)
    }

    private var einheit: Einheit { Einheit(rawValue: einheitRaw) ?? .ml }

    /// Aus "0,4" oder "0.4" wird 0.4 – deutsche Tastaturen liefern ein Komma.
    ///
    /// Gibt nur zurück, was als Menge durchgeht. Ein verrutschtes Komma macht
    /// aus 250 sonst 25.000, und dieser eine Eintrag verzieht Ring, Statistik
    /// und Erfolge dauerhaft.
    private var mengeML: Int? {
        let sauber = eingabe.replacingOccurrences(of: ",", with: ".")
        guard let zahl = Double(sauber), zahl > 0 else { return nil }
        let ml = einheit.nachML(zahl)
        return Menge.istGueltig(ml) ? ml : nil
    }

    /// Steht unter dem Feld, sobald etwas Unmögliches drinsteht – sonst
    /// bliebe nur der graue Sichern-Knopf, ohne zu verraten warum.
    private var eingabeStimmtNicht: Bool {
        !eingabe.isEmpty && mengeML == nil
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack {
                        TextField("Menge", text: $eingabe)
                            .keyboardType(.decimalPad)
                            .focused($mengeImFokus)
                        Text(einheit.kuerzel)
                            .foregroundStyle(.secondary)
                    }
                } footer: {
                    if eingabeStimmtNicht {
                        Text(Menge.hinweis)
                            .foregroundStyle(.red)
                    }
                }

                if mitZeitpunkt {
                    Section {
                        Picker("Getränk", selection: $typ) {
                            ForEach(Getraenk.allCases) { getraenk in
                                Label(getraenk.name, systemImage: getraenk.symbol)
                                    .tag(getraenk)
                            }
                        }

                        DatePicker(
                            "Zeitpunkt",
                            selection: $zeitpunkt,
                            in: ...Date(),
                            displayedComponents: [.date, .hourAndMinute]
                        )
                    } footer: {
                        Text("Du kannst nur Zeitpunkte in der Vergangenheit wählen.")
                    }
                }
            }
            .navigationTitle(titel)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Sichern") {
                        if let ml = mengeML {
                            speichern(ml, typ, mitZeitpunkt ? zeitpunkt : Date())
                        }
                        dismiss()
                    }
                    .disabled(mengeML == nil)
                }
            }
        }
        .presentationDetents(mitZeitpunkt ? [.medium] : [.height(190)])
        // Tastatur gleich aufziehen – man öffnet dieses Fenster nur, um eine
        // Zahl einzutippen. Der kurze Aufschub ist nötig, weil das Fenster
        // erst fertig eingeblendet sein muss, sonst geht der Fokus verloren.
        .task {
            guard !mitZeitpunkt else { return }
            try? await Task.sleep(for: .milliseconds(350))
            mengeImFokus = true
        }
    }
}
