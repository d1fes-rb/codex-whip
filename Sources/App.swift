import AppKit

private let cxWhipBundleID = "local.cxwhip.app"
private let cxWhipCommandNotification = Notification.Name("local.cxwhip.cmd")

private enum PrefKey {
    static let preset = "cxwhip.preset"
    static let customStepSeconds = "cxwhip.customStepSeconds"
    static let enabled = "cxwhip.enabled"
    static let showBubbles = "cxwhip.showBubbles"
    static let showWhenIdle = "cxwhip.showWhenIdle"
    static let onlyWhenCodexRuns = "cxwhip.onlyWhenCodexRuns"
    static let cowboyScale = "cxwhip.cowboyScale"
    static let enabledAutoScenes = "cxwhip.enabledAutoScenes"
    static let relX = "cxwhip.relX"
    static let relY = "cxwhip.relY"
}

func resolveAppBundleURL() -> URL? {
    let fm = FileManager.default
    let bundleURL = Bundle.main.bundleURL
    if bundleURL.pathExtension == "app" && fm.fileExists(atPath: bundleURL.path) {
        return bundleURL
    }
    var execCandidates: [URL] = []
    if let execURL = Bundle.main.executableURL {
        execCandidates.append(execURL.resolvingSymlinksInPath())
    }
    if let arg0 = CommandLine.arguments.first {
        if arg0.contains("/") {
            execCandidates.append(URL(fileURLWithPath: arg0).resolvingSymlinksInPath())
        } else if let pathEnv = ProcessInfo.processInfo.environment["PATH"] {
            for dir in pathEnv.split(separator: ":") {
                let candidate = URL(fileURLWithPath: String(dir)).appendingPathComponent(arg0)
                if fm.isExecutableFile(atPath: candidate.path) {
                    execCandidates.append(candidate.resolvingSymlinksInPath())
                    break
                }
            }
        }
    }
    for exec in execCandidates {
        var candidate = exec
        for _ in 0..<3 {
            candidate = candidate.deletingLastPathComponent()
        }
        if candidate.pathExtension == "app" && fm.fileExists(atPath: candidate.path) {
            return candidate
        }
    }
    let fallbacks = [
        fm.homeDirectoryForCurrentUser.appendingPathComponent("Applications/CxWhip.app"),
        URL(fileURLWithPath: "/Applications/CxWhip.app")
    ]
    return fallbacks.first { fm.fileExists(atPath: $0.path) }
}

enum CxWhipCommand: String, CaseIterable {
    case demo
    case whip
    case reinforcements
    case mega
    case airstrike
    case duel
    case jurassic
    case destroyer
    case impatient
    case normal
    case chill
    case on
    case off
    case pause
    case resume
    case settings
    case status
    case uninstall
    case quit

    static func parse(_ arg: String) -> CxWhipCommand? {
        CxWhipCommand(rawValue: arg.lowercased())
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let watcher = CodexWatcher()
    private let director = SceneDirector()
    private let launchAgent = LaunchAgentManager()
    private let effectsView = EffectsView()
    private let cowboyView = CowboyHitView()
    private var effectsPanel: OverlayPanel!
    private var cowboyPanel: OverlayPanel!
    private var settingsController: SettingsWindowController?

    private var currentTarget: TerminalTarget?
    private var geometryTimer: Timer?
    private var lastGeometryCheck: TimeInterval = 0
    private var lastCodexProcessCheck: TimeInterval = 0
    private var lastCheckedTerminalPID: pid_t = 0
    private var codexRunning = false
    private var lastMouseLocation: NSPoint?
    private var animationTimer: Timer?
    private var animationInterval: TimeInterval = 0
    private var showWhenIdle: Bool = true
    private var onlyWhenCodexRuns: Bool = true
    private var cowboyScale: CowboyScale = .normal

    // Relative position of Cowboy's feet inside terminal's overlayRect.
    private var cowboyRelX = ReelArt.defaultX
    private var cowboyRelY = ReelArt.defaultY

    private var cowboySize: CGSize {
        CGSize(width: round(84 * cowboyScale.factor), height: round(126 * cowboyScale.factor))
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        loadPreferences()
        effectsPanel = OverlayPanel.make(contentView: effectsView, clickThrough: true, levelOffset: 1)
        cowboyPanel = OverlayPanel.make(contentView: cowboyView, clickThrough: false, levelOffset: 2)

        cowboyView.onLeftClick = { [weak self] in
            self?.execute(.whip)
        }
        cowboyView.onDragDelta = { [weak self] dx, dy in
            self?.moveCowboy(dx: dx, dy: dy)
        }
        cowboyView.onDragEnd = { [weak self] in
            self?.savePreferences()
        }
        cowboyView.contextMenuProvider = { [weak self] in
            self?.buildContextMenu() ?? NSMenu()
        }

        DistributedNotificationCenter.default().addObserver(
            self,
            selector: #selector(handleCommandNotification(_:)),
            name: cxWhipCommandNotification,
            object: nil,
            suspensionBehavior: .deliverImmediately
        )

        let ws = NSWorkspace.shared.notificationCenter
        for name in [
            NSWorkspace.didActivateApplicationNotification,
            NSWorkspace.activeSpaceDidChangeNotification,
            NSWorkspace.didWakeNotification
        ] {
            ws.addObserver(self, selector: #selector(refreshGeometry), name: name, object: nil)
        }

        cowboyView.cowboyScale = cowboyScale.factor
        effectsView.cowboyScale = cowboyScale.factor

        watcher.start { [weak self] activity in
            guard let self = self else { return }
            self.lastCodexProcessCheck = 0
            self.director.updateCodexActivity(activity)
            self.syncAnimationState()
        }
        refreshGeometry()
    }

    private func currentSettingsSnapshot() -> SettingsWindowController.Snapshot {
        SettingsWindowController.Snapshot(
            preset: director.preset,
            customStepSeconds: director.customStepSeconds,
            cowboyScale: cowboyScale,
            onlyWhenCodexRuns: onlyWhenCodexRuns,
            showWhenIdle: showWhenIdle,
            showBubbles: effectsView.showBubbles,
            autoWhipEnabled: director.enabled,
            launchAtLogin: launchAgent.isEnabled(),
            enabledAutoScenes: director.enabledAutoScenes,
            isPaused: director.isPaused()
        )
    }

    private func refreshSettingsWindow() {
        settingsController?.refresh(snapshot: currentSettingsSnapshot())
    }

    private func openSettingsWindow() {
        if settingsController == nil {
            let callbacks = SettingsWindowController.Callbacks(
                onPresetChange: { [weak self] preset in
                    guard let self = self else { return }
                    self.director.selectPreset(preset)
                    self.savePreferences()
                    self.refreshSettingsWindow()
                },
                onCustomSpeedChange: { [weak self] seconds in
                    guard let self = self else { return }
                    self.director.setCustomSpeed(seconds)
                    self.savePreferences()
                    self.refreshSettingsWindow()
                },
                onScaleChange: { [weak self] scale in
                    self?.applyCowboyScale(scale)
                },
                onOnlyWhenCodexRunsChange: { [weak self] value in
                    guard let self = self else { return }
                    self.onlyWhenCodexRuns = value
                    self.lastCodexProcessCheck = 0
                    self.savePreferences()
                    self.syncAnimationState()
                    self.refreshSettingsWindow()
                },
                onShowWhenIdleChange: { [weak self] value in
                    guard let self = self else { return }
                    self.showWhenIdle = value
                    self.savePreferences()
                    self.syncAnimationState()
                    self.refreshSettingsWindow()
                },
                onShowBubblesChange: { [weak self] value in
                    guard let self = self else { return }
                    self.effectsView.showBubbles = value
                    self.effectsView.needsDisplay = true
                    self.savePreferences()
                    self.refreshSettingsWindow()
                },
                onAutoWhipChange: { [weak self] value in
                    guard let self = self else { return }
                    self.director.enabled = value
                    self.savePreferences()
                    self.syncAnimationState()
                    self.refreshSettingsWindow()
                },
                onLaunchAtLoginChange: { [weak self] value in
                    self?.setLaunchAtLogin(value)
                },
                onSceneToggle: { [weak self] kind, enabled in
                    guard let self = self else { return }
                    if enabled {
                        self.director.enabledAutoScenes.insert(kind)
                    } else {
                        self.director.enabledAutoScenes.remove(kind)
                    }
                    self.savePreferences()
                    self.refreshSettingsWindow()
                },
                onResetPosition: { [weak self] in
                    self?.menuResetPosition()
                },
                onTogglePause: { [weak self] in
                    self?.menuTogglePause()
                },
                onRunDemo: { [weak self] in
                    self?.execute(.demo)
                },
                onUninstall: { [weak self] in
                    self?.performUninstall(interactive: true)
                }
            )
            settingsController = SettingsWindowController(callbacks: callbacks)
        }
        settingsController?.present(snapshot: currentSettingsSnapshot())
    }

    private func applyCowboyScale(_ scale: CowboyScale) {
        cowboyScale = scale
        cowboyView.cowboyScale = scale.factor
        effectsView.cowboyScale = scale.factor
        savePreferences()
        if let target = currentTarget {
            positionCowboy(in: target.overlayRect())
        }
        effectsView.needsDisplay = true
        refreshSettingsWindow()
    }

    private func setLaunchAtLogin(_ enabled: Bool) {
        let appURL = resolveAppBundleURL() ?? Bundle.main.bundleURL
        let execPath = appURL.appendingPathComponent("Contents/MacOS/CxWhip").path
        do {
            try launchAgent.setEnabled(enabled, executablePath: execPath)
        } catch {
            fputs("LaunchAgent error: \(error)\n", stderr)
        }
        refreshSettingsWindow()
    }

    private func buildContextMenu() -> NSMenu {
        let menu = NSMenu()
        let titleItem = NSMenuItem(title: statusTitle(), action: nil, keyEquivalent: "")
        titleItem.isEnabled = false
        menu.addItem(titleItem)
        menu.addItem(.separator())

        menu.addItem(NSMenuItem(title: "⚡ Whip Now", action: #selector(menuWhip), keyEquivalent: ""))
        menu.addItem(NSMenuItem(title: "📣 Call Reinforcements", action: #selector(menuReinforcements), keyEquivalent: ""))
        menu.addItem(NSMenuItem(title: "💥 MEGA ULTRA GIGA WHIP", action: #selector(menuMega), keyEquivalent: ""))
        menu.addItem(NSMenuItem(title: "✈️ Call Airstrike", action: #selector(menuAirstrike), keyEquivalent: ""))
        menu.addItem(NSMenuItem(title: "🤠 Duel vs Codex", action: #selector(menuDuel), keyEquivalent: ""))
        menu.addItem(NSMenuItem(title: "🦖 Jurassic Whip", action: #selector(menuJurassic), keyEquivalent: ""))
        menu.addItem(NSMenuItem(title: "☢️ ULTIMATE WORLD DESTROYER", action: #selector(menuDestroyer), keyEquivalent: ""))
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "🎬 Demo All Scenes", action: #selector(menuDemo), keyEquivalent: ""))
        let pauseTitle = director.isPaused() ? "Resume Auto-Whip" : "Pause for 30 min"
        menu.addItem(NSMenuItem(title: pauseTitle, action: #selector(menuTogglePause), keyEquivalent: ""))
        menu.addItem(.separator())

        let autoItem = NSMenuItem(title: "Auto-Whip When Slow", action: #selector(menuToggleAuto), keyEquivalent: "")
        autoItem.state = director.enabled ? .on : .off
        menu.addItem(autoItem)

        let onlyCodexItem = NSMenuItem(title: "Only When Codex Runs", action: #selector(menuToggleOnlyCodex), keyEquivalent: "")
        onlyCodexItem.state = onlyWhenCodexRuns ? .on : .off
        menu.addItem(onlyCodexItem)

        let bubblesItem = NSMenuItem(title: "Speech Bubbles", action: #selector(menuToggleBubbles), keyEquivalent: "")
        bubblesItem.state = effectsView.showBubbles ? .on : .off
        menu.addItem(bubblesItem)

        let idleItem = NSMenuItem(title: "Show When Idle", action: #selector(menuToggleIdle), keyEquivalent: "")
        idleItem.state = showWhenIdle ? .on : .off
        menu.addItem(idleItem)

        let loginItem = NSMenuItem(title: "Launch at Login", action: #selector(menuToggleLaunchLogin), keyEquivalent: "")
        loginItem.state = launchAgent.isEnabled() ? .on : .off
        menu.addItem(loginItem)

        let speedMenu = NSMenu()
        for preset in ThresholdPreset.allCases {
            let item = NSMenuItem(title: preset.rawValue, action: #selector(menuSelectPreset(_:)), keyEquivalent: "")
            item.representedObject = preset
            item.state = (director.customStepSeconds == nil && preset == director.preset) ? .on : .off
            speedMenu.addItem(item)
        }
        speedMenu.addItem(.separator())
        if let custom = director.customStepSeconds {
            let info = NSMenuItem(title: "Custom (\(Int(custom))s) — Edit in Settings…", action: #selector(menuSettings), keyEquivalent: "")
            info.state = .on
            speedMenu.addItem(info)
        } else {
            speedMenu.addItem(NSMenuItem(title: "Custom…", action: #selector(menuSettings), keyEquivalent: ""))
        }
        let speedRoot = NSMenuItem(title: "Speed", action: nil, keyEquivalent: "")
        speedRoot.submenu = speedMenu
        menu.addItem(speedRoot)

        let sizeMenu = NSMenu()
        for scale in CowboyScale.allCases {
            let item = NSMenuItem(title: scale.rawValue, action: #selector(menuSelectScale(_:)), keyEquivalent: "")
            item.representedObject = scale
            item.state = scale == cowboyScale ? .on : .off
            sizeMenu.addItem(item)
        }
        let sizeRoot = NSMenuItem(title: "Size", action: nil, keyEquivalent: "")
        sizeRoot.submenu = sizeMenu
        menu.addItem(sizeRoot)

        let scenesMenu = NSMenu()
        for kind in GagKind.allCases {
            let item = NSMenuItem(title: kind.displayName, action: #selector(menuToggleAutoScene(_:)), keyEquivalent: "")
            item.representedObject = kind
            item.state = director.enabledAutoScenes.contains(kind) ? .on : .off
            scenesMenu.addItem(item)
        }
        let scenesRoot = NSMenuItem(title: "Auto-Scenes", action: nil, keyEquivalent: "")
        scenesRoot.submenu = scenesMenu
        menu.addItem(scenesRoot)

        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Settings…", action: #selector(menuSettings), keyEquivalent: ","))
        menu.addItem(NSMenuItem(title: "Reset Position", action: #selector(menuResetPosition), keyEquivalent: ""))
        menu.addItem(NSMenuItem(title: "Quit CxWhip", action: #selector(menuQuit), keyEquivalent: ""))
        return menu
    }

    private func statusTitle() -> String {
        if director.isDemoActive { return "Demo Mode" }
        if director.isPaused() { return "Paused (Right-click to resume)" }
        if case .working(let startedAt) = director.codexActivity {
            let secs = max(0, Int(Date().timeIntervalSince(startedAt)))
            return "Codex: Working (\(secs)s)"
        }
        return codexRunning ? "Codex: Idle (Right-click Cowboy)" : "Codex: Not running"
    }

    @objc private func menuMega() { execute(.mega) }
    @objc private func menuDestroyer() { execute(.destroyer) }
    @objc private func menuAirstrike() { execute(.airstrike) }
    @objc private func menuReinforcements() { execute(.reinforcements) }
    @objc private func menuDuel() { execute(.duel) }
    @objc private func menuJurassic() { execute(.jurassic) }
    @objc private func menuWhip() { execute(.whip) }
    @objc private func menuDemo() { execute(.demo) }

    @objc private func menuToggleAuto() {
        director.enabled.toggle()
        savePreferences()
        syncAnimationState()
        refreshSettingsWindow()
    }

    @objc private func menuToggleOnlyCodex() {
        onlyWhenCodexRuns.toggle()
        lastCodexProcessCheck = 0
        savePreferences()
        syncAnimationState()
        refreshSettingsWindow()
    }

    @objc private func menuToggleBubbles() {
        effectsView.showBubbles.toggle()
        effectsView.needsDisplay = true
        savePreferences()
        refreshSettingsWindow()
    }

    @objc private func menuToggleIdle() {
        showWhenIdle.toggle()
        savePreferences()
        syncAnimationState()
        refreshSettingsWindow()
    }

    @objc private func menuToggleLaunchLogin() {
        setLaunchAtLogin(!launchAgent.isEnabled())
    }

    @objc private func menuTogglePause() {
        if director.isPaused() {
            director.resume()
        } else {
            director.pause(minutes: 30)
        }
        syncAnimationState()
        refreshSettingsWindow()
    }

    @objc private func menuSelectPreset(_ sender: NSMenuItem) {
        if let preset = sender.representedObject as? ThresholdPreset {
            director.selectPreset(preset)
            savePreferences()
            refreshSettingsWindow()
        }
    }

    @objc private func menuSelectScale(_ sender: NSMenuItem) {
        if let scale = sender.representedObject as? CowboyScale {
            applyCowboyScale(scale)
        }
    }

    @objc private func menuToggleAutoScene(_ sender: NSMenuItem) {
        if let kind = sender.representedObject as? GagKind {
            if director.enabledAutoScenes.contains(kind) {
                director.enabledAutoScenes.remove(kind)
            } else {
                director.enabledAutoScenes.insert(kind)
            }
            savePreferences()
            refreshSettingsWindow()
        }
    }

    @objc private func menuSettings() {
        openSettingsWindow()
    }

    @objc private func menuResetPosition() {
        cowboyRelX = ReelArt.defaultX
        cowboyRelY = ReelArt.defaultY
        savePreferences()
        if let target = currentTarget {
            positionCowboy(in: target.overlayRect())
        }
    }

    private func performUninstall(interactive: Bool) {
        if interactive {
            let alert = NSAlert()
            alert.alertStyle = .warning
            alert.messageText = "Uninstall CxWhip?"
            alert.informativeText = "This will quit CxWhip, remove Launch at Login, remove ~/.local/bin/cxwhip, clear saved settings, and move CxWhip.app from Applications to the Trash."
            alert.addButton(withTitle: "Uninstall")
            alert.addButton(withTitle: "Cancel")
            if #available(macOS 12.0, *) {
                alert.buttons.first?.hasDestructiveAction = true
            }
            if alert.runModal() != .alertFirstButtonReturn {
                return
            }
        }
        try? launchAgent.setEnabled(false, executablePath: "")
        let fm = FileManager.default
        let binLink = fm.homeDirectoryForCurrentUser.appendingPathComponent(".local/bin/cxwhip")
        try? fm.removeItem(at: binLink)

        let defaults = UserDefaults.standard
        for key in [
            PrefKey.preset, PrefKey.customStepSeconds, PrefKey.enabled, PrefKey.showBubbles,
            PrefKey.showWhenIdle, PrefKey.onlyWhenCodexRuns,
            PrefKey.cowboyScale, PrefKey.enabledAutoScenes,
            PrefKey.relX, PrefKey.relY
        ] {
            defaults.removeObject(forKey: key)
        }

        if let appURL = resolveAppBundleURL() {
            let stdPath = appURL.standardizedFileURL.path
            let userApps = fm.homeDirectoryForCurrentUser.appendingPathComponent("Applications").standardizedFileURL.path
            if stdPath.hasPrefix(userApps + "/") || stdPath.hasPrefix("/Applications/") {
                try? fm.trashItem(at: appURL, resultingItemURL: nil)
            }
        }
        NSApp.terminate(nil)
    }

    @objc private func menuQuit() {
        NSApp.terminate(nil)
    }

    private func loadPreferences() {
        let defaults = UserDefaults.standard
        if let rawPreset = defaults.string(forKey: PrefKey.preset),
           let preset = ThresholdPreset(rawValue: rawPreset) {
            director.selectPreset(preset)
        }
        let storedCustom = defaults.double(forKey: PrefKey.customStepSeconds)
        if storedCustom >= 3 {
            director.setCustomSpeed(storedCustom)
        }
        if let rawScale = defaults.string(forKey: PrefKey.cowboyScale),
           let scale = CowboyScale(rawValue: rawScale) {
            cowboyScale = scale
        }
        if defaults.object(forKey: PrefKey.enabled) != nil {
            director.enabled = defaults.bool(forKey: PrefKey.enabled)
        }
        if defaults.object(forKey: PrefKey.onlyWhenCodexRuns) != nil {
            onlyWhenCodexRuns = defaults.bool(forKey: PrefKey.onlyWhenCodexRuns)
        }
        if defaults.object(forKey: PrefKey.showBubbles) != nil {
            effectsView.showBubbles = defaults.bool(forKey: PrefKey.showBubbles)
        }
        if defaults.object(forKey: PrefKey.showWhenIdle) != nil {
            showWhenIdle = defaults.bool(forKey: PrefKey.showWhenIdle)
        }
        if let rawScenes = defaults.stringArray(forKey: PrefKey.enabledAutoScenes) {
            director.enabledAutoScenes = Set(rawScenes.compactMap { GagKind(rawValue: $0) })
        }
        if defaults.object(forKey: PrefKey.relX) != nil {
            cowboyRelX = CGFloat(limit(defaults.double(forKey: PrefKey.relX), 0.05, 0.95))
        }
        if defaults.object(forKey: PrefKey.relY) != nil {
            cowboyRelY = CGFloat(limit(defaults.double(forKey: PrefKey.relY), 24, 600))
        }
    }

    private func savePreferences() {
        let defaults = UserDefaults.standard
        defaults.set(director.preset.rawValue, forKey: PrefKey.preset)
        defaults.set(director.customStepSeconds ?? 0, forKey: PrefKey.customStepSeconds)
        defaults.set(cowboyScale.rawValue, forKey: PrefKey.cowboyScale)
        defaults.set(director.enabled, forKey: PrefKey.enabled)
        defaults.set(onlyWhenCodexRuns, forKey: PrefKey.onlyWhenCodexRuns)
        defaults.set(effectsView.showBubbles, forKey: PrefKey.showBubbles)
        defaults.set(showWhenIdle, forKey: PrefKey.showWhenIdle)
        defaults.set(director.enabledAutoScenes.map { $0.rawValue }, forKey: PrefKey.enabledAutoScenes)
        defaults.set(Double(cowboyRelX), forKey: PrefKey.relX)
        defaults.set(Double(cowboyRelY), forKey: PrefKey.relY)
    }

    private func moveCowboy(dx: CGFloat, dy: CGFloat) {
        guard let target = currentTarget else { return }
        let rect = target.overlayRect()
        let curX = cowboyRelX * rect.width + dx
        let curY = cowboyRelY + dy
        let clampedX = max(44, min(rect.width - 44, curX))
        let clampedY = max(24, min(rect.height - 116, curY))
        cowboyRelX = clampedX / max(1, rect.width)
        cowboyRelY = clampedY
        positionCowboy(in: rect)
    }

    private func positionCowboy(in rect: CGRect) {
        let size = cowboySize
        let footX = max(44, min(rect.width - 44, cowboyRelX * rect.width))
        let footY = max(24, min(rect.height - 116 * cowboyScale.factor, cowboyRelY))
        effectsView.cowboyAnchor = CGPoint(x: footX, y: footY)
        cowboyView.direction = footX < min(210, rect.width * 0.30) ? 1 : -1
        let panelOrigin = CGPoint(x: rect.minX + footX - size.width * 0.5, y: rect.minY + footY - 12 * cowboyScale.factor)
        cowboyPanel.setFrame(CGRect(origin: panelOrigin, size: size), display: false)
    }

    @objc private func handleCommandNotification(_ note: Notification) {
        guard let raw = note.object as? String else { return }
        if raw.hasPrefix("speed:") {
            let valueStr = raw.dropFirst("speed:".count)
            if let seconds = Double(valueStr), seconds >= 3, seconds <= 120 {
                DispatchQueue.main.async { [weak self] in
                    guard let self = self else { return }
                    self.director.setCustomSpeed(seconds)
                    self.savePreferences()
                    self.refreshSettingsWindow()
                    self.syncAnimationState()
                }
            }
            return
        }
        guard let cmd = CxWhipCommand.parse(raw) else { return }
        DispatchQueue.main.async { [weak self] in
            self?.execute(cmd)
        }
    }

    private func execute(_ cmd: CxWhipCommand) {
        switch cmd {
        case .demo:
            director.startDemo()
        case .whip:
            director.triggerManual(.whip)
        case .mega:
            director.triggerManual(.megaWhip)
        case .destroyer:
            director.triggerManual(.destroyer)
        case .airstrike:
            director.triggerManual(.airstrike)
        case .reinforcements:
            director.triggerManual(.reinforcements)
        case .duel:
            director.triggerManual(.duel)
        case .jurassic:
            director.triggerManual(.jurassic)
        case .impatient:
            director.selectPreset(.impatient)
            savePreferences()
            refreshSettingsWindow()
        case .normal:
            director.selectPreset(.normal)
            savePreferences()
            refreshSettingsWindow()
        case .chill:
            director.selectPreset(.chill)
            savePreferences()
            refreshSettingsWindow()
        case .on:
            director.enabled = true
            savePreferences()
            refreshSettingsWindow()
        case .off:
            director.enabled = false
            savePreferences()
            refreshSettingsWindow()
        case .pause:
            director.pause(minutes: 30)
            refreshSettingsWindow()
        case .resume:
            director.resume()
            refreshSettingsWindow()
        case .settings:
            openSettingsWindow()
            return
        case .status:
            return
        case .uninstall:
            performUninstall(interactive: false)
            return
        case .quit:
            NSApp.terminate(nil)
            return
        }
        syncAnimationState()
    }

    @objc private func refreshGeometry() {
        guard let front = NSWorkspace.shared.frontmostApplication,
              supportedTerminalBundleIDs.contains(front.bundleIdentifier ?? "") else {
            geometryTimer?.invalidate()
            geometryTimer = nil
            lastCheckedTerminalPID = 0
            hidePanels()
            stopAnimationTimer()
            return
        }

        if geometryTimer == nil {
            let t = Timer.scheduledTimer(withTimeInterval: 0.45, repeats: true) { [weak self] _ in
                guard let self = self else { return }
                // WindowServer snapshots are comparatively expensive. Follow mouse
                // moves promptly and back off while the terminal is stationary.
                let now = ProcessInfo.processInfo.systemUptime
                let mouse = NSEvent.mouseLocation
                guard self.director.isAnimating || mouse != self.lastMouseLocation ||
                      now - self.lastGeometryCheck >= 2 else { return }
                self.lastMouseLocation = mouse
                self.lastGeometryCheck = now
                self.refreshGeometry()
            }
            t.tolerance = 0.10
            geometryTimer = t
        }

        let termPID = front.processIdentifier
        let nowUptime = ProcessInfo.processInfo.systemUptime
        if termPID != lastCheckedTerminalPID || nowUptime - lastCodexProcessCheck >= 1.0 {
            lastCheckedTerminalPID = termPID
            lastCodexProcessCheck = nowUptime
            codexRunning = ProcessMonitor.isInteractiveCodexRunning(inTerminalPID: termPID)
        }

        let allowInThisTerminal = director.isManualGagActive || director.isDemoActive || !onlyWhenCodexRuns || codexRunning
        guard allowInThisTerminal else {
            hidePanels()
            stopAnimationTimer()
            return
        }

        let mainHeight = TerminalTarget.primaryScreenHeight()
        guard mainHeight > 0,
              let windows = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]],
              let target = TerminalTarget.find(windows, pid: front.processIdentifier, mainHeight: mainHeight) else {
            hidePanels()
            stopAnimationTimer()
            return
        }

        let rect = target.overlayRect()
        guard rect.width > 20 && rect.height > 20 else {
            hidePanels()
            stopAnimationTimer()
            return
        }
        if currentTarget != target {
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            effectsPanel.setFrame(rect, display: false)
            effectsView.frame = CGRect(origin: .zero, size: rect.size)
            positionCowboy(in: rect)
            CATransaction.commit()
            currentTarget = target
        }

        if director.isAnimating {
            if !effectsPanel.isVisible || !target.hasOverlay(effectsPanel.windowNumber, in: windows) {
                effectsPanel.orderFrontRegardless()
            }
            cowboyView.shouldDrawCowboy = false
            if !cowboyPanel.isVisible || !target.hasOverlay(cowboyPanel.windowNumber, in: windows) {
                cowboyPanel.orderFrontRegardless()
            }
            syncAnimationTimer()
        } else {
            if effectsPanel.isVisible { effectsPanel.orderOut(nil) }
            stopAnimationTimer()
            if showWhenIdle && director.enabled {
                cowboyView.shouldDrawCowboy = true
                if !cowboyPanel.isVisible || !target.hasOverlay(cowboyPanel.windowNumber, in: windows) {
                    cowboyPanel.orderFrontRegardless()
                }
            } else if cowboyPanel.isVisible {
                cowboyPanel.orderOut(nil)
            }
        }
    }

    private func syncAnimationState() {
        refreshGeometry()
        if director.isAnimating && currentTarget != nil {
            effectsView.sceneState = director.state
            effectsView.needsDisplay = true
        }
    }

    private func hidePanels() {
        if effectsPanel.isVisible { effectsPanel.orderOut(nil) }
        if cowboyPanel.isVisible { cowboyPanel.orderOut(nil) }
        currentTarget = nil
    }

    private func syncAnimationTimer() {
        let desired: TimeInterval = director.isGagActive ? (1.0 / 60.0) : (1.0 / 12.0)
        if animationTimer != nil && abs(animationInterval - desired) <= 0.001 {
            return
        }
        animationTimer?.invalidate()
        animationInterval = desired
        let t = Timer.scheduledTimer(withTimeInterval: desired, repeats: true) { [weak self] _ in
            self?.stepAnimation()
        }
        t.tolerance = desired * 0.25
        animationTimer = t
    }

    private func stopAnimationTimer() {
        animationTimer?.invalidate()
        animationTimer = nil
        animationInterval = 0
    }

    private func stepAnimation() {
        director.tick()
        if !director.isAnimating {
            refreshGeometry()
            return
        }
        syncAnimationTimer()
        effectsView.sceneState = director.state
        effectsView.needsDisplay = true
    }
}

// MARK: - CLI & Entry Point

func printUsage() {
    print("""
    Usage: cxwhip [command]
      --render-previews <dir>    Write scene previews
      --render-gif-frames <dir>  Write animated GIF frames
      demo            Run all 7 scenes + done (Whip → Reinforcements → Mega → Airstrike → Duel → Jurassic → Destroyer)
      whip            Classic whip crack
      reinforcements  10-hat stickman swarm
      mega            MEGA ULTRA GIGA WHIP (full-window spiderweb shatter)
      airstrike       Walkie-talkie + TAKE COVER sprint + 3-bomber airstrike
      duel            Wild West horse duel vs Codex (with tumbleweed!)
      jurassic        Jurassic Whip (Cowboy riding a roaring T-Rex!)
      destroyer       ULTIMATE WORLD DESTROYER (orbital meteor + mushroom cloud)
      impatient       Threshold preset (5s / 12s / 20s / 28s / 36s)
      normal          Threshold preset (15s / 30s / 45s / 60s / 75s)
      chill           Threshold preset (30s / 60s / 90s / 110s / 130s)
      speed <3-120>   Set custom escalation speed in seconds (e.g. 'cxwhip speed 10')
      pause           Pause auto-whip for 30 minutes
      resume          Resume auto-whip immediately
      settings        Open native Settings window
      on | off        Enable or disable overlay
      status          Show running status, PID, and resolved bundle path
      uninstall       Remove LaunchAgent, CLI symlink, prefs, and Applications bundle
      quit            Stop background CxWhip.app
    """)
}

func performCLIUninstall() {
    for app in NSRunningApplication.runningApplications(withBundleIdentifier: cxWhipBundleID) {
        app.terminate()
    }
    Thread.sleep(forTimeInterval: 0.25)
    for app in NSRunningApplication.runningApplications(withBundleIdentifier: cxWhipBundleID) {
        app.forceTerminate()
    }
    let fm = FileManager.default
    let launchAgent = LaunchAgentManager()
    try? launchAgent.setEnabled(false, executablePath: "")
    let binLink = fm.homeDirectoryForCurrentUser.appendingPathComponent(".local/bin/cxwhip")
    try? fm.removeItem(at: binLink)
    let defaults = UserDefaults.standard
    for key in [
        PrefKey.preset, PrefKey.customStepSeconds, PrefKey.enabled, PrefKey.showBubbles,
        PrefKey.showWhenIdle, PrefKey.onlyWhenCodexRuns,
        PrefKey.cowboyScale, PrefKey.enabledAutoScenes,
        PrefKey.relX, PrefKey.relY
    ] {
        defaults.removeObject(forKey: key)
    }
    for candidate in [
        fm.homeDirectoryForCurrentUser.appendingPathComponent("Applications/CxWhip.app"),
        URL(fileURLWithPath: "/Applications/CxWhip.app")
    ] where fm.fileExists(atPath: candidate.path) {
        try? fm.trashItem(at: candidate, resultingItemURL: nil)
    }
    print("CxWhip uninstalled.")
}

func ensureRunningAndPost(_ rawPayload: String, label: String) {
    let running = NSRunningApplication.runningApplications(withBundleIdentifier: cxWhipBundleID)
    if running.isEmpty {
        guard let appURL = resolveAppBundleURL() else {
            fputs("Could not locate CxWhip.app\n", stderr)
            exit(1)
        }
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/usr/bin/open")
        task.arguments = ["-g", appURL.path]
        try? task.run()
        task.waitUntilExit()
        for _ in 0..<40 {
            if let launched = NSRunningApplication.runningApplications(withBundleIdentifier: cxWhipBundleID).first,
               launched.isFinishedLaunching {
                break
            }
            Thread.sleep(forTimeInterval: 0.05)
        }
        Thread.sleep(forTimeInterval: 0.15)
    }
    DistributedNotificationCenter.default().postNotificationName(
        cxWhipCommandNotification,
        object: rawPayload,
        userInfo: nil,
        deliverImmediately: true
    )
    print("CxWhip: \(label)")
}

func sendCommand(_ cmd: CxWhipCommand) {
    if cmd == .uninstall {
        performCLIUninstall()
        return
    }
    let running = NSRunningApplication.runningApplications(withBundleIdentifier: cxWhipBundleID)
    if cmd == .status {
        let bundlePath = resolveAppBundleURL()?.path ?? "not found"
        if let app = running.first {
            print("CxWhip: running (pid \(app.processIdentifier)) — \(bundlePath)")
        } else {
            print("CxWhip: stopped — \(bundlePath)")
        }
        return
    }
    if cmd == .quit {
        DistributedNotificationCenter.default().postNotificationName(
            cxWhipCommandNotification,
            object: cmd.rawValue,
            userInfo: nil,
            deliverImmediately: true
        )
        print("CxWhip: \(cmd.rawValue)")
        return
    }
    ensureRunningAndPost(cmd.rawValue, label: cmd.rawValue)
}

// MARK: - Headless Tests

func runTests() -> Int32 {
    // 1. JSONL parser tests
    var parser = CodexLogParser()
    precondition(CodexLogParser.parseLine("{\"type\":\"event_msg\",\"payload\":{\"type\":\"task_started\"}}") == .started)
    precondition(CodexLogParser.parseLine("{\"type\":\"event_msg\",\"payload\":{\"type\":\"task_complete\"}}") == .completed)
    precondition(CodexLogParser.parseLine("{\"type\":\"event_msg\",\"payload\":{\"type\":\"turn_aborted\"}}") == .aborted)
    precondition(CodexLogParser.parseLine("{\"type\":\"response_item\",\"payload\":{\"type\":\"message\"}}") == nil)
    // False-positive immunity: payload text containing "task_complete" must not end an active turn
    let trickyLine = "{\"timestamp\":\"2026-12-25T01:09:22.000Z\",\"type\":\"event_msg\",\"payload\":{\"type\":\"item_completed\",\"item\":{\"text\":\"if line.contains(\\\"\\\\\\\"task_complete\\\\\\\"\\\") { return .completed }\"}}}"
    precondition(CodexLogParser.parseLine(trickyLine) == nil)
    let chunk = """
    {"type":"event_msg","payload":{"type":"task_started"}}
    {"type":"event_msg","payload":{"type":"token_count"}}
    {"type":"event_msg","payload":{"type":"task_complete"}}
    """
    precondition(parser.ingest(text: chunk) == .completed)
    precondition(parser.lastEvent == .completed)

    // Large rollout (>120 KB) attach test: task_started on line 1 must still be detected
    let tempRoot = FileManager.default.temporaryDirectory.appendingPathComponent("cxwhip_test_\(ProcessInfo.processInfo.processIdentifier)")
    let cal = Calendar(identifier: .gregorian)
    let df = DateFormatter()
    df.calendar = cal
    df.locale = Locale(identifier: "en_US_POSIX")
    df.dateFormat = "yyyy/MM/dd"
    let now = Date()
    let dayDir = tempRoot.appendingPathComponent(df.string(from: now))
    try! FileManager.default.createDirectory(at: dayDir, withIntermediateDirectories: true)
    let rolloutURL = dayDir.appendingPathComponent("rollout-test.jsonl")
    var bigLog = "{\"timestamp\":\"2026-12-25T01:09:16.000Z\",\"type\":\"event_msg\",\"payload\":{\"type\":\"task_started\"}}\n"
    let padPayload = String(repeating: "A", count: 8192)
    for _ in 0..<18 {
        bigLog += "{\"timestamp\":\"2026-12-25T01:09:20.000Z\",\"type\":\"response_item\",\"payload\":{\"type\":\"message\",\"content\":\"\(padPayload)\"}}\n"
    }
    try! bigLog.write(to: rolloutURL, atomically: true, encoding: .utf8)
    let testWatcher = CodexWatcher(sessionsRoot: tempRoot)
    testWatcher.poll(now: now)
    if case .working = testWatcher.activity {} else { preconditionFailure("Expected .working on >120KB rollout") }

    // Stale-mtime recovery: 6 minutes without writes resets .working -> .idle
    testWatcher.poll(now: now.addingTimeInterval(360))
    precondition(testWatcher.activity == .idle, "Expected .idle after stale mtime > 300s")

    // Deleted-file recovery: removing active rollout resets .working -> .idle
    let tempRoot2 = FileManager.default.temporaryDirectory.appendingPathComponent("cxwhip_del_\(ProcessInfo.processInfo.processIdentifier)")
    let dayDir2 = tempRoot2.appendingPathComponent(df.string(from: now))
    try! FileManager.default.createDirectory(at: dayDir2, withIntermediateDirectories: true)
    let rolloutURL2 = dayDir2.appendingPathComponent("rollout-del.jsonl")
    try! "{\"timestamp\":\"2026-12-25T01:09:16.000Z\",\"type\":\"event_msg\",\"payload\":{\"type\":\"task_started\"}}\n".write(to: rolloutURL2, atomically: true, encoding: .utf8)
    let delWatcher = CodexWatcher(sessionsRoot: tempRoot2)
    delWatcher.poll(now: now)
    if case .working = delWatcher.activity {} else { preconditionFailure("Expected .working before delete") }
    try! FileManager.default.removeItem(at: rolloutURL2)
    delWatcher.poll(now: now)
    precondition(delWatcher.activity == .idle, "Expected .idle after active rollout deleted")

    try? FileManager.default.removeItem(at: tempRoot)
    try? FileManager.default.removeItem(at: tempRoot2)

    // 2. Escalation order, auto-scene filtering, pause/resume & manual/demo director tests
    let director = SceneDirector()
    director.preset = .normal
    let t0 = Date(timeIntervalSince1970: 1000)
    precondition(director.state == .idle && !director.isAnimating)
    director.updateCodexActivity(.working(startedAt: t0), now: t0)
    precondition(director.state == .working(elapsed: 0) && director.isAnimating)
    director.tick(now: t0.addingTimeInterval(15))
    if case .whip = director.state {} else { preconditionFailure("Expected whip at 15s") }
    director.tick(now: t0.addingTimeInterval(30))
    if case .reinforcements = director.state {} else { preconditionFailure("Expected reinforcements at 30s") }
    director.tick(now: t0.addingTimeInterval(45))
    if case .megaWhip = director.state {} else { preconditionFailure("Expected megaWhip at 45s") }
    director.tick(now: t0.addingTimeInterval(60))
    if case .airstrike = director.state {} else { preconditionFailure("Expected airstrike at 60s") }
    director.tick(now: t0.addingTimeInterval(75))
    if case .duel = director.state {} else { preconditionFailure("Expected duel at 75s") }

    // Auto-scene filtering skips disabled stage without blocking later stages
    let filterDirector = SceneDirector()
    filterDirector.preset = .impatient
    filterDirector.enabledAutoScenes = [.whip, .megaWhip]
    filterDirector.updateCodexActivity(.working(startedAt: t0), now: t0)
    filterDirector.tick(now: t0.addingTimeInterval(5))
    if case .whip = filterDirector.state {} else { preconditionFailure("Expected whip at 5s") }
    filterDirector.tick(now: t0.addingTimeInterval(12))
    if case .working = filterDirector.state {} else { preconditionFailure("Expected skipped reinforcements at 12s") }
    filterDirector.tick(now: t0.addingTimeInterval(20))
    if case .megaWhip = filterDirector.state {} else { preconditionFailure("Expected megaWhip at 20s") }

    // Pause / resume suppresses auto-whip and restores it cleanly
    let pauseDirector = SceneDirector()
    pauseDirector.preset = .impatient
    pauseDirector.pause(minutes: 30, now: t0)
    precondition(pauseDirector.isPaused(now: t0))
    pauseDirector.updateCodexActivity(.working(startedAt: t0), now: t0.addingTimeInterval(10))
    if case .working = pauseDirector.state {} else { preconditionFailure("Expected .working while paused") }
    pauseDirector.resume(now: t0.addingTimeInterval(10))
    precondition(!pauseDirector.isPaused(now: t0.addingTimeInterval(10)))
    if case .whip = pauseDirector.state {} else { preconditionFailure("Expected whip immediately after resume") }

    director.updateCodexActivity(.completed(at: t0.addingTimeInterval(82)), now: t0.addingTimeInterval(82))
    if case .done(_, let aborted) = director.state, !aborted {} else { preconditionFailure("Expected done") }
    director.tick(now: t0.addingTimeInterval(85))
    precondition(director.state == .idle && !director.isAnimating)

    director.triggerManual(.megaWhip, now: t0.addingTimeInterval(90))
    if case .megaWhip = director.state {} else { preconditionFailure("Expected manual megaWhip") }
    director.startDemo(now: t0.addingTimeInterval(100))
    if case .whip = director.state {} else { preconditionFailure("Expected demo start with whip") }

    // Custom escalation speed (3-120s) + minimum 8s gap + preset reset
    let customDirector = SceneDirector()
    customDirector.setCustomSpeed(10)
    customDirector.updateCodexActivity(.working(startedAt: t0), now: t0)
    customDirector.tick(now: t0.addingTimeInterval(10))
    if case .whip = customDirector.state {} else { preconditionFailure("Expected whip at 10s") }
    customDirector.tick(now: t0.addingTimeInterval(20))
    if case .reinforcements = customDirector.state {} else { preconditionFailure("Expected reinforcements at 20s") }
    customDirector.tick(now: t0.addingTimeInterval(30))
    if case .megaWhip = customDirector.state {} else { preconditionFailure("Expected megaWhip at 30s") }
    customDirector.tick(now: t0.addingTimeInterval(40))
    if case .airstrike = customDirector.state {} else { preconditionFailure("Expected airstrike at 40s") }
    customDirector.tick(now: t0.addingTimeInterval(50))
    if case .duel = customDirector.state {} else { preconditionFailure("Expected duel at 50s") }

    let fastCustom = SceneDirector()
    fastCustom.setCustomSpeed(4)
    precondition(fastCustom.effectiveWhipAt == 4 && fastCustom.effectiveReinforcementsAt == 12)
    fastCustom.selectPreset(.normal)
    precondition(fastCustom.customStepSeconds == nil && fastCustom.effectiveWhipAt == 15)

    // ProcessMonitor & LaunchAgentManager unit tests
    precondition(ProcessMonitor.matchesInteractiveCodex(comm: "codex", tdev: 268435456))
    precondition(!ProcessMonitor.matchesInteractiveCodex(comm: "codex", tdev: -1))
    precondition(!ProcessMonitor.matchesInteractiveCodex(comm: "zsh", tdev: 268435456))

    // Direct ancestry: Codex inside Ghostty (57544) must NOT trigger Terminal.app (30790)
    let directTree: [ProcessEntry] = [
        ProcessEntry(pid: 57544, ppid: 1, comm: "ghostty", tdev: -1),
        ProcessEntry(pid: 93279, ppid: 57544, comm: "login", tdev: 100),
        ProcessEntry(pid: 93280, ppid: 93279, comm: "zsh", tdev: 100),
        ProcessEntry(pid: 30713, ppid: 93280, comm: "bash", tdev: 100),
        ProcessEntry(pid: 30728, ppid: 30713, comm: "codex", tdev: 100),
        ProcessEntry(pid: 30790, ppid: 1, comm: "Terminal", tdev: -1),
        ProcessEntry(pid: 89943, ppid: 30790, comm: "login", tdev: 101),
        ProcessEntry(pid: 30880, ppid: 89943, comm: "zsh", tdev: 101)
    ]
    precondition(ProcessMonitor.isCodexActive(inTerminalPID: 57544, processes: directTree))
    precondition(!ProcessMonitor.isCodexActive(inTerminalPID: 30790, processes: directTree))

    // Multiplexer (tmux): Codex under tmux daemon + client attached inside Ghostty only
    let tmuxTree: [ProcessEntry] = [
        ProcessEntry(pid: 57544, ppid: 1, comm: "ghostty", tdev: -1),
        ProcessEntry(pid: 30790, ppid: 1, comm: "Terminal", tdev: -1),
        ProcessEntry(pid: 500, ppid: 1, comm: "tmux: server", tdev: -1),
        ProcessEntry(pid: 501, ppid: 500, comm: "zsh", tdev: 200),
        ProcessEntry(pid: 502, ppid: 501, comm: "codex", tdev: 200),
        ProcessEntry(pid: 600, ppid: 57544, comm: "tmux", tdev: 100),
        ProcessEntry(pid: 700, ppid: 30790, comm: "zsh", tdev: 101)
    ]
    precondition(ProcessMonitor.isCodexActive(inTerminalPID: 57544, processes: tmuxTree))
    precondition(!ProcessMonitor.isCodexActive(inTerminalPID: 30790, processes: tmuxTree))

    // Background daemon (tdev == -1) must never activate any terminal
    let daemonOnly: [ProcessEntry] = [
        ProcessEntry(pid: 57544, ppid: 1, comm: "ghostty", tdev: -1),
        ProcessEntry(pid: 95061, ppid: 1, comm: "codex", tdev: -1),
        ProcessEntry(pid: 27424, ppid: 95061, comm: "codex", tdev: -1)
    ]
    precondition(!ProcessMonitor.isCodexActive(inTerminalPID: 57544, processes: daemonOnly))

    let tempPlist = FileManager.default.temporaryDirectory
        .appendingPathComponent("cxwhip_agent_\(ProcessInfo.processInfo.processIdentifier)/local.cxwhip.plist")
    let agent = LaunchAgentManager(plistURL: tempPlist)
    precondition(!agent.isEnabled())
    try! agent.setEnabled(true, executablePath: "/Applications/CxWhip.app/Contents/MacOS/CxWhip")
    precondition(agent.isEnabled())
    try! agent.setEnabled(false, executablePath: "/Applications/CxWhip.app/Contents/MacOS/CxWhip")
    precondition(!agent.isEnabled())
    try? FileManager.default.removeItem(at: tempPlist.deletingLastPathComponent())

    // 3. CLI command parsing tests
    precondition(CxWhipCommand.parse("demo") == .demo)
    precondition(CxWhipCommand.parse("MEGA") == .mega)
    precondition(CxWhipCommand.parse("destroyer") == .destroyer)
    precondition(CxWhipCommand.parse("airstrike") == .airstrike)
    precondition(CxWhipCommand.parse("reinforcements") == .reinforcements)
    precondition(CxWhipCommand.parse("duel") == .duel)
    precondition(CxWhipCommand.parse("jurassic") == .jurassic)
    precondition(CxWhipCommand.parse("settings") == .settings)
    precondition(CxWhipCommand.parse("pause") == .pause)
    precondition(CxWhipCommand.parse("resume") == .resume)
    precondition(CxWhipCommand.parse("status") == .status)
    precondition(CxWhipCommand.parse("uninstall") == .uninstall)
    precondition(CxWhipCommand.parse("invalid") == nil)
    if let bundleURL = resolveAppBundleURL() {
        precondition(bundleURL.pathExtension == "app" && FileManager.default.fileExists(atPath: bundleURL.path))
    } else {
        preconditionFailure("Expected resolveAppBundleURL() to locate CxWhip.app")
    }

    // 4. WindowTracker geometry, tiny/invisible filtering, supported terminals & z-order tests
    for required in [
        "com.mitchellh.ghostty",
        "com.apple.Terminal",
        "com.googlecode.iterm2",
        "dev.warp.Warp-Stable",
        "net.kovidgoyal.kitty",
        "com.github.wez.wezterm",
        "org.alacritty"
    ] {
        precondition(supportedTerminalBundleIDs.contains(required), "Missing terminal \(required)")
    }
    let windows: [[String: Any]] = [
        [
            "kCGWindowOwnerPID": Int32(777),
            "kCGWindowNumber": 8,
            "kCGWindowLayer": 0,
            "kCGWindowAlpha": 1.0,
            "kCGWindowBounds": CGRect(x: 10, y: 10, width: 40, height: 30).dictionaryRepresentation
        ],
        [
            "kCGWindowOwnerPID": Int32(777),
            "kCGWindowNumber": 9,
            "kCGWindowLayer": 0,
            "kCGWindowAlpha": 0.0,
            "kCGWindowBounds": CGRect(x: 50, y: 50, width: 800, height: 600).dictionaryRepresentation
        ],
        [
            "kCGWindowOwnerPID": Int32(777),
            "kCGWindowNumber": 10,
            "kCGWindowLayer": 0,
            "kCGWindowAlpha": 1.0,
            "kCGWindowBounds": CGRect(x: 100, y: 40, width: 900, height: 600).dictionaryRepresentation
        ]
    ]
    let target = TerminalTarget.find(windows, pid: 777, mainHeight: 900)!
    precondition(target.windowID == 10 && target.frame.minY == 260 && target.overlayRect().height == 566)
    let overlayWindow: [[String: Any]] = [["kCGWindowNumber": 11]]
    precondition(target.hasOverlay(11, in: overlayWindow + windows))
    precondition(!target.hasOverlay(11, in: windows + overlayWindow))

    // 5. Offscreen rendering of all scenes + idle cowboy
    let scenes: [SceneState] = [
        .idle,
        .working(elapsed: 12),
        .whip(progress: 0.55, caption: "Compile faster!"),
        .megaWhip(progress: 0.35),
        .megaWhip(progress: 0.72),
        .destroyer(progress: 0.12),
        .destroyer(progress: 0.64),
        .airstrike(progress: 0.12),
        .airstrike(progress: 0.22),
        .airstrike(progress: 0.65),
        .reinforcements(progress: 0.55),
        .duel(progress: 0.11),
        .duel(progress: 0.40),
        .duel(progress: 0.62),
        .duel(progress: 0.72),
        .duel(progress: 0.82),
        .jurassic(progress: 0.48),
        .done(progress: 0.30, aborted: true),
        .done(progress: 0.30, aborted: false)
    ]
    let cs = CGColorSpaceCreateDeviceRGB()
    for state in scenes {
        let w = 900, h = 600
        let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                            space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ReelArt.render(state: state, in: ctx, bounds: CGRect(x: 0, y: 0, width: w, height: h), cowboyFeet: CGPoint(x: 640, y: 68))
        let ptr = ctx.data!.assumingMemoryBound(to: UInt8.self)
        var nonZeroAlpha = 0
        for i in stride(from: 3, to: w * h * 4, by: 4) {
            if ptr[i] > 0 { nonZeroAlpha += 1 }
        }
        precondition(nonZeroAlpha > 50, "Expected visible pixels for \(state)")
    }

    // 6. Narrow split-screen stress render (420x380)
    let narrowScenes: [SceneState] = [
        .whip(progress: 0.55, caption: "Move it!"),
        .airstrike(progress: 0.65),
        .reinforcements(progress: 0.55),
        .megaWhip(progress: 0.72),
        .duel(progress: 0.72),
        .jurassic(progress: 0.48),
        .destroyer(progress: 0.64)
    ]
    for state in narrowScenes {
        let w = 420, h = 380
        let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                            space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ReelArt.render(state: state, in: ctx, bounds: CGRect(x: 0, y: 0, width: w, height: h), cowboyFeet: CGPoint(x: 336, y: 68))
        let ptr = ctx.data!.assumingMemoryBound(to: UInt8.self)
        var nonZeroAlpha = 0
        for i in stride(from: 3, to: w * h * 4, by: 4) {
            if ptr[i] > 0 { nonZeroAlpha += 1 }
        }
        precondition(nonZeroAlpha > 50, "Expected visible pixels on narrow window for \(state)")
    }

    // 7. CowboyScale rendering checks (.compact and .large)
    for scale in [CowboyScale.compact, CowboyScale.large] {
        let w = 900, h = 600
        let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                            space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ReelArt.render(state: .whip(progress: 0.55, caption: "Move it!"), in: ctx,
                       bounds: CGRect(x: 0, y: 0, width: w, height: h),
                       cowboyFeet: CGPoint(x: 640, y: 68), cowboyScale: scale.factor)
        let ptr = ctx.data!.assumingMemoryBound(to: UInt8.self)
        var nonZeroAlpha = 0
        for i in stride(from: 3, to: w * h * 4, by: 4) {
            if ptr[i] > 0 { nonZeroAlpha += 1 }
        }
        precondition(nonZeroAlpha > 50, "Expected visible pixels for scale \(scale.rawValue)")
    }

    print("OK: CxWhip tests passed (parser, watcher recovery, director v1.1 order/filter/pause, ProcessMonitor, LaunchAgent, CLI, multi-terminal geometry, \(scenes.count) keyframes, \(narrowScenes.count) narrow keyframes, 2 scale checks)")
    return 0
}

@main
enum CxWhipMain {
    static func main() {
        let args = Array(CommandLine.arguments.dropFirst())
        if let first = args.first {
            if first == "--render-previews" {
                guard args.count == 2 else {
                    fputs("Usage: cxwhip --render-previews <dir>\n", stderr)
                    exit(1)
                }
                do {
                    try Previews.write(to: URL(fileURLWithPath: args[1], isDirectory: true))
                    return
                } catch {
                    fputs("Could not render previews: \(error)\n", stderr)
                    exit(1)
                }
            }
            if first == "--render-gif-frames" {
                guard args.count == 2 else {
                    fputs("Usage: cxwhip --render-gif-frames <dir>\n", stderr)
                    exit(1)
                }
                do {
                    try Previews.writeGifFrames(to: URL(fileURLWithPath: args[1], isDirectory: true))
                    return
                } catch {
                    fputs("Could not render GIF frames: \(error)\n", stderr)
                    exit(1)
                }
            }
            if first == "--test" {
                exit(runTests())
            }
            if first == "-h" || first == "--help" || first == "help" {
                printUsage()
                exit(0)
            }
            if first.lowercased() == "speed" {
                guard args.count == 2, let raw = Double(args[1]) else {
                    fputs("Usage: cxwhip speed <3-120>\n", stderr)
                    exit(1)
                }
                let clamped = Int(max(3, min(120, raw.rounded())))
                ensureRunningAndPost("speed:\(clamped)", label: "speed \(clamped)s")
                exit(0)
            }
            if let cmd = CxWhipCommand.parse(first) {
                sendCommand(cmd)
                exit(0)
            }
            fputs("Unknown command: \(first)\n", stderr)
            printUsage()
            exit(1)
        }

        let currentPID = ProcessInfo.processInfo.processIdentifier
        let existing = NSRunningApplication.runningApplications(withBundleIdentifier: cxWhipBundleID)
            .filter { $0.processIdentifier != currentPID }
        if !existing.isEmpty {
            exit(0)
        }

        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.run()
    }
}
