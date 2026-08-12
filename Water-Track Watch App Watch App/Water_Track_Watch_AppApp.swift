//
//  Water_Track_Watch_AppApp.swift
//  Water-Track Watch App Watch App
//

import SwiftUI
import SwiftData

@main
struct Water_Track_Watch_AppApp: App {

    @Environment(\.scenePhase) private var phase

    var body: some Scene {
        WindowGroup {
            ContentView()
                // Den Abgleich gleich beim Start anmelden, sonst geht
                // verloren, was ankommt, während die App noch schläft.
                .task { Uhrensync.shared.starten() }
        }
        // Eine Uhr-App wird selten beendet, sie schläft nur. Deshalb bei
        // jedem Aufwachen abholen, was das iPhone hinterlegt hat.
        .onChange(of: phase) { _, neu in
            if neu == .active { Uhrensync.shared.abgleichen() }
        }
        // Der eigentliche Grund, warum bisher nur half, wer die Uhr-App von
        // Hand öffnete: Ohne diese Zeile weckt das System die App bei
        // ankommenden Daten überhaupt nicht. Mit ihr holt sie sich den
        // Stand selbst ab, während das Zifferblatt zu bleibt – knapp
        // bemessene Zeit, daher nur der Abgleich selbst, keine Ansicht.
        .backgroundTask(.watchConnectivity) {
            await Uhrensync.shared.starten()
            await Uhrensync.shared.abgleichen()
        }
        // Dieselbe Datenbank wie das Uhr-Widget – über die App Group.
        // Mit dem iPhone teilt sich die Uhr nichts: das läuft über Uhrensync.
        .modelContainer(Datenspeicher.container)
    }
}
