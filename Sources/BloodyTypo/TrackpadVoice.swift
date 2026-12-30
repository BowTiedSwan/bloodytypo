import Foundation

enum VoiceStyle: String, Codable, CaseIterable {
    case smooth = "Smooth", robot = "Robot"
}

/// One voiced syllable, synthesized in pitch periods as in No Speaker (MIT).
/// Only a compact resonance contour is needed; no TTS or audio file at runtime.
enum TrackpadVoice {
    struct Frame {
        let start: Double
        let duration: Double
        let firstHz: Double
        let secondHz: Double
        let firstWeight: Double
        let level: Double

        // The motor starts each sine at phase zero. Blend neighboring harmonics
        // so each also ends at zero as the resonances slide between them.
        func tones(_ style: VoiceStyle) -> [(Double, Double)] {
            if style == .robot { return [(firstHz, firstWeight), (secondHz, 1 - firstWeight)] }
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
    // Nasal onset, quick opening to /o/, then round the vowel and drop the pitch.
    private static let contour: [(Double, Double, Double, Double, Double, Double)] = [
        (  0,  86, 215, 1490, 0.78, 0.18),
        ( 22,  89, 215, 1490, 0.78, 0.61),
        ( 76,  95, 220, 1450, 0.80, 0.54),
        ( 94,  99, 245, 1390, 0.75, 0.48),
        (115, 102, 370, 1240, 0.63, 0.80),
        (136, 104, 495, 1110, 0.54, 0.95),
        (185, 102, 480, 1050, 0.56, 1.00),
        (230,  94, 452,  980, 0.58, 0.92),
        (295,  82, 418,  900, 0.61, 0.83),
        (370,  76, 376,  810, 0.66, 0.71),
        (420,  73, 350,  760, 0.69, 0.53),
        (465,  71, 330,  730, 0.72, 0.00)
    ]

    // A longer nasal consonant with a brief dip at the release. The vowel
    // opens quickly, then the second resonance falls as the lips round.
    private static let smoothContour: [(Double, Double, Double, Double, Double, Double)] = [
        (  0,  96, 235, 1590, 0.84, 0.05),
        ( 35, 101, 240, 1560, 0.86, 0.60),
        ( 88, 106, 250, 1540, 0.84, 0.66),
        (117, 110, 255, 1510, 0.80, 0.37),
        (136, 114, 370, 1370, 0.68, 0.58),
        (161, 118, 535, 1210, 0.62, 0.90),
        (205, 119, 515, 1140, 0.60, 1.00),
        (253, 113, 490, 1060, 0.61, 0.94),
        (318, 100, 450,  990, 0.63, 0.85),
        (384,  91, 410,  890, 0.66, 0.76),
        (446,  86, 350,  790, 0.68, 0.56),
        (495,  84, 325,  735, 0.72, 0.26),
        (540,  83, 310,  710, 0.75, 0.00)
    ]

    static func no(_ style: VoiceStyle) -> [Frame] {
        let points = style == .smooth ? smoothContour : contour
        var frames: [Frame] = []
        var ms = 0.0
        for (a, b) in zip(points, points.dropFirst()) {
            while ms < b.0 {
                let t = (ms - a.0) / (b.0 - a.0)
                func mix(_ x: Double, _ y: Double) -> Double { x + t * (y - x) }
                let period = 1000 / mix(a.1, b.1)
                frames.append(Frame(start: ms, duration: period, firstHz: mix(a.2, b.2),
                                    secondHz: mix(a.3, b.3), firstWeight: mix(a.4, b.4),
                                    level: mix(a.5, b.5)))
                ms += period
            }
        }
        return frames
    }
}
