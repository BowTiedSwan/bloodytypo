import Foundation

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

    static let no: [Frame] = {
        var frames: [Frame] = []
        var ms = 0.0
        for (a, b) in zip(contour, contour.dropFirst()) {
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
    }()
}
