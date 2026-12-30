import AppKit

let target = URL(filePath: ".build/AppIcon.iconset")
try FileManager.default.createDirectory(at: target, withIntermediateDirectories: true)
for size in [16, 32, 128, 256, 512] {
    for scale in [1,2] {
        let px = size * scale
        let img = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px,
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: img)
        let ctx = NSGraphicsContext.current!.cgContext
        ctx.scaleBy(x: CGFloat(px)/1024, y: CGFloat(px)/1024)
        func plate(_ x: Int, _ y: Int, _ width: Int, _ height: Int, radius: CGFloat, white: CGFloat) {
            NSColor(white: white, alpha: 1).setFill()
            NSBezierPath(roundedRect: NSRect(x:x,y:y,width:width,height:height), xRadius: radius, yRadius: radius).fill()
        }
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0,height: -CGFloat(px)*0.02), blur: CGFloat(px)*0.03)
        plate(94,94,836,836,radius: 185, white: 0.045)
        ctx.restoreGState()
        plate(111,150,802,760,radius: 175, white: 0.25)
        plate(118,157,788,746,radius: 168, white: 0.09)
        NSColor(srgbRed: 0.94, green: 0.12, blue: 0.21, alpha: 1).setFill()
        for i in 0..<3 {
            let x = 225 + i * 165
            let p = NSBezierPath()
            p.move(to: NSPoint(x: x, y: 354))
            p.line(to: NSPoint(x: x+122,y: 745))
            p.line(to: NSPoint(x: x+244,y: 745))
            p.line(to: NSPoint(x: x+122,y: 354))
            p.close()
            p.fill()
        }
        plate(418,247,188,28,radius: 14,white: 0.9)
        NSGraphicsContext.restoreGraphicsState()
        let name = "icon_\(size)x\(size)" + (scale == 2 ? "@2x" : "") + ".png"
        try img.representation(using: .png, properties: [:])!.write(to: target.appending(path: name))
    }
}
