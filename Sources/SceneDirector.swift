import Foundation

enum ThresholdPreset: String, CaseIterable {
    case impatient = "Impatient (5s)"
    case normal = "Normal (15s)"
    case chill = "Chill (30s)"

    var whipAt: TimeInterval {
        switch self {
        case .impatient: return 5
        case .normal: return 15
        case .chill: return 30
        }
    }

    var reinforcementsAt: TimeInterval {
        switch self {
        case .impatient: return 12
        case .normal: return 30
        case .chill: return 60
        }
    }

    var megaWhipAt: TimeInterval {
        switch self {
        case .impatient: return 20
        case .normal: return 45
        case .chill: return 90
        }
    }

    var airstrikeAt: TimeInterval {
        switch self {
        case .impatient: return 28
        case .normal: return 60
        case .chill: return 110
        }
    }

    var duelAt: TimeInterval {
        switch self {
        case .impatient: return 36
        case .normal: return 75
        case .chill: return 130
        }
    }

    var cycleInterval: TimeInterval {
        switch self {
        case .impatient: return 10
        case .normal: return 18
        case .chill: return 25
        }
    }
}

enum GagKind: String, CaseIterable, Hashable {
    case whip
    case reinforcements
    case megaWhip
    case airstrike
    case duel
    case jurassic
    case destroyer

    var displayName: String {
        switch self {
        case .whip: return "Classic Whip"
        case .reinforcements: return "Reinforcements"
        case .megaWhip: return "MEGA ULTRA GIGA"
        case .airstrike: return "Airstrike"
        case .duel: return "Duel vs Codex"
        case .jurassic: return "Jurassic Whip"
        case .destroyer: return "World Destroyer"
        }
    }

    var duration: TimeInterval {
        switch self {
        case .whip: return 2.8
        case .reinforcements: return 5.0
        case .megaWhip: return 5.4
        case .airstrike: return 6.2
        case .duel: return 8.2
        case .jurassic: return 4.6
        case .destroyer: return 5.6
        }
    }
}

enum SceneState: Equatable {
    case idle
    case working(elapsed: TimeInterval)
    case whip(progress: Double, caption: String)
    case megaWhip(progress: Double)
    case destroyer(progress: Double)
    case airstrike(progress: Double)
    case reinforcements(progress: Double)
    case duel(progress: Double)
    case jurassic(progress: Double)
    case done(progress: Double, aborted: Bool)
}

final class SceneDirector {
    var preset: ThresholdPreset = .normal
    private(set) var customStepSeconds: TimeInterval?
    var enabledAutoScenes: Set<GagKind> = Set(GagKind.allCases)
    private(set) var pausedUntil: Date?
    var enabled: Bool = true {
        didSet {
            if !enabled {
                resetToIdle()
            }
        }
    }

    var effectiveWhipAt: TimeInterval {
        customStepSeconds ?? preset.whipAt
    }

    var effectiveStepGap: TimeInterval {
        max(customStepSeconds ?? 0, 8)
    }

    var effectiveReinforcementsAt: TimeInterval {
        customStepSeconds.map { $0 + max($0, 8) } ?? preset.reinforcementsAt
    }

    var effectiveMegaWhipAt: TimeInterval {
        customStepSeconds.map { $0 + max($0, 8) * 2 } ?? preset.megaWhipAt
    }

    var effectiveAirstrikeAt: TimeInterval {
        customStepSeconds.map { $0 + max($0, 8) * 3 } ?? preset.airstrikeAt
    }

    var effectiveDuelAt: TimeInterval {
        customStepSeconds.map { $0 + max($0, 8) * 4 } ?? preset.duelAt
    }

    var effectiveCycleInterval: TimeInterval {
        customStepSeconds.map { max($0, 10) } ?? preset.cycleInterval
    }

    func setCustomSpeed(_ seconds: TimeInterval) {
        let clamped = max(3, min(120, seconds.rounded()))
        customStepSeconds = clamped
        if case .working = codexActivity, !firedDuel {
            nextCycleAt = effectiveDuelAt + effectiveCycleInterval
        }
    }

    func selectPreset(_ preset: ThresholdPreset) {
        self.preset = preset
        customStepSeconds = nil
        if case .working = codexActivity, !firedDuel {
            nextCycleAt = effectiveDuelAt + effectiveCycleInterval
        }
    }

    func isPaused(now: Date = Date()) -> Bool {
        guard let until = pausedUntil else { return false }
        if now >= until {
            pausedUntil = nil
            return false
        }
        return true
    }

    func pause(minutes: Int = 30, now: Date = Date()) {
        pausedUntil = now.addingTimeInterval(TimeInterval(minutes * 60))
        if !isDemoActive {
            activeGag = nil
        }
        tick(now: now)
    }

    func resume(now: Date = Date()) {
        pausedUntil = nil
        tick(now: now)
    }

    private(set) var state: SceneState = .idle
    private(set) var codexActivity: CodexActivity = .idle
    private(set) var isDemoActive: Bool = false
    private(set) var isManualGagActive: Bool = false

    private var activeGag: (kind: GagKind, startedAt: Date, caption: String)?
    private var doneState: (startedAt: Date, aborted: Bool)?
    private var demoQueue: [GagKind] = []
    private var demoFinishWithDone: Bool = false

    private var firedWhip = false
    private var firedAirstrike = false
    private var firedReinforcements = false
    private var firedMegaWhip = false
    private var firedDuel = false
    private var nextCycleAt: TimeInterval = 0
    private var cycleIndex = 0
    private let whipCaptions = ["Type, type, type!", "Compile faster!", "Ship it!", "Move it!", "Tick tock, Codex!"]

    var isAnimating: Bool {
        state != .idle
    }

    var isGagActive: Bool {
        switch state {
        case .idle, .working: return false
        default: return true
        }
    }

    func resetToIdle() {
        activeGag = nil
        doneState = nil
        demoQueue = []
        demoFinishWithDone = false
        isDemoActive = false
        isManualGagActive = false
        state = .idle
    }

    func updateCodexActivity(_ activity: CodexActivity, now: Date = Date()) {
        let previous = codexActivity
        codexActivity = activity
        guard enabled else {
            state = .idle
            return
        }

        switch activity {
        case .idle:
            if activeGag == nil && doneState == nil && !isDemoActive {
                state = .idle
            }
        case .working:
            if case .working = previous {
                // Keep escalation state for the current turn.
            } else {
                firedWhip = false
                firedAirstrike = false
                firedReinforcements = false
                firedMegaWhip = false
                firedDuel = false
                nextCycleAt = effectiveDuelAt + effectiveCycleInterval
                doneState = nil
                isDemoActive = false
                demoQueue = []
            }
            tick(now: now)
        case .completed(let at):
            if !isDemoActive {
                activeGag = nil
                doneState = (at, false)
            }
            tick(now: now)
        case .aborted(let at):
            if !isDemoActive {
                activeGag = nil
                doneState = (at, true)
            }
            tick(now: now)
        }
    }

    func triggerManual(_ kind: GagKind, now: Date = Date()) {
        isDemoActive = false
        isManualGagActive = true
        demoQueue = []
        demoFinishWithDone = false
        doneState = nil
        let caption = whipCaptions[cycleIndex % whipCaptions.count]
        cycleIndex += 1
        activeGag = (kind, now, caption)
        tick(now: now)
    }

    func startDemo(now: Date = Date()) {
        isDemoActive = true
        isManualGagActive = true
        doneState = nil
        demoQueue = [.reinforcements, .megaWhip, .airstrike, .duel, .jurassic, .destroyer]
        demoFinishWithDone = true
        activeGag = (.whip, now, whipCaptions[0])
        tick(now: now)
    }

    func tick(now: Date = Date()) {
        if let gag = activeGag {
            let elapsed = now.timeIntervalSince(gag.startedAt)
            let progress = elapsed / gag.kind.duration
            if progress < 1.0 {
                let p = max(0, progress)
                switch gag.kind {
                case .whip: state = .whip(progress: p, caption: gag.caption)
                case .megaWhip: state = .megaWhip(progress: p)
                case .destroyer: state = .destroyer(progress: p)
                case .airstrike: state = .airstrike(progress: p)
                case .reinforcements: state = .reinforcements(progress: p)
                case .duel: state = .duel(progress: p)
                case .jurassic: state = .jurassic(progress: p)
                }
                return
            }
            activeGag = nil
            if isDemoActive {
                if !demoQueue.isEmpty {
                    let next = demoQueue.removeFirst()
                    activeGag = (next, now, whipCaptions[cycleIndex % whipCaptions.count])
                    cycleIndex += 1
                    tick(now: now)
                    return
                } else if demoFinishWithDone {
                    demoFinishWithDone = false
                    doneState = (now, false)
                }
            } else {
                isManualGagActive = false
            }
        }

        if let done = doneState {
            let elapsed = now.timeIntervalSince(done.startedAt)
            let progress = elapsed / 2.2
            if progress < 1.0 {
                state = .done(progress: max(0, progress), aborted: done.aborted)
                return
            }
            doneState = nil
            isDemoActive = false
            if case .working = codexActivity {
                // Continue working view if a new turn started.
            } else {
                codexActivity = .idle
                state = .idle
                return
            }
        }

        guard enabled else {
            state = .idle
            return
        }

        if case .working(let startedAt) = codexActivity {
            let elapsed = max(0, now.timeIntervalSince(startedAt))
            if isPaused(now: now) {
                state = .working(elapsed: elapsed)
                return
            }
            if !firedWhip && elapsed >= effectiveWhipAt {
                firedWhip = true
                if enabledAutoScenes.contains(.whip) {
                    startAutoGag(.whip, now: now)
                    return
                }
            }
            if !firedReinforcements && elapsed >= effectiveReinforcementsAt {
                firedReinforcements = true
                if enabledAutoScenes.contains(.reinforcements) {
                    startAutoGag(.reinforcements, now: now)
                    return
                }
            }
            if !firedMegaWhip && elapsed >= effectiveMegaWhipAt {
                firedMegaWhip = true
                if enabledAutoScenes.contains(.megaWhip) {
                    startAutoGag(.megaWhip, now: now)
                    return
                }
            }
            if !firedAirstrike && elapsed >= effectiveAirstrikeAt {
                firedAirstrike = true
                if enabledAutoScenes.contains(.airstrike) {
                    startAutoGag(.airstrike, now: now)
                    return
                }
            }
            if !firedDuel && elapsed >= effectiveDuelAt {
                firedDuel = true
                if enabledAutoScenes.contains(.duel) {
                    startAutoGag(.duel, now: now)
                    return
                }
            }
            if firedDuel && elapsed >= nextCycleAt {
                nextCycleAt = elapsed + effectiveCycleInterval
                let gags = GagKind.allCases.filter { enabledAutoScenes.contains($0) }
                if !gags.isEmpty {
                    let pick = gags[cycleIndex % gags.count]
                    startAutoGag(pick, now: now)
                    return
                }
            }
            state = .working(elapsed: elapsed)
            return
        }

        state = .idle
    }

    private func startAutoGag(_ kind: GagKind, now: Date) {
        isManualGagActive = false
        let caption = whipCaptions[cycleIndex % whipCaptions.count]
        cycleIndex += 1
        activeGag = (kind, now, caption)
        tick(now: now)
    }
}
