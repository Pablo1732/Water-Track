import SwiftUI

/// Der große Ring auf dem Heute-Bildschirm.
///
/// Diese Ansicht weiß nichts über Getränke oder Datenbanken – sie bekommt
/// nur Zahlen und zeigt sie an. Solche kleinen, dummen Bausteine sind der
/// Trick bei SwiftUI: man kann sie überall wiederverwenden.
struct FortschrittsRing: View {

    let aktuellML: Double
    let zielML: Int
    let einheit: Einheit

    private var fortschritt: Double {
        guard zielML > 0 else { return 0 }
        return min(aktuellML / Double(zielML), 1.0)
    }

    private var prozent: Int {
        guard zielML > 0 else { return 0 }
        return Int((aktuellML / Double(zielML) * 100).rounded())
    }

    private var zielErreicht: Bool { aktuellML >= Double(zielML) }

    private var fehlendML: Double { max(Double(zielML) - aktuellML, 0) }

    private let strichbreite: CGFloat = 22

    /// Ob gerade die Restmenge statt des Getrunkenen in der Mitte steht.
    /// Ein Tipp schaltet um, nach kurzer Zeit springt es von selbst zurück.
    @State private var zeigeFehlend = false

    var body: some View {
        ZStack {
            // "inset" rückt die Kreisbahn um die halbe Strichbreite nach
            // innen. Ohne das zeichnet SwiftUI die Linie mittig auf der Bahn,
            // sie ragt also über den Rahmen hinaus – und wird abgeschnitten,
            // sobald etwas den Bereich begrenzt (etwa der Tages-Blätterer).
            Circle()
                .inset(by: strichbreite / 2)
                .stroke(Color.blue.opacity(0.15), lineWidth: strichbreite)

            Circle()
                .inset(by: strichbreite / 2)
                .trim(from: 0, to: fortschritt)
                .stroke(
                    LinearGradient(
                        colors: zielErreicht ? [.green, .mint] : [.cyan, .blue],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    style: StrokeStyle(lineWidth: strichbreite, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .animation(.spring(duration: 0.5), value: fortschritt)

            VStack(spacing: 1) {
                Text(einheit.text(zeigeFehlend ? fehlendML : aktuellML, mitEinheit: false))
                    .font(.system(size: 44, weight: .bold, design: .rounded))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .contentTransition(.numericText())
                    .animation(.snappy, value: aktuellML)

                Text(zeigeFehlend
                     ? "noch zu trinken"
                     : "von \(einheit.text(Double(zielML)))")
                    .font(.subheadline)
                    .foregroundStyle(zeigeFehlend ? Color.cyan : Color.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)

                if zielErreicht {
                    Label("Ziel geschafft", systemImage: "checkmark.circle.fill")
                        .font(.caption.bold())
                        .foregroundStyle(.green)
                        .padding(.top, 6)
                } else {
                    Text("\(prozent) %")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.tertiary)
                        .padding(.top, 6)
                }
            }
        }
        .frame(width: 230, height: 230)
        // Nur die Kreisfläche reagiert, nicht das umgebende Quadrat – sonst
        // fängt der Ring Tipps ab, die neben ihm landen.
        .contentShape(Circle())
        .onTapGesture {
            guard !zielErreicht else { return }
            withAnimation(.snappy) { zeigeFehlend.toggle() }
        }
        // Von selbst zurück: Im Ruhezustand soll der Ring immer dasselbe
        // zeigen, sonst rätselt man später, welche Zahl da gerade steht.
        .task(id: zeigeFehlend) {
            guard zeigeFehlend else { return }
            try? await Task.sleep(for: .seconds(2.5))
            guard !Task.isCancelled else { return }
            withAnimation(.snappy) { zeigeFehlend = false }
        }
        .accessibilityElement()
        .accessibilityLabel(zielErreicht
            ? "Ziel geschafft, \(einheit.text(aktuellML)) von \(einheit.text(Double(zielML)))"
            : "\(einheit.text(aktuellML)) von \(einheit.text(Double(zielML))), noch \(einheit.text(fehlendML))")
    }
}

#Preview {
    VStack(spacing: 40) {
        FortschrittsRing(aktuellML: 1250, zielML: 2000, einheit: .ml)
        FortschrittsRing(aktuellML: 2100, zielML: 2000, einheit: .ml)
    }
}
