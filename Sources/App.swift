import AppKit

private let cxWhipBundleID = "local.cxwhip.app"
private let cxWhipCommandNotification = Notification.Name("local.cxwhip.cmd")

private enum PrefKey {
    static let preset = "cxwhip.preset"
    static let enabled = "cxwhip.enabled"
    static let showBubbles = "cxwhip.showBubbles"
    static let showWhenIdle = "cxwhip.showWhenIdle"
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
    case mega
    case destroyer
    case airstrike
    case reinforcements
    case duel
    case jurassic
    case impatient
    case normal
    case chill
    case on
    case off
    case status
    case quit

    static func parse(_ arg: String) -> CxWhipCommand? {
        CxWhipCommand(rawValue: arg.lowercased())
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let watcher = CodexWatcher()
    private let director = SceneDirector()
    private let effectsView = EffectsView()
    private let cowboyView = CowboyHitView()
    private var effectsPanel: OverlayPanel!
    private var cowboyPanel: OverlayPanel!

    private var currentTarget: TerminalTarget?
    private var geometryTimer: Timer?
    private var lastGeometryCheck: TimeInterval = 0
    private var lastMouseLocation: NSPoint?
    private var animationTimer: Timer?
    private var animationInterval: TimeInterval = 0
    private var showWhenIdle: Bool = true

    // Relative position of Cowboy's feet inside terminal's overlayRect.
    private var cowboyRelX = ReelArt.defaultX
    private var cowboyRelY = ReelArt.defaultY

    private let cowboySize = CGSize(width: 84, height: 126)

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

        watcher.start { [weak self] activity in
            guard let self = self else { return }
            self.director.updateCodexActivity(activity)
            self.syncAnimationState()
        }
        refreshGeometry()
    }

    private func buildContextMenu() -> NSMenu {
        let menu = NSMenu()
        let titleItem = NSMenuItem(title: statusTitle(), action: nil, keyEquivalent: "")
        titleItem.isEnabled = false
        menu.addItem(titleItem)
        menu.addItem(.separator())

        menu.addItem(NSMenuItem(title: "💥 MEGA ULTRA GIGA WHIP", action: #selector(menuMega), keyEquivalent: ""))
        menu.addItem(NSMenuItem(title: "☢️ ULTIMATE WORLD DESTROYER", action: #selector(menuDestroyer), keyEquivalent: ""))
        menu.addItem(NSMenuItem(title: "📣 Call Reinforcements", action: #selector(menuReinforcements), keyEquivalent: ""))
        menu.addItem(NSMenuItem(title: "✈️ Call Airstrike", action: #selector(menuAirstrike), keyEquivalent: ""))
        menu.addItem(NSMenuItem(title: "🤠 Duel vs Codex", action: #selector(menuDuel), keyEquivalent: ""))
        menu.addItem(NSMenuItem(title: "🦖 Jurassic Whip", action: #selector(menuJurassic), keyEquivalent: ""))
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "⚡ Whip Now", action: #selector(menuWhip), keyEquivalent: ""))
        menu.addItem(NSMenuItem(title: "🎬 Demo All Scenes", action: #selector(menuDemo), keyEquivalent: ""))
        menu.addItem(.separator())

        let autoItem = NSMenuItem(title: "Auto-Whip When Slow", action: #selector(menuToggleAuto), keyEquivalent: "")
        autoItem.state = director.enabled ? .on : .off
        menu.addItem(autoItem)

        let bubblesItem = NSMenuItem(title: "Speech Bubbles", action: #selector(menuToggleBubbles), keyEquivalent: "")
        bubblesItem.state = effectsView.showBubbles ? .on : .off
        menu.addItem(bubblesItem)

        let speedMenu = NSMenu()
        for preset in ThresholdPreset.allCases {
            let item = NSMenuItem(title: preset.rawValue, action: #selector(menuSelectPreset(_:)), keyEquivalent: "")
            item.representedObject = preset
            item.state = preset == director.preset ? .on : .off
            speedMenu.addItem(item)
        }
        let speedRoot = NSMenuItem(title: "Speed", action: nil, keyEquivalent: "")
        speedRoot.submenu = speedMenu
        menu.addItem(speedRoot)

        let idleItem = NSMenuItem(title: "Show When Idle", action: #selector(menuToggleIdle), keyEquivalent: "")
        idleItem.state = showWhenIdle ? .on : .off
        menu.addItem(idleItem)

        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Reset Position", action: #selector(menuResetPosition), keyEquivalent: ""))
        menu.addItem(NSMenuItem(title: "Quit CxWhip", action: #selector(menuQuit), keyEquivalent: ""))
        return menu
    }

    private func statusTitle() -> String {
        if director.isDemoActive { return "Demo Mode" }
        if case .working(let startedAt) = director.codexActivity {
            let secs = max(0, Int(Date().timeIntervalSince(startedAt)))
            return "Codex: Working (\(secs)s)"
        }
        return "Codex: Idle (Right-click Cowboy)"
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
    }

    @objc private func menuToggleBubbles() {
        effectsView.showBubbles.toggle()
        effectsView.needsDisplay = true
        savePreferences()
    }

    @objc private func menuToggleIdle() {
        showWhenIdle.toggle()
        savePreferences()
        syncAnimationState()
    }

    @objc private func menuSelectPreset(_ sender: NSMenuItem) {
        if let preset = sender.representedObject as? ThresholdPreset {
            director.preset = preset
            savePreferences()
        }
    }

    @objc private func menuResetPosition() {
        cowboyRelX = ReelArt.defaultX
        cowboyRelY = ReelArt.defaultY
        savePreferences()
        if let target = currentTarget {
            positionCowboy(in: target.overlayRect())
        }
    }

    @objc private func menuQuit() {
        NSApp.terminate(nil)
    }

    private func loadPreferences() {
        let defaults = UserDefaults.standard
        if let rawPreset = defaults.string(forKey: PrefKey.preset),
           let preset = ThresholdPreset(rawValue: rawPreset) {
            director.preset = preset
        }
        if defaults.object(forKey: PrefKey.enabled) != nil {
            director.enabled = defaults.bool(forKey: PrefKey.enabled)
        }
        if defaults.object(forKey: PrefKey.showBubbles) != nil {
            effectsView.showBubbles = defaults.bool(forKey: PrefKey.showBubbles)
        }
        if defaults.object(forKey: PrefKey.showWhenIdle) != nil {
            showWhenIdle = defaults.bool(forKey: PrefKey.showWhenIdle)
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
        defaults.set(director.enabled, forKey: PrefKey.enabled)
        defaults.set(effectsView.showBubbles, forKey: PrefKey.showBubbles)
        defaults.set(showWhenIdle, forKey: PrefKey.showWhenIdle)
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
        let footX = max(44, min(rect.width - 44, cowboyRelX * rect.width))
        let footY = max(24, min(rect.height - 116, cowboyRelY))
        effectsView.cowboyAnchor = CGPoint(x: footX, y: footY)
        cowboyView.direction = footX < min(210, rect.width * 0.30) ? 1 : -1
        let panelOrigin = CGPoint(x: rect.minX + footX - cowboySize.width * 0.5, y: rect.minY + footY - 12)
        cowboyPanel.setFrame(CGRect(origin: panelOrigin, size: cowboySize), display: false)
    }

    @objc private func handleCommandNotification(_ note: Notification) {
        guard let raw = note.object as? String,
              let cmd = CxWhipCommand.parse(raw) else {
            return
        }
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
            director.preset = .impatient
            savePreferences()
        case .normal:
            director.preset = .normal
            savePreferences()
        case .chill:
            director.preset = .chill
            savePreferences()
        case .on:
            director.enabled = true
            savePreferences()
        case .off:
            director.enabled = false
            savePreferences()
        case .status:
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
      --render-previews <dir>  Write scene previews
      demo            Run all 7 scenes + done
      whip            Classic whip crack
      mega            MEGA ULTRA GIGA WHIP (full-window spiderweb shatter)
      destroyer       ULTIMATE WORLD DESTROYER (orbital meteor + mushroom cloud)
      airstrike       Walkie-talkie + TAKE COVER sprint + 3-bomber airstrike
      reinforcements  10-hat stickman swarm
      duel            Wild West horse duel vs Codex (with tumbleweed!)
      jurassic        Jurassic Whip (Cowboy riding a roaring T-Rex!)
      impatient       Threshold preset (5s / 12s / 20s / 28s / 36s)
      normal          Threshold preset (15s / 30s / 45s / 60s / 75s)
      chill           Threshold preset (30s / 60s / 90s / 110s / 130s)
      on | off        Enable or disable overlay
      status          Show running status, PID, and resolved bundle path
      quit            Stop background CxWhip.app
    """)
}

func sendCommand(_ cmd: CxWhipCommand) {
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
    if cmd != .quit && running.isEmpty {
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
        object: cmd.rawValue,
        userInfo: nil,
        deliverImmediately: true
    )
    print("CxWhip: \(cmd.rawValue)")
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

    // 2. Escalation thresholds & manual/demo director tests
    let director = SceneDirector()
    director.preset = .normal
    let t0 = Date(timeIntervalSince1970: 1000)
    precondition(director.state == .idle && !director.isAnimating)
    director.updateCodexActivity(.working(startedAt: t0), now: t0)
    precondition(director.state == .working(elapsed: 0) && director.isAnimating)
    director.tick(now: t0.addingTimeInterval(15))
    if case .whip = director.state {} else { preconditionFailure("Expected whip at 15s") }
    director.tick(now: t0.addingTimeInterval(30))
    if case .airstrike = director.state {} else { preconditionFailure("Expected airstrike at 30s") }
    director.tick(now: t0.addingTimeInterval(45))
    if case .reinforcements = director.state {} else { preconditionFailure("Expected reinforcements at 45s") }
    director.tick(now: t0.addingTimeInterval(60))
    if case .megaWhip = director.state {} else { preconditionFailure("Expected megaWhip at 60s") }
    director.tick(now: t0.addingTimeInterval(75))
    if case .duel = director.state {} else { preconditionFailure("Expected duel at 75s") }

    director.updateCodexActivity(.completed(at: t0.addingTimeInterval(82)), now: t0.addingTimeInterval(82))
    if case .done(_, let aborted) = director.state, !aborted {} else { preconditionFailure("Expected done") }
    director.tick(now: t0.addingTimeInterval(85))
    precondition(director.state == .idle && !director.isAnimating)

    director.triggerManual(.megaWhip, now: t0.addingTimeInterval(90))
    if case .megaWhip = director.state {} else { preconditionFailure("Expected manual megaWhip") }
    director.startDemo(now: t0.addingTimeInterval(100))
    if case .whip = director.state {} else { preconditionFailure("Expected demo start with whip") }

    // 3. CLI command parsing tests
    precondition(CxWhipCommand.parse("demo") == .demo)
    precondition(CxWhipCommand.parse("MEGA") == .mega)
    precondition(CxWhipCommand.parse("destroyer") == .destroyer)
    precondition(CxWhipCommand.parse("airstrike") == .airstrike)
    precondition(CxWhipCommand.parse("reinforcements") == .reinforcements)
    precondition(CxWhipCommand.parse("duel") == .duel)
    precondition(CxWhipCommand.parse("jurassic") == .jurassic)
    precondition(CxWhipCommand.parse("status") == .status)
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

    print("OK: CxWhip tests passed (parser, watcher recovery, director, CLI, multi-terminal geometry, \(scenes.count) keyframes, \(narrowScenes.count) narrow keyframes)")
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
            if first == "--test" {
                exit(runTests())
            }
            if first == "-h" || first == "--help" || first == "help" {
                printUsage()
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
