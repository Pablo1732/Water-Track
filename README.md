# Water-Track

Trink-Tracker für iPhone und Apple Watch. Alles bleibt auf dem Gerät – kein Konto, kein Server, keine Werbung.

## Was drin ist

- **Tagesziel** aus Gewicht, Bewegung und Klima vorgeschlagen, jederzeit änderbar
- **Serie mit Schutz**: Alle 14 perfekten Tage gibt es einen Schutz, der einen verpassten Tag abfängt (höchstens 3 auf Vorrat)
- **Apple Watch**: eigene App mit Mengen-Rad an der Digital Crown, Komplikation im Smart Stack
- **Widgets** für Home- und Sperrbildschirm, Live Activity am Abend
- **Erinnerungen**, die sich nur melden, wenn man wirklich zurückliegt
- **Apple Health**: schreibt Wasseraufnahme, entfernt sie beim Löschen wieder
- **Statistik** über 7/30/90 Tage, Erfolge, Export und Import als Datei

## Aufbau

Vier Ziele in einem Projekt:

| Ziel | Zweck |
|---|---|
| `Water-Track` | iPhone-App |
| `Water-Track-Widget` | Widget + Live Activity |
| `Water-Track Watch App` | Uhr-App |
| `Water-Track Watch Widget` | Komplikation |

Daten liegen in SwiftData in einer App Group, damit die Widgets mitlesen können. Zwischen iPhone und Uhr gleicht `Uhrensync` über WatchConnectivity ab – zusammenführend, damit nichts verloren geht.

Serie, Streak-Schutz und Erfolge werden **nicht gespeichert**, sondern bei jedem Blick neu aus den Einträgen berechnet. Deshalb stimmt alles wieder, sobald nachgetragene oder verspätet angekommene Einträge da sind.

## Bauen

Xcode 26, iOS 26.5, watchOS 26.5.

Vor dem ersten Bau in Xcode einrichten:

1. **App Groups** bei allen vier Zielen: `group.pablo1732.Water-Track`
2. **HealthKit** beim iPhone-Ziel
3. Signierung auf das eigene Team stellen

## Werkzeuge

`Werkzeuge/AppIconZeichnen.swift` erzeugt das App-Symbol. Anleitung liegt daneben.

## Datenschutz

Siehe [DATENSCHUTZ.md](DATENSCHUTZ.md). Kurz: Es werden keine Daten erhoben oder übertragen.

## Mitarbeiten

[instructions.md](instructions.md) lesen – Sprache, Konventionen und die Fallen, die schon einmal Zeit gekostet haben.
