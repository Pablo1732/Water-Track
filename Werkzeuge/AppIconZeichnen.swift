import AppKit
import ImageIO
import UniformTypeIdentifiers
import CoreGraphics
import Foundation

/// Zeichnet das App-Symbol: ein Wassertropfen aus Glas.
///
/// Der Tropfen ist **durchscheinend**, nicht weiß gefüllt – das ist der
/// eigentliche Unterschied zu einem flachen Symbol. Man sieht den Hintergrund
/// hindurch, oben dünner, unten dichter, und an den Kanten bricht sich das
/// Licht. Erst dadurch wirkt er wie ein Körper und nicht wie ein Aufkleber.
///
/// Gezeichnet wird in Schichten, von hinten nach vorn:
/// Grund, Vignette, Schatten, Glaskörper, Lichtsammlung, Kantenlicht,
/// innerer Schatten, Spiegelung.
enum Stil: String {
    case hell, dunkel, getoent
}

struct Ton {
    let hell: (CGFloat, CGFloat, CGFloat)
    let dunkel: (CGFloat, CGFloat, CGFloat)
    let grau: CGFloat

    func farbe(_ stil: Stil, _ alpha: CGFloat = 1) -> CGColor {
        switch stil {
        case .hell:    CGColor(srgbRed: hell.0, green: hell.1, blue: hell.2, alpha: alpha)
        case .dunkel:  CGColor(srgbRed: dunkel.0, green: dunkel.1, blue: dunkel.2, alpha: alpha)
        case .getoent: CGColor(srgbRed: grau, green: grau, blue: grau, alpha: alpha)
        }
    }
}

// Der Grund ist kräftig und tief – helles Glas braucht etwas, wogegen es steht.
let grundHell  = Ton(hell: (0.16, 0.62, 0.98), dunkel: (0.07, 0.24, 0.48), grau: 0.26)
let grundTief  = Ton(hell: (0.02, 0.24, 0.72), dunkel: (0.01, 0.05, 0.16), grau: 0.06)
let lichtCyan  = Ton(hell: (0.62, 0.94, 1.00), dunkel: (0.48, 0.86, 1.00), grau: 0.97)
let weiss      = Ton(hell: (1, 1, 1), dunkel: (1, 1, 1), grau: 1)

// Der Tropfenkörper – hell, aber nicht kreideweiß: ein Hauch Blau darin
// verbindet ihn mit dem Grund, sonst sieht er aufgeklebt aus.
let koerperHell  = Ton(hell: (1.00, 1.00, 1.00), dunkel: (0.98, 1.00, 1.00), grau: 1.00)
let koerperMitte = Ton(hell: (0.90, 0.97, 1.00), dunkel: (0.86, 0.95, 1.00), grau: 0.92)
let koerperTief  = Ton(hell: (0.66, 0.87, 1.00), dunkel: (0.55, 0.79, 0.99), grau: 0.76)

func verlauf(_ raum: CGColorSpace, _ farben: [CGColor], _ stellen: [CGFloat]) -> CGGradient? {
    CGGradient(colorsSpace: raum, colors: farben as CFArray, locations: stellen)
}

/// Die Tropfenform: unten ein Kreis, oben eine Spitze, dazwischen zwei
/// Kurven, die tangential in den Kreis laufen – so entsteht kein Knick.
func tropfen(mitteX: CGFloat, spitzeY: CGFloat, kreisY: CGFloat, radius: CGFloat) -> CGPath {
    let p = CGMutablePath()
    p.move(to: CGPoint(x: mitteX, y: spitzeY))
    p.addCurve(
        to: CGPoint(x: mitteX + radius, y: kreisY),
        control1: CGPoint(x: mitteX + radius * 0.40, y: spitzeY + (kreisY - spitzeY) * 0.36),
        control2: CGPoint(x: mitteX + radius, y: kreisY - radius * 0.80)
    )
    p.addArc(center: CGPoint(x: mitteX, y: kreisY), radius: radius,
             startAngle: 0, endAngle: .pi, clockwise: false)
    p.addCurve(
        to: CGPoint(x: mitteX, y: spitzeY),
        control1: CGPoint(x: mitteX - radius, y: kreisY - radius * 0.80),
        control2: CGPoint(x: mitteX - radius * 0.40, y: spitzeY + (kreisY - spitzeY) * 0.36)
    )
    p.closeSubpath()
    return p
}

func zeichnen(groesse: Int, stil: Stil, nach pfad: String) {
    let w = CGFloat(groesse)

    guard let raum = CGColorSpace(name: CGColorSpace.sRGB),
          let ctx = CGContext(
            data: nil, width: groesse, height: groesse,
            bitsPerComponent: 8, bytesPerRow: 0, space: raum,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
          ) else { fatalError("Kein Zeichenbereich") }

    ctx.translateBy(x: 0, y: w)
    ctx.scaleBy(x: 1, y: -1)
    ctx.interpolationQuality = .high

    let mitteX = w / 2
    // Etwas höher als die geometrische Mitte: Durch die schmale Spitze wirkt
    // ein mittig gesetzter Tropfen nach unten gerutscht – das Auge wiegt die
    // schwere runde Basis stärker als die leichte Spitze.
    let spitzeY = w * 0.150
    let kreisY = w * 0.580
    let radius = w * 0.245
    let form = tropfen(mitteX: mitteX, spitzeY: spitzeY, kreisY: kreisY, radius: radius)
    let unten = kreisY + radius

    // --- 1. Grund -----------------------------------------------------------
    if let g = verlauf(raum, [grundHell.farbe(stil), grundTief.farbe(stil)], [0, 1]) {
        ctx.drawLinearGradient(g, start: CGPoint(x: w * 0.1, y: 0), end: CGPoint(x: w * 0.9, y: w),
                               options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    }

    // --- 2. Vignette --------------------------------------------------------
    // Zu den Ecken hin abdunkeln. Das lenkt den Blick zur Mitte und lässt die
    // Fläche gewölbt statt bedruckt wirken.
    if let g = verlauf(raum,
                       [CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 0),
                        CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 0.30)],
                       [0.45, 1]) {
        ctx.drawRadialGradient(
            g,
            startCenter: CGPoint(x: mitteX, y: w * 0.42), startRadius: 0,
            endCenter: CGPoint(x: mitteX, y: w * 0.42), endRadius: w * 0.78,
            options: [.drawsAfterEndLocation]
        )
    }

    // --- 2b. Lichtschein hinter dem Tropfen ---------------------------------
    // Ein kaum sichtbarer Hof. Er bettet den Tropfen in den Grund ein – ohne
    // ihn steht er wie ausgeschnitten davor.
    if let g = verlauf(raum,
                       [lichtCyan.farbe(stil, 0.30), lichtCyan.farbe(stil, 0)],
                       [0, 1]) {
        ctx.drawRadialGradient(
            g,
            startCenter: CGPoint(x: mitteX, y: kreisY - radius * 0.2), startRadius: radius * 0.5,
            endCenter: CGPoint(x: mitteX, y: kreisY - radius * 0.2), endRadius: radius * 2.3,
            options: []
        )
    }

    // --- 3. Schatten --------------------------------------------------------
    // Blau statt neutral: Ein grauer Schatten wirkt vor farbigem Grund
    // schmutzig, ein farbiger gehört dazu.
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -w * 0.028),
                  blur: w * 0.085,
                  color: CGColor(srgbRed: 0, green: 0.06, blue: 0.22,
                                 alpha: stil == .getoent ? 0.45 : 0.50))
    ctx.addPath(form)
    ctx.setFillColor(CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 1))
    ctx.fillPath()
    ctx.restoreGState()

    // Ab hier wird alles auf die Tropfenform beschnitten.
    ctx.saveGState()
    ctx.addPath(form)
    ctx.clip()

    // --- 4. Körper ----------------------------------------------------------
    // Drei Stufen von fast weiß zu einem satten Hellblau. Zwei Farben ergäben
    // einen gleichmäßigen Übergang – erst die Mitte bringt die Wölbung.
    if let g = verlauf(raum,
                       [koerperHell.farbe(stil), koerperMitte.farbe(stil), koerperTief.farbe(stil)],
                       [0, 0.48, 1]) {
        ctx.drawLinearGradient(g,
                               start: CGPoint(x: mitteX - radius * 0.4, y: spitzeY),
                               end: CGPoint(x: mitteX + radius * 0.4, y: unten),
                               options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    }

    // --- 5. Lichtsammlung ---------------------------------------------------
    // In einem echten Tropfen bündelt sich das Licht unten zu einem hellen
    // Kern. Ohne den bleibt das Glas leer.
    if let g = verlauf(raum,
                       [lichtCyan.farbe(stil, 0.85), lichtCyan.farbe(stil, 0.35),
                        lichtCyan.farbe(stil, 0)],
                       [0, 0.45, 1]) {
        ctx.drawRadialGradient(
            g,
            startCenter: CGPoint(x: mitteX, y: kreisY + radius * 0.30), startRadius: 0,
            endCenter: CGPoint(x: mitteX, y: kreisY + radius * 0.30), endRadius: radius * 1.05,
            options: []
        )
    }

    // --- 6. Innerer Schatten oben -------------------------------------------
    // Wo das Glas zur Spitze zusammenläuft, ist es am dicksten und dunkelt ab.
    // Zurückhaltend und deutlich blau: Zu kräftig wirkt die Spitze grau und
    // schmutzig statt gläsern – bei Glas dunkelt Dicke ab, sie vergraut nicht.
    if let g = verlauf(raum,
                       [CGColor(srgbRed: 0.10, green: 0.34, blue: 0.62, alpha: 0.16),
                        CGColor(srgbRed: 0.10, green: 0.34, blue: 0.62, alpha: 0)],
                       [0, 1]) {
        ctx.drawLinearGradient(g,
                               start: CGPoint(x: mitteX, y: spitzeY),
                               end: CGPoint(x: mitteX, y: spitzeY + (kreisY - spitzeY) * 0.45),
                               options: [.drawsBeforeStartLocation])
    }

    // --- 7. Spiegelung ------------------------------------------------------
    // Ein schmaler Streifen, der der linken Kontur folgt – dort, wo Licht von
    // oben links auf die Wölbung trifft.
    let spiegel = CGMutablePath()
    spiegel.move(to: CGPoint(x: mitteX - radius * 0.10, y: spitzeY + (kreisY - spitzeY) * 0.20))
    spiegel.addCurve(
        to: CGPoint(x: mitteX - radius * 0.66, y: kreisY + radius * 0.10),
        control1: CGPoint(x: mitteX - radius * 0.46, y: spitzeY + (kreisY - spitzeY) * 0.52),
        control2: CGPoint(x: mitteX - radius * 0.70, y: kreisY - radius * 0.42)
    )
    spiegel.addCurve(
        to: CGPoint(x: mitteX - radius * 0.02, y: spitzeY + (kreisY - spitzeY) * 0.24),
        control1: CGPoint(x: mitteX - radius * 0.42, y: kreisY - radius * 0.34),
        control2: CGPoint(x: mitteX - radius * 0.22, y: spitzeY + (kreisY - spitzeY) * 0.56)
    )
    spiegel.closeSubpath()

    ctx.saveGState()
    ctx.addPath(spiegel)
    ctx.clip()
    // Der Verlauf endet, bevor die Form endet – so läuft der Streifen aus,
    // statt unten mit einer sichtbaren Kante abzubrechen.
    if let g = verlauf(raum,
                       [weiss.farbe(stil, 0.85), weiss.farbe(stil, 0.30), weiss.farbe(stil, 0)],
                       [0, 0.55, 1]) {
        ctx.drawLinearGradient(g,
                               start: CGPoint(x: mitteX - radius * 0.5, y: spitzeY + (kreisY - spitzeY) * 0.15),
                               end: CGPoint(x: mitteX - radius * 0.5, y: kreisY - radius * 0.15),
                               options: [.drawsBeforeStartLocation])
    }
    ctx.restoreGState()

    ctx.restoreGState()   // Beschnitt auf die Tropfenform aufheben

    // --- 8. Kantenlicht -----------------------------------------------------
    // Rundherum, aber nicht gleichmäßig: unten am hellsten, wo sich das Licht
    // im dicken Glas sammelt. Das ist der Zug, an dem man Glas erkennt.
    ctx.saveGState()
    ctx.setLineWidth(w * 0.0135)
    ctx.addPath(form)
    ctx.replacePathWithStrokedPath()
    ctx.clip()
    if let g = verlauf(raum,
                       [weiss.farbe(stil, 0.55), weiss.farbe(stil, 0.22), weiss.farbe(stil, 1.0)],
                       [0, 0.42, 1]) {
        ctx.drawLinearGradient(g,
                               start: CGPoint(x: mitteX, y: spitzeY),
                               end: CGPoint(x: mitteX, y: unten),
                               options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    }
    ctx.restoreGState()

    guard let bild = ctx.makeImage() else { fatalError("Kein Bild") }
    guard let sammlung = CGImageDestinationCreateWithURL(
        URL(fileURLWithPath: pfad) as CFURL, UTType.png.identifier as CFString, 1, nil
    ) else { fatalError("Kein Ziel") }
    CGImageDestinationAddImage(sammlung, bild, nil)
    CGImageDestinationFinalize(sammlung)
}

let args = CommandLine.arguments
guard args.count == 4,
      let groesse = Int(args[1]),
      let stil = Stil(rawValue: args[2]) else {
    print("Aufruf: icon <groesse> <hell|dunkel|getoent> <pfad>")
    exit(1)
}
zeichnen(groesse: groesse, stil: stil, nach: args[3])
