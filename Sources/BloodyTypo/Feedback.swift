import AppKit
import AVFoundation
import UserNotifications
import TypingCore

enum Assets {
    static var bundle: Bundle {
        #if APP_BUNDLE
        .main
        #else
        .module
        #endif
    }

    static func registerFonts() {
        for url in bundle.urls(forResourcesWithExtension: "ttf", subdirectory: nil) ?? [] {
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
    }
}

@MainActor
final class Feedback: ObservableObject {
    private var sounds: [String: [AVAudioPlayer]] = [:]
    private var burst: Task<Void, Never>?
    private var alternate = false
    private var selector = SoundSelector()
    private var errorPlayer: AVAudioPlayer?
    private var actuator: DirectTrackpad?
    private var nextRumble = ContinuousClock.now
    private var nextVoice = ContinuousClock.now
    private var lastWord: VoiceWord?
    @Published private(set) var testMessage = ""
    @Published private(set) var directFailed = false
    @Published private(set) var rumbleFailed = false

    init() {
        for url in Assets.bundle.urls(forResourcesWithExtension: "wav", subdirectory: nil) ?? [] {
            let name = url.deletingPathExtension().lastPathComponent
            let count = ["strike", "return", "space"].contains(name) ? 3 : 1
            sounds[name] = (0..<count).compactMap { _ in
                let player = try? AVAudioPlayer(contentsOf: url)
                player?.prepareToPlay()
                return player
            }
        }
    }

    func stop() {
        burst?.cancel()
        burst = nil
        testMessage = ""
    }

    func resetTrackpad() {
        stop()
        actuator = nil
        directFailed = false
        rumbleFailed = false
    }

    func silence() {
        for player in sounds.values.joined() where player.isPlaying { player.stop() }
    }

    @discardableResult
    private func play(_ name: String, pan: Float, volume: Double) -> AVAudioPlayer? {
        guard let pool = sounds[name], let player = pool.first(where: { !$0.isPlaying }) ?? pool.first else { return nil }
        player.currentTime = 0
        player.pan = pan
        player.volume = Float(volume)
        player.play()
        return player
    }

    func hit(space: Bool, preferences: Preferences) {
        alternate.toggle()
        if !preferences.silent && preferences.clicks {
            play(space ? "space" : alternate ? "strike" : "return", pan: 0, volume: preferences.volume)
        }
    }

    func miss(_ band: Band, pan: Float, vertical: String = "", preferences: Preferences) {
        // Let the syllable finish if a second typo arrives mid-word.
        if preferences.speaks && nextVoice > .now { return }
        stop()
        if let sound = selector.error(band, vertical: vertical, preferences: preferences) {
            errorPlayer?.stop()
            errorPlayer = play(sound, pan: pan, volume: preferences.volume)
        }
        guard preferences.useHaptics else { return }
        perform(band, preferences: preferences, test: false)
    }

    /// Delay the first pulse so the physical button click doesn't mask it.
    func testTrackpad(_ preferences: Preferences, compare: Bool = false) {
        stop()
        guard preferences.useHaptics else { return }
        silence()
        testMessage = "Ready…"
        perform(.far, preferences: preferences, test: true, compare: compare)
    }

    private func perform(_ band: Band, preferences: Preferences, test: Bool, compare: Bool = false) {
        if preferences.speaks && !compare {
            playVoice(band, preferences: preferences, test: test)
            return
        }
        let direct = preferences.directTaps == true
        let strength = preferences.outputStrength
        let isRumble = strength == .rumble
        let steps = compare && isRumble ? TapStrength.comparison : strength.sequence(band, test: test)
        burst = Task { [weak self] in
            var useDirect = direct
            var useWave = isRumble
            for step in steps {
                if step.delay > 0 {
                    do { try await Task.sleep(for: .milliseconds(step.delay)) } catch { return }
                }
                guard !Task.isCancelled, let self else { return }
                // A new miss cancels queued steps, but a submitted waveform plays to completion.
                if useWave && self.nextRumble > .now {
                    do { try await Task.sleep(until: self.nextRumble, clock: .continuous) } catch { return }
                    guard !Task.isCancelled else { return }
                }
                if test && step.first {
                    self.testMessage = step.frequency?.label ?? "\(strength.unit.capitalized) \(step.group) / 3"
                }
                if useWave {
                    if self.actuator == nil { self.actuator = DirectTrackpad() }
                    if self.actuator?.rumble(step.frequency ?? preferences.frequency, level: preferences.motorLevel) == true {
                        self.nextRumble = .now.advanced(by: .milliseconds(RumbleFrequency.spacingMS))
                        if self.rumbleFailed { self.rumbleFailed = false }
                        if self.directFailed { self.directFailed = false }
                        continue
                    }
                    useWave = false
                    self.rumbleFailed = true
                    if compare {
                        self.testMessage = ""
                        return
                    }
                }
                if useDirect { useDirect = self.sendDirect(step.tap) }
                // Only one fallback tap per group, even after a partial burst.
                if !useDirect && step.first { self.standardTap(band) }
            }
            if test {
                do { try await Task.sleep(for: .milliseconds(800)) } catch { return }
                guard !Task.isCancelled else { return }
                self?.testMessage = ""
            }
        }
    }

    private func playVoice(_ band: Band, preferences: Preferences, test: Bool) {
        let level = preferences.motorLevel * (band == .near ? 0.6 : band == .middle ? 0.8 : 1)
        burst = Task { [weak self] in
            do {
                if test { try await Task.sleep(for: .milliseconds(350)) }
                try Task.checkCancellation()
                guard let self else { return }
                let word = preferences.word.next(shuffle: preferences.shuffleWords == true, after: self.lastWord)
                self.lastWord = word
                let frames = TrackpadVoice.frames(for: word, style: preferences.voice)
                if test { self.testMessage = word.rawValue }
                if self.actuator == nil { self.actuator = DirectTrackpad() }
                self.nextVoice = .now.advanced(by: .milliseconds((frames.last?.end ?? 0) + 70))
                let count = try await self.actuator?.speak(frames, style: preferences.voice, level: level) ?? 0
                try Task.checkCancellation()
                self.rumbleFailed = count == 0
                if count == 0 {
                    if !self.sendDirect(.firm) { self.standardTap(band) }
                } else {
                    self.directFailed = false
                }
                if test {
                    try await Task.sleep(for: .milliseconds(500))
                    try Task.checkCancellation()
                    self.testMessage = ""
                }
            } catch { /* Cancelled by navigation, a new preview or a settings change. */ }
        }
    }

    private func sendDirect(_ shape: DirectTrackpad.Tap) -> Bool {
        if actuator == nil { actuator = DirectTrackpad() }
        if actuator?.send(shape) == true {
            if directFailed { directFailed = false }
            return true
        }
        // Drop stale handles after sleep or device changes. Retry on the next miss.
        actuator = nil
        if !directFailed { directFailed = true }
        return false
    }

    private func standardTap(_ band: Band) {
        let pattern: NSHapticFeedbackManager.FeedbackPattern =
            band == .near ? .alignment : band == .middle ? .levelChange : .generic
        NSHapticFeedbackManager.defaultPerformer.perform(pattern, performanceTime: .now)
    }
}

enum TapStrength: String, CaseIterable, Codable {
    case normal = "Normal", firm = "Firm", burst = "Burst", rumble = "Rumble"

    var unit: String {
        switch self {
        case .normal, .firm: return "tap"
        case .burst: return "burst"
        case .rumble: return "pulse"
        }
    }

    struct Step {
        let tap: DirectTrackpad.Tap
        let group: Int
        let first: Bool
        let delay: Int // Milliseconds since the previous pulse
        var frequency: RumbleFrequency?
    }

    static let comparison: [Step] = RumbleFrequency.tones.enumerated().flatMap { index, hz in
        [Step(tap: .firm, group: index + 1, first: true, delay: 900, frequency: hz),
         Step(tap: .firm, group: index + 1, first: false, delay: 340, frequency: hz)]
    }

    func sequence(_ band: Band, test: Bool) -> [Step] {
        let count = band == .near ? 1 : band == .middle ? 2 : 3
        let group: [DirectTrackpad.Tap]
        switch self {
        case .normal: group = [band == .near ? .light : band == .middle ? .medium : .firm]
        case .firm, .rumble: group = [.firm] // Also the fallback if custom waves are unavailable.
        case .burst: group = [.thud, .click, .firm]
        }
        let gap: Int
        switch self {
        case _ where test: gap = 340
        case .rumble: gap = RumbleFrequency.spacingMS
        case .burst: gap = 125
        case .normal, .firm: gap = 105
        }
        var steps = [Step]()
        for n in 1...count {
            for (i, wave) in group.enumerated() {
                let delay = steps.isEmpty ? (test ? 650 : 0) : i == 0 ? gap : 45
                steps.append(Step(tap: wave, group: n, first: i == 0, delay: delay))
            }
        }
        return steps
    }
}

struct SoundSelector {
    private var lastScream = 0
    mutating func error(_ band: Band, vertical: String, preferences: Preferences) -> String? {
        guard !preferences.silent, !preferences.speaks else { return nil }
        switch preferences.mistake {
        case .buzz: return band.rawValue + (vertical.isEmpty ? "" : "-\(vertical)")
        case .splash: return "splash"
        case .scream:
            // Sample uniformly without repeating the previous voice.
            lastScream = (1...5).filter { $0 != lastScream }.randomElement()!
            return "scream-\(lastScream)"
        }
    }
}

enum MistakeSound: String, CaseIterable, Codable {
    case buzz = "Spatial buzz", splash = "Blood splash", scream = "Scream"
}

struct Preferences: Codable {
    var layout = Layout.qwerty
    var haptics = true
    // Missing in v0.1.0; preserve existing settings and require explicit opt-in.
    var directTaps: Bool?
    var tapStrength: TapStrength?
    var rumbleHz: RumbleFrequency?
    var frequency: RumbleFrequency { rumbleHz ?? .mid }
    var rumbleLevel: Double?
    var voiceStyle: VoiceStyle?
    var voice: VoiceStyle { voiceStyle ?? .smooth }
    var voiceWord: VoiceWord?
    var word: VoiceWord { voiceWord ?? .no }
    var shuffleWords: Bool?
    var motorLevel: Double { min(1, max(0.1, rumbleLevel ?? 0.55)) }
    var voiceSelected: Bool { strength == .rumble && frequency == .voice }
    var speaks: Bool { voiceSelected && useHaptics && !silent }
    var outputStrength: TapStrength { voiceSelected && silent ? .normal : strength }
    var strength: TapStrength { directTaps == true ? tapStrength ?? .normal : .normal }
    var clicks = true
    var mistake = MistakeSound.buzz
    var silent = false
    var useHaptics: Bool { silent || haptics }
    var splashes = true
    var volume = 0.55
    var guide = true
    var reminder = false
    var hour = 18
    var minute = 0
}

enum Reminders {
    static let id = "daily-practice"
    static func update(_ prefs: Preferences) async throws {
        guard Bundle.main.bundleIdentifier != nil else {
            throw CocoaError(.featureUnsupported)
        }
        let center = UNUserNotificationCenter.current()
        guard prefs.reminder else {
            center.removePendingNotificationRequests(withIdentifiers: [id])
            return
        }
        guard try await center.requestAuthorization(options: [.alert]) else {
            throw CocoaError(.userCancelled)
        }
        try Task.checkCancellation()
        let content = UNMutableNotificationContent()
        content.title = "Time to type"
        content.body = "Find the bumps and practice one short exercise in Bloody Typo."
        let time = DateComponents(hour: prefs.hour, minute: prefs.minute)
        let trigger = UNCalendarNotificationTrigger(dateMatching: time, repeats: true)
        try await center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
    }
}
