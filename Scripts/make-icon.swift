// Zeichnet das App-Icon (Dodo mit Namensfeld und Schreibmarke) und schreibt alle Größen nach
// App/Resources/Assets.xcassets/AppIcon.appiconset. Der Dodo selbst kommt aus der gemeinsamen Datei
// Scripts/DodoMarke.swift (unverändert aus dodo-marke kopiert, nie hier ändern); hier stehen nur Palette und Zeichen.
// Aufruf im Projektordner:
//   swiftc -O -parse-as-library Scripts/DodoMarke.swift Scripts/make-icon.swift -o /tmp/make-icon && /tmp/make-icon
import AppKit

// Farbe der Fläche: Türkis.
let palette = DodoPalette(gradientTop: 0x5EEAD4, gradientMid: 0x0D9488, gradientBottom: 0x115E59,
                          base: 0x0F766E, wingShade: 0xCCFBF1, eye: 0x134E4A)

// Zeichen: Namensfeld mit Schreibmarke. Maße relativ zum Feld unten rechts.
func nameField(ctx: CGContext, field outer: CGRect) {
    let white = dodoColor(0xFFFFFF)
    let field = CGRect(x: outer.minX + 8, y: outer.minY + 6, width: 330, height: 150)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -8), blur: 22, color: dodoColor(0x000000, 0.28))
    ctx.addPath(CGPath(roundedRect: field, cornerWidth: 34, cornerHeight: 34, transform: nil))
    ctx.setFillColor(white)
    ctx.fillPath()
    ctx.restoreGState()
    ctx.addPath(CGPath(roundedRect: field.insetBy(dx: 5, dy: 5), cornerWidth: 30, cornerHeight: 30, transform: nil))
    ctx.setStrokeColor(dodoColor(0x0D9488))
    ctx.setLineWidth(10)
    ctx.strokePath()
    let letters = NSAttributedString(string: "ab", attributes: [
        .font: NSFont.systemFont(ofSize: 104, weight: .bold),
        .foregroundColor: NSColor(cgColor: dodoColor(0x134E4A))!,
    ])
    let line = CTLineCreateWithAttributedString(letters)
    ctx.textPosition = CGPoint(x: field.minX + 40, y: field.minY + 42)
    CTLineDraw(line, ctx)
    let width = CTLineGetTypographicBounds(line, nil, nil, nil)
    ctx.setFillColor(dodoColor(0xF59E0B))
    ctx.fill(CGRect(x: field.minX + 40 + CGFloat(width) + 16, y: field.minY + 28, width: 14, height: 94))
}

@main
struct MakeIcon {
    static func main() throws {
        let folder = CommandLine.arguments.count > 1
            ? URL(fileURLWithPath: CommandLine.arguments[1])
            : URL(fileURLWithPath: "App/Resources/Assets.xcassets/AppIcon.appiconset")
        try writeDodoAppIconSet(palette: palette, folder: folder, emblem: nameField)
    }
}
