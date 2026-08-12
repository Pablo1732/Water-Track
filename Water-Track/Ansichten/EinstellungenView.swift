import SwiftUI
import SwiftData
import UniformTypeIdentifiers

/// Vierter Tab: nur noch eine Übersicht mit Kategorien.
///
/// Vorher war das eine einzige lange Liste – jede neue Funktion machte sie
/// unübersichtlicher. Jetzt führt jede Zeile auf einen eigenen Bildschirm,
/// so wie die iOS-Einstellungen selbst aufgebaut sind.
struct EinstellungenView: View {

    /// Die Fassung, wie sie auch im App Store steht.
    private static var fassung: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    NavigationLink {
                        ZielEinstellungen()
                    } label: {
                        Eintragszeile(symbol: "target", farbe: .green,
                                      titel: "Ziel & Einheit")
                    }
                    NavigationLink {
                        MengenEinstellungen()
                    } label: {
                        Eintragszeile(symbol: "square.grid.2x2.fill", farbe: .blue,
                                      titel: "Mengen-Knöpfe")
                    }
                }

                Section {
                    NavigationLink {
                        ErinnerungsEinstellungen()
                    } label: {
                        Eintragszeile(symbol: "bell.fill", farbe: .orange,
                                      titel: "Erinnerungen")
                    }
                    NavigationLink {
                        LiveEinstellungen()
                    } label: {
                        Eintragszeile(symbol: "sparkles", farbe: .purple,
                                      titel: "Abend-Hinweis")
                    }
                }

                Section {
                    NavigationLink {
                        HydrationUebersicht()
                    } label: {
                        Eintragszeile(symbol: "drop.fill", farbe: .cyan,
                                      titel: "Getränke & Hydration")
                    }
                    NavigationLink {
                        HealthEinstellungen()
                    } label: {
                        Eintragszeile(symbol: "heart.fill", farbe: .pink,
                                      titel: "Apple Health")
                    }
                }

                Section {
                    NavigationLink {
                        DatenEinstellungen()
                    } label: {
                        Eintragszeile(symbol: "externaldrive.fill", farbe: .gray,
                                      titel: "Daten & Sicherung")
                    }
                }

                Section {
                } footer: {
                    // Die Fassung kommt aus den Projekteinstellungen, damit
                    // hier nicht irgendwann eine veraltete Zahl steht.
                    Text("© Pablo1732 · Version \(Self.fassung)")
                        .frame(maxWidth: .infinity)
                        .padding(.top, 4)
                }
            }
            .navigationTitle("Mehr")
            .scrollEdgeEffectStyle(.soft, for: .bottom)
        }
    }
}

private extension View {
    /// Zeigt eine kurze Rückmeldung und räumt sie danach selbst weg.
    ///
    /// Eigener Baustein, weil `.constant(...)` als Bedingung zwar aussieht,
    /// als würde es reichen, aber nicht zurückschreiben kann: Schließt das
    /// System den Hinweis von sich aus, bliebe der Text stehen – und weil er
    /// dann nie wieder auf `nil` fällt, ließe sich kein weiterer mehr zeigen.
    func hinweis(_ text: Binding<String?>) -> some View {
        alert("Hinweis", isPresented: Binding(
            get: { text.wrappedValue != nil },
            set: { if !$0 { text.wrappedValue = nil } }
        )) {
            Button("OK") { text.wrappedValue = nil }
        } message: {
            Text(text.wrappedValue ?? "")
        }
    }
}

/// Eine Zeile der Übersicht: farbiges Kästchen plus Text, wie in den
/// iOS-Einstellungen. Ausgelagert, damit alle Zeilen gleich aussehen.
private struct Eintragszeile: View {
    let symbol: String
    let farbe: Color
    let titel: String

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 7)
                    .fill(farbe)
                    .frame(width: 30, height: 30)
                Image(systemName: symbol)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.white)
            }
            Text(titel)
        }
    }
}

// MARK: - Ziel & Einheit

struct ZielEinstellungen: View {

    @Environment(\.modelContext) private var context
    @Query private var zielwerte: [Zielwert]

    @AppStorage(Schluessel.einheit, store: Datenspeicher.gemeinsameEinstellungen) private var einheitRaw = Einheit.ml.rawValue
    @State private var entwurfZiel = Zielplan.standard
    @State private var zeigeNeuBerechnen = false

    private var einheit: Einheit { Einheit(rawValue: einheitRaw) ?? .ml }
    private var plan: Zielplan { Zielplan(zielwerte) }

    var body: some View {
        List {
            Section {
                Stepper(value: $entwurfZiel, in: Zielplan.bereich, step: 100) {
                    HStack {
                        Text("Tagesziel")
                        Spacer()
                        Text(einheit.text(Double(entwurfZiel)))
                            .foregroundStyle(.secondary)
                    }
                }

                Button {
                    zeigeNeuBerechnen = true
                } label: {
                    Label("Neu berechnen", systemImage: "function")
                }

                if zielwerte.count > 1 {
                    NavigationLink("Ziel-Verlauf") { ZielVerlaufView() }
                }
            } header: {
                Text("Ziel")
            } footer: {
                Text("Gilt ab heute. Vergangene Tage werden weiter an dem Ziel gemessen, das damals galt – eine verdiente Serie bleibt dir also erhalten.\n\nNeu berechnen lohnt sich, wenn sich dein Gewicht geändert hat oder du dich mehr bewegst als früher.")
            }

            // Ein Ziel, das niemand mehr über den Durst schafft, ist kein
            // gutes Ziel. Kein Verbot – wer viel schwitzt, braucht wirklich
            // mehr –, aber es soll eine bewusste Entscheidung sein.
            if entwurfZiel >= Zielrechner.hinweisAb {
                Section {
                    Label {
                        Text("Mehr ist nicht besser. Die Nieren schaffen rund einen Liter pro Stunde; wer dauerhaft deutlich darüber trinkt, verdünnt das Natrium im Blut. Trink nach Durst – ein hohes Ziel ergibt nur Sinn, wenn du wirklich viel schwitzt.")
                            .font(.footnote)
                    } icon: {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                    }
                }
            }

            Section("Anzeige") {
                Picker("Einheit", selection: $einheitRaw) {
                    ForEach(Einheit.allCases) { e in
                        Text(e.name).tag(e.rawValue)
                    }
                }
            }
        }
        .navigationTitle("Ziel & Einheit")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $zeigeNeuBerechnen) {
            ZielNeuBerechnenView(einheit: einheit) { neu in
                entwurfZiel = neu
                zielSetzen(neu)
            }
        }
        .onAppear { entwurfZiel = plan.heute }
        .onChange(of: entwurfZiel) { _, neu in zielSetzen(neu) }
    }

    private func zielSetzen(_ neu: Int) {
        guard neu != plan.heute else { return }
        let heute = Calendar.current.startOfDay(for: Date())

        if let vorhanden = zielwerte.first(where: { Calendar.current.isDate($0.abDatum, inSameDayAs: heute) }) {
            vorhanden.zielML = neu
        } else {
            context.insert(Zielwert(abDatum: heute, zielML: neu))
        }
        try? context.save()
        Datenspeicher.widgetAktualisieren()
        // Ohne das rechnet die Uhr weiter mit dem alten Ziel.
        Uhrensync.shared.standMelden()
    }
}

// MARK: - Mengen-Knöpfe

struct MengenEinstellungen: View {

    @AppStorage(Schluessel.einheit, store: Datenspeicher.gemeinsameEinstellungen)       private var einheitRaw = Einheit.ml.rawValue
    @AppStorage(Schluessel.presets)       private var presetsRaw = "200,330,500,750"
    @AppStorage(Schluessel.vorschlaegeAn) private var vorschlaegeAn = true

    @State private var zeigeNeuesPreset = false
    @State private var eingabe = ""
    @State private var meldung: String?

    private var einheit: Einheit { Einheit(rawValue: einheitRaw) ?? .ml }
    private var presets: [Int] { Presets.lesen(presetsRaw) }

    var body: some View {
        List {
            Section {
                Toggle("Häufige Mengen vorschlagen", isOn: $vorschlaegeAn)
            } footer: {
                Text("Zeigt auf dem Heute-Bildschirm zusätzlich die drei Mengen, die du für das gewählte Getränk am häufigsten einträgst. Fast gleiche Mengen wie 350 und 360 ml werden dabei zu einem Vorschlag zusammengefasst.")
            }

            Section {
                ForEach(presets, id: \.self) { menge in
                    Text(einheit.text(Double(menge)))
                }
                .onDelete(perform: loeschen)

                Button {
                    eingabe = ""
                    zeigeNeuesPreset = true
                } label: {
                    Label("Menge hinzufügen", systemImage: "plus")
                }
            } header: {
                Text("Feste Knöpfe")
            } footer: {
                Text("Zum Löschen nach links wischen.")
            }
        }
        .navigationTitle("Mengen-Knöpfe")
        .navigationBarTitleDisplayMode(.inline)
        .alert("Menge hinzufügen", isPresented: $zeigeNeuesPreset) {
            TextField("z. B. 400", text: $eingabe)
                .keyboardType(.decimalPad)
            Button("Abbrechen", role: .cancel) { eingabe = "" }
            Button("Hinzufügen") { hinzufuegen() }
        } message: {
            Text("Menge in \(einheit.kuerzel)")
        }
        .hinweis($meldung)
    }

    private func hinzufuegen() {
        let sauber = eingabe.replacingOccurrences(of: ",", with: ".")
        guard let zahl = Double(sauber), zahl > 0 else { return }
        let ml = einheit.nachML(zahl)

        guard Menge.istGueltig(ml) else {
            meldung = "Diese Menge ergibt keinen Knopf. \(Menge.hinweis)"
            eingabe = ""
            return
        }

        presetsRaw = Presets.schreiben(presets + [ml])
        eingabe = ""
    }

    private func loeschen(_ positionen: IndexSet) {
        var liste = presets
        // Mindestens eine Menge muss bleiben, sonst steht man ohne Knöpfe da.
        guard liste.count - positionen.count >= 1 else {
            meldung = "Mindestens eine Menge muss übrig bleiben."
            return
        }
        for position in positionen.sorted(by: >) {
            liste.remove(at: position)
        }
        presetsRaw = Presets.schreiben(liste)
    }
}

// MARK: - Erinnerungen

struct ErinnerungsEinstellungen: View {

    @Query private var alleEintraege: [Eintrag]
    @Query private var zielwerte: [Zielwert]

    @AppStorage(Schluessel.erinnerungenAn)    private var erinnerungenAn = false
    @AppStorage(Schluessel.erinnerungVon)     private var erinnerungVon = 8
    @AppStorage(Schluessel.erinnerungBis)     private var erinnerungBis = 20
    @AppStorage(Schluessel.erinnerungStaerke) private var staerkeRaw = Erinnerungsstaerke.normal.rawValue

    @State private var meldung: String?

    private var staerke: Erinnerungsstaerke { Erinnerungsstaerke(rawValue: staerkeRaw) ?? .normal }

    var body: some View {
        List {
            Section {
                Toggle("Erinnerungen", isOn: $erinnerungenAn)
                    .onChange(of: erinnerungenAn) { _, an in
                        Task { await aktualisieren(an) }
                    }
            } footer: {
                Text("Statt starrer Intervalle meldet sich die App nur, wenn du wirklich hinter dem liegst, was zu dieser Uhrzeit fällig wäre. Trinkst du genug, bleibt es still.")
            }

            if erinnerungenAn {
                Section {
                    Picker("Häufigkeit", selection: $staerkeRaw) {
                        ForEach(Erinnerungsstaerke.allCases) { stufe in
                            Text(stufe.name).tag(stufe.rawValue)
                        }
                    }
                    .onChange(of: staerkeRaw) { _, _ in Task { await aktualisieren(true) } }
                } footer: {
                    Text(staerke.beschreibung)
                }

                Section {
                    Picker("Erinnern ab", selection: $erinnerungVon) {
                        ForEach(4...12, id: \.self) { Text("\($0):00").tag($0) }
                    }
                    .onChange(of: erinnerungVon) { _, _ in Task { await aktualisieren(true) } }

                    Picker("Erinnern bis", selection: $erinnerungBis) {
                        ForEach(14...23, id: \.self) { Text("\($0):00").tag($0) }
                    }
                    .onChange(of: erinnerungBis) { _, _ in Task { await aktualisieren(true) } }
                } header: {
                    Text("Zeitraum")
                } footer: {
                    // Der zweite Absatz ist der wichtige: Die alte Fassung
                    // („Tag beginnt“, „Ziel erreicht bis“) klang, als würde
                    // hier festgelegt, wann ein Tag für die Serie zählt.
                    Text("Innerhalb dieser Zeiten verteilt die App dein Tagesziel gleichmäßig und meldet sich, wenn du zurückliegst. Außerhalb bleibt es still.\n\nAuf deine Serie hat das keinen Einfluss: Dafür zählt immer der ganze Tag von Mitternacht bis Mitternacht. Was du spätabends noch trinkst, zählt also ganz normal mit.")
                }
            }
        }
        .navigationTitle("Erinnerungen")
        .navigationBarTitleDisplayMode(.inline)
        .hinweis($meldung)
    }

    private func aktualisieren(_ an: Bool) async {
        if an, await !Erinnerungen.istErlaubt() {
            let erlaubt = await Erinnerungen.berechtigungAnfragen()
            if !erlaubt {
                erinnerungenAn = false
                meldung = "Mitteilungen sind für Water-Track nicht erlaubt. Du kannst das in den iOS-Einstellungen unter Mitteilungen ändern."
                return
            }
        }
        let heuteML = alleEintraege
            .filter { Calendar.current.isDateInToday($0.zeitpunkt) }
            .reduce(0.0) { $0 + $1.wirksameML }

        await Erinnerungen.neuPlanen(
            aktiv: an, staerke: staerke,
            vonStunde: erinnerungVon, bisStunde: erinnerungBis,
            zielML: Zielplan(zielwerte).heute, getrunkenML: heuteML
        )
    }
}

// MARK: - Abend-Hinweis (Live Activity)

struct LiveEinstellungen: View {

    @AppStorage(Schluessel.liveAktivitaetAn) private var liveAn = true
    @AppStorage(Schluessel.liveStartWeit)    private var liveStartWeit = Uhrzeit.standardWeitZurueck
    @AppStorage(Schluessel.liveStartFast)    private var liveStartFast = Uhrzeit.standardFastGeschafft

    var body: some View {
        List {
            Section {
                Toggle("Abend-Hinweis", isOn: $liveAn)
                    .onChange(of: liveAn) { _, an in
                        if !an { Task { await LiveAktivitaet.beenden() } }
                    }
            } footer: {
                Text("Zeigt am Abend einen Hinweis auf dem Sperrbildschirm, mit dem du direkt eintragen kannst – ähnlich wie bei Duolingo. Ist dein Ziel geschafft, verschwindet er von selbst.")
            }

            if liveAn {
                Section {
                    Picker("Wenn viel fehlt ab", selection: $liveStartWeit) {
                        ForEach(Uhrzeit.auswahl(vonStunde: 17, bisStunde: 23), id: \.self) { minute in
                            Text(Uhrzeit.text(minute)).tag(minute)
                        }
                    }
                    Picker("Wenn wenig fehlt ab", selection: $liveStartFast) {
                        ForEach(Uhrzeit.auswahl(vonStunde: 17, bisStunde: 23), id: \.self) { minute in
                            Text(Uhrzeit.text(minute)).tag(minute)
                        }
                    }
                } header: {
                    Text("Ab wann")
                } footer: {
                    Text("Fehlen mehr als \(Int(LiveAktivitaet.weitZurueckAnteil * 100)) % deines Ziels, erscheint der Hinweis ab der ersten Uhrzeit, sonst erst ab der zweiten.\n\niOS erlaubt das Starten nur, während die App offen ist. Deshalb kommt vorher eine Mitteilung: tippst du sie an, startet der Hinweis.")
                }
            }
        }
        .navigationTitle("Abend-Hinweis")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Apple Health

struct HealthEinstellungen: View {

    @AppStorage(Schluessel.healthAn) private var healthAn = false
    @State private var meldung: String?

    var body: some View {
        List {
            Section {
                Toggle("Nach Health schreiben", isOn: $healthAn)
                    .onChange(of: healthAn) { _, an in
                        guard an else { return }
                        Task {
                            let erlaubt = await Gesundheit.berechtigungAnfragen()
                            if !erlaubt {
                                healthAn = false
                                meldung = Gesundheit.verfuegbar
                                    ? "Health hat den Zugriff nicht erlaubt. Du kannst ihn in der Health-App unter „Profil → Apps“ nachträglich erteilen."
                                    : "Auf diesem Gerät gibt es kein Apple Health."
                            }
                        }
                    }
            } footer: {
                Text("Neue Einträge werden zusätzlich als Wasseraufnahme in Health gespeichert. Löschst du einen Eintrag hier, verschwindet er auch dort – egal ob du ihn am iPhone oder auf der Uhr entfernst.\n\nWas du in Health selbst oder mit einer anderen App eingetragen hast, bleibt unangetastet.")
            }
        }
        .navigationTitle("Apple Health")
        .navigationBarTitleDisplayMode(.inline)
        // Die Erlaubnis lässt sich in der Health-App jederzeit wieder
        // entziehen, ohne dass diese App etwas davon mitbekäme. Der Schalter
        // stünde dann weiter auf "an" und schriebe stillschweigend nichts
        // mehr – schlimmer als aus, weil man sich darauf verlässt.
        .task {
            if healthAn, !Gesundheit.darfSchreiben {
                healthAn = false
                meldung = "Health nimmt gerade nichts mehr an. In der Health-App unter „Profil → Apps“ lässt sich der Zugriff wieder erlauben."
            }
        }
        .hinweis($meldung)
    }
}

// MARK: - Getränke & Hydration

struct HydrationUebersicht: View {
    var body: some View {
        List {
            Section {
                ForEach(Getraenk.allCases) { getraenk in
                    HStack {
                        Image(systemName: getraenk.symbol)
                            .foregroundStyle(getraenk.farbe)
                            .frame(width: 26)
                        Text(getraenk.name)
                        Spacer()
                        Text("\(Int(getraenk.hydration * 100)) %")
                            .foregroundStyle(.secondary)
                    }
                }
            } footer: {
                Text("Wie viel von einem Getränk auf das Tagesziel angerechnet wird. Alkohol und Zucker entziehen dem Körper Wasser, deshalb die niedrigen Werte bei Bier und Wein.")
            }
        }
        .navigationTitle("Hydration")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Daten & Sicherung

struct DatenEinstellungen: View {

    @Environment(\.modelContext) private var context
    @Query private var alleEintraege: [Eintrag]
    @Query private var zielwerte: [Zielwert]

    @State private var zeigeExport = false
    @State private var exportDatei: SicherungsDatei?
    @State private var zeigeImport = false
    @State private var zeigeLoeschWarnung = false
    @State private var zeigeTestWarnung = false
    #if DEBUG
    @State private var zeigeAlleErfolge = false
    #endif
    @State private var meldung: String?


    var body: some View {
        List {
            Section {
                HStack {
                    Text("Einträge gesamt")
                    Spacer()
                    Text("\(alleEintraege.count)")
                        .foregroundStyle(.secondary)
                }
            }

            Section {
                Button {
                    exportVorbereiten()
                } label: {
                    Label("Daten exportieren", systemImage: "square.and.arrow.up")
                }
                Button {
                    zeigeImport = true
                } label: {
                    Label("Daten importieren", systemImage: "square.and.arrow.down")
                }
            } header: {
                Text("Sicherung")
            } footer: {
                Text("Der Export ist eine JSON-Datei mit allen Einträgen und Zielen. Beim Import werden bereits vorhandene Einträge übersprungen – du kannst dieselbe Datei also gefahrlos zweimal einlesen.\n\niCloud-Sync zwischen mehreren Geräten braucht ein kostenpflichtiges Apple-Developer-Konto und ist deshalb noch nicht aktiv.")
            }

            Section {
                Button("Alle Daten löschen", role: .destructive) {
                    zeigeLoeschWarnung = true
                }
            } footer: {
                Text("Setzt die App vollständig zurück – Einträge, Ziel und Einstellungen. Danach beginnt sie wieder mit der Einrichtung.")
            }

            // Nur in der Entwicklerfassung. In der veröffentlichten App hat
            // ein Knopf nichts zu suchen, der 180 erfundene Einträge unter
            // die echten mischt und sich nur zusammen mit allem anderen
            // wieder entfernen lässt.
            #if DEBUG
            Section {
                Button {
                    zeigeTestWarnung = true
                } label: {
                    Label("45-Tage-Serie anlegen", systemImage: "flask")
                }

                // Zeigt den Feier-Bildschirm mit **allen** Abzeichen auf
                // einmal – auch denen, die noch zu sind. So lässt sich in
                // einem Blick prüfen, wie Symbole, Farben und Texte
                // nebeneinander wirken, ohne sie erst verdienen zu müssen.
                Button {
                    zeigeAlleErfolge = true
                } label: {
                    Label("Feier-Bildschirm ansehen", systemImage: "trophy")
                }

                // Der ehrliche Weg: setzt zurück, was schon gezeigt wurde.
                // Danach steht der Kringel wieder an der Tab-Leiste und die
                // Feier kommt beim nächsten Öffnen von Erfolge – genau so,
                // wie ein Nutzer sie erlebt.
                Button {
                    UserDefaults.standard.removeObject(forKey: Schluessel.erfolgeGesehen)
                    meldung = "Alle verdienten Abzeichen gelten wieder als neu. Geh auf „Erfolge“."
                } label: {
                    Label("Erfolge wieder als neu zeigen", systemImage: "arrow.counterclockwise")
                }
            } header: {
                Text("Zum Ausprobieren")
            } footer: {
                Text("Legt Beispiel-Einträge für die letzten 46 Tage an, damit du Serie, Streak-Schutz und Statistik einmal mit echten Zahlen siehst. Ein Tag ist absichtlich verpasst, damit ein Schutz einspringt.\n\nDas mischt sich unter deine echten Einträge. Entfernen geht nur über „Alle Daten löschen“ – sichere vorher über Export, was du behalten willst.")
            }

            #endif
        }
        .navigationTitle("Daten & Sicherung")
        .navigationBarTitleDisplayMode(.inline)
        #if DEBUG
        .sheet(isPresented: $zeigeAlleErfolge) {
            ErfolgFeierView(erfolge: Erfolge.alle(
                eintraege: alleEintraege, plan: Zielplan(zielwerte)
            ))
        }
        .alert("Testdaten anlegen?", isPresented: $zeigeTestWarnung) {
            Button("Abbrechen", role: .cancel) { }
            Button("Anlegen") { testdatenAnlegen() }
        } message: {
            Text("Es werden rund 180 Beispiel-Einträge für die letzten 46 Tage angelegt. Deine bisherigen Einträge bleiben erhalten, lassen sich danach aber nur zusammen mit den Testdaten wieder entfernen.")
        }
        #endif
        .alert("Wirklich alles löschen?", isPresented: $zeigeLoeschWarnung) {
            Button("Abbrechen", role: .cancel) { }
            Button("Alles löschen", role: .destructive) { allesLoeschen() }
        } message: {
            Text("Alle \(alleEintraege.count) Einträge, dein Tagesziel und sämtliche Einstellungen werden entfernt. Die App startet danach wieder mit der Einrichtung.\n\nDas lässt sich nicht rückgängig machen. Bereits nach Health geschriebene Einträge bleiben dort stehen.")
        }
        .hinweis($meldung)
        .fileExporter(
            isPresented: $zeigeExport,
            document: exportDatei,
            contentType: .json,
            defaultFilename: "Water-Track-Sicherung"
        ) { ergebnis in
            if case .failure = ergebnis { meldung = "Export fehlgeschlagen." }
        }
        .fileImporter(isPresented: $zeigeImport, allowedContentTypes: [.json]) { ergebnis in
            importieren(ergebnis)
        }
    }

    private func exportVorbereiten() {
        guard let daten = Datenaustausch.exportieren(eintraege: alleEintraege, ziele: zielwerte) else {
            meldung = "Export konnte nicht erstellt werden."
            return
        }
        exportDatei = SicherungsDatei(daten: daten)
        zeigeExport = true
    }

    private func importieren(_ ergebnis: Result<URL, Error>) {
        guard case .success(let adresse) = ergebnis else {
            meldung = "Datei konnte nicht geöffnet werden."
            return
        }

        // Dateien außerhalb der App brauchen eine ausdrückliche Freigabe.
        let freigabe = adresse.startAccessingSecurityScopedResource()
        defer { if freigabe { adresse.stopAccessingSecurityScopedResource() } }

        guard let daten = try? Data(contentsOf: adresse) else {
            meldung = "Datei konnte nicht gelesen werden."
            return
        }

        guard let ergebnisse = Datenaustausch.importieren(
            daten: daten,
            vorhandeneEintraege: alleEintraege,
            vorhandeneZiele: zielwerte,
            context: context
        ) else {
            meldung = "Das ist keine gültige Water-Track-Sicherung."
            return
        }

        Datenspeicher.widgetAktualisieren()
        // Das Eingelesene gleich an die Uhr weiterreichen.
        Uhrensync.shared.standMelden()
        // Unbrauchbares getrennt nennen: "war schon vorhanden" wäre eine
        // andere Aussage als "stand Unsinn drin", und wer eine kaputte Datei
        // einliest, soll das erfahren statt sich über fehlende Tage zu wundern.
        var text = "\(ergebnisse.neu) Einträge importiert"
        if ergebnisse.uebersprungen > 0 {
            text += ", \(ergebnisse.uebersprungen) waren schon vorhanden"
        }
        if ergebnisse.unbrauchbar > 0 {
            text += ", \(ergebnisse.unbrauchbar) unbrauchbar und übersprungen"
        }
        meldung = text + "."
    }

    private func allesLoeschen() {
        // Der Uhr Bescheid geben, *bevor* die Einträge weg sind – danach
        // fehlen die Angaben, aus denen sie erkennt, was gemeint ist. Ohne
        // diesen Schritt spielt sie beim nächsten Abgleich alles wieder ein,
        // denn dabei wird nur ergänzt und nie blind entfernt.
        Uhrensync.shared.loeschungSenden(alleEintraege)

        // Und ausdrücklich vermerken, dass hier alles weggeräumt wurde. Die
        // Grabsteine oben decken nur ab, was dieses Gerät kennt – ein Eintrag,
        // den die Uhr noch nicht abgeliefert hat, käme sonst gleich wieder.
        Uhrensync.shared.zuruecksetzenMerken()

        // **Vor** dem Löschen zurücksetzen, nicht danach.
        //
        // Sobald die Einträge verschwinden, meldet SwiftData das an die
        // Ansichten, und die prüfen dabei, ob eine Serie gerissen ist.
        // Stünde der gemerkte Serienstand da noch, käme genau in diesem
        // Moment der Bildschirm „Deine Serie ist gerissen" – obwohl man
        // gerade selbst aufgeräumt hat.
        //
        // Zurück auf den Zustand direkt nach der Installation, auch die
        // Einrichtung. Bliebe etwas stehen, wäre es kein Aufräumen, sondern
        // ein halber Zustand: Vorschläge aus gelöschten Einträgen, ein Ziel
        // ohne Grundlage.
        Schluessel.zuruecksetzen()
        Kronenwahl.historieLeeren()
        Datenspeicher.serieMerken(0)

        for eintrag in alleEintraege {
            context.delete(eintrag)
        }
        // "Alle Daten" heißt auch die Ziele – sonst verspricht die Warnung
        // mehr, als sie hält, und der Ziel-Verlauf überlebt das Aufräumen.
        for wert in zielwerte {
            context.delete(wert)
        }

        try? context.save()

        // Geplante Mitteilungen beziehen sich auf ein Ziel, das es nicht mehr
        // gibt, und der Abend-Hinweis auf einen Tag ohne Daten.
        Erinnerungen.alleLoeschen()
        Task { await LiveAktivitaet.beenden() }

        Datenspeicher.widgetAktualisieren()
        Uhrensync.shared.standMelden()
    }

    /// Erzeugt genau die Lage, mit der die Serien-Logik geprüft wurde:
    /// 45 Tage Serie, ein verpasster Tag vor drei Tagen, den ein Schutz
    /// abgefangen hat, und 2 Schutz auf Vorrat.
    ///
    /// Gehört zur Entwicklerfassung – in der veröffentlichten App fehlt der
    /// Knopf dazu, siehe oben.
    #if DEBUG
    private func testdatenAnlegen() {
        let kalender = Calendar.current
        let heute = kalender.startOfDay(for: Date())

        for versatz in 0...46 {
            guard let tag = kalender.date(byAdding: .day, value: -versatz, to: heute) else { continue }

            // Heute noch unfertig, vor drei Tagen absichtlich verpasst.
            let glaeser = switch versatz {
            case 0: 3
            case 3: 1
            default: 4
            }

            for nummer in 0..<glaeser {
                let zeit = kalender.date(byAdding: .hour, value: 8 + nummer * 3, to: tag) ?? tag
                context.insert(Eintrag(
                    zeitpunkt: zeit,
                    mengeML: 550,
                    typ: nummer == 1 ? .kaffee : .wasser
                ))
            }
        }

        try? context.save()
        Datenspeicher.widgetAktualisieren()
        Uhrensync.shared.standMelden()
        meldung = "Testdaten angelegt. Schau dir Heute, Statistik und Erfolge an."
    }
    #endif
}

// MARK: - Ziel-Verlauf

/// Zeigt, wann du dein Ziel geändert hast.
struct ZielVerlaufView: View {

    @Environment(\.modelContext) private var context
    @Query(sort: \Zielwert.abDatum, order: .reverse) private var zielwerte: [Zielwert]

    @AppStorage(Schluessel.einheit, store: Datenspeicher.gemeinsameEinstellungen) private var einheitRaw = Einheit.ml.rawValue
    private var einheit: Einheit { Einheit(rawValue: einheitRaw) ?? .ml }

    var body: some View {
        List {
            Section {
                ForEach(zielwerte) { wert in
                    HStack {
                        Text(wert.abDatum, format: .dateTime.day().month().year())
                        Spacer()
                        Text(einheit.text(Double(wert.zielML)))
                            .foregroundStyle(.secondary)
                    }
                }
                .onDelete { positionen in
                    // Das letzte Ziel bleibt stehen. Ohne eines gälten
                    // rückwirkend die voreingestellten 2.000 ml – und damit
                    // würde jeder vergangene Tag neu bewertet, Serie und
                    // Erfolge inbegriffen.
                    guard zielwerte.count - positionen.count >= 1 else { return }

                    // Über die Indizes abgesichert: Kommt zwischen Zeichnen
                    // und Wischen etwas dazwischen, fällt die Position weg,
                    // statt die App abstürzen zu lassen.
                    for wert in positionen.compactMap({
                        zielwerte.indices.contains($0) ? zielwerte[$0] : nil
                    }) {
                        context.delete(wert)
                    }
                    try? context.save()
                    Datenspeicher.widgetAktualisieren()
                    // Die Uhr gleicht ihre Ziele vollständig ab und entfernt
                    // den gelöschten dadurch ebenfalls.
                    Uhrensync.shared.standMelden()
                }
            } footer: {
                Text("Ab dem jeweiligen Datum galt dieses Ziel. Löschst du einen Eintrag, gilt für die betroffenen Tage wieder das davor gültige Ziel.")
            }
        }
        .navigationTitle("Ziel-Verlauf")
        .navigationBarTitleDisplayMode(.inline)
    }
}

#Preview {
    EinstellungenView()
        .modelContainer(for: [Eintrag.self, Zielwert.self], inMemory: true)
}
