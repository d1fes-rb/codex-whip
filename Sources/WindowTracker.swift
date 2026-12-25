import AppKit

let supportedTerminalBundleIDs: Set<String> = [
    "com.mitchellh.ghostty",
    "com.apple.Terminal",
    "com.googlecode.iterm2",
    "dev.warp.Warp-Stable",
    "net.kovidgoyal.kitty",
    "com.github.wez.wezterm",
    "org.alacritty",
    "co.zeit.hyper"
]

struct TerminalTarget: Equatable {
    let windowID: Int
    let frame: CGRect

    func overlayRect() -> CGRect {
        CGRect(
            x: frame.minX + 6,
            y: frame.minY + 6,
            width: max(0, frame.width - 12),
            height: max(0, frame.height - 34)
        )
    }

    func hasOverlay(_ overlayWindowNumber: Int, in windows: [[String: Any]]) -> Bool {
        for item in windows {
            let number = item[kCGWindowNumber as String] as? Int
            if number == windowID { return false }
            if number == overlayWindowNumber { return true }
        }
        return false
    }

    static func primaryScreenHeight() -> CGFloat {
        NSScreen.screens.first(where: { $0.frame.origin == .zero })?.frame.height
            ?? NSScreen.screens.first?.frame.height
            ?? 0
    }

    static func find(_ windows: [[String: Any]], pid: pid_t, mainHeight: CGFloat) -> TerminalTarget? {
        for item in windows {
            guard item[kCGWindowOwnerPID as String] as? pid_t == pid,
                  item[kCGWindowLayer as String] as? Int == 0,
                  let id = item[kCGWindowNumber as String] as? Int,
                  let dict = item[kCGWindowBounds as String] as? NSDictionary,
                  let rect = CGRect(dictionaryRepresentation: dict) else {
                continue
            }
            if let alpha = item[kCGWindowAlpha as String] as? Double, alpha <= 0.01 {
                continue
            }
            guard rect.width >= 160, rect.height >= 100 else { continue }
            let flippedY = mainHeight - rect.maxY
            return TerminalTarget(
                windowID: id,
                frame: CGRect(x: rect.minX, y: flippedY, width: rect.width, height: rect.height)
            )
        }
        return nil
    }
}

final class OverlayPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    static func make(contentView: NSView, clickThrough: Bool, levelOffset: Int = 1) -> OverlayPanel {
        let panel = OverlayPanel(
            contentRect: .zero,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.contentView = contentView
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = false
        panel.ignoresMouseEvents = clickThrough
        panel.hidesOnDeactivate = false
        panel.isExcludedFromWindowsMenu = true
        panel.isReleasedWhenClosed = false
        panel.level = NSWindow.Level(rawValue: NSWindow.Level.normal.rawValue + levelOffset)
        panel.animationBehavior = .none
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
        return panel
    }
}
