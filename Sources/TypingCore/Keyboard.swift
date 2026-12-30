import Foundation

public enum Layout: String, Codable, CaseIterable {
    case qwerty = "QWERTY", dvorak = "Dvorak"

    // ANSI hardware codes in physical order. Never change the system input source.
    static let codes: [[UInt16]] = [
        [50,18,19,20,21,23,22,26,28,25,29,27,24],
        [12,13,14,15,17,16,32,34,31,35,33,30,42],
        [0,1,2,3,5,4,38,40,37,41,39],
        [6,7,8,9,11,45,46,43,47,44], [49]
    ]

    var legends: [String] {
        switch self {
        case .qwerty: return ["`1234567890-=", "qwertyuiop[]\\", "asdfghjkl;'", "zxcvbnm,./", " "]
        case .dvorak: return ["`1234567890[]", "',.pyfgcrl/=\\", "aoeuidhtns-", ";qjkxbmwvz", " "]
        }
    }

    public var keys: [Key] {
        let shift = Dictionary(uniqueKeysWithValues: zip("`1234567890-=[]\\;',./", "~!@#$%^&*()_+{}|:\"<>?"))
        var result: [Key] = []
        for (row, line) in legends.enumerated() {
            for (col, letter) in line.enumerated() {
                let offset = [0.0,1.5,1.75,2.25,3.75][row]
                let index = row == 0 ? max(0, col - 1) : col
                let id = row == 4 ? 4 : [0,1,2,3,3,6,6,7,8,9][min(9,index)]
                result.append(Key(code: Self.codes[row][col], base: letter,
                                  shifted: shift[letter] ?? Character(letter.uppercased()),
                                  row: row, x: offset + Double(col), width: row == 4 ? 6.25 : 1,
                                  finger: id))
            }
        }
        return result
    }
}

public struct Key: Identifiable, Equatable {
    public var id: UInt16 { code }
    public let code: UInt16
    public let base, shifted: Character
    public let row: Int
    public let x, width: Double
    // From left little finger (0) to right little finger (9).
    public let finger: Int
    public var bump: Bool { code == 3 || code == 38 }
    public var center: Double { x + width / 2 }
    public var name: String { base == " " ? "Space" : String(base).uppercased() }
    public var hand: String {
        if base == " " { return "Either thumb" }
        return (finger < 5 ? "Left " : "Right ") + ["little","ring","middle","index"][min(finger,9-finger)]
    }

    public func correction(from wrong: Key) -> Correction {
        // On wide keys, measure to the nearest key-sized region.
        let dx = max(0, abs(center - wrong.center) - (width + wrong.width - 2) / 2)
        let dy = row - wrong.row
        let distance = hypot(dx, Double(dy))
        let horizontal = dx >= 0.5 ? (center > wrong.center ? "right" : "left") : ""
        let vertical = dy == 0 ? "" : (dy > 0 ? "down" : "up")
        let direction = [vertical, horizontal].filter { !$0.isEmpty }.joined(separator: " + ")
        return Correction(band: distance < 1.65 ? .near : distance < 3.6 ? .middle : .far,
                          pan: dx < 0.5 ? 0 : center > wrong.center ? 0.65 : -0.65,
                          vertical: vertical,
                          direction: direction.isEmpty ? "check Shift" : "move " + direction)
    }
}

public enum Band: String, CaseIterable { case near, middle, far }
public struct Correction {
    public let band: Band
    public let pan: Float
    public let vertical: String
    public let direction: String
}

public struct Board {
    public let keys: [Key]
    public let byCode: [UInt16: Key]
    public let byLetter: [Character: Key]
    public init(_ layout: Layout) {
        keys = layout.keys
        byCode = Dictionary(uniqueKeysWithValues: keys.map { ($0.code, $0) })
        var mapping: [Character: Key] = [:]
        for k in keys { mapping[k.base] = k; mapping[k.shifted] = k }
        byLetter = mapping
    }
}
