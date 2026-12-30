import Foundation

enum VoiceStyle: String, Codable, CaseIterable {
    case smooth = "Smooth", robot = "Robot"
}

enum VoiceWord: String, Codable, CaseIterable {
    case no = "No", error = "Error!", fuck = "Fuck"

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let saved = try container.decode(String.self)
        // Migrate the v0.1.6 word without losing the user's other preferences.
        if saved == "Wrong!" { self = .error; return }
        guard let word = Self(rawValue: saved) else {
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Unknown trackpad word")
        }
        self = word
    }

    func next(shuffle: Bool, after previous: VoiceWord?) -> VoiceWord {
        guard shuffle else { return self }
        return Self.allCases.filter { $0 != previous }.randomElement() ?? self
    }
}

/// Short reactions synthesized in pitch periods as in No Speaker (MIT).
/// Only a compact resonance contour is needed; no TTS or audio file at runtime.
enum TrackpadVoice {
    struct Frame {
        let start: Double
        let duration: Double
        let firstHz: Double
        let secondHz: Double
        let firstWeight: Double
        let level: Double
        var unvoiced = false
        var thirdHz: Double?
        var end: Double { start + duration }

        // The motor starts each sine at phase zero. Blend neighboring harmonics
        // so each also ends at zero as the resonances slide between them.
        func tones(_ style: VoiceStyle) -> [(Double, Double)] {
            let base = primaryTones(style)
            guard let thirdHz else { return base }
            let pitch = 1000 / duration
            let hz = style == .smooth ? (thirdHz / pitch).rounded() * pitch : thirdHz
            return base.map { ($0.0, $0.1 * 0.83) } + [(hz, 0.17)]
        }

        private func primaryTones(_ style: VoiceStyle) -> [(Double, Double)] {
            if unvoiced || style == .robot { return [(firstHz, firstWeight), (secondHz, 1 - firstWeight)] }
            let pitch = 1000 / duration
            var result = [(pitch, 0.14)]
            func add(_ frequency: Double, _ weight: Double) {
                let position = frequency / pitch
                let lower = floor(position)
                let fraction = position - lower
                result.append((lower * pitch, 0.86 * weight * (1 - fraction)))
                result.append(((lower + 1) * pitch, 0.86 * weight * fraction))
            }
            add(firstHz, firstWeight)
            add(secondHz, 1 - firstWeight)
            return result
        }
    }

    // Time (ms), fundamental, two formants (Hz), lower formant share, envelope.
    private typealias Point = (Double, Double, Double, Double, Double, Double)

    // Clip the /o/ on a steady pitch. Only the last pitch period softens.
    private static let no: [Point] = [
        (  0,  97, 218, 1540, 0.84, 0.20),
        ( 20, 103, 225, 1530, 0.84, 0.64),
        ( 65, 110, 233, 1500, 0.81, 0.58),
        ( 79, 112, 268, 1420, 0.74, 0.40),
        (100, 114, 510, 1180, 0.60, 0.93),
        (126, 112, 510, 1090, 0.60, 1.00),
        (176, 108, 445,  950, 0.63, 0.95),
        (210, 108, 410,  889, 0.67, 0.92),
        (251, 108, 410,  889, 0.67, 0.92),
        (261, 108, 410,  889, 0.67, 0.00)
    ]

    // Stressed /ɛ/, a short dip, then a softer, r-colored second syllable.
    private static let error: [Point] = [
        (  0, 109, 460, 1810, 0.56, 0.28),
        ( 22, 113, 475, 1790, 0.56, 0.92),
        ( 58, 121, 500, 1770, 0.58, 1.00),
        (104, 128, 518, 1740, 0.58, 0.94),
        (137, 122, 490, 1610, 0.55, 0.77),
        (169, 113, 445, 1400, 0.51, 0.36),
        (188, 108, 420, 1360, 0.50, 0.23),
        (219, 108, 455, 1410, 0.56, 0.78),
        (253, 102, 446, 1390, 0.56, 0.83),
        (313,  96, 431, 1350, 0.55, 0.72),
        (353,  94, 430, 1350, 0.55, 0.59),
        (378,  94, 430, 1350, 0.55, 0.00)
    ]

    // Leave room either side of /ʌ/ for the fricative and the stop.
    private static let vowel: [Point] = [
        ( 96, 124, 436, 1030, 0.60, 0.50),
        (118, 131, 567, 1090, 0.58, 1.00),
        (149, 121, 627, 1150, 0.60, 0.96),
        (194, 106, 617, 1240, 0.57, 0.89),
        (227,  98, 575, 1340, 0.53, 0.79),
        (246,  96, 387, 1550, 0.49, 0.35),
        (255,  96, 360, 1650, 0.48, 0.00)
    ]

    static func frames(for word: VoiceWord, style: VoiceStyle) -> [Frame] {
        switch word {
        case .no: return voiced(no, style)
        case .error:
            var frames = voiced(error, style)
            for i in frames.indices {
                // Bring F3 close to F2 through the /r/ transition.
                let t = min(1, max(0, (frames[i].start - 105) / 75))
                frames[i].thirdHz = 2500 - 845 * t
            }
            return frames
        case .fuck:
            // A short closure before the /k/ makes its release stand out.
            return noise(start: 0, levels: [0.07,0.12,0.16,0.19,0.21,0.24,0.26,0.25,
                                            0.28,0.28,0.29,0.30,0.28,0.26,0.25,0.21])
                + voiced(vowel, style)
                + noise(start: 308, levels: [0.61,0.50,0.35,0.21,0.13,0.09,0.05])
        }
    }

    private static func noise(start: Double, levels: [Double]) -> [Frame] {
        // Short, changing pairs of high frequencies approximate air noise.
        levels.enumerated().map { i, level in
            let first = (start == 0 ? 1900 : 1430) + (i * 557 + i * i * 31) % 925
            let second = 2950 + (i * 733 + 317) % 995
            return Frame(start: start + Double(i * 6), duration: 6, firstHz: Double(first),
                         secondHz: Double(second), firstWeight: start == 0 ? 0.42 : 0.74,
                         level: level, unvoiced: true)
        }
    }

    private static func voiced(_ points: [Point], _ style: VoiceStyle) -> [Frame] {
        var frames: [Frame] = []
        var ms = points[0].0
        for (a, b) in zip(points, points.dropFirst()) {
            while ms < b.0 {
                let t = (ms - a.0) / (b.0 - a.0)
                func mix(_ x: Double, _ y: Double) -> Double { x + t * (y - x) }
                let period = 1000 / (style == .robot ? 96 : mix(a.1, b.1))
                frames.append(Frame(start: ms, duration: period, firstHz: mix(a.2, b.2),
                                    secondHz: mix(a.3, b.3), firstWeight: mix(a.4, b.4),
                                    level: mix(a.5, b.5)))
                ms += period
            }
        }
        return frames
    }
}
