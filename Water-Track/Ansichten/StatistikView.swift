import SwiftUI
import SwiftData
import Charts

/// Zweiter Tab: Diagramm, Streaks, Durchschnitte, Getränke-Verteilung.
struct StatistikView: View {

    @Query(sort: \Eintrag.zeitpunkt, order: .reverse) private var alleEintraege: [Eintrag]
    @Query private var zielwerte: [Zielwert]

    @AppStorage(Schluessel.einheit, store: Datenspeicher.gemeinsameEinstellungen) private var einheitRaw = Einheit.ml.rawValue

    /// Welcher Zeitraum wird gerade angezeigt.
    @State private var zeitraum = 7

    private var einheit: Einheit { Einheit(rawValue: einheitRaw) ?? .ml }

    /// Alles Berechnete auf einen Schlag – einmal pro Zeichnung.
    ///
    /// Vorher waren das lauter berechnete Eigenschaften, und `balkenFarbe`
    /// fragte den Serienstand für *jeden* Balken neu ab. Bei 90 Tagen Ansicht
    /// und einem Jahr Historie lief die Tagesschleife dadurch zehntausende
    /// Male pro Bildaufbau. Gerechnet wird jetzt einmal, das Ergebnis reicht
    /// die Ansicht durch.
    private struct Zahlen {
        let tage: [TagesSumme]
        let stand: StreakStand
        let eintraegeImZeitraum: [Eintrag]
        let durchschnitt: Double
        let zielTage: Int
        let gesamt: Double
    }

    private func rechnen() -> Zahlen {
        let plan = Zielplan(zielwerte)
        let summen = Statistik.summenProTag(alleEintraege)
        let tage = Statistik.letzteTage(zeitraum, summen: summen, plan: plan)
        let gesamt = tage.reduce(0) { $0 + $1.ml }

        return Zahlen(
            tage: tage,
            stand: Statistik.streakStand(summen: summen, plan: plan),
            eintraegeImZeitraum: tage.first.map { erster in
                alleEintraege.filter { $0.zeitpunkt >= erster.datum }
            } ?? [],
            durchschnitt: tage.isEmpty ? 0 : gesamt / Double(tage.count),
            zielTage: tage.filter(\.erreicht).count,
            gesamt: gesamt
        )
    }

    var body: some View {
        let zahlen = rechnen()

        return NavigationStack {
            List {
                diagramm(zahlen)
                kennzahlen(zahlen)
                schutzAbschnitt(zahlen)
                verteilung(zahlen)
            }
            .navigationTitle("Statistik")
            .scrollEdgeEffectStyle(.soft, for: .bottom)
            .listSectionSpacing(.compact)
        }
    }

    // MARK: - Diagramm

    private func diagramm(_ zahlen: Zahlen) -> some View {
        Section {
            Picker("Zeitraum", selection: $zeitraum) {
                Text("7 Tage").tag(7)
                Text("30 Tage").tag(30)
                Text("90 Tage").tag(90)
            }
            .pickerStyle(.segmented)
            .listRowSeparator(.hidden)

            Chart {
                ForEach(zahlen.tage) { tag in
                    BarMark(
                        x: .value("Tag", tag.datum, unit: .day),
                        y: .value("Menge", tag.ml)
                    )
                    .foregroundStyle(balkenFarbe(tag, gerettet: zahlen.stand.geretteteTage))
                    .cornerRadius(3)
                }

                // Die Ziel-Linie folgt der Zielhistorie: hast du dein Ziel
                // irgendwann geändert, macht die Linie an dem Tag eine Stufe.
                ForEach(zahlen.tage) { tag in
                    LineMark(
                        x: .value("Tag", tag.datum, unit: .day),
                        y: .value("Ziel", Double(tag.ziel)),
                        series: .value("Reihe", "ziel")
                    )
                    .foregroundStyle(.orange)
                    .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
                    .interpolationMethod(.stepCenter)
                }
            }
            .frame(height: 200)
            .chartXAxis {
                AxisMarks(values: .stride(by: .day, count: schrittweite)) { _ in
                    AxisGridLine()
                    AxisValueLabel(format: .dateTime.day().month(.defaultDigits))
                }
            }
            .padding(.top, 4)
            .padding(.bottom, 2)
            .listRowSeparator(.hidden)
        }
    }

    /// Erreicht = kräftig, durch Schutz gerettet = türkis, verpasst = blass.
    ///
    /// Bekommt die geretteten Tage übergeben, statt sie sich zu holen: Diese
    /// Funktion läuft einmal je Balken, und der Serienstand kostet jedes Mal
    /// einen Durchlauf über die gesamte Historie.
    private func balkenFarbe(_ tag: TagesSumme, gerettet: Set<Date>) -> Color {
        if tag.erreicht { return .blue }
        if gerettet.contains(tag.datum) { return .cyan.opacity(0.55) }
        return .blue.opacity(0.3)
    }

    /// Bei 90 Tagen wäre jeder Tag als Beschriftung unlesbar – deshalb größere Schritte.
    private var schrittweite: Int {
        switch zeitraum {
        case 7:  1
        case 30: 7
        default: 14
        }
    }

    // MARK: - Kennzahlen

    private func kennzahlen(_ zahlen: Zahlen) -> some View {
        let stand = zahlen.stand
        return Section("Auf einen Blick") {
            kennzahl(
                symbol: stand.perfekt ? "flame.fill" : "snowflake",
                farbe: stand.perfekt ? .orange : .cyan,
                titel: "Aktuelle Serie",
                wert: stand.perfekt
                    ? Statistik.tageText(stand.aktuell)
                    : "\(Statistik.tageText(stand.aktuell)) · \(stand.geretteteInSerie)× gerettet"
            )
            kennzahl(
                symbol: "trophy.fill", farbe: .yellow,
                titel: "Längste Serie",
                wert: Statistik.tageText(stand.laengste)
            )
            kennzahl(
                symbol: "target", farbe: .green,
                titel: "Ziel erreicht",
                wert: "\(zahlen.zielTage) von \(zeitraum) Tagen"
            )
            kennzahl(
                symbol: "chart.bar.fill", farbe: .blue,
                titel: "Ø pro Tag",
                wert: einheit.text(zahlen.durchschnitt)
            )
            kennzahl(
                symbol: "drop.fill", farbe: .cyan,
                titel: "Gesamt im Zeitraum",
                wert: einheit.text(zahlen.gesamt)
            )
            kennzahl(
                symbol: "snowflake", farbe: .cyan,
                titel: "Schutz insgesamt genutzt",
                wert: "\(stand.schutzGenutztGesamt)×"
            )
        }
    }

    /// Eine Zeile der Kennzahlen-Liste. Ausgelagert, damit es nicht fünfmal
    /// derselbe Code ist.
    private func kennzahl(symbol: String, farbe: Color, titel: String, wert: String) -> some View {
        HStack {
            Image(systemName: symbol)
                .foregroundStyle(farbe)
                .frame(width: 26)
            Text(titel)
            Spacer()
            Text(wert)
                .foregroundStyle(.secondary)
        }
    }

    // MARK: - Streak-Schutz

    private func schutzAbschnitt(_ zahlen: Zahlen) -> some View {
        let stand = zahlen.stand
        return Section {
            HStack(spacing: 10) {
                // Drei Plätze, gefüllte sind verfügbar.
                ForEach(0..<StreakStand.maximalerSchutz, id: \.self) { index in
                    Image(systemName: "snowflake")
                        .font(.title2)
                        .foregroundStyle(index < stand.schutzVorrat ? .cyan : .gray.opacity(0.3))
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 2) {
                    Text("\(stand.schutzVorrat) von \(StreakStand.maximalerSchutz)")
                        .font(.body.weight(.medium))
                    if stand.schutzVoll {
                        Text("Vorrat voll")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else {
                        Text("Nächster in \(Statistik.tageTextDativ(stand.tageBisNaechsterSchutz))")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .padding(.vertical, 4)

            if !stand.geretteteTage.isEmpty {
                let gerettetImZeitraum = zahlen.tage.filter { stand.geretteteTage.contains($0.datum) }
                if !gerettetImZeitraum.isEmpty {
                    ForEach(gerettetImZeitraum) { tag in
                        HStack {
                            Image(systemName: "snowflake")
                                .foregroundStyle(.cyan)
                                .frame(width: 26)
                            Text(tag.datum, format: .dateTime.day().month().year())
                            Spacer()
                            Text("gerettet")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
        } header: {
            Text("Streak-Schutz")
        } footer: {
            Text("Alle \(StreakStand.tageProSchutz) perfekten Tage bekommst du einen Schutz, höchstens \(StreakStand.maximalerSchutz) auf Vorrat. Verpasst du einen Tag, springt automatisch einer ein und deine Serie läuft weiter – sie wächst an dem Tag aber nicht.")
        }
    }

    // MARK: - Verteilung nach Getränk

    private func verteilung(_ zahlen: Zahlen) -> some View {
        Section("Was du getrunken hast") {
            let liste = Statistik.nachGetraenk(zahlen.eintraegeImZeitraum)
            let gesamt = liste.reduce(0) { $0 + $1.ml }

            if liste.isEmpty {
                Text("Noch keine Einträge in diesem Zeitraum.")
                    .foregroundStyle(.secondary)
                    .font(.subheadline)
            } else {
                ForEach(liste, id: \.getraenk) { zeile in
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Image(systemName: zeile.getraenk.symbol)
                                .foregroundStyle(zeile.getraenk.farbe)
                                .frame(width: 26)
                            Text(zeile.getraenk.name)
                            Spacer()
                            Text(einheit.text(Double(zeile.ml)))
                                .foregroundStyle(.secondary)
                        }
                        // Ein einfacher Balken: Anteil an der Gesamtmenge.
                        ProgressView(value: Double(zeile.ml), total: Double(max(gesamt, 1)))
                            .tint(zeile.getraenk.farbe)
                    }
                    .padding(.vertical, 2)
                }
            }
        }
    }
}

#Preview {
    StatistikView()
        .modelContainer(for: [Eintrag.self, Zielwert.self], inMemory: true)
}
