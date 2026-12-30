import SwiftUI
import TypingCore

enum Page: String, CaseIterable {
    case practice = "Practice", lessons = "Lessons", progress = "Progress", settings = "Settings"
}

@MainActor
final class Coach: ObservableObject {
    @Published var page = Page.practice
    @Published var session: Session
    @Published var result: Run?
    @Published var paused = false
    @Published var prefs: Preferences {
        didSet {
            if prefs.silent && !oldValue.silent { feedback.silence() }
            if !prefs.useHaptics || prefs.directTaps != oldValue.directTaps ||
                prefs.strength != oldValue.strength || prefs.frequency != oldValue.frequency ||
                prefs.speaks != oldValue.speaks || prefs.motorLevel != oldValue.motorLevel ||
                prefs.voice != oldValue.voice || prefs.word != oldValue.word ||
                prefs.shuffleWords != oldValue.shuffleWords {
                feedback.resetTrackpad()
            }
            if !preview { defaults.set(try? JSONEncoder().encode(prefs), forKey: "preferences") }
        }
    }
    @Published var history: History
    @Published var reminderError = ""
    @Published var storageError = ""
    @Published var capsLock = false
    var course: Course
    var board: Board
    let feedback = Feedback()
    let pack: Language
    private let defaults = UserDefaults.standard
    private let preview: Bool
    private var monitor: Any?
    private var schedule: Task<Void, Never>?
    private let file = URL.applicationSupportDirectory.appending(path: "Bloody Typo/history.json")
    private var canWrite = true

    init(preview: Bool = false) {
        self.preview = preview
        let data = try! Data(contentsOf: Assets.bundle.url(forResource: "en", withExtension: "json")!)
        let language = try! JSONDecoder().decode(Language.self, from: data)
        pack = language
        let options = preview ? Preferences() : (try? JSONDecoder().decode(Preferences.self, from: defaults.data(forKey: "preferences") ?? Data())) ?? Preferences()
        prefs = options
        board = Board(options.layout)
        let path = Course(language, layout: options.layout)
        course = path
        var saved = History()
        if !preview, FileManager.default.fileExists(atPath: file.path) {
            do { saved = try JSONDecoder().decode(History.self, from: Data(contentsOf: file)) }
            catch { canWrite = false }
        }
        history = saved
        let id = preview ? nil : defaults.string(forKey: path.prefix + "resume")
        session = Session(path.drills.first { $0.id == id } ?? path.drills[0])
        if !canWrite { storageError = "History could not be read. Saving is paused to protect the original file." }
    }

    var now: Double { ProcessInfo.processInfo.systemUptime }
    var drill: Drill { session.drill }
    var lesson: Lesson? {
        course.lessons.first { $0.drills.contains(where: { $0.id == drill.id }) }
    }
    var target: Key? { session.expected.flatMap { board.byLetter[$0] } }
    var wrong: Key? { session.wrong.flatMap { board.byLetter[$0] } }
    var needsShift: Bool { target?.base != session.expected }
    var stats: History {
        var subset = History()
        subset.runs = history.runs.filter { $0.drillID.hasPrefix(course.prefix) }
        return subset
    }
    var next: Drill? {
        let drills = course.drills
        if let n = drills.firstIndex(where: { $0.id == drill.id }) {
            return n+1 < drills.count ? drills[n+1] : nil
        }
        let done = history.completed
        return drills.first { !done.contains($0.id) }
    }
    var learned: String {
        let done = history.completed
        return course.lessons.last { $0.drills.contains { done.contains($0.id) } }?.learned ?? course.lessons[0].learned
    }

    func attach() {
        guard monitor == nil else { return }
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .flagsChanged]) { [weak self] event in
            guard let self, NSApp.keyWindow?.isMainWindow == true, self.page == .practice else { return event }
            if event.type == .flagsChanged {
                self.capsLock = event.modifierFlags.contains(.capsLock)
                return event
            }
            return self.handle(event) ? nil : event
        }
    }

    func handle(_ event: NSEvent) -> Bool {
        let flags = event.modifierFlags
        if flags.contains(.command) || flags.contains(.control) || flags.contains(.option) { return false }
        if event.isARepeat { return true }
        if event.keyCode == 53 { togglePause(); return true }
        if event.keyCode == 36 || event.keyCode == 76 {
            if result != nil { advance() }
            else if paused { togglePause() }
            return true
        }
        guard result == nil, !paused, let key = board.byCode[event.keyCode] else { return false }
        capsLock = flags.contains(.capsLock)
        let shifted = flags.contains(.shift) != (capsLock && key.base.isLetter)
        strike(shifted ? key.shifted : key.base)
        return true
    }

    func strike(_ char: Character) {
        let time = now
        guard !paused, result == nil, page == .practice else { return }
        if session.finished(time) { finish(); return }
        if session.enter(char, at: time) {
            if !preview { feedback.hit(space: char == " ", preferences: prefs) }
        } else if let wrong, let correction = target?.correction(from: wrong), !preview {
            feedback.miss(correction.band, pan: correction.pan, vertical: correction.vertical, preferences: prefs)
        }
        if session.finished(time) { finish() }
    }

    func finish() {
        guard result == nil, session.finished(now) else { return }
        session.pause(now)
        let run = session.result(at: now)
        history.runs.append(run)
        result = run
        guard !preview, canWrite else { return }
        do {
            try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try JSONEncoder().encode(history).write(to: file, options: .atomic)
            storageError = ""
            if let next { defaults.set(next.id, forKey: course.prefix + "resume") }
        } catch { storageError = "Progress is in memory only. Could not save history." }
    }

    func start(_ drill: Drill) {
        feedback.stop()
        session = Session(drill)
        result = nil
        paused = false
        page = .practice
        if !preview, lesson != nil { defaults.set(drill.id, forKey: course.prefix + "resume") }
    }

    func custom(_ seconds: Int? = nil) {
        let weak = stats.trouble.compactMap { $0.key.lowercased().first }
        start(course.practice(learned: learned, weak: weak, seconds: seconds))
    }

    func advance() {
        if let next { start(next) } else { navigate(.lessons) }
    }

    func changeLayout(_ layout: TypingCore.Layout) {
        guard layout != prefs.layout else { return }
        prefs.layout = layout
        board = Board(layout)
        course = Course(pack, layout: layout)
        let saved = defaults.string(forKey: course.prefix + "resume")
        start(course.drills.first { $0.id == saved } ?? course.drills[0])
    }

    func pause() {
        feedback.stop()
        if session.running { session.pause(now); paused = true }
    }

    func togglePause() {
        guard result == nil else { return }
        if paused { session.resume(now); paused = false }
        else { pause(); paused = true }
    }

    func navigate(_ destination: Page) {
        if page == .practice && destination != page { pause() }
        if page == .settings && destination != page { feedback.stop() }
        page = destination
    }

    func updateReminder() {
        schedule?.cancel()
        reminderError = ""
        schedule = Task {
            do { try await Reminders.update(prefs) }
            catch {
                guard !Task.isCancelled else { return }
                prefs.reminder = false
                try? await Reminders.update(prefs)
                reminderError = "Open Bloody Typo.app and allow notifications in System Settings."
            }
        }
    }
}
