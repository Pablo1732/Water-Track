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
        // Dieselbe Datenbank wie das Uhr-Widget – über die App Group.
        // Mit dem iPhone teilt sich die Uhr nichts: das läuft über Uhrensync.
        .modelContainer(Datenspeicher.container)
    }
}
