//
//  ContentView.swift
//  Water-Track
//
//  Created by Pablo on 10.08.26.
//

import SwiftUI
import SwiftData

/// Eine gerissene Serie, so wie der Hinweisbildschirm sie braucht.
struct SerieVerlust: Identifiable {
    let id = UUID()
    /// Wie lang die Serie war, bevor sie riss.
    let tage: Int
    /// Ob über den Abgleich je Einträge von der Uhr hereinkamen.
    let mitUhr: Bool
}

/// Eine Feier mit allem, was der Bildschirm dafür braucht.
struct Erfolgsfeier: Identifiable {
    let id = UUID()
    let erfolge: [Erfolg]
}

/// Welcher Tab gerade offen ist.
///
/// Als eigener Typ statt einer Zahl, damit man beim Umschalten aus einer
/// anderen Ansicht heraus nicht versehentlich den falschen Tab erwischt.
enum Bereich: Hashable {
    case heute, statistik, erfolge, mehr
}

/// Die Leiste unten mit den vier Tabs. Dazu die beiden Fenster, die sich von
/// selbst melden: die Einrichtung beim ersten Start und der Hinweis, wenn ein
/// Streak-Schutz verbraucht wurde.
struct ContentView: View {

    @Query private var alleEintraege: [Eintrag]
    @Query private var zielwerte: [Zielwert]

    @AppStorage(Schluessel.setupErledigt) private var setupErledigt = false
    /// Der zuletzt *bestätigte* gerettete Tag, als Zeitstempel.
    /// Damit erscheint der Hinweis pro Rettung genau einmal.
    @AppStorage(Schluessel.schutzQuittiert) private var schutzQuittiert = 0.0

    /// Die zuletzt gesehene Serienlänge – Grundlage für "gerissen".
    @AppStorage(Schluessel.letzteSerie) private var letzteSerie = 0

    @State private var bereich: Bereich = .heute
    @State private var zeigeSchutzHinweis = false

    /// Die gerissene Serie – vorhanden heißt: Bildschirm zeigen.
    ///
    /// Bewusst ein Wert und kein Ja/Nein-Schalter mit getrennter Zahl
    /// daneben: Setzt man beides einzeln, baut SwiftUI das Blatt noch mit
    /// dem Stand von davor auf, und die Zahl kommt zu spät an – der
    /// Bildschirm zeigte dann eine Serie von null Tagen.
    @State private var serieVerloren: SerieVerlust?

    /// Die frisch freigeschalteten Abzeichen – Grundlage für den Kringel an
    /// der Tab-Leiste. Bewusst ein Zustand und keine berechnete Eigenschaft:
    /// Die Erfolgsrechnung läuft einmal über die gesamte Historie, das gehört
    /// nicht in jeden Bildaufbau.
    @State private var neueErfolge: [Erfolg] = []

    /// Die Feier, die gerade läuft. Aus demselben Grund ein Wert und kein
    /// Ja/Nein-Schalter wie bei `serieVerloren`: Sonst baut SwiftUI das Blatt
    /// mit dem Stand von davor auf und zeigt eine leere Liste.
    @State private var feier: Erfolgsfeier?

    var body: some View {
        // Einmal je Bildaufbau statt bei jedem Zugriff: Als berechnete
        // Eigenschaft lief die komplette Serienrechnung mehrfach durch,
        // sobald sich am Tab-Gerüst irgendetwas änderte.
        let stand = Statistik.streakStand(
            summen: Statistik.summenProTag(alleEintraege),
            plan: Zielplan(zielwerte)
        )

        return TabView(selection: $bereich) {
            Tab("Heute", systemImage: "drop.fill", value: Bereich.heute) {
                // Die Bindung reicht den offenen Tab weiter, damit die
                // Serien-Anzeige auf der Startseite zur Statistik springen kann.
                HeuteView(bereich: $bereich)
            }
            Tab("Statistik", systemImage: "chart.bar.fill", value: Bereich.statistik) {
                StatistikView()
            }
            Tab("Erfolge", systemImage: "trophy.fill", value: Bereich.erfolge) {
                ErfolgeView()
            }
            // Der rote Kringel an der Tab-Leiste. Bei 0 zeigt SwiftUI von
            // selbst keinen an – es braucht kein eigenes Wenn-Dann.
            .badge(neueErfolge.count)
            Tab("Mehr", systemImage: "gearshape.fill", value: Bereich.mehr) {
                EinstellungenView()
            }
        }
        // Beim allerersten Start einmalig die Einrichtung zeigen.
        .fullScreenCover(isPresented: .constant(!setupErledigt)) {
            SetupView()
        }
        .sheet(isPresented: $zeigeSchutzHinweis) {
            if let tag = stand.letzterGeretteterTag {
                SchutzHinweisView(
                    stand: stand,
                    geretteterTag: tag,
                    // Wird beim Anzeigen frisch gelesen, kommt also nicht aus
                    // dem Ansichtszustand – das Timing-Problem von der
                    // gerissenen Serie gibt es hier nicht.
                    mitUhr: Datenspeicher.uhrLiefertDaten
                )
            }
        }
        .sheet(item: $serieVerloren) { verlust in
            SerieVerlorenView(tage: verlust.tage, mitUhr: verlust.mitUhr)
        }
        .sheet(item: $feier) { lauf in
            ErfolgFeierView(erfolge: lauf.erfolge)
                // Erst beim Zumachen als gesehen vermerken, nicht beim
                // Aufmachen: Wird die App dazwischen abgewürgt, soll die
                // Feier beim nächsten Mal noch einmal kommen statt still
                // verloren zu gehen.
                .onDisappear {
                    Erfolge.gesehenMerken(lauf.erfolge)
                    feier = nil
                    // Neu nachsehen statt einfach zu leeren: Ist während der
                    // Feier noch ein Abzeichen dazugekommen – etwa durch einen
                    // Eintrag von der Uhr –, ginge es sonst unter.
                    erfolgePruefen()
                }
        }
        // Nachsehen, was neu ist – aber nicht bei jedem Bildaufbau, sondern
        // nur, wenn sich an den Daten wirklich etwas geändert hat. Der
        // Fingerabdruck deckt beides ab: neue oder gelöschte Einträge und ein
        // geändertes Tagesziel, das rückwirkend Abzeichen öffnen kann.
        .task(id: erfolgsFingerabdruck) {
            neueErfolge = Erfolge.neue(aus: Erfolge.alle(
                eintraege: alleEintraege, plan: Zielplan(zielwerte)
            ))
            feierZeigenFalls()
        }
        // Und beim Wechsel auf den Tab: Der Kringel führt hin, dort wartet
        // die Feier.
        .onChange(of: bereich) { _, _ in feierZeigenFalls() }
        // Stand vorhin ein anderes Fenster im Weg, hier noch einmal fragen,
        // sobald es zu ist.
        .onChange(of: serieVerloren?.id) { _, _ in feierZeigenFalls() }
        .onChange(of: zeigeSchutzHinweis) { _, _ in feierZeigenFalls() }
        .task {
            // **Erst den Abgleich abwarten.** Was die Uhr gestern Abend ohne
            // Telefon aufgenommen hat, ist beim Start noch nicht da – und ohne
            // diese Zeilen liefe die Prüfung darauf los und meldete eine
            // gerissene Serie, die es nie gab. Der Bildschirm dazu lässt sich
            // nicht zurücknehmen.
            await Uhrensync.shared.ersteRundeAbwarten()

            // Danach frisch nachsehen: Der Stand von oben stammt vom Aufbau
            // der Ansicht und kennt die eben eingetroffenen Einträge nicht.
            let frisch = standJetzt()
            schutzPruefen(frisch)
            seriePruefen(frisch)
            // Den Serienstand ablegen, damit das Widget ihn nicht selbst
            // ausrechnen muss.
            Datenspeicher.serieMerken(frisch.aktuell)
        }
        .onChange(of: stand.aktuell) { _, neu in
            seriePruefen(stand)
            Datenspeicher.serieMerken(neu)
        }
        // Beim Start sind die Daten manchmal noch nicht geladen – zusätzlich
        // prüfen, sobald sich eine neue Rettung ergibt (z. B. nach einem
        // Import oder um Mitternacht).
        .onChange(of: stand.letzterGeretteterTag) { _, _ in schutzPruefen(stand) }
    }

    /// Woran erkannt wird, dass sich für die Erfolge etwas geändert haben
    /// kann: die Zahl der Einträge und die Tagesziele. Ein geändertes Ziel
    /// hat keine neue Anzahl, verschiebt aber, welche Tage als geschafft
    /// gelten – deshalb steht seine Summe mit drin.
    private var erfolgsFingerabdruck: String {
        "\(alleEintraege.count)|\(zielwerte.count)|\(zielwerte.reduce(0) { $0 + $1.zielML })"
    }

    /// Zeigt die Feier, sobald der Erfolge-Tab offen ist und etwas ansteht.
    ///
    /// Nicht sofort beim Freischalten: Wer gerade auf "Heute" trinkt, will
    /// nicht mitten im Eintragen von einem Fenster unterbrochen werden. Der
    /// Kringel zeigt an, dass da etwas ist – die Feier kommt, wenn er hingeht.
    private func feierZeigenFalls() {
        guard setupErledigt, bereich == .erfolge, !neueErfolge.isEmpty, feier == nil else { return }

        // Immer nur ein Fenster auf einmal. Steht gerade der Serien- oder
        // Schutz-Hinweis an, hat der Vorrang – zwei Blätter gleichzeitig kann
        // SwiftUI nicht zeigen, und das zweite fiele stillschweigend aus.
        // Sobald das andere zu ist, wird hier erneut nachgefragt.
        guard serieVerloren == nil, !zeigeSchutzHinweis else { return }

        feier = Erfolgsfeier(erfolge: neueErfolge)
    }

    /// Sieht nach, was neu ist – und zeigt es, falls gerade der richtige
    /// Moment dafür ist.
    private func erfolgePruefen() {
        neueErfolge = Erfolge.neue(aus: Erfolge.alle(
            eintraege: alleEintraege, plan: Zielplan(zielwerte)
        ))
        feierZeigenFalls()
    }

    /// Der Serienstand, direkt aus der Datenbank statt aus dem Ansichtsstand.
    ///
    /// `@Query` liefert, was beim Aufbau der Ansicht galt. Nach einem Abgleich
    /// ist das überholt, und genau darauf darf keine Entscheidung fußen, die
    /// dem Nutzer etwas Falsches anzeigt.
    private func standJetzt() -> StreakStand {
        let context = ModelContext(Datenspeicher.container)
        let eintraege = (try? context.fetch(FetchDescriptor<Eintrag>())) ?? []
        let ziele = (try? context.fetch(FetchDescriptor<Zielwert>())) ?? []
        return Statistik.streakStand(
            summen: Statistik.summenProTag(eintraege),
            plan: Zielplan(ziele)
        )
    }

    /// Ist die Serie seit dem letzten Blick gerissen?
    ///
    /// Erkannt wird das am Vergleich mit dem zuletzt gesehenen Stand – eine
    /// gerissene Serie hinterlässt in den Daten sonst keine Spur, sie ist
    /// einfach nur noch null.
    ///
    /// Der Hinweis kommt bewusst nicht, wenn vorher schon null dastand: Wer
    /// gerade erst anfängt oder ohnehin keine Serie hatte, soll nicht wegen
    /// nichts angesprochen werden.
    private func seriePruefen(_ stand: StreakStand) {
        guard setupErledigt else { return }

        if stand.aktuell == 0, letzteSerie > 0 {
            // Alles, was der Bildschirm braucht, in einem Rutsch – siehe
            // die Anmerkung bei `serieVerloren`.
            serieVerloren = SerieVerlust(
                tage: letzteSerie,
                mitUhr: Datenspeicher.uhrLiefertDaten
            )
        }
        letzteSerie = stand.aktuell
    }

    /// Gab es seit dem letzten Mal eine neue Rettung?
    private func schutzPruefen(_ stand: StreakStand) {
        guard setupErledigt, let letzter = stand.letzterGeretteterTag else { return }
        guard letzter.timeIntervalSince1970 > schutzQuittiert else { return }

        schutzQuittiert = letzter.timeIntervalSince1970
        zeigeSchutzHinweis = true
    }
}

#Preview {
    ContentView()
        .modelContainer(for: [Eintrag.self, Zielwert.self], inMemory: true)
}
