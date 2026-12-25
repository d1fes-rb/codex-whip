import Foundation

enum CodexActivity: Equatable {
    case idle
    case working(startedAt: Date)
    case completed(at: Date)
    case aborted(at: Date)
}

enum CodexLifecycleEvent: Equatable {
    case started
    case completed
    case aborted
}

struct CodexLogParser {
    private(set) var lastEvent: CodexLifecycleEvent?
    private(set) var lastStartedAt: Date?

    private static let isoFractional: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()

    private static let isoWhole: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime]
        return f
    }()

    static func parseLine(_ line: String) -> CodexLifecycleEvent? {
        let compact = String(line.prefix(320).filter { !$0.isWhitespace })
        guard compact.contains("\"type\":\"event_msg\"") else { return nil }
        if compact.contains("\"payload\":{\"type\":\"task_started\"") { return .started }
        if compact.contains("\"payload\":{\"type\":\"task_complete\"") { return .completed }
        if compact.contains("\"payload\":{\"type\":\"turn_aborted\"") { return .aborted }
        return nil
    }

    static func parseTimestamp(_ line: String) -> Date? {
        let head = String(line.prefix(80))
        guard let marker = head.range(of: "\"timestamp\":\"") else { return nil }
        let rest = head[marker.upperBound...]
        guard let end = rest.firstIndex(of: "\"") else { return nil }
        let raw = String(rest[..<end])
        return isoFractional.date(from: raw) ?? isoWhole.date(from: raw)
    }

    @discardableResult
    mutating func ingest(text: String) -> CodexLifecycleEvent? {
        var latest: CodexLifecycleEvent?
        var startedAt = lastStartedAt
        text.enumerateLines { line, _ in
            if let event = Self.parseLine(line) {
                latest = event
                if event == .started, let ts = Self.parseTimestamp(line) {
                    startedAt = ts
                }
            }
        }
        lastStartedAt = startedAt
        if let latest = latest {
            lastEvent = latest
        }
        return latest
    }

    /// Streams newline-delimited data without retaining long line tails (e.g., base64 images).
    /// Returns the number of complete bytes consumed (up to and including the last `\n`).
    @discardableResult
    mutating func ingestStream(handle: FileHandle, startOffset: UInt64 = 0) -> (bytesConsumed: UInt64, latest: CodexLifecycleEvent?) {
        try? handle.seek(toOffset: startOffset)
        let chunkSize = 262_144
        let maxLineHead = 320

        var headBuffer = [UInt8]()
        headBuffer.reserveCapacity(maxLineHead)
        var currentLineBytes: UInt64 = 0
        var totalBytes: UInt64 = 0
        var consumedBytes: UInt64 = 0
        var latest: CodexLifecycleEvent?

        while true {
            let chunk = handle.readData(ofLength: chunkSize)
            if chunk.isEmpty { break }
            chunk.withUnsafeBytes { raw in
                guard let ptr = raw.bindMemory(to: UInt8.self).baseAddress else { return }
                for i in 0..<chunk.count {
                    let byte = ptr[i]
                    totalBytes += 1
                    if byte == 0x0A { // '\n'
                        if !headBuffer.isEmpty, let line = String(bytes: headBuffer, encoding: .utf8) {
                            if let event = Self.parseLine(line) {
                                latest = event
                                if event == .started, let ts = Self.parseTimestamp(line) {
                                    lastStartedAt = ts
                                }
                            }
                        }
                        headBuffer.removeAll(keepingCapacity: true)
                        currentLineBytes = 0
                        consumedBytes = totalBytes
                    } else {
                        if headBuffer.count < maxLineHead {
                            headBuffer.append(byte)
                        }
                        currentLineBytes += 1
                    }
                }
            }
        }

        if let latest = latest {
            lastEvent = latest
        }
        return (consumedBytes, latest)
    }
}

final class CodexWatcher {
    private let sessionsRoot: URL
    private var timer: Timer?
    private var onChange: ((CodexActivity) -> Void)?
    private var activeFileURL: URL?
    private var fileOffset: UInt64 = 0
    private var listings: [String: (modified: Date, files: [URL])] = [:]
    private var dateCache: (day: DateInterval, paths: [String])?
    private var parser = CodexLogParser()
    private(set) var activity: CodexActivity = .idle {
        didSet {
            if activity != oldValue {
                onChange?(activity)
            }
        }
    }

    static func defaultSessionsRoot() -> URL {
        if let codexHome = ProcessInfo.processInfo.environment["CODEX_HOME"], !codexHome.isEmpty {
            return URL(fileURLWithPath: codexHome).appendingPathComponent("sessions")
        }
        return FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".codex/sessions")
    }

    init(sessionsRoot: URL = CodexWatcher.defaultSessionsRoot()) {
        self.sessionsRoot = sessionsRoot
    }

    func start(onChange: @escaping (CodexActivity) -> Void) {
        self.onChange = onChange
        poll()
        timer?.invalidate()
        let t = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            self?.poll()
        }
        t.tolerance = 0.25
        timer = t
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }

    func poll(now: Date = Date()) {
        let candidate = findLatestSessionFile(now: now)
        if candidate != activeFileURL {
            attach(to: candidate, now: now)
            return
        }
        readAppendedBytes(now: now)
    }

    private func dateSubpaths(now: Date) -> [String] {
        if let cached = dateCache, now >= cached.day.start, now < cached.day.end {
            return cached.paths
        }
        let cal = Calendar(identifier: .gregorian)
        let formatter = DateFormatter()
        formatter.calendar = cal
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy/MM/dd"
        var paths = [formatter.string(from: now)]
        if let yesterdayDate = cal.date(byAdding: .day, value: -1, to: now) {
            paths.append(formatter.string(from: yesterdayDate))
        }
        if let day = cal.dateInterval(of: .day, for: now) {
            dateCache = (day, paths)
            listings = listings.filter { paths.contains($0.key) }
        }
        return paths
    }

    private func findLatestSessionFile(now: Date) -> URL? {
        let fm = FileManager.default
        var latestURL: URL?
        var latestMTime: Date = .distantPast

        for sub in dateSubpaths(now: now) {
            let dir = sessionsRoot.appendingPathComponent(sub)
            guard let dirAttrs = try? fm.attributesOfItem(atPath: dir.path),
                  let dirMTime = dirAttrs[.modificationDate] as? Date else {
                continue
            }
            if listings[sub]?.modified != dirMTime {
                guard let items = try? fm.contentsOfDirectory(
                    at: dir, includingPropertiesForKeys: [], options: [.skipsHiddenFiles]
                ) else { continue }
                let files = items.filter { $0.lastPathComponent.hasPrefix("rollout-") && $0.pathExtension == "jsonl" }
                listings[sub] = (dirMTime, files)
            }
            for item in listings[sub]?.files ?? [] {
                guard let attrs = try? fm.attributesOfItem(atPath: item.path),
                      let mtime = attrs[.modificationDate] as? Date else { continue }
                if mtime > latestMTime {
                    latestMTime = mtime
                    latestURL = item
                }
            }
        }
        return latestURL
    }

    private func attach(to url: URL?, now: Date) {
        activeFileURL = url
        fileOffset = 0
        parser = CodexLogParser()
        guard let url = url,
              let attrs = try? FileManager.default.attributesOfItem(atPath: url.path) else {
            activity = .idle
            return
        }

        let mtime = (attrs[.modificationDate] as? Date) ?? now
        if let handle = try? FileHandle(forReadingFrom: url) {
            defer { try? handle.close() }
            let result = parser.ingestStream(handle: handle, startOffset: 0)
            fileOffset = result.bytesConsumed
        }

        if parser.lastEvent == .started && now.timeIntervalSince(mtime) <= 600 {
            activity = .working(startedAt: parser.lastStartedAt ?? mtime)
        } else {
            activity = .idle
        }
    }

    private func readAppendedBytes(now: Date) {
        guard let url = activeFileURL else {
            return
        }
        guard let attrs = try? FileManager.default.attributesOfItem(atPath: url.path),
              let size = attrs[.size] as? UInt64 else {
            activeFileURL = nil
            fileOffset = 0
            parser = CodexLogParser()
            activity = .idle
            return
        }
        if size < fileOffset {
            attach(to: url, now: now)
            return
        }
        guard size > fileOffset else {
            if case .working = activity {
                let mtime = (attrs[.modificationDate] as? Date) ?? now
                if now.timeIntervalSince(mtime) > 300 {
                    activity = .idle
                }
            }
            return
        }

        guard let handle = try? FileHandle(forReadingFrom: url) else { return }
        defer { try? handle.close() }
        let result = parser.ingestStream(handle: handle, startOffset: fileOffset)
        fileOffset += result.bytesConsumed

        if let event = result.latest {
            switch event {
            case .started:
                activity = .working(startedAt: parser.lastStartedAt ?? now)
            case .completed:
                activity = .completed(at: now)
            case .aborted:
                activity = .aborted(at: now)
            }
        }
    }
}
