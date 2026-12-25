import AppKit
import ImageIO

enum Previews {
    static let frames: [(String, SceneState)] = [
        ("01_idle", .idle),
        ("02_whip", .whip(progress: 0.35, caption: "Type, type, type!")),
        ("03_mega_spin", .megaWhip(progress: 0.47)),
        ("04_mega_shatter", .megaWhip(progress: 0.72)),
        ("05_airstrike_cover", .airstrike(progress: 0.21)),
        ("06_airstrike_bombs", .airstrike(progress: 0.66)),
        ("07_reinforcements", .reinforcements(progress: 0.55)),
        ("08_duel_tumbleweed", .duel(progress: 0.41)),
        ("09_duel_disarm", .duel(progress: 0.72)),
        ("10_duel_rules", .duel(progress: 0.83)),
        ("11_destroyer", .destroyer(progress: 0.64)),
        ("12_jurassic", .jurassic(progress: 0.48))
    ]

    static let bounds = CGRect(x: 0, y: 0, width: 900, height: 600)

    static func write(to directory: URL) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        for (name, state) in frames {
            try autoreleasepool {
                let file = directory.appendingPathComponent(name + ".png")
                guard let ctx = CGContext(data: nil, width: 900, height: 600, bitsPerComponent: 8,
                                          bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else {
                    throw CocoaError(.fileWriteUnknown)
                }
                terminal(ctx, bounds: bounds, workingSeconds: 42)
                ReelArt.render(state: state, in: ctx, bounds: bounds,
                               cowboyFeet: pt(bounds.width * ReelArt.defaultX, ReelArt.defaultY))
                guard let frame = ctx.makeImage(),
                      let output = CGImageDestinationCreateWithURL(file as CFURL, "public.png" as CFString, 1, nil) else {
                    throw CocoaError(.fileWriteUnknown)
                }
                CGImageDestinationAddImage(output, frame, nil)
                guard CGImageDestinationFinalize(output) else { throw CocoaError(.fileWriteUnknown) }
                print(file.path)
            }
        }
    }

    static func writeGifFrames(to directory: URL) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let gifBounds = CGRect(x: 0, y: 0, width: 640, height: 400)
        let segments: [(frames: Int, start: Double, end: Double, workingStart: Int, make: (Double) -> SceneState)] = [
            (22, 0.05, 0.95, 15, { .whip(progress: $0, caption: "Type, type, type!") }),
            (28, 0.12, 0.88, 30, { .reinforcements(progress: $0) }),
            (16, 0.25, 0.54, 45, { .megaWhip(progress: $0) }),
            (18, 0.56, 0.92, 48, { .megaWhip(progress: $0) }),
            (36, 0.02, 0.88, 60, { .airstrike(progress: $0) }),
            (40, 0.28, 0.91, 75, { .duel(progress: $0) }),
            (24, 0.16, 0.82, 92, { .jurassic(progress: $0) }),
            (28, 0.10, 0.86, 108, { .destroyer(progress: $0) }),
            (14, 0.05, 0.78, 120, { .done(progress: $0, aborted: false) })
        ]
        var index = 1
        for seg in segments {
            for f in 0..<seg.frames {
                try autoreleasepool {
                    let frac = seg.frames > 1 ? Double(f) / Double(seg.frames - 1) : 0
                    let p = seg.start + (seg.end - seg.start) * frac
                    let workingSecs = seg.workingStart + Int(frac * 4)
                    let file = directory.appendingPathComponent(String(format: "frame_%04d.png", index))
                    index += 1
                    guard let ctx = CGContext(data: nil, width: 640, height: 400, bitsPerComponent: 8,
                                              bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                              bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else {
                        throw CocoaError(.fileWriteUnknown)
                    }
                    terminal(ctx, bounds: gifBounds, workingSeconds: workingSecs)
                    ReelArt.render(state: seg.make(p), in: ctx, bounds: gifBounds,
                                   cowboyFeet: pt(gifBounds.width * ReelArt.defaultX, 56))
                    guard let frame = ctx.makeImage(),
                          let output = CGImageDestinationCreateWithURL(file as CFURL, "public.png" as CFString, 1, nil) else {
                        throw CocoaError(.fileWriteUnknown)
                    }
                    CGImageDestinationAddImage(output, frame, nil)
                    guard CGImageDestinationFinalize(output) else { throw CocoaError(.fileWriteUnknown) }
                }
            }
        }
        print("Wrote \(index - 1) GIF frames to \(directory.path)")
    }

    private static func terminal(_ ctx: CGContext, bounds: CGRect, workingSeconds: Int) {
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
        ctx.setFillColor(color(0x0F1117))
        ctx.fill(bounds)
        let sx = bounds.width / 900.0
        let sy = bounds.height / 600.0
        let dim = 0x858E9E
        let light = 0xCDD3DE
        let green = 0x65D9AA
        let fontSize = 14 * min(sx, sy)
        func line(_ text: String, _ y: CGFloat, _ tint: Int = 0xABB3C1, x: CGFloat = 24, bold: Bool = false) {
            let font = NSFont.monospacedSystemFont(ofSize: fontSize, weight: bold ? .semibold : .regular)
            (text as NSString).draw(at: pt(x * sx, y * sy), withAttributes: [.font: font, .foregroundColor: NSColor(cgColor: color(tint))!])
        }
        func prompt(_ y: CGFloat) {
            ctx.setFillColor(color(0x1C202A))
            ctx.fill(CGRect(x: 14 * sx, y: (y - 10) * sy, width: 872 * sx, height: 38 * sy))
            line("›", y, light, bold: true)
        }
        line("╭───────────────────────────────────────╮", 562, dim)
        line("│                                       │", 542, dim)
        line(">_ OpenAI Codex", 542, light, x: 42, bold: true)
        line("│   model:      gpt-5.4   high          │", 522, dim)
        line("│   directory:  ~/Gits/cx-whip          │", 502, dim)
        line("╰───────────────────────────────────────╯", 482, dim)
        prompt(435)
        line("Speed up the renderer and run the tests.", 435, light, x: 44)
        line("• I'll check where the sprites are loaded, then time the build.", 387, light)
        line("• Explored", 339, green, bold: true)
        line("  └ List Sources", 316, dim)
        line("    Read Renderer.swift, SceneDirector.swift", 294, dim)
        line("• Ran make test", 250, green, bold: true)
        line("  └ Compiling CxWhip…", 228, dim)
        line("    Running scene checks", 206, dim)
        line("• Working (\(workingSeconds)s)", 142, light, bold: true)
        line("· esc to interrupt", 142, dim, x: 162)
        prompt(78)
        line("Ask Codex", 78, dim, x: 44)
        line("  gpt-5.4 high · 86% context left · ~/Gits/cx-whip", 26, dim)
    }
}
