import Foundation

public struct Language: Decodable {
    public struct Unit: Decodable {
        let title, hint: String
        let texts: [String]
    }
    let id: String
    let paths: [String: [String]]
    let frequency, words: String
    let units: [Unit]
}

public struct Drill: Identifiable {
    public let id, title, text: String
    public let seconds: Int?
    public init(id: String, title: String, text: String, seconds: Int? = nil) {
        self.id = id
        self.title = title
        self.text = text
        self.seconds = seconds
    }
}

public struct Lesson: Identifiable {
    public let id: Int
    public let title, hint, learned: String
    public let drills: [Drill]
}

public struct Course {
    public let lessons: [Lesson]
    public var drills: [Drill] { lessons.flatMap(\.drills) }
    public let words: [String]
    public let prefix: String
    public init(_ pack: Language, layout: Layout) {
        let base = "\(pack.id).\(layout.rawValue)."
        prefix = base
        var seen = Set<String>()
        let ranked = pack.words.split(separator: " ").map(String.init).filter { seen.insert($0).inserted }
        words = ranked
        var path = [Lesson]()
        var learned = ""
        for (i, pair) in pack.paths[layout.rawValue]!.enumerated() {
            let a = String(pair.first!), b = String(pair.last!)
            let anchors = i == 0 ? pair : String(learned.prefix(2))
            let f = String(anchors.first!), j = String(anchors.last!)
            learned += pair
            let allowed = Set(learned)
            let eligible = ranked.filter { Set($0).isSubset(of: allowed) }
            let common = pack.frequency.filter { allowed.contains($0) }
            let id = base + pair
            let drills = [
                Drill(id: id + ".home", title: i == 0 ? "Find the bumps" : "Find the keys",
                      text: "\(a)\(a) \(b)\(b) \(a)\(b) \(b)\(a) \(a)\(a) \(b)\(b) \(a)\(b) \(a)\(b)"),
                Drill(id: id + ".reach", title: "Back to home",
                      text: "\(f)\(a)\(f) \(j)\(b)\(j) \(a)\(j)\(a) \(b)\(f)\(b) \(a)\(a)\(b) \(b)\(b)\(a) \(f)\(b)\(j) \(j)\(a)\(f)"),
                Drill(id: id + ".rhythm", title: "Hand changes",
                      text: "\(a)\(b)\(f)\(j) \(b)\(a)\(j)\(f) \(a)\(a)\(j)\(j) \(b)\(b)\(f)\(f) \(f)\(b)\(a)\(j) \(j)\(a)\(b)\(f)"),
                Drill(id: id + ".review", title: "Mixed review",
                      text: Self.pattern(Array(common), focus: Array(pair)))
            ]
            var group = drills
            if eligible.count >= 3 {
                let focus = eligible.filter { !Set($0).isDisjoint(with: pair) }
                var list = [String]()
                for n in 0..<14 {
                    let pool = n % 2 == 0 || focus.isEmpty ? eligible : focus
                    var index = (n / 2) % pool.count
                    if pool[index] == list.last { index = (index + 1) % pool.count }
                    list.append(pool[index])
                }
                group.append(Drill(id: id + ".words", title: "Common words", text: list.joined(separator: " ")))
                if eligible.count > 14 {
                    group.append(Drill(id: id + ".flow", title: "Word flow",
                                       text: eligible.dropFirst(7).prefix(22).joined(separator: " ")))
                }
            }
            let title = pair.uppercased().map(String.init).joined(separator: " & ")
            let hint = i == 0 ? "Rest your index fingers on the two bumps. Use a thumb for space." :
                "Reach for \(title), then return your index fingers to \(f.uppercased()) and \(j.uppercased())."
            path.append(Lesson(id: i, title: i == 0 ? "\(a.uppercased()), \(b.uppercased()) & Space" : title,
                               hint: hint, learned: learned, drills: group))
        }
        for (i, unit) in pack.units.enumerated() {
            let group = unit.texts.enumerated().map { n, text in
                Drill(id: "\(base)unit.\(i).\(n)", title: String(text.prefix(28)) + (text.count > 28 ? "…" : ""), text: text)
            }
            path.append(Lesson(id: path.count, title: unit.title, hint: unit.hint, learned: learned, drills: group))
        }
        lessons = path
    }

    static func pattern(_ pool: [Character], focus: [Character]) -> String {
        (0..<10).map { n in
            String([pool[n % pool.count], focus[n % focus.count], pool[(n*3+1) % pool.count]])
        }.joined(separator: " ")
    }

    public func practice(learned: String, weak: [Character], seconds: Int?) -> Drill {
        let keys = Set(learned)
        let focus = weak.filter(keys.contains).prefix(4)
        let pool = words.filter { Set($0).isSubset(of: keys) }.prefix(180)
        let targeted = pool.filter { !Set($0).isDisjoint(with: focus) }
        let count = seconds == nil ? 16 : 500
        let groups = (0..<count).map { n -> String in
            if n.isMultiple(of: 3), let letter = focus.randomElement(), seconds == nil {
                return String([learned.randomElement()!, letter, letter])
            }
            if pool.count >= 3 {
                return (seconds == nil ? targeted.randomElement() : nil) ?? pool.randomElement()!
            }
            return String((0..<3).map { _ in learned.randomElement()! })
        }
        return Drill(id: prefix + (seconds == nil ? "focus" : "sprint"),
                     title: seconds.map { "\($0)-second sprint" } ?? "Personal practice",
                     text: groups.joined(separator: " "), seconds: seconds)
    }
}
