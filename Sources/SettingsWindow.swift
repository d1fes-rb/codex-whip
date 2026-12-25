import AppKit

final class SettingsWindowController: NSWindowController {
    struct Snapshot {
        var preset: ThresholdPreset
        var customStepSeconds: TimeInterval?
        var cowboyScale: CowboyScale
        var onlyWhenCodexRuns: Bool
        var showWhenIdle: Bool
        var showBubbles: Bool
        var autoWhipEnabled: Bool
        var launchAtLogin: Bool
        var enabledAutoScenes: Set<GagKind>
        var isPaused: Bool
    }

    struct Callbacks {
        var onPresetChange: (ThresholdPreset) -> Void
        var onCustomSpeedChange: (TimeInterval) -> Void
        var onScaleChange: (CowboyScale) -> Void
        var onOnlyWhenCodexRunsChange: (Bool) -> Void
        var onShowWhenIdleChange: (Bool) -> Void
        var onShowBubblesChange: (Bool) -> Void
        var onAutoWhipChange: (Bool) -> Void
        var onLaunchAtLoginChange: (Bool) -> Void
        var onSceneToggle: (GagKind, Bool) -> Void
        var onResetPosition: () -> Void
        var onTogglePause: () -> Void
        var onRunDemo: () -> Void
        var onUninstall: () -> Void
    }

    private let callbacks: Callbacks
    private var hasCentered = false

    private let speedSegment = NSSegmentedControl()
    private let customSpeedSlider = NSSlider(value: 15, minValue: 3, maxValue: 120, target: nil, action: nil)
    private let customSpeedValue = NSTextField(labelWithString: "15s")
    private let orderLabel = NSTextField(labelWithString: "")
    private let sizeSegment = NSSegmentedControl()
    private let onlyCodexCheck = NSButton(checkboxWithTitle: "Only show when Codex CLI is running", target: nil, action: nil)
    private let showIdleCheck = NSButton(checkboxWithTitle: "Show cowboy when idle", target: nil, action: nil)
    private let bubblesCheck = NSButton(checkboxWithTitle: "Show speech bubbles", target: nil, action: nil)
    private let autoWhipCheck = NSButton(checkboxWithTitle: "Auto-whip when Codex is slow", target: nil, action: nil)
    private let launchLoginCheck = NSButton(checkboxWithTitle: "Launch at Login", target: nil, action: nil)
    private var sceneChecks: [GagKind: NSButton] = [:]
    private let pauseButton = NSButton(title: "Pause 30 min", target: nil, action: nil)

    init(callbacks: Callbacks) {
        self.callbacks = callbacks
        let win = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 410, height: 568),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        win.title = "CxWhip Settings"
        win.isReleasedWhenClosed = false
        super.init(window: win)
        buildUI()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    func present(snapshot: Snapshot) {
        refresh(snapshot: snapshot)
        if !hasCentered {
            window?.center()
            hasCentered = true
        }
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func refresh(snapshot: Snapshot) {
        let whipAt: TimeInterval
        let reinforcementsAt: TimeInterval
        let megaAt: TimeInterval
        let airstrikeAt: TimeInterval
        let duelAt: TimeInterval
        if let custom = snapshot.customStepSeconds {
            speedSegment.selectedSegment = -1
            let gap = max(custom, 8)
            whipAt = custom
            reinforcementsAt = custom + gap
            megaAt = custom + gap * 2
            airstrikeAt = custom + gap * 3
            duelAt = custom + gap * 4
            customSpeedSlider.doubleValue = custom
            customSpeedValue.stringValue = "\(Int(round(custom)))s"
        } else {
            if let idx = ThresholdPreset.allCases.firstIndex(of: snapshot.preset) {
                speedSegment.selectedSegment = idx
            }
            let p = snapshot.preset
            whipAt = p.whipAt
            reinforcementsAt = p.reinforcementsAt
            megaAt = p.megaWhipAt
            airstrikeAt = p.airstrikeAt
            duelAt = p.duelAt
            customSpeedSlider.doubleValue = p.whipAt
            customSpeedValue.stringValue = "\(Int(round(p.whipAt)))s"
        }
        orderLabel.stringValue = "Whip \(Int(whipAt))s → Reinforcements \(Int(reinforcementsAt))s → Mega \(Int(megaAt))s → Airstrike \(Int(airstrikeAt))s → Duel \(Int(duelAt))s"

        if let idx = CowboyScale.allCases.firstIndex(of: snapshot.cowboyScale) {
            sizeSegment.selectedSegment = idx
        }
        onlyCodexCheck.state = snapshot.onlyWhenCodexRuns ? .on : .off
        showIdleCheck.state = snapshot.showWhenIdle ? .on : .off
        bubblesCheck.state = snapshot.showBubbles ? .on : .off
        autoWhipCheck.state = snapshot.autoWhipEnabled ? .on : .off
        launchLoginCheck.state = snapshot.launchAtLogin ? .on : .off
        for (kind, button) in sceneChecks {
            button.state = snapshot.enabledAutoScenes.contains(kind) ? .on : .off
        }
        pauseButton.title = snapshot.isPaused ? "Resume" : "Pause 30 min"
    }

    private func buildUI() {
        guard let content = window?.contentView else { return }

        let root = NSStackView()
        root.orientation = .vertical
        root.alignment = .leading
        root.spacing = 14
        root.edgeInsets = NSEdgeInsets(top: 18, left: 20, bottom: 18, right: 20)
        root.translatesAutoresizingMaskIntoConstraints = false
        content.addSubview(root)

        NSLayoutConstraint.activate([
            root.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            root.trailingAnchor.constraint(equalTo: content.trailingAnchor),
            root.topAnchor.constraint(equalTo: content.topAnchor),
            root.bottomAnchor.constraint(lessThanOrEqualTo: content.bottomAnchor)
        ])

        // 1. Escalation Speed
        let speedHeader = makeSectionLabel("Escalation Speed")
        speedSegment.segmentCount = ThresholdPreset.allCases.count
        speedSegment.segmentStyle = .rounded
        speedSegment.trackingMode = .selectOne
        for (i, preset) in ThresholdPreset.allCases.enumerated() {
            speedSegment.setLabel(preset.rawValue, forSegment: i)
            speedSegment.setWidth(120, forSegment: i)
        }
        speedSegment.target = self
        speedSegment.action = #selector(speedChanged)

        let customLabel = NSTextField(labelWithString: "Custom:")
        customLabel.font = NSFont.systemFont(ofSize: 11.5)
        customLabel.textColor = .secondaryLabelColor
        customSpeedSlider.isContinuous = true
        customSpeedSlider.target = self
        customSpeedSlider.action = #selector(customSpeedChanged)
        customSpeedSlider.translatesAutoresizingMaskIntoConstraints = false
        customSpeedSlider.widthAnchor.constraint(equalToConstant: 245).isActive = true

        customSpeedValue.font = NSFont.monospacedDigitSystemFont(ofSize: 11.5, weight: .semibold)
        customSpeedValue.alignment = .right
        customSpeedValue.translatesAutoresizingMaskIntoConstraints = false
        customSpeedValue.widthAnchor.constraint(equalToConstant: 44).isActive = true

        let customRow = NSStackView(views: [customLabel, customSpeedSlider, customSpeedValue])
        customRow.orientation = .horizontal
        customRow.alignment = .centerY
        customRow.spacing = 8

        orderLabel.font = NSFont.systemFont(ofSize: 10.5)
        orderLabel.textColor = .secondaryLabelColor
        orderLabel.lineBreakMode = .byWordWrapping
        orderLabel.preferredMaxLayoutWidth = 370

        let speedStack = NSStackView(views: [speedHeader, speedSegment, customRow, orderLabel])
        speedStack.orientation = .vertical
        speedStack.alignment = .leading
        speedStack.spacing = 6
        root.addArrangedSubview(speedStack)

        // 2. Cowboy Size
        let sizeHeader = makeSectionLabel("Cowboy Size")
        sizeSegment.segmentCount = CowboyScale.allCases.count
        sizeSegment.segmentStyle = .rounded
        sizeSegment.trackingMode = .selectOne
        for (i, scale) in CowboyScale.allCases.enumerated() {
            sizeSegment.setLabel(scale.shortLabel, forSegment: i)
            sizeSegment.setWidth(120, forSegment: i)
        }
        sizeSegment.target = self
        sizeSegment.action = #selector(sizeChanged)

        let sizeStack = NSStackView(views: [sizeHeader, sizeSegment])
        sizeStack.orientation = .vertical
        sizeStack.alignment = .leading
        sizeStack.spacing = 6
        root.addArrangedSubview(sizeStack)

        // 3. Behavior
        let behaviorHeader = makeSectionLabel("Behavior")
        onlyCodexCheck.target = self; onlyCodexCheck.action = #selector(onlyCodexToggled)
        showIdleCheck.target = self; showIdleCheck.action = #selector(showIdleToggled)
        bubblesCheck.target = self; bubblesCheck.action = #selector(bubblesToggled)
        autoWhipCheck.target = self; autoWhipCheck.action = #selector(autoWhipToggled)
        launchLoginCheck.target = self; launchLoginCheck.action = #selector(launchLoginToggled)

        let behaviorStack = NSStackView(views: [
            behaviorHeader, onlyCodexCheck, showIdleCheck, bubblesCheck, autoWhipCheck, launchLoginCheck
        ])
        behaviorStack.orientation = .vertical
        behaviorStack.alignment = .leading
        behaviorStack.spacing = 6
        root.addArrangedSubview(behaviorStack)

        // 4. Auto-Scenes (2-column grid)
        let scenesHeader = makeSectionLabel("Auto-Scenes")
        let allKinds = GagKind.allCases
        var rows: [[NSView]] = []
        for idx in stride(from: 0, to: allKinds.count, by: 2) {
            let leftKind = allKinds[idx]
            let leftBtn = makeSceneCheck(leftKind, tag: idx)
            if idx + 1 < allKinds.count {
                let rightKind = allKinds[idx + 1]
                let rightBtn = makeSceneCheck(rightKind, tag: idx + 1)
                rows.append([leftBtn, rightBtn])
            } else {
                rows.append([leftBtn, NSGridCell.emptyContentView])
            }
        }
        let grid = NSGridView(views: rows)
        grid.rowSpacing = 6
        grid.columnSpacing = 24
        grid.column(at: 0).width = 175
        grid.column(at: 1).width = 175

        let scenesStack = NSStackView(views: [scenesHeader, grid])
        scenesStack.orientation = .vertical
        scenesStack.alignment = .leading
        scenesStack.spacing = 6
        root.addArrangedSubview(scenesStack)

        // Divider + Action Footer
        let divider = NSBox()
        divider.boxType = .separator
        divider.translatesAutoresizingMaskIntoConstraints = false
        divider.widthAnchor.constraint(equalToConstant: 370).isActive = true
        root.addArrangedSubview(divider)

        let resetBtn = NSButton(title: "Reset Position", target: self, action: #selector(resetClicked))
        pauseButton.target = self
        pauseButton.action = #selector(pauseClicked)
        let demoBtn = NSButton(title: "Run Demo", target: self, action: #selector(demoClicked))
        demoBtn.bezelStyle = .rounded
        demoBtn.keyEquivalent = "\r"

        let spacer = NSView()
        spacer.setContentHuggingPriority(.defaultLow, for: .horizontal)

        let footer = NSStackView(views: [resetBtn, pauseButton, spacer, demoBtn])
        footer.orientation = .horizontal
        footer.spacing = 8
        footer.translatesAutoresizingMaskIntoConstraints = false
        footer.widthAnchor.constraint(equalToConstant: 370).isActive = true
        root.addArrangedSubview(footer)

        let uninstallBtn = NSButton(title: "Uninstall CxWhip…", target: self, action: #selector(uninstallClicked))
        uninstallBtn.bezelStyle = .rounded
        if #available(macOS 12.0, *) {
            uninstallBtn.hasDestructiveAction = true
        }
        let uninstallRow = NSStackView(views: [uninstallBtn])
        uninstallRow.orientation = .horizontal
        uninstallRow.alignment = .centerY
        root.addArrangedSubview(uninstallRow)
    }

    private func makeSectionLabel(_ title: String) -> NSTextField {
        let label = NSTextField(labelWithString: title)
        label.font = NSFont.systemFont(ofSize: 12, weight: .semibold)
        label.textColor = .labelColor
        return label
    }

    private func makeSceneCheck(_ kind: GagKind, tag: Int) -> NSButton {
        let btn = NSButton(checkboxWithTitle: kind.displayName, target: self, action: #selector(sceneToggled(_:)))
        btn.tag = tag
        sceneChecks[kind] = btn
        return btn
    }

    @objc private func speedChanged() {
        let idx = speedSegment.selectedSegment
        guard idx >= 0, idx < ThresholdPreset.allCases.count else { return }
        callbacks.onPresetChange(ThresholdPreset.allCases[idx])
    }

    @objc private func customSpeedChanged() {
        let rounded = max(3, min(120, customSpeedSlider.doubleValue.rounded()))
        customSpeedSlider.doubleValue = rounded
        customSpeedValue.stringValue = "\(Int(rounded))s"
        callbacks.onCustomSpeedChange(rounded)
    }

    @objc private func sizeChanged() {
        let idx = sizeSegment.selectedSegment
        guard idx >= 0, idx < CowboyScale.allCases.count else { return }
        callbacks.onScaleChange(CowboyScale.allCases[idx])
    }

    @objc private func onlyCodexToggled() {
        callbacks.onOnlyWhenCodexRunsChange(onlyCodexCheck.state == .on)
    }

    @objc private func showIdleToggled() {
        callbacks.onShowWhenIdleChange(showIdleCheck.state == .on)
    }

    @objc private func bubblesToggled() {
        callbacks.onShowBubblesChange(bubblesCheck.state == .on)
    }

    @objc private func autoWhipToggled() {
        callbacks.onAutoWhipChange(autoWhipCheck.state == .on)
    }

    @objc private func launchLoginToggled() {
        callbacks.onLaunchAtLoginChange(launchLoginCheck.state == .on)
    }

    @objc private func sceneToggled(_ sender: NSButton) {
        let all = GagKind.allCases
        guard sender.tag >= 0, sender.tag < all.count else { return }
        callbacks.onSceneToggle(all[sender.tag], sender.state == .on)
    }

    @objc private func resetClicked() {
        callbacks.onResetPosition()
    }

    @objc private func pauseClicked() {
        callbacks.onTogglePause()
    }

    @objc private func demoClicked() {
        callbacks.onRunDemo()
    }

    @objc private func uninstallClicked() {
        callbacks.onUninstall()
    }
}
