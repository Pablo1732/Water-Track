//
//  ContentView.swift
//  Water-Track Watch App Watch App
//

import SwiftUI
import SwiftData

/// Die Uhr-App als vier Seiten, durch die man mit dem Finger oder der
/// Digital Crown blättert – die übliche Bauweise auf der Apple Watch:
///
/// 1. Der Ring für heute, groß und allein
/// 2. Eintragen: Getränk und Mengen
/// 3. Was heute schon drin ist
/// 4. Serie, Schutz und Durchschnitt
struct ContentView: View {

    @Environment(\.modelContext) private var context
    @Query(sort: \Eintrag.zeitpunkt, order: .reverse) private var alleEintraege: [Eintrag]
    @Query private var zielwerte: [Zielwert]

    @AppStorage(Schluessel.letzterTyp) private var typRaw = Getraenk.wasser.rawValue

    /// Milliliter oder Unzen – eingestellt am iPhone, hierher übertragen.
    /// Aus den gemeinsamen Einstellungen, damit das Uhr-Widget dieselbe
    /// Einheit zeigt.
    @AppStorage(Schluessel.einheit, store: Datenspeicher.gemeinsameEinstellungen)
    private var einheitRaw = Einheit.ml.rawValue

    /// Wann das Getränk von Hand gewählt wurde – danach laufen die drei
    /// Minuten, nach denen wieder das übliche gilt.
    @AppStorage(Schluessel.typZeit) private var typZeit = 0.0

    // Was am Mengen-Rad zuletzt eingestellt war – und wann. Zusammen ergeben
    // die beiden das kurze Gedächtnis, siehe `startmenge`.
    @AppStorage(Schluessel.kroneMenge) private var kroneMenge = 0
    @AppStorage(Schluessel.kroneZeit)  private var kroneZeit = 0.0

    @State private var zeigeGetraenkeWahl = false
    @State private var zeigeRad = false
    @State private var radMenge = 250
    @State private var gemeldet = false

    /// Die Reihenfolge der Mengen-Vorschläge, eingefroren pro Getränk.
    ///
    /// Ohne das würde jeder neue Eintrag die Häufigkeiten sofort verschieben
    /// – und damit ausgerechnet den gerade getippten Knopf unter dem Finger
    /// wegrücken. Neu berechnet wird erst beim nächsten Öffnen der Seite.
    @State private var mengenReihenfolge: [Getraenk: [Int]] = [:]

    /// Ob der Ring gerade die Restmenge statt des Getrunkenen zeigt.
    @State private var zeigeFehlend = false

    // Beobachtet, damit die Ansicht beim Aufwachen neu rechnet. Ohne das
    // stünde nach einer Pause noch das von Hand gewählte Getränk da, obwohl
    // die drei Minuten längst abgelaufen sind.
    @Environment(\.scenePhase) private var phase

    /// Das Getränk, das gerade gilt.
    ///
    /// Eine Wahl von Hand hält drei Minuten, danach gilt wieder das übliche.
    /// So bleibt der Kaffee eine Ausnahme für diesen einen Eintrag, statt
    /// unbemerkt den Rest des Tages zu bestimmen.
    private var typ: Getraenk {
        let alter = Date().timeIntervalSinceReferenceDate - typZeit
        if alter <= Kronenwahl.getraenkGedaechtnis,
           let gewaehlt = Getraenk(rawValue: typRaw) {
            return gewaehlt
        }
        return uebliches
    }

    /// Was du in den letzten Tagen am häufigsten getrunken hast.
    private var uebliches: Getraenk {
        Statistik.haeufigstesGetraenk(alleEintraege)
    }

    private var einheit: Einheit { Einheit(rawValue: einheitRaw) ?? .ml }

    private var plan: Zielplan { Zielplan(zielwerte) }

    private var heutigeEintraege: [Eintrag] {
        alleEintraege.filter { Calendar.current.isDateInToday($0.zeitpunkt) }
    }

    private var heuteML: Double {
        heutigeEintraege.reduce(0) { $0 + $1.wirksameML }
    }

    private var fehlend: Int { max(plan.heute - Int(heuteML), 0) }

    /// Die kleinen Schnellknöpfe. Deine häufigsten Mengen zuerst, danach mit
    /// den üblichen Mengen des Getränks aufgefüllt – als kleine Pillen passen
    /// sechs Stück aufs Bild, ohne dass man daneben tippt.
    private var mengen: [Int] {
        var liste = mengenReihenfolge[typ] ?? []
        for menge in typ.standardMengen where !liste.contains(menge) {
            liste.append(menge)
        }
        return Array(liste.prefix(6)).sorted()
    }

    /// Die Menge, die am Rad üblich ist.
    ///
    /// Zuerst das, was zuletzt am häufigsten über das Rad kam – wer es nur
    /// für seine große Flasche aufmacht, soll die dort vorfinden. Erst wenn
    /// es dafür noch keine Anhaltspunkte gibt, hilft das Getränk aus.
    private var uebliche: Int {
        Kronenwahl.uebliche
            ?? Mengenvorschlaege.haeufigste(eintraege: alleEintraege, typ: typ).first
            ?? typ.standardMengen.first
            ?? 250
    }

    /// Mit welcher Menge das Rad aufgeht.
    ///
    /// Normalerweise die übliche. Warst du aber in den letzten Minuten schon
    /// am Rad, steht wieder dein letzter Wert da: Wer kurz hintereinander
    /// zweimal einträgt, will meist dieselbe Menge noch einmal – oder sie nur
    /// um eine Kleinigkeit nachbessern.
    private var startmenge: Int {
        let alter = Date().timeIntervalSinceReferenceDate - kroneZeit
        if kroneMenge > 0, alter <= Kronenwahl.gedaechtnis {
            return Kronenwahl.naechster(zu: kroneMenge)
        }
        return Kronenwahl.naechster(zu: uebliche)
    }

    var body: some View {
        TabView {
            ringSeite
            eintragenSeite
            eintraegeSeite
            serieSeite
        }
        // Senkrechtes Blättern: mit dem Finger oder der Digital Crown.
        .tabViewStyle(.verticalPage)
        .sheet(isPresented: $zeigeGetraenkeWahl) { getraenkeWahl }
        // Beim Zumachen merken, was eingestellt war – auch beim Abbrechen.
        // Genau das holt `startmenge` in den nächsten 45 Sekunden zurück.
        .sheet(isPresented: $zeigeRad, onDismiss: radMerken) {
            MengenRad(typ: typ, einheit: einheit, mengeML: $radMenge) { menge in
                zeigeRad = false
                // Festhalten, was hier eingetragen wurde – daraus ergibt sich
                // die Vorauswahl beim nächsten Mal.
                Kronenwahl.merken(menge)
                hinzufuegen(menge)
            }
        }
        .sensoryFeedback(.success, trigger: gemeldet)
        // Beim Öffnen abgleichen: holen, was vom iPhone bereitliegt, und den
        // eigenen Stand hinterlegen.
        .task { Uhrensync.shared.abgleichen() }
        // Und bei jedem Aufwachen erneut. Eine Uhr-App wird selten beendet –
        // sie schläft nur. Ohne das bliebe der Stand von vorhin stehen.
        .onChange(of: phase) { _, neu in
            guard neu == .active else { return }
            Uhrensync.shared.abgleichen()
            // Erst hier greift "beim nächsten Öffnen" für die Vorschläge
            // wirklich zuverlässig – ob watchOS die Ansicht laufen lässt
            // oder zwischendurch verwirft, ist sonst reine Glückssache.
            mengenReihenfolge[typ] = Mengenvorschlaege.haeufigste(eintraege: alleEintraege, typ: typ)
        }
        // Und beim allerersten Aufbau bzw. wenn das Getränk wechselt –
        // dafür sorgt `onChange(of: phase)` allein nicht.
        .task(id: typ) {
            mengenReihenfolge[typ] = Mengenvorschlaege.haeufigste(eintraege: alleEintraege, typ: typ)
        }
        .onOpenURL { url in
            // Aus dem Widget heraus direkt ins Mengen-Rad.
            if url.host == Uhrenziel.rad { radOeffnen() }
        }
    }

    // MARK: - Seite 1: der Ring

    /// Der Ring, darunter der Knopf – beides mittig.
    ///
    /// Die Maße werden hier selbst gerechnet, statt sie dem Rahmenwerk zu
    /// überlassen. Auf der Uhr ist der Bildschirm nur wenig höher als breit,
    /// und die Ränder, die watchOS ringsum frei hält, sind nicht auf allen
    /// Seiten gleich. Lässt man SwiftUI aufteilen, ist das Ergebnis dadurch
    /// schwer vorhersehbar – der Kreis wird mal zu groß und stößt an, mal
    /// sitzt er sichtbar außermittig.
    ///
    /// Mit dem verfügbaren Platz als Ausgangspunkt ist es dagegen simpel:
    /// Der Knopf bekommt seine feste Höhe, der Rest gehört dem Kreis, und
    /// weil er quadratisch ist, entscheidet die kleinere der beiden Seiten.
    private var ringSeite: some View {
        GeometryReader { raum in
            let knopfHoehe: CGFloat = 26
            let abstand: CGFloat = 8
            // Oben wie unten derselbe Abstand zur Bildschirmkante: über dem
            // Ring genauso viel Luft wie unter dem Knopf.
            let rand: CGFloat = 12
            let durchmesser = min(
                raum.size.width,
                raum.size.height - 2 * rand - abstand - knopfHoehe
            )

            VStack(spacing: abstand) {
                // Ohne Datenbank nimmt die Uhr nichts an. Das muss dastehen –
                // sonst tippt man weiter und wundert sich später über die
                // Lücke im Telefon.
                if Datenspeicher.notbetrieb {
                    Text("Daten nicht erreichbar – App neu starten")
                        .font(.caption2)
                        .foregroundStyle(.orange)
                        .multilineTextAlignment(.center)
                }

                // Der Kreis zeichnet sich etwas kleiner, behält aber seinen
                // vollen Platz. Dadurch bleibt sein Mittelpunkt berechenbar –
                // er schrumpft nach innen, statt nach oben zu rutschen. Die
                // Ausrichtung nach unten schiebt ihn zugleich ein Stück tiefer
                // ins Bild, ohne dass der Knopf darunter weicht.
                ring
                    .frame(width: durchmesser * 0.88, height: durchmesser * 0.88)
                    .frame(width: durchmesser, height: durchmesser, alignment: .bottom)

                eintragenKnopf
                    .frame(height: knopfHoehe)
            }
            .padding(.vertical, rand)
            // Waagerecht mittig, senkrecht oben. Der Block füllt die Höhe
            // genau aus, solange der Kreis von ihr begrenzt wird – auf der
            // Uhr ist das der Normalfall.
            .frame(
                width: raum.size.width,
                height: raum.size.height,
                alignment: .top
            )
        }
        // Senkrecht bis an beide Kanten rechnen, damit "gleicher Abstand oben
        // wie unten" sich auf den Bildschirm bezieht und nicht auf die Ränder,
        // die watchOS von sich aus frei hält – die sind oben und unten
        // unterschiedlich breit. Seitlich bleiben sie stehen, dort rundet
        // sich das Display.
        .ignoresSafeArea(edges: [.top, .bottom])
    }

    /// Der kurze Weg zum Eintragen: von hier aus ohne Umweg über die zweite
    /// Seite. Das Getränk ist das übliche – wer etwas anderes trinkt, wählt
    /// es drüben aus.
    private var eintragenKnopf: some View {
        Button {
            radOeffnen()
        } label: {
            Label(typ.name, systemImage: "plus")
                .font(.system(size: 13, weight: .semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .foregroundStyle(.white)
                // Nur so breit wie nötig statt über die ganze Zeile – der
                // Ring soll das Bild bestimmen, nicht der Knopf.
                .padding(.horizontal, 16)
                .frame(maxHeight: .infinity)
                .background(typ.farbe, in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(typ.name) eintragen")
    }

    private var ring: some View {
        // Etwas schmaler als vorher (16), damit innen mehr Platz für die
        // Zahl bleibt – auf der 41 mm wurde "von 2.000 ml" sonst geschrumpft.
        let strich: CGFloat = 14

        return ZStack {
            Circle()
                .inset(by: strich / 2)
                .stroke(Color.blue.opacity(0.2), lineWidth: strich)

            Circle()
                .inset(by: strich / 2)
                .trim(from: 0, to: min(heuteML / Double(max(plan.heute, 1)), 1))
                .stroke(
                    LinearGradient(
                        colors: fehlend == 0 ? [.green, .mint] : [.cyan, .blue],
                        startPoint: .topLeading, endPoint: .bottomTrailing
                    ),
                    style: StrokeStyle(lineWidth: strich, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .animation(.spring(duration: 0.4), value: heuteML)

            VStack(spacing: 1) {
                Text(einheit.text(zeigeFehlend ? Double(fehlend) : heuteML, mitEinheit: false))
                    .font(.system(size: 38, weight: .bold, design: .rounded))
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .contentTransition(.numericText())
                    .animation(.snappy, value: heuteML)

                if fehlend == 0 {
                    Label("geschafft", systemImage: "checkmark")
                        .font(.caption2)
                        .foregroundStyle(.green)
                } else {
                    Text(zeigeFehlend ? "noch zu trinken" : "von \(einheit.text(Double(plan.heute)))")
                        .font(.caption2)
                        .foregroundStyle(zeigeFehlend ? .cyan : .secondary)
                        // Ohne das bricht "von 2.000 ml" auf kleinen Uhren um.
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                }
            }
            .padding(16)
        }
        // Quadratisch statt fester Höhe – passt so auf jede Uhrengröße.
        .aspectRatio(1, contentMode: .fit)
        // Ein Tipp zeigt kurz, was heute noch fehlt. Die ganze Kreisfläche
        // ist der Knopf, nicht nur die gezeichneten Striche.
        .contentShape(Circle())
        .onTapGesture {
            guard fehlend > 0 else { return }
            withAnimation(.snappy) { zeigeFehlend.toggle() }
        }
        // Von selbst zurückspringen: Der Ring soll im Ruhezustand immer
        // dasselbe zeigen, sonst rätselt man später, welche Zahl da steht.
        .task(id: zeigeFehlend) {
            guard zeigeFehlend else { return }
            try? await Task.sleep(for: .seconds(2.5))
            guard !Task.isCancelled else { return }
            withAnimation(.snappy) { zeigeFehlend = false }
        }
        .accessibilityElement()
        .accessibilityLabel(fehlend == 0
            ? "Ziel geschafft, \(einheit.text(heuteML)) von \(einheit.text(Double(plan.heute)))"
            : "\(einheit.text(heuteML)) von \(einheit.text(Double(plan.heute))), noch \(einheit.text(Double(fehlend)))")
    }

    // MARK: - Seite 2: eintragen

    private var eintragenSeite: some View {
        ScrollView {
            VStack(spacing: 6) {
                Button {
                    zeigeGetraenkeWahl = true
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: typ.symbol)
                        Text(typ.name)
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    .font(.footnote.weight(.medium))
                }
                .tint(typ.farbe)

                radKnopf

                // Die festen Mengen bewusst klein und mehrspaltig: als volle
                // Zeilen brauchten drei Stück die ganze Seite. So sieht man
                // sechs auf einen Blick, und das Rad darüber bleibt sichtbar.
                //
                // Das seitliche Polster ist kein Zierrat: Knöpfe mit
                // Systemstil rücken von sich aus ein Stück vom Rand ab, ein
                // Raster tut das nicht. Ohne die Angleichung stehen die
                // kleinen Mengen sichtbar weiter außen als alles darüber.
                LazyVGrid(
                    columns: [GridItem(.adaptive(minimum: 44), spacing: 4)],
                    spacing: 4
                ) {
                    ForEach(mengen, id: \.self) { menge in
                        MengenKnopf(menge: menge, einheit: einheit, farbe: typ.farbe) {
                            hinzufuegen(menge)
                        }
                    }
                }
                .padding(.horizontal, kantenAbstand)
                .padding(.top, 2)
            }
            .padding(.horizontal, 2)
        }
    }

    /// Womit ein Raster auf die Breite der Systemknöpfe darüber kommt.
    /// Ermittelt, nicht hergeleitet – watchOS nennt diesen Wert nirgends.
    private let kantenAbstand: CGFloat = 9

    /// Der Weg zum Mengen-Rad. Steht bewusst direkt unter dem Getränk: erst
    /// was, dann wie viel.
    ///
    /// Ohne Zahl auf dem Knopf: Darunter stehen die festen Mengen, und eine
    /// weitere Zahl dazwischen liest sich wie ein siebter Schnellknopf. Hier
    /// geht es aber nicht um eine bestimmte Menge, sondern um jede andere.
    private var radKnopf: some View {
        Button {
            radOeffnen()
        } label: {
            HStack(spacing: 5) {
                Image(systemName: "digitalcrown.arrow.clockwise.fill")
                    .font(.caption2)
                Text("Andere")
                    .font(.body.weight(.semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
            .frame(maxWidth: .infinity, minHeight: 36)
        }
        .buttonStyle(.borderedProminent)
        .tint(typ.farbe)
        .accessibilityLabel("Andere Menge mit der Digital Crown einstellen")
    }

    // MARK: - Seite 3: heutige Einträge

    private var eintraegeSeite: some View {
        Group {
            if heutigeEintraege.isEmpty {
                VStack(spacing: 6) {
                    Image(systemName: "drop")
                        .font(.title2)
                        .foregroundStyle(.secondary)
                    Text("Heute noch nichts")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            } else {
                // Einmal festhalten, was gezeigt wird: Genau diese Liste muss
                // das Wischen später auflösen. Wird sie im Löschen neu
                // berechnet und ist inzwischen etwas vom iPhone eingetroffen,
                // zeigt die Position auf einen anderen Eintrag.
                let gezeigte = heutigeEintraege
                List {
                    ForEach(gezeigte) { eintrag in
                        HStack(spacing: 8) {
                            Image(systemName: eintrag.typ.symbol)
                                .foregroundStyle(eintrag.typ.farbe)
                                .font(.caption)

                            VStack(alignment: .leading, spacing: 0) {
                                Text(einheit.text(Double(eintrag.mengeML)))
                                    .font(.footnote.weight(.medium))
                                Text(eintrag.zeitpunkt, format: .dateTime.hour().minute())
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                        }
                    }
                    .onDelete { loeschen($0, aus: gezeigte) }
                }
            }
        }
    }

    // MARK: - Seite 4: Serie und Durchschnitt

    /// Serie und Schutz kommen vom iPhone – die Uhr hält nur wenige Tage vor
    /// und käme selbst gerechnet immer auf eine zu kleine Zahl. Der Wochen-
    /// schnitt daneben stammt sehr wohl aus ihren eigenen Einträgen: Sieben
    /// Tage hat sie vollständig.
    private var serieSeite: some View {
        let summen = Statistik.summenProTag(alleEintraege)
        let serie = Statistik.serieLautPhone(summen: summen, plan: plan)
        let woche = Statistik.letzteTage(7, summen: summen, plan: plan)
        let schnitt = woche.isEmpty ? 0 : woche.reduce(0) { $0 + $1.ml } / Double(woche.count)

        return ScrollView {
            VStack(spacing: 10) {
                if let serie {
                    kennzahl("flame.fill", .orange,
                             "\(serie.tage)",
                             serie.sicher ? "Tage in Folge" : "Tage in Folge · ungeprüft")
                    kennzahl("snowflake", .cyan,
                             "\(serie.schutzGenutzt)", "Schutz genutzt")
                } else {
                    // Lieber ein Strich als eine Zahl, die zu klein ist.
                    kennzahl("flame.fill", .orange, "–", "Serie: warte aufs iPhone")
                }
                kennzahl("chart.bar.fill", .blue,
                         "\(Int(schnitt))", "Ø ml pro Tag")
            }
            .padding(.horizontal, 2)
        }
    }

    private func kennzahl(_ symbol: String, _ farbe: Color,
                          _ wert: String, _ titel: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: symbol)
                .foregroundStyle(farbe)
                .font(.body)
                .frame(width: 22)

            VStack(alignment: .leading, spacing: 0) {
                Text(wert)
                    .font(.title3.weight(.bold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Text(titel)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            Spacer()
        }
        .padding(.vertical, 6)
        .padding(.horizontal, 10)
        .background(farbe.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
    }

    // MARK: - Getränkeauswahl

    private var getraenkeWahl: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(Getraenk.allCases) { getraenk in
                        Button {
                            typRaw = getraenk.rawValue
                            // Ab jetzt laufen die drei Minuten, in denen diese
                            // Wahl das übliche Getränk übersteuert.
                            typZeit = Date().timeIntervalSinceReferenceDate
                            zeigeGetraenkeWahl = false
                        } label: {
                            HStack {
                                Image(systemName: getraenk.symbol)
                                    .foregroundStyle(getraenk.farbe)
                                Text(getraenk.name)
                                Spacer()
                                if typ == getraenk {
                                    Image(systemName: "checkmark")
                                        .foregroundStyle(.blue)
                                }
                            }
                        }
                    }
                } footer: {
                    // Sonst wundert man sich, warum später wieder etwas
                    // anderes dasteht – und trägt es unbemerkt falsch ein.
                    Text("Die Wahl gilt ein paar Minuten. Danach steht wieder \(uebliches.name) bereit.")
                        .font(.caption2)
                }
            }
            .navigationTitle("Getränk")
        }
    }

    // MARK: - Aktionen

    private func hinzufuegen(_ mengeML: Int) {
        let eintrag = Eintrag(mengeML: mengeML, typ: typ)
        context.insert(eintrag)
        try? context.save()

        // Sofort in die Warteschlange zum iPhone. Ob es gerade erreichbar
        // ist, spielt keine Rolle – das System liefert nach.
        Uhrensync.shared.senden(eintrag)
        Datenspeicher.widgetAktualisieren()
        gemeldet.toggle()
    }

    /// Das Mengen-Rad aufmachen – von beiden Seiten aus derselbe Weg.
    private func radOeffnen() {
        radMenge = startmenge
        zeigeRad = true
    }

    /// Nach dem Zumachen des Rads: Wert und Zeitpunkt festhalten. Ab hier
    /// laufen die 45 Sekunden, in denen `startmenge` diesen Wert zurückholt.
    private func radMerken() {
        kroneMenge = radMenge
        kroneZeit = Date().timeIntervalSinceReferenceDate
    }

    private func loeschen(_ positionen: IndexSet, aus liste: [Eintrag]) {
        let zuLoeschen = positionen.compactMap { liste.indices.contains($0) ? liste[$0] : nil }
        guard !zuLoeschen.isEmpty else { return }

        // Vor dem Löschen melden – danach fehlen die Angaben, aus denen das
        // iPhone erkennt, welcher Eintrag gemeint ist. Die Warteschlange des
        // Systems liefert das auch nach, wenn das Telefon gerade aus ist.
        Uhrensync.shared.loeschungSenden(zuLoeschen)

        for eintrag in zuLoeschen {
            context.delete(eintrag)
        }
        try? context.save()
        Datenspeicher.widgetAktualisieren()
    }
}

#Preview {
    ContentView()
        .modelContainer(for: [Eintrag.self, Zielwert.self], inMemory: true)
}
