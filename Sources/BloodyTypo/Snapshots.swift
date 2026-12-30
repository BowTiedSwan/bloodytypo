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
    precondition(restored.strength == .normal)
    options.tapStrength = .burst
    precondition(options.strength == .normal)
    options.directTaps = true
    let roundTrip = try! JSONDecoder().decode(Preferences.self, from: JSONEncoder().encode(options))
    precondition(roundTrip.strength == .burst)
    precondition(roundTrip.frequency == .mid)
    options.tapStrength = .rumble
    options.rumbleHz = .high
    let tuned = try! JSONDecoder().decode(Preferences.self, from: JSONEncoder().encode(options))
    precondition(tuned.frequency == .high && tuned.strength == .rumble)
    precondition(TapStrength.comparison.compactMap(\.frequency) == RumbleFrequency.tones.flatMap { [$0, $0] })
    precondition(RumbleFrequency.tones.map(\.rawValue) == [120,160,200,240])
    options.rumbleHz = .voice
    precondition(!options.speaks && options.motorLevel == 0.55)
    options.haptics = true
    options.rumbleLevel = 0.4
    let voice = try! JSONDecoder().decode(Preferences.self, from: JSONEncoder().encode(options))
    precondition(voice.speaks && voice.motorLevel == 0.4)
    precondition(selector.error(.near, vertical: "", preferences: voice) == nil)
    options.silent = true
    precondition(!options.speaks && options.outputStrength == .normal)
    precondition(voice.voice == .smooth && voice.word == .no && voice.shuffleWords != true)
    var oldVoice = try! JSONSerialization.jsonObject(with: JSONEncoder().encode(voice)) as! [String: Any]
    oldVoice["voiceWord"] = "Wrong!"
    oldVoice["shuffleWords"] = true
    let updated = try! JSONDecoder().decode(Preferences.self, from: JSONSerialization.data(withJSONObject: oldVoice))
    precondition(updated.word == .error && updated.shuffleWords == true && updated.motorLevel == 0.4)
    precondition(VoiceWord.allCases.map(\.rawValue) == ["No", "Error!", "Fuck"])
    for word in VoiceWord.allCases {
        precondition(word.next(shuffle: false, after: word) == word)
        precondition(word.next(shuffle: true, after: word) != word)
        options.voiceWord = word
        options.shuffleWords = true
        let saved = try! JSONDecoder().decode(Preferences.self, from: JSONEncoder().encode(options))
        precondition(saved.word == word && saved.shuffleWords == true)
        for style in VoiceStyle.allCases {
            let frames = TrackpadVoice.frames(for: word, style: style)
            precondition(frames.count > 20 && frames.last!.end < 450)
            precondition(zip(frames, frames.dropFirst()).allSatisfy { $0.end <= $1.start + 0.001 })
            if word == .no {
                precondition(frames.last!.end < 275)
                let last = frames.last!
                precondition(frames.suffix(4).allSatisfy { $0.duration == last.duration && $0.firstHz == last.firstHz })
            }
            if word == .fuck { precondition(frames.first!.unvoiced && frames.last!.unvoiced) }
            if word == .error {
                precondition(frames.contains { $0.start < 100 && $0.level > 0.9 })
                precondition(frames.contains { (160...200).contains($0.start) && $0.level < 0.35 })
                precondition(frames.contains { $0.start > 210 && $0.level > 0.75 })
            }
            for frame in frames {
                precondition((0...1).contains(frame.firstWeight) && (0...1).contains(frame.level))
                precondition(frame.firstHz > 0 && frame.firstHz < frame.secondHz && frame.secondHz <= 4000)
                precondition((6...15).contains(frame.duration))
                let tones = frame.tones(style)
                precondition(abs(tones.reduce(0.0) { $0 + $1.1 } - 1) < 1e-8)
                for (hz, weight) in tones {
                    precondition(hz > 0 && hz <= 4000 && (0...1).contains(weight))
                    let cycles = hz * frame.duration / 1000
                    if style == .smooth && !frame.unvoiced { precondition(abs(cycles.rounded() - cycles) < 1e-8) }
                }
            }
        }
    }
    precondition(TapStrength.comparison.allSatisfy { $0.delay >= RumbleFrequency.spacingMS })
    precondition(RumbleFrequency.durationMS * 2 < RumbleFrequency.spacingMS)
    options.directTaps = false
    precondition(options.strength == .normal)
    for (band, count) in [(Band.near, 1), (.middle, 2), (.far, 3)] {
        let steps = TapStrength.burst.sequence(band, test: false)
        precondition(steps.count == 3 * count && steps.filter(\.first).count == count)
        precondition(steps.prefix(3).map(\.tap) == [.thud, .click, .firm])
        precondition(steps.first?.delay == 0 && steps.dropFirst().allSatisfy { $0.delay >= 45 })
        precondition(steps.map(\.delay).reduce(0,+) <= 520)
        precondition(TapStrength.firm.sequence(band, test: false).allSatisfy { $0.tap == .firm })
        precondition(TapStrength.normal.sequence(band, test: true).count == count)
        let pulses = TapStrength.rumble.sequence(band, test: false)
        precondition(pulses.count == count && pulses.first?.delay == 0)
        precondition(pulses.dropFirst().allSatisfy { $0.delay >= RumbleFrequency.spacingMS })
        precondition(pulses.allSatisfy { $0.first && $0.tap == .firm })
    }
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
    coach.prefs.tapStrength = .burst
    await save("burst")
    coach.prefs.tapStrength = .rumble
    await save("rumble")
    coach.prefs.rumbleHz = .voice
    await save("voice")
    coach.prefs.shuffleWords = true
    await save("shuffle")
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
