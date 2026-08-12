import Foundation
import UserNotifications

/// Plant die Trink-Erinnerungen – aber nur dann, wenn du wirklich hinterherhinkst.
///
/// Der Trick: Mitteilungen müssen im Voraus geplant werden, sie können zum
/// Zeitpunkt des Klingelns nicht mehr nachrechnen. Also planen wir sie unter
/// der Annahme "ab jetzt trinkt er nichts mehr" – und planen komplett neu,
/// sobald die App geöffnet wird oder ein Eintrag dazukommt. Trinkst du brav,
/// verschwinden die Mitteilungen wieder, bevor sie klingeln.
enum Erinnerungen {

    static func berechtigungAnfragen() async -> Bool {
        do {
            return try await UNUserNotificationCenter.current()
                .requestAuthorization(options: [.alert, .sound, .badge])
        } catch {
            return false
        }
    }

    static func istErlaubt() async -> Bool {
        let status = await UNUserNotificationCenter.current().notificationSettings()
        return status.authorizationStatus == .authorized
            || status.authorizationStatus == .provisional
    }

    /// Sorgt dafür, dass immer nur eine Neuplanung läuft.
    ///
    /// Sie fängt damit an, **alle** wartenden Mitteilungen zu löschen. Laufen
    /// zwei gleichzeitig – beim Öffnen und gleich danach ein Eintrag –, räumt
    /// die zweite weg, was die erste eben angelegt hat, und der Rest ihrer
    /// Planung fehlt. Danach wäre bis zum nächsten Öffnen Ruhe, ohne dass
    /// jemand wüsste warum.
    private static let einzeln = Warteschlange()

    private actor Warteschlange {
        private var laeuft: Task<Void, Never>?

        func anstellen(_ arbeit: @escaping @Sendable () async -> Void) async {
            let vorherige = laeuft
            let neue = Task {
                await vorherige?.value
                await arbeit()
            }
            laeuft = neue
            await neue.value
        }
    }

    /// Löscht alle wartenden Erinnerungen und plant die restlichen Kontrollpunkte
    /// des heutigen Tages neu.
    static func neuPlanen(
        aktiv: Bool,
        staerke: Erinnerungsstaerke,
        vonStunde: Int,
        bisStunde: Int,
        zielML: Int,
        getrunkenML: Double
    ) async {
        await einzeln.anstellen {
            await planen(
                aktiv: aktiv, staerke: staerke,
                vonStunde: vonStunde, bisStunde: bisStunde,
                zielML: zielML, getrunkenML: getrunkenML
            )
        }
    }

    private static func planen(
        aktiv: Bool,
        staerke: Erinnerungsstaerke,
        vonStunde: Int,
        bisStunde: Int,
        zielML: Int,
        getrunkenML: Double
    ) async {
        let zentrale = UNUserNotificationCenter.current()
        zentrale.removeAllPendingNotificationRequests()

        guard aktiv, bisStunde > vonStunde, zielML > 0 else { return }

        let schwelle = Double(zielML) * staerke.schwelleAnteil
        let jetzt = Trinkplan.minutenSeitMitternacht()
        let ende = bisStunde * 60

        // Beim nächsten Kontrollpunkt anfangen, nicht sofort.
        var minute = max(vonStunde * 60, jetzt + staerke.abstandMinuten)
        var anzahl = 0

        while minute <= ende, anzahl < 8 {
            let soll = Trinkplan.sollMenge(
                minuten: minute, zielML: zielML,
                vonStunde: vonStunde, bisStunde: bisStunde
            )
            let rueckstand = soll - getrunkenML

            if rueckstand >= schwelle {
                let fehlend = Int((rueckstand / 50).rounded()) * 50  // auf 50 ml runden
                let inhalt = UNMutableNotificationContent()
                inhalt.title = "Dir fehlen rund \(fehlend) ml"
                // Der Grund wechselt je Tag und Uhrzeit – sonst blendet man
                // die Mitteilung nach ein paar Tagen einfach aus.
                inhalt.body = Motivationstexte.grund(tag: Date(), position: anzahl)
                inhalt.sound = .default
                inhalt.interruptionLevel = .active

                var wann = DateComponents()
                wann.hour = minute / 60
                wann.minute = minute % 60

                let anfrage = UNNotificationRequest(
                    identifier: "rueckstand-\(minute)",
                    content: inhalt,
                    // Nicht wiederholen: morgen wird ohnehin neu gerechnet.
                    trigger: UNCalendarNotificationTrigger(dateMatching: wann, repeats: false)
                )
                try? await zentrale.add(anfrage)
                anzahl += 1
            }

            minute += staerke.abstandMinuten
        }

        // Ein fester Weckruf am nächsten Morgen, damit auch dann etwas kommt,
        // wenn die App den ganzen Tag nicht geöffnet wird.
        await morgenAnstupsen(vonStunde: vonStunde, staerke: staerke)
    }

    /// Ohne diesen Anker würde die App nach einem Tag ohne Öffnen verstummen:
    /// die geplanten Mitteilungen wären abgelaufen, neue gäbe es nicht.
    private static func morgenAnstupsen(vonStunde: Int, staerke: Erinnerungsstaerke) async {
        let inhalt = UNMutableNotificationContent()
        inhalt.title = "Guten Morgen"
        inhalt.body = Motivationstexte.morgengruss(tag: Date())
        inhalt.sound = .default

        var wann = DateComponents()
        wann.hour = vonStunde
        wann.minute = 30

        let anfrage = UNNotificationRequest(
            identifier: "morgen-anker",
            content: inhalt,
            trigger: UNCalendarNotificationTrigger(dateMatching: wann, repeats: true)
        )
        try? await UNUserNotificationCenter.current().add(anfrage)
    }

    static func alleLoeschen() {
        UNUserNotificationCenter.current().removeAllPendingNotificationRequests()
    }
}
