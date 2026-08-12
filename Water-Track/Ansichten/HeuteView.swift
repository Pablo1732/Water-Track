import SwiftUI
import SwiftData

/// Der Hauptbildschirm: Ring, Getränkeauswahl, Mengen-Knöpfe, Tagesliste.
///
/// Der Ring lässt sich seitlich blättern: nach rechts wischen zeigt gestern,
/// vorgestern und so weiter. Alles Tagesbezogene folgt dabei mit – Titel,
/// Liste und auch neue Einträge landen am angezeigten Tag. Wäre das nicht so,
/// könnte man beim Blättern versehentlich auf dem falschen Tag eintragen.
struct HeuteView: View {

    // Die Verbindung zur Datenbank – darüber legen wir neue Einträge an und löschen sie.
    @Environment(\.modelContext) private var context

    // @Query holt automatisch alle Einträge aus der Datenbank und hält sie
    // aktuell. Ändert sich etwas, zeichnet SwiftUI den Bildschirm von selbst neu.
    @Query(sort: \Eintrag.zeitpunkt, order: .reverse) private var alleEintraege: [Eintrag]
    @Query private var zielwerte: [Zielwert]

    /// Welcher Tab offen ist – damit die Serien-Anzeige zur Statistik springen kann.
    @Binding var bereich: Bereich

    @AppStorage(Schluessel.einheit, store: Datenspeicher.gemeinsameEinstellungen)        private var einheitRaw = Einheit.ml.rawValue
    @AppStorage(Schluessel.letzterTyp)     private var typRaw = Getraenk.wasser.rawValue
    @AppStorage(Schluessel.presets)        private var presetsRaw = "200,330,500,750"
    @AppStorage(Schluessel.vorschlaegeAn)  private var vorschlaegeAn = true
    @AppStorage(Schluessel.healthAn)       private var healthAn = false
    @AppStorage(Schluessel.erinnerungenAn)   private var erinnerungenAn = false
    @AppStorage(Schluessel.erinnerungVon)    private var erinnerungVon = 8
    @AppStorage(Schluessel.erinnerungBis)    private var erinnerungBis = 20
    @AppStorage(Schluessel.erinnerungStaerke) private var staerkeRaw = Erinnerungsstaerke.normal.rawValue
    @AppStorage(Schluessel.liveAktivitaetAn) private var liveAn = true
    @AppStorage(Schluessel.liveStartWeit)    private var liveStartWeit = Uhrzeit.standardWeitZurueck
    @AppStorage(Schluessel.liveStartFast)    private var liveStartFast = Uhrzeit.standardFastGeschafft

    @Environment(\.scenePhase) private var phase

    @State private var zeigeEigeneMenge = false
    @State private var zeigeNachtragen = false

    /// Die Reihenfolge der Mengen-Vorschläge, eingefroren pro Getränk.
    ///
    /// Ohne das würde jeder neue Eintrag die Häufigkeiten sofort verschieben
    /// – und damit ausgerechnet den gerade getippten Knopf unter dem Finger
    /// wegrücken. Neu berechnet wird erst beim nächsten Öffnen der Seite.
    @State private var mengenReihenfolge: [Getraenk: [Int]] = [:]

    /// Der Tag, der gerade im Ring steht. Wird vom Blättern gesetzt.
    @State private var sichtbarerTag: Date = Calendar.current.startOfDay(for: Date())

    /// Der heutige Tag, wie die Ansicht ihn kennt.
    ///
    /// Muss ein Zustand sein, kein `Date()` bei jedem Zugriff: Wer die App über
    /// Mitternacht offen liegen lässt, sähe sonst weiter den Ring von gestern,
    /// und ein Eintrag landete am falschen Tag. SwiftUI zeichnet von sich aus
    /// nichts neu, bloß weil die Uhr weiterläuft.
    @State private var heuteStand: Date = Calendar.current.startOfDay(for: Date())

    /// Nach welchen Seiten die Getränke-Liste noch weitergeht.
    @State private var getraenkeRand = Randverlauf()

    private var einheit: Einheit { Einheit(rawValue: einheitRaw) ?? .ml }
    private var typ: Getraenk { Getraenk(rawValue: typRaw) ?? .wasser }
    private var plan: Zielplan { Zielplan(zielwerte) }

    private var heute: Date { heuteStand }

    private var tag: Date { sichtbarerTag }

    private var istHeute: Bool { Calendar.current.isDateInToday(tag) }

    /// Alle Tage, durch die geblättert werden kann: vom ersten Eintrag bis heute.
    private var tage: [Date] {
        let kalender = Calendar.current
        // Die Liste ist absteigend sortiert, der letzte Eintrag ist also der älteste.
        let aeltester = alleEintraege.last.map { kalender.startOfDay(for: $0.zeitpunkt) } ?? heute
        let spanne = kalender.dateComponents([.day], from: aeltester, to: heute).day ?? 0
        let anzahl = min(max(spanne, 0), 365)

        return (0...anzahl).reversed().compactMap {
            kalender.date(byAdding: .day, value: -$0, to: heute)
        }
    }

    private func eintraege(am welcherTag: Date) -> [Eintrag] {
        alleEintraege.filter { Calendar.current.isDate($0.zeitpunkt, inSameDayAs: welcherTag) }
    }

    /// Was heute zusammengekommen ist – unabhängig davon, welcher Tag gerade
    /// im Ring steht. Erinnerungen und Live Activity dürfen sich nie auf einen
    /// zurückgeblätterten Tag beziehen.
    private var heuteML: Double {
        eintraege(am: heute).reduce(0) { $0 + $1.wirksameML }
    }

    /// "Heute", "Gestern" oder "7. Aug."
    private var titelText: String {
        let kalender = Calendar.current
        if kalender.isDateInToday(tag) { return "Heute" }
        if kalender.isDateInYesterday(tag) { return "Gestern" }
        return tag.formatted(.dateTime.day().month(.abbreviated))
    }

    /// Die Mengen, die du am häufigsten für dieses Getränk einträgst.
    private var haeufigeMengen: [Int] {
        guard vorschlaegeAn else { return [] }
        return mengenReihenfolge[typ] ?? []
    }

    /// Deine festen Knöpfe – ohne die, die schon als Vorschlag oben stehen.
    private var presetMengen: [Int] {
        Presets.lesen(presetsRaw).filter { !haeufigeMengen.contains($0) }
    }

    var body: some View {
        // Diese drei Zeilen sind der Grund, warum das Blättern flüssig läuft:
        // einmal rechnen statt einmal pro Ring. Vorher wurde beim Wischen für
        // jeden der bis zu 366 Tage die komplette Bilanz neu aufgebaut.
        let summen = Statistik.summenProTag(alleEintraege)
        let stand = Statistik.streakStand(summen: summen, plan: plan)
        let tagesEintraege = eintraege(am: tag)

        NavigationStack {
            List {
                if Datenspeicher.notbetrieb { notbetriebHinweis }
                titelZeile(stand)
                ringAbschnitt(summen)
                getraenkeAuswahl
                mengenKnoepfe
                tagesListe(tagesEintraege)
            }
            .listStyle(.insetGrouped)
            // Der Titel steht als erste Listenzeile statt in der
            // Navigationsleiste. Sieht identisch aus, spart aber die rund
            // 80 Punkte Leerraum, die iOS über einem großen Titel einplant.
            .toolbar(.hidden, for: .navigationBar)
            // Ohne das behält die Liste oben ihren eigenen Rand bei und der
            // gewonnene Platz wäre gleich wieder weg.
            .contentMargins(.top, 0, for: .scrollContent)
            // Unten Luft lassen, sonst schneidet die Bildschirmkante die
            // letzte Karte an, statt sie sauber unter der Tab-Leiste enden
            // zu lassen.
            .contentMargins(.bottom, 28, for: .scrollContent)
            // Unten übernimmt iOS den weichen Verlauf an der Tab-Leiste.
            .scrollEdgeEffectStyle(.soft, for: .bottom)
            // Oben geht das nicht: Den Verlauf zeichnet iOS an einer Leiste,
            // und diese Seite hat keine – die haben wir ausgeblendet, um die
            // rund 80 Punkte Leerraum zu sparen. Also legen wir ihn selbst
            // darüber: oben deckend in der Hintergrundfarbe, nach unten
            // auslaufend. Dadurch löst sich hochgescrollter Inhalt weich in
            // den Hintergrund auf, statt hart abzureißen.
            .overlay(alignment: .top) { kopfVerlauf }
            .listSectionSpacing(.compact)
            .sheet(isPresented: $zeigeEigeneMenge) {
                EintragSheet(titel: "Eigene Menge", startTyp: typ, mitZeitpunkt: false) { ml, sorte, _ in
                    hinzufuegen(mengeML: ml, typ: sorte, zeitpunkt: zeitpunktAmTag)
                }
            }
            .sheet(isPresented: $zeigeNachtragen) {
                EintragSheet(titel: "Nachtragen", startTyp: typ, mitZeitpunkt: true) { ml, sorte, wann in
                    hinzufuegen(mengeML: ml, typ: sorte, zeitpunkt: wann)
                }
            }
            // Kleine Vibration, sobald ein Eintrag dazukommt.
            .sensoryFeedback(.increase, trigger: alleEintraege.count)
            .task {
                await hinweiseAktualisieren()
                // Beim Öffnen abgleichen: holen, was von der Uhr bereitliegt,
                // und den eigenen Stand hinterlegen.
                Uhrensync.shared.abgleichen()
            }
            // Wacht über den Tageswechsel: schläft bis kurz nach Mitternacht
            // und schaltet dann weiter. Ohne das bliebe eine App, die über
            // Nacht offen liegt, auf dem gestrigen Tag stehen.
            .task(id: heuteStand) {
                let naechster = Calendar.current.startOfDay(
                    for: heuteStand.addingTimeInterval(36 * 60 * 60)
                )
                let warten = naechster.timeIntervalSinceNow + 2
                guard warten > 0 else { return }
                try? await Task.sleep(for: .seconds(warten))
                guard !Task.isCancelled else { return }

                let jetztHeute = Calendar.current.startOfDay(for: Date())
                // Mitgeblättert wird nur, wer auf "heute" stand – wer gerade
                // die Vergangenheit ansieht, soll nicht wegspringen.
                if sichtbarerTag == heuteStand { sichtbarerTag = jetztHeute }
                heuteStand = jetztHeute
                await hinweiseAktualisieren()
            }
            .onChange(of: phase) { _, neu in
                guard neu == .active else { return }
                // Aus dem Hintergrund zurück kann ein neuer Tag angefangen
                // haben – der Wecker oben schläft dabei nicht zuverlässig zu
                // Ende, das System hält ihn an.
                let jetztHeute = Calendar.current.startOfDay(for: Date())
                if jetztHeute != heuteStand {
                    if sichtbarerTag == heuteStand { sichtbarerTag = jetztHeute }
                    heuteStand = jetztHeute
                }
                Task { await hinweiseAktualisieren() }
                // Auch beim Zurückkehren aus dem Hintergrund – sonst steht
                // hier noch der Stand von vorhin, obwohl die Uhr längst
                // etwas gemeldet hat.
                Uhrensync.shared.abgleichen()
                // Und die Vorschlags-Reihenfolge: Erst hier greift "beim
                // nächsten Öffnen" wirklich zuverlässig – ob SwiftUI die
                // Ansicht laufen lässt oder zwischendurch verwirft, ist
                // sonst reine Glückssache.
                mengenReihenfolge[typ] = Mengenvorschlaege.haeufigste(eintraege: alleEintraege, typ: typ)
            }
            // Und beim allerersten Aufbau bzw. wenn das Getränk wechselt –
            // dafür sorgt `onChange(of: phase)` allein nicht.
            .task(id: typ) {
                mengenReihenfolge[typ] = Mengenvorschlaege.haeufigste(eintraege: alleEintraege, typ: typ)
            }
        }
    }

    // MARK: - Die einzelnen Abschnitte

    /// Steht ganz oben, wenn die Datenbank nicht aufgegangen ist.
    ///
    /// Ohne diesen Hinweis sähe die App aus wie frisch installiert – und wer
    /// dann eintippt, verliert es beim Beenden wieder.
    private var notbetriebHinweis: some View {
        Section {
            Label {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Deine Daten sind gerade nicht erreichbar")
                        .font(.subheadline.weight(.semibold))
                    Text("Was du jetzt einträgst, wird nicht gespeichert. Starte die App neu. Bleibt es dabei, hilft oft, Speicherplatz freizumachen.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            } icon: {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
            }
        }
    }

    private var kopfVerlauf: some View {
        let hintergrund = Color(.systemGroupedBackground)
        return LinearGradient(
            stops: [
                .init(color: hintergrund, location: 0),
                // Deckend bis knapp unter die Statusleiste (rund 56 Punkte),
                // danach 20 Punkte Auslauf. Der endet oberhalb des Titels,
                // der erst bei etwa 81 Punkten anfängt – sonst läge schon im
                // Ruhezustand ein Hauch Verlauf auf dem "Heute".
                .init(color: hintergrund, location: 0.74),
                .init(color: hintergrund.opacity(0), location: 1)
            ],
            startPoint: .top,
            endPoint: .bottom
        )
        .frame(height: 76)
        // Bis unter die Statusleiste ziehen, sonst bliebe dort eine Kante.
        .ignoresSafeArea(edges: .top)
        // Rein optisch – Tippen und Wischen müssen weiter durchgehen.
        .allowsHitTesting(false)
    }

    private func titelZeile(_ stand: StreakStand) -> some View {
        Section {
            HStack(spacing: 14) {
                // An einem zurückgeblätterten Tag führt ein Tipp auf das
                // Datum zurück zu heute – sonst müsste man sich mühsam
                // zurückwischen.
                Button {
                    withAnimation(.snappy) { sichtbarerTag = heute }
                } label: {
                    Text(titelText)
                        .font(.largeTitle.bold())
                        .foregroundStyle(.primary)
                }
                .buttonStyle(.plain)
                // Nicht ".disabled": das blendet den Titel grau ab. Wir
                // nehmen ihm nur die Antippbarkeit, die Farbe bleibt.
                .allowsHitTesting(!istHeute)
                .accessibilityLabel(istHeute ? titelText : "\(titelText), tippen für heute")

                Spacer(minLength: 8)

                if stand.aktuell > 0 {
                    serienKnopf(
                        "\(stand.aktuell)", symbol: "flame.fill", farbe: .orange,
                        beschreibung: "\(Statistik.tageText(stand.aktuell)) in Folge, zur Statistik"
                    )
                }

                // Absichtlich die *verbrauchten* Schutze, nicht die übrigen.
                if stand.schutzGenutztGesamt > 0 {
                    serienKnopf(
                        "\(stand.schutzGenutztGesamt)", symbol: "snowflake", farbe: .cyan,
                        beschreibung: "\(stand.schutzGenutztGesamt) mal Streak-Schutz verbraucht, zur Statistik"
                    )
                }
            }
            .font(.title3.weight(.semibold))
            .lineLimit(1)
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
            // Unten und links etwas Luft: Listenzeilen werden auf die
            // abgerundete Kartenform beschnitten. Ohne Abstand schneidet
            // diese runde Ecke dem "H" unten links eine Ecke ab.
            .listRowInsets(EdgeInsets(top: 14, leading: 2, bottom: 12, trailing: 20))
        }
    }

    /// Flamme und Schneeflocke sind Knöpfe – sie führen zur Statistik,
    /// wo die Serie ausführlich steht.
    private func serienKnopf(_ text: String, symbol: String,
                             farbe: Color, beschreibung: String) -> some View {
        Button {
            bereich = .statistik
        } label: {
            Label(text, systemImage: symbol)
                .foregroundStyle(farbe)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(beschreibung)
    }

    private func ringAbschnitt(_ summen: [Date: Double]) -> some View {
        Section {
            // Bewusst ein TabView im Seiten-Stil statt eines ScrollViews:
            // das ist Apples natives Blättern (dasselbe wie in der
            // Wetter-App). Es bringt Trägheit, Gummiband an den Enden und
            // sauberes Einrasten mit, und die Auswahl wird erst gemeldet,
            // wenn die Seite steht.
            //
            // Vorher lief hier ein ScrollView mit ".paging" *und* einer
            // Positions-Bindung. Beide wollten beim Loslassen bestimmen,
            // wohin gesprungen wird – daher der harte Wechsel.
            TabView(selection: $sichtbarerTag) {
                ForEach(tage, id: \.self) { einTag in
                    FortschrittsRing(
                        aktuellML: summen[einTag] ?? 0,
                        zielML: plan.ziel(am: einTag),
                        einheit: einheit
                    )
                    .tag(einTag)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .frame(height: 234)
            .padding(.top, 4)
            .listRowInsets(EdgeInsets())
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
        }
    }

    private var getraenkeAuswahl: some View {
        Section("Getränk") {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(Getraenk.allCases) { getraenk in
                        Button {
                            typRaw = getraenk.rawValue
                        } label: {
                            VStack(spacing: 5) {
                                Image(systemName: getraenk.symbol)
                                    .font(.title3)
                                Text(getraenk.name)
                                    .font(.caption2)
                            }
                            .frame(width: 68, height: 62)
                            .foregroundStyle(typ == getraenk ? getraenk.farbe : .secondary)
                            .background(
                                typ == getraenk ? getraenk.farbe.opacity(0.15) : Color.gray.opacity(0.12),
                                in: RoundedRectangle(cornerRadius: 14)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 14)
                                    .stroke(typ == getraenk ? getraenk.farbe : .clear, lineWidth: 2)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
            }
            // Merkt sich, ob links oder rechts noch etwas kommt.
            .onScrollGeometryChange(for: Randverlauf.self) { geometrie in
                let strecke = geometrie.contentSize.width - geometrie.containerSize.width
                let stand = geometrie.contentOffset.x
                // Ein Punkt Spielraum: Beim Einrasten am Ende bleibt oft ein
                // Bruchteil stehen, und ohne die Toleranz flackert der
                // Verlauf dort ständig auf und ab.
                return Randverlauf(
                    links: stand > 1,
                    rechts: stand < strecke - 1
                )
            } action: { _, neu in
                getraenkeRand = neu
            }
            // Weicher Übergang dort, wo es weitergeht – aber nur dort. Am
            // Ende der Liste wäre die Ausblendung sinnlos: Sie würde das
            // letzte Getränk verschlucken, obwohl dahinter nichts mehr kommt.
            .mask(randVerlauf)
            .animation(.easeOut(duration: 0.2), value: getraenkeRand)
            .listRowInsets(EdgeInsets())
            .listRowSeparator(.hidden)
        }
    }

    /// Die Ausblendung an den Rändern der Getränke-Liste.
    ///
    /// Deckend heißt sichtbar: Wo nichts mehr kommt, bleibt die Kante scharf.
    private var randVerlauf: some View {
        LinearGradient(
            stops: [
                .init(color: getraenkeRand.links ? .clear : .black, location: 0),
                .init(color: .black, location: 0.04),
                .init(color: .black, location: 0.88),
                .init(color: getraenkeRand.rechts ? .clear : .black, location: 1)
            ],
            startPoint: .leading,
            endPoint: .trailing
        )
    }

    private var mengenKnoepfe: some View {
        Section {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 76), spacing: 8)], spacing: 8) {
                // Vorschläge zuerst und farbig gefüllt – die willst du am ehesten.
                ForEach(haeufigeMengen, id: \.self) { menge in
                    mengenKnopf(menge, hervorgehoben: true)
                }
                ForEach(presetMengen, id: \.self) { menge in
                    mengenKnopf(menge, hervorgehoben: false)
                }

                Button {
                    zeigeEigeneMenge = true
                } label: {
                    Text("Andere")
                        .font(.footnote.weight(.medium))
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .frame(maxWidth: .infinity, minHeight: 38)
                }
                .buttonStyle(.bordered)
                .tint(.secondary)
            }
            .padding(.vertical, 2)
        } header: {
            Text("Menge")
        }
    }

    private func mengenKnopf(_ menge: Int, hervorgehoben: Bool) -> some View {
        MengenKnopf(
            beschriftung: einheit.text(Double(menge)),
            hervorgehoben: hervorgehoben,
            farbe: typ.farbe
        ) {
            hinzufuegen(mengeML: menge, typ: typ, zeitpunkt: zeitpunktAmTag)
        }
        .accessibilityLabel("\(einheit.text(Double(menge))) eintragen")
    }

    private func tagesListe(_ eintraegeAmTag: [Eintrag]) -> some View {
        Section {
            // Ist noch nichts da, gibt es bewusst keine Karte: eine große
            // weiße Fläche für einen halben Satz sieht nach Fehler aus und
            // wurde unten von der Tab-Leiste angeschnitten. Der Hinweis
            // steht stattdessen als Fußzeile.
            if !eintraegeAmTag.isEmpty {
                ForEach(eintraegeAmTag) { eintrag in
                    HStack(spacing: 12) {
                        Image(systemName: eintrag.typ.symbol)
                            .foregroundStyle(eintrag.typ.farbe)
                            .frame(width: 26)

                        VStack(alignment: .leading, spacing: 2) {
                            Text(eintrag.typ.name)
                            Text(eintrag.zeitpunkt, format: .dateTime.hour().minute())
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }

                        Spacer()

                        VStack(alignment: .trailing, spacing: 2) {
                            Text(einheit.text(Double(eintrag.mengeML)))
                                .font(.body.weight(.medium))
                            if eintrag.typ.hydration < 1.0 {
                                Text("zählt \(einheit.text(eintrag.wirksameML))")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                // Ausdrücklich gegen **die gezeigte** Liste aufgelöst, nicht
                // gegen eine neu berechnete: Zwischen dem Zeichnen und dem
                // Wischen kann ein Eintrag von der Uhr hereinkommen. Die
                // Position zeigte dann auf einen anderen – und gelöscht würde
                // etwas, das niemand angefasst hat.
                .onDelete { loeschen($0, aus: eintraegeAmTag) }
            }
        } header: {
            HStack {
                Text(istHeute ? "Heute getrunken" : "Getrunken")
                Spacer()
                Button("Nachtragen") { zeigeNachtragen = true }
                    .font(.caption.weight(.medium))
                    .textCase(.none)
            }
        } footer: {
            if eintraegeAmTag.isEmpty {
                Text("Noch nichts eingetragen.")
            }
        }
    }

    // MARK: - Aktionen

    /// Wann ein neuer Eintrag angesetzt wird: heute die aktuelle Uhrzeit,
    /// an einem zurückgeblätterten Tag die Mittagszeit.
    private var zeitpunktAmTag: Date {
        guard !istHeute else { return Date() }
        return Calendar.current.date(bySettingHour: 12, minute: 0, second: 0, of: tag) ?? tag
    }

    private func hinzufuegen(mengeML: Int, typ: Getraenk, zeitpunkt: Date) {
        let eintrag = Eintrag(zeitpunkt: zeitpunkt, mengeML: mengeML, typ: typ)
        context.insert(eintrag)

        // **Sofort sichern, bevor irgendetwas anderes passiert.**
        //
        // SwiftData speichert von selbst, aber erst kurz später. In dieser
        // Lücke ist der Eintrag nur in dieser Ansicht bekannt und steht noch
        // nicht in der Datenbank. Der Abgleich arbeitet aber mit einem
        // eigenen Datenbank-Zugang: Meldet die Uhr in diesem Moment ihren
        // Stand zurück – und das tut sie, weil wir ihr den Eintrag gerade
        // geschickt haben –, findet er ihn dort nicht, hält ihn für neu und
        // legt ihn ein zweites Mal an.
        //
        // Das war der Grund, warum Einträge vom iPhone eine Sekunde später
        // doppelt dastanden. Auf der Uhr trat es nie auf: dort wurde immer
        // gespeichert.
        try? context.save()

        typRaw = typ.rawValue
        Datenspeicher.widgetAktualisieren()
        // Ab in die Warteschlange zur Uhr – ob sie gerade da ist, egal.
        Uhrensync.shared.senden(eintrag)
        Task { await hinweiseAktualisieren() }

        if healthAn {
            let wirksam = eintrag.wirksameML
            let kennung = eintrag.kennung
            Task {
                await Gesundheit.schreiben(
                    wirksameML: wirksam, zeitpunkt: zeitpunkt, kennung: kennung
                )
            }
        }
    }

    private func loeschen(_ positionen: IndexSet, aus liste: [Eintrag]) {
        // Positionen, die es nicht mehr gibt, fallen weg statt abzustürzen.
        let zuLoeschen = positionen.compactMap { liste.indices.contains($0) ? liste[$0] : nil }
        guard !zuLoeschen.isEmpty else { return }

        // Vor dem Löschen melden – danach fehlen die Angaben, aus denen die
        // Uhr erkennt, welcher Eintrag gemeint ist.
        Uhrensync.shared.loeschungSenden(zuLoeschen)

        // Die Angaben sichern, bevor die Einträge weg sind – danach lässt
        // sich in Health nicht mehr finden, was gemeint war.
        let fuerHealth = zuLoeschen.map {
            (kennung: $0.kennung, menge: $0.wirksameML, zeitpunkt: $0.zeitpunkt)
        }

        for eintrag in zuLoeschen {
            context.delete(eintrag)
        }
        // Aus demselben Grund wie oben: Solange die Löschung nicht in der
        // Datenbank steht, sieht der Abgleich den Eintrag noch – und schickt
        // ihn womöglich als "kenne ich" wieder in die Runde.
        try? context.save()

        if healthAn {
            Task {
                for satz in fuerHealth {
                    await Gesundheit.loeschen(
                        kennung: satz.kennung, wirksameML: satz.menge, zeitpunkt: satz.zeitpunkt
                    )
                }
            }
        }

        Datenspeicher.widgetAktualisieren()
        Task { await hinweiseAktualisieren() }
    }

    /// Rechnet Erinnerungen und Live Activity neu durch.
    ///
    /// Wird bei jedem Öffnen der App und nach jedem Eintrag aufgerufen. Nur so
    /// bleiben die im Voraus geplanten Mitteilungen ehrlich: trinkst du etwas,
    /// verschwinden die Erinnerungen, die dadurch überflüssig geworden sind.
    private func hinweiseAktualisieren() async {
        let ziel = plan.heute
        let getrunken = heuteML

        await Erinnerungen.neuPlanen(
            aktiv: erinnerungenAn,
            staerke: Erinnerungsstaerke(rawValue: staerkeRaw) ?? .normal,
            vonStunde: erinnerungVon,
            bisStunde: erinnerungBis,
            zielML: ziel,
            getrunkenML: getrunken
        )

        await LiveAktivitaet.pruefen(
            aktiv: liveAn,
            getrunkenML: getrunken,
            zielML: ziel,
            startWeitZurueck: liveStartWeit,
            startFastGeschafft: liveStartFast,
            schnellmengen: Statistik.haeufigsteMengen(alleEintraege, anzahl: 2)
        )

        // Und nachtragen, was in Health fehlt: Einträge von der Uhr kommen
        // über den Abgleich herein, der Widget-Knopf schreibt direkt in die
        // Datenbank – beide gehen an Health vorbei.
        if healthAn {
            await Gesundheit.nachtragen(alleEintraege)
        }
    }
}

/// Nach welchen Seiten eine seitlich scrollbare Liste noch weitergeht.
///
/// Grundlage für die weichen Kanten: Sie sind ein Hinweis („hier kommt noch
/// was"), keine Verzierung. Am Ende der Liste würden sie nur den letzten
/// Eintrag anknabbern, ohne etwas auszusagen.
struct Randverlauf: Equatable {
    var links = false
    /// Am Anfang geht es nach rechts weiter – bis das Gegenteil gemessen ist.
    var rechts = true
}

/// Ein Mengen-Knopf, der nach dem Tippen kurz bestätigt.
///
/// Ohne Rückmeldung tippt man leicht ein zweites Mal und hat unbemerkt das
/// Doppelte in der Bilanz. Solange der Haken steht, nimmt der Knopf nichts
/// mehr an.
///
/// Die halbe Sekunde ist bewusst knapp: Wer zwei Gläser hintereinander
/// einträgt, soll nicht warten müssen. Sie reicht, um ein Zittern abzufangen,
/// aber nicht, um im Weg zu stehen.
struct MengenKnopf: View {

    let beschriftung: String
    let hervorgehoben: Bool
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
                        .font(.footnote.weight(.bold))
                } else {
                    Text(beschriftung)
                        .font(.footnote.weight(.medium))
                        .lineLimit(1)
                        // Auch "1.500 ml" soll noch sauber in die Pille passen.
                        .minimumScaleFactor(0.6)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 38)
        }
        .buttonStyle(hervorgehoben ? AnyButtonStyle(.borderedProminent) : AnyButtonStyle(.bordered))
        .tint(farbe)
        .disabled(bestaetigt)
        .animation(.snappy(duration: 0.12), value: bestaetigt)
        .task(id: bestaetigt) {
            guard bestaetigt else { return }
            try? await Task.sleep(for: .milliseconds(500))
            guard !Task.isCancelled else { return }
            bestaetigt = false
        }
    }
}

/// Kleiner Helfer: erlaubt es, zwischen zwei Button-Stilen umzuschalten.
/// Swift verlangt sonst, dass beide Zweige denselben Typ haben.
struct AnyButtonStyle: PrimitiveButtonStyle {
    private let bauen: (Configuration) -> AnyView

    init<S: PrimitiveButtonStyle>(_ stil: S) {
        bauen = { konfiguration in
            AnyView(Button(konfiguration).buttonStyle(stil))
        }
    }

    func makeBody(configuration: Configuration) -> some View {
        bauen(configuration)
    }
}

#Preview {
    HeuteView(bereich: .constant(.heute))
        .modelContainer(for: [Eintrag.self, Zielwert.self], inMemory: true)
}
