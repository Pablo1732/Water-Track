//
//  Water_TrackApp.swift
//  Water-Track
//
//  Created by Pablo on 10.08.26.
//

import SwiftUI
import SwiftData

@main
struct Water_TrackApp: App {

    @Environment(\.scenePhase) private var phase

    var body: some Scene {
        WindowGroup {
            ContentView()
                // Den Abgleich mit der Uhr anmelden. Muss beim Start
                // passieren, sonst verfällt, was in der Warteschlange liegt.
                .task {
                    // Muss vor der ersten Anzeige laufen: holt eine früher
                    // gewählte Einheit dorthin, wo auch Widgets und Uhr sie
                    // sehen.
                    Datenspeicher.einheitUebernehmen()
                    Uhrensync.shared.starten()
                }
        }
        // Bei jedem Aufwachen abgleichen – hier und nicht in einer einzelnen
        // Ansicht, damit es auch greift, wenn gerade Statistik oder Erfolge
        // offen sind.
        .onChange(of: phase) { _, neu in
            if neu == .active { Uhrensync.shared.abgleichen() }
        }
        // Die Datenbank kommt aus Datenspeicher – die liegt im gemeinsamen
        // Ordner von App und Widget, damit das Widget sie mitlesen kann.
        //
        // Für iCloud-Sync käme dort später "cloudKitDatabase: .automatic"
        // dazu – das braucht aber ein kostenpflichtiges Developer-Konto.
        .modelContainer(Datenspeicher.container)
    }
}
