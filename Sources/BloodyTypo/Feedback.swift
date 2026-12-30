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
final class Feedback {
    private var sounds: [String: [AVAudioPlayer]] = [:]
    private var burst: Task<Void, Never>?
    private var alternate = false
    private var selector = SoundSelector()
    private var errorPlayer: AVAudioPlayer?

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

    func stop() { burst?.cancel() }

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
        stop()
        alternate.toggle()
        if !preferences.silent && preferences.clicks {
            play(space ? "space" : alternate ? "strike" : "return", pan: 0, volume: preferences.volume)
        }
    }

    func miss(_ band: Band, pan: Float, vertical: String = "", preferences: Preferences) {
        stop()
        if let sound = selector.error(band, vertical: vertical, preferences: preferences) {
            errorPlayer?.stop()
            errorPlayer = play(sound, pan: pan, volume: preferences.volume)
        }
        guard preferences.useHaptics else { return }
        let pattern: NSHapticFeedbackManager.FeedbackPattern
        let count: Int
        switch band {
        case .near: pattern = .alignment; count = 1
        case .middle: pattern = .levelChange; count = 2
        case .far: pattern = .generic; count = 3
        }
        NSHapticFeedbackManager.defaultPerformer.perform(pattern, performanceTime: .now)
        burst = Task {
            for _ in 1..<count {
                do { try await Task.sleep(for: .milliseconds(82)) } catch { return }
                guard !Task.isCancelled else { return }
                NSHapticFeedbackManager.defaultPerformer.perform(pattern, performanceTime: .now)
            }
        }
    }
}

struct SoundSelector {
    private var lastScream = 0
    mutating func error(_ band: Band, vertical: String, preferences: Preferences) -> String? {
        guard !preferences.silent else { return nil }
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
