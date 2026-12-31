import AppKit

// Produce a complete macOS iconset from the transparent master, including Retina sizes.
// Keep the face of the icon aligned with the other macOS Dock icons.
let directory = URL(fileURLWithPath: CommandLine.arguments[1])
let source = URL(fileURLWithPath: CommandLine.arguments[2])
guard let bitmap = NSBitmapImageRep(data: try Data(contentsOf: source)),
      bitmap.hasAlpha, bitmap.pixelsWide == bitmap.pixelsHigh, let image = bitmap.cgImage
else { fatalError("Expected a square transparent master") }

func render(_ size: Int) -> Data {
    let pixels = CGFloat(size)
    let space = CGColorSpace(name: CGColorSpace.sRGB)!
    let context = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8,
                            bytesPerRow: 0, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    context.interpolationQuality = .high
    let margin = pixels * 0.019
    let rect = CGRect(x: margin, y: margin + pixels * 0.004, width: pixels - 2*margin, height: pixels - 2*margin)
    context.setShadow(offset: CGSize(width: 0, height: -pixels * 0.012), blur: pixels * 0.021,
                      color: CGColor(gray: 0.05, alpha: 0.23))
    context.draw(image, in: rect)
    let rep = NSBitmapImageRep(cgImage: context.makeImage()!)
    return rep.representation(using: .png, properties: [:])!
}

for n in [16, 32, 128, 256, 512] {
    for scale in 1...2 {
        let name = "icon_\(n)x\(n)" + (scale == 2 ? "@2x" : "") + ".png"
        try render(n * scale).write(to: directory.appendingPathComponent(name))
    }
}
