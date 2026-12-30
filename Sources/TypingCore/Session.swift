import Foundation

public struct Run: Codable, Identifiable {
    public let id: UUID
    public let date: Date
    public let drillID, title: String
    public let correct, errors: Int
    public let duration: Double
    public let missed: [String: Int]
    public var accuracy: Double { Double(correct) / Double(max(1, correct + errors)) }
    public var speed: Double { Double(correct) * 12 / max(duration, 1) }
    public var points: Int { Int(Double(correct) * accuracy) + (errors == 0 ? 10 : 0) }
}

public struct Session {
    public let drill: Drill
    public let letters: [Character]
    public private(set) var cursor = 0
    public private(set) var missed = [String: Int]()
    public private(set) var wrong: Character?
    private var start: Double?
    private var banked = 0.0
    public var running: Bool { start != nil }
    public var attempts: Int { cursor + errors }
    public var errors: Int { missed.values.reduce(0,+) }
    public var accuracy: Double { Double(cursor) / Double(max(1, attempts)) }
    public var expected: Character? { cursor < letters.count ? letters[cursor] : nil }

    public init(_ drill: Drill) {
        self.drill = drill
        letters = Array(drill.text)
    }

    public func elapsed(_ now: Double) -> Double {
        let total = banked + max(0, now - (start ?? now))
        return min(total, drill.seconds.map(Double.init) ?? .infinity)
    }

    public func finished(_ now: Double) -> Bool {
        expected == nil || drill.seconds.map { elapsed(now) >= Double($0) } == true
    }

    public mutating func pause(_ now: Double) {
        banked = elapsed(now)
        start = nil
    }

    public mutating func resume(_ now: Double) {
        if !running, attempts > 0 { start = now }
    }

    @discardableResult
    public mutating func enter(_ letter: Character, at now: Double) -> Bool {
        guard !finished(now), let target = expected else { return false }
        if start == nil { start = now }
        if letter == target {
            cursor += 1
            wrong = nil
        } else {
            missed[String(target), default: 0] += 1
            wrong = letter
        }
        if finished(now) { pause(now) }
        return letter == target
    }

    public func result(at now: Double, date: Date = Date()) -> Run {
        Run(id: UUID(), date: date, drillID: drill.id, title: drill.title, correct: cursor,
            errors: errors, duration: elapsed(now), missed: missed)
    }

    // Keep the surrounding word so punctuation, Shift and awkward pairs are
    // rehearsed in context. Space mistakes get an extra word boundary.
    public func repair(prefix: String) -> Drill? {
        guard !missed.isEmpty else { return nil }
        let chunks = letters.prefix(cursor + 1).split(separator: " ").map { String($0) }
        var targets = [String]()
        for (glyph, _) in missed.sorted(by: { $0.value > $1.value }).prefix(5) {
            if glyph == " " {
                targets.append(contentsOf: chunks.prefix(2))
            } else {
                let context = chunks.first { $0.contains(glyph) } ?? glyph
                targets.append(contentsOf: [glyph + glyph, context, context])
            }
        }
        guard !targets.isEmpty else { return nil }
        let pass = targets.joined(separator: " ")
        return Drill(id: prefix + "repair", title: "Practice misses",
                     text: pass.count < 24 ? [pass, pass, pass].joined(separator: " ") : pass)
    }
}

public struct History: Codable {
    public var runs: [Run] = []
    public init() {}
    public var points: Int { runs.reduce(0) { $0 + $1.points } }
    public var completed: Set<String> { Set(runs.map(\.drillID)) }
    public var speed: Double {
        let total = runs.reduce(0.0) { $0 + max(1,$1.duration) }
        return Double(runs.reduce(0) { $0 + $1.correct }) * 12 / max(1,total)
    }
    public var accuracy: Double {
        let correct = runs.reduce(0) { $0 + $1.correct }
        return Double(correct) / Double(max(1, correct + runs.reduce(0) { $0 + $1.errors }))
    }
    public var trouble: [(key: String, value: Int)] {
        var counts: [String: Int] = [:]
        for run in runs.suffix(20) {
            for (key,n) in run.missed { counts[key, default: 0] += n }
        }
        return counts.sorted { $0.value == $1.value ? $0.key < $1.key : $0.value > $1.value }
    }
    public func streak(today: Date = Date(), calendar: Calendar = .current) -> Int {
        let days = Set(runs.map { calendar.startOfDay(for: $0.date) })
        var date = calendar.startOfDay(for: today)
        if !days.contains(date) { date = calendar.date(byAdding: .day, value: -1, to: date)! }
        var count = 0
        while days.contains(date) {
            count += 1
            date = calendar.date(byAdding: .day, value: -1, to: date)!
        }
        return count
    }
}
