#if DEBUG
import SwiftUI
import TypingCore
import AVFoundation

// Render only this app's content, with an isolated, unsaved practice session.
@MainActor
func snapshots(_ coach: Coach) async {
    let output = URL(filePath: ".build/screens")
    try! FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
    func save(_ name: String, after ms: Int = 350) async {
        try! await Task.sleep(for: .milliseconds(ms))
        let view = NSApp.windows.first { $0.contentView?.bounds.width ?? 0 >= 950 }!.contentView!
        let bitmap = view.bitmapImageRepForCachingDisplay(in: view.bounds)!
        view.cacheDisplay(in: view.bounds, to: bitmap)
        try! bitmap.representation(using: .png, properties: [:])!.write(to: output.appending(path: name + ".png"))
    }
    func press(_ code: UInt16) {
        let event = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [],
             timestamp: coach.now, windowNumber: 0, context: nil, characters: "", charactersIgnoringModifiers: "",
             isARepeat: false, keyCode: code)!
        precondition(coach.handle(event))
    }
    let window = NSApp.windows.first { $0.contentView?.bounds.width ?? 0 >= 950 }!
    window.setContentSize(NSSize(width: 1160, height: 805))
    var selector = SoundSelector()
    var options = Preferences()
    options.haptics = false
    options.mistake = .splash
    let legacy = try! JSONEncoder().encode(options)
    let restored = try! JSONDecoder().decode(Preferences.self, from: legacy)
    precondition(restored.directTaps == nil && !restored.useHaptics && restored.mistake == .splash)
    options = Preferences()
    precondition(selector.error(.near, vertical: "up", preferences: options) == "near-up")
    options.mistake = .splash
    precondition(selector.error(.far, vertical: "", preferences: options) == "splash")
    options.mistake = .scream
    var previous = ""
    for _ in 0..<100 {
        let next = selector.error(.middle, vertical: "", preferences: options)!
        precondition(next != previous && next.hasPrefix("scream-"))
        previous = next
    }
    options.silent = true
    precondition(selector.error(.middle, vertical: "", preferences: options) == nil)
    let sounds = Assets.bundle.urls(forResourcesWithExtension: "wav", subdirectory: nil)!
    precondition(sounds.count == 18)
    for sound in sounds {
        let player = try! AVAudioPlayer(contentsOf: sound)
        precondition(player.duration > 0 && player.duration < 0.5)
    }
    await save("practice")
    press(3)
    press(3)
    press(49)
    press(2)
    precondition(coach.session.cursor == 3 && coach.session.errors == 1)
    await save("miss", after: 175)
    press(53)
    precondition(coach.paused)
    press(36)
    for letter in coach.session.letters.dropFirst(3) { press(coach.board.byLetter[letter]!.code) }
    precondition(coach.history.runs.count == 1)
    await save("result")
    press(36)
    precondition(coach.drill.id == coach.course.drills[1].id)
    for letter in coach.session.letters { press(coach.board.byLetter[letter]!.code) }
    precondition(coach.history.runs.count == 2)
    for page in [Page.lessons, .progress, .settings] {
        coach.navigate(page)
        await save(page.rawValue)
    }
    coach.prefs.mistake = .scream
    coach.prefs.directTaps = true
    coach.prefs.haptics = false
    coach.prefs.silent = true
    precondition(coach.prefs.useHaptics)
    await save("silent")
    coach.prefs.silent = false
    precondition(!coach.prefs.useHaptics)
    coach.changeLayout(.dvorak)
    press(3)
    precondition(coach.session.cursor == 1)
    coach.start(coach.course.lessons[13].drills[0])
    await save("shift")
    window.setContentSize(NSSize(width: 960, height: 710))
    coach.start(coach.course.drills[0])
    await save("compact")
    NSApp.terminate(nil)
}
#endif
