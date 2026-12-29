import AppKit

let out = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "/tmp/appicon_1024.png"
let side: CGFloat = 1024
let image = NSImage(size: NSSize(width: side, height: side))
image.lockFocus()

let background = NSBezierPath(roundedRect: NSRect(x: 0, y: 0, width: side, height: side),
                              xRadius: 190, yRadius: 190)
NSColor(calibratedRed: 0.085, green: 0.085, blue: 0.095, alpha: 1).setFill()
background.fill()
NSColor.white.withAlphaComponent(0.16).setStroke()
background.lineWidth = 18
background.stroke()

let bars: [(CGFloat, CGFloat, NSColor)] = [
    (0.14, 0.72, NSColor(calibratedRed: 0.2, green: 0.8, blue: 0.4, alpha: 1)),
    (0.35, 0.55, NSColor(calibratedRed: 0.35, green: 0.55, blue: 1.0, alpha: 1)),
    (0.56, 0.88, NSColor(calibratedRed: 0.2, green: 0.8, blue: 0.4, alpha: 1)),
]
for (y, widthFraction, color) in bars {
    let bar = NSBezierPath(
        roundedRect: NSRect(x: 150, y: side * y, width: side * widthFraction, height: 80),
        xRadius: 40, yRadius: 40)
    color.setFill()
    bar.fill()
}

image.unlockFocus()
guard let tiff = image.tiffRepresentation,
      let rep = NSBitmapImageRep(data: tiff),
      let png = rep.representation(using: .png, properties: [:]) else {
    exit(1)
}
try png.write(to: URL(fileURLWithPath: out))
print("wrote \(out)")
