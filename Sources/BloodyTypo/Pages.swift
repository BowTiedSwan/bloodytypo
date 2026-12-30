import SwiftUI
import TypingCore
import Charts

struct Lessons: View {
    @EnvironmentObject var coach: Coach
    @State private var selected = 0
    var body: some View {
        let lessons = coach.course.lessons
        let done = coach.history.completed
        let lesson = lessons[selected]
        HStack(spacing: 0) {
            VStack(spacing: 0) {
                HStack {
                    LayoutMenu()
                    Spacer()
                    Text("\(coach.course.drills.filter { done.contains($0.id) }.count) / \(coach.course.drills.count)")
                        .foregroundStyle(Color.muted)
                }.padding(24)
                Rule()
                ScrollViewReader { reader in
                    ScrollView {
                        VStack(spacing: 0) {
                            ForEach(lessons) { item in
                                let complete = item.drills.allSatisfy { done.contains($0.id) }
                                Button {
                                    selected = item.id
                                } label: {
                                    HStack(spacing: 14) {
                                        Text(number(item.id+1)).foregroundStyle(selected == item.id ? Color.bright : Color.muted)
                                        Text(item.title).lineLimit(1)
                                        Spacer()
                                        if complete { Image(systemName: "checkmark").foregroundStyle(Color.bright) }
                                    }.padding(.horizontal, 24).frame(height: 44)
                                    .background(selected == item.id ? Color.rule : .clear).contentShape(Rectangle())
                                }.id(item.id)
                            }
                        }
                    }.onAppear {
                        selected = coach.lesson?.id ?? 0
                        reader.scrollTo(selected, anchor: .center)
                    }
                }
            }.frame(width: 285).background(Color.panel)
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Stamp("Lesson \(number(selected+1))")
                    Text(lesson.title.uppercased()).font(.headline(46))
                    Text(lesson.hint).foregroundStyle(Color.muted)
                    VStack(spacing: 0) {
                        ForEach(lesson.drills) { drill in
                            Rule()
                            Button { coach.start(drill) } label: {
                                HStack(spacing: 15) {
                                    Image(systemName: done.contains(drill.id) ? "checkmark.circle.fill" : "circle")
                                        .foregroundStyle(done.contains(drill.id) ? Color.bright : .muted)
                                    Text(drill.title).font(.mono(15, bold: true))
                                    Spacer()
                                    Text("\(drill.text.count) keys").foregroundStyle(Color.muted)
                                    Image(systemName: "arrow.right").foregroundStyle(Color.bright)
                                }.frame(height: 50).contentShape(Rectangle())
                            }
                        }
                        Rule()
                    }.padding(.vertical, 8)
                    Text("EXTRA PRACTICE").font(.mono(12, bold: true)).foregroundStyle(Color.bright)
                    Text("Based on your last 20 runs and the keys you’ve covered.").foregroundStyle(Color.muted)
                    HStack {
                        Button("Personal practice") { coach.custom() }
                        Button("30s sprint") { coach.custom(30) }
                        Button("60s sprint") { coach.custom(60) }
                    }.buttonStyle(ActionStyle())
                }.padding(38).frame(maxWidth: 850, alignment: .leading).frame(maxWidth: .infinity)
            }
        }
    }
}

struct ProgressPage: View {
    @EnvironmentObject var coach: Coach
    var body: some View {
        let stats = coach.stats
        let done = stats.completed
        let drills = coach.course.drills
        let count = drills.filter { done.contains($0.id) }.count
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                HStack {
                    Text("YOUR PROGRESS").font(.headline(48))
                    Spacer()
                    LayoutMenu()
                }
                HStack {
                    Metric(label: "Exercises", value: "\(count)/\(drills.count)")
                    Spacer()
                    Metric(label: "Avg. WPM", value: stats.runs.isEmpty ? "—" : String(format: "%.1f", stats.speed))
                    Spacer()
                    Metric(label: "Accuracy", value: stats.runs.isEmpty ? "—" : percent(stats.accuracy))
                    Spacer()
                    Metric(label: "Day streak", value: "\(stats.streak())")
                    Spacer()
                    Metric(label: "Total XP", value: "\(stats.points)")
                }
                ProgressView(value: Double(count), total: Double(drills.count)).tint(Color.ink)
                if stats.runs.isEmpty {
                    Text("Finish your first exercise to see your speed, accuracy and most missed keys.").foregroundStyle(Color.muted)
                    Button("Practice  →") { coach.navigate(.practice) }.buttonStyle(ActionStyle(primary: true))
                } else {
                    if stats.runs.count >= 2 { SpeedHistory(runs: Array(stats.runs.suffix(20))) }
                    HStack {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("MOST MISSED  /  LAST 20 RUNS").font(.mono(12, bold: true)).foregroundStyle(Color.muted)
                            let trouble = stats.trouble.prefix(5)
                            Text(trouble.isEmpty ? "No misses" : trouble.map { "\(name($0.key.first!)) ×\($0.value)" }.joined(separator: "    "))
                                .font(.mono(17, bold: true))
                        }
                        Spacer()
                        Button("Personal practice  →") { coach.custom() }.buttonStyle(ActionStyle())
                    }.padding(22).background(Color.panel)
                    Stamp("Run history")
                    LazyVStack(spacing: 0) {
                        ForEach(stats.runs.reversed()) { run in
                            Rule()
                            HStack {
                                Text(run.date.formatted(date: .abbreviated, time: .shortened)).foregroundStyle(Color.muted).frame(width: 206, alignment: .leading)
                                Text(label(run)).lineLimit(1)
                                Spacer()
                                Text("\(Int(run.speed.rounded())) WPM").frame(width: 85)
                                Text(percent(run.accuracy)).frame(width: 65)
                                Text(clock(run.duration)).foregroundStyle(Color.muted)
                                Text("+\(run.points) XP").foregroundStyle(Color.bright).frame(width: 90, alignment: .trailing)
                            }.frame(height: 45).font(.mono(13))
                        }
                    }
                }
            }.frame(maxWidth: 980).padding(40).frame(maxWidth: .infinity)
        }
    }
    func label(_ run: Run) -> String {
        let chapter = coach.course.lessons.first { $0.drills.contains { $0.id == run.drillID } }
        return chapter.map { "\(number($0.id+1)) · \(run.title)" } ?? run.title
    }
}

struct SpeedHistory: View {
    let runs: [Run]
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("WPM  /  LAST \(runs.count) RUNS").foregroundStyle(Color.muted)
                Spacer()
                let best = runs.map(\.speed).max() ?? 0
                Text("BEST  \(String(format: "%.1f", best)) WPM")
            }.font(.mono(12, bold: true))
            Chart(Array(runs.enumerated()), id: \.element.id) { index, run in
                LineMark(x: .value("Run", index+1), y: .value("WPM", run.speed))
                    .foregroundStyle(Color.bright)
                PointMark(x: .value("Run", index+1), y: .value("WPM", run.speed))
                    .foregroundStyle(Color.paper)
            }.chartXScale(domain: 1...runs.count).chartXAxis(.hidden).frame(height: 110)
        }.padding(22).background(Color.panel)
    }
}

struct SettingsPage: View {
    @EnvironmentObject var coach: Coach
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                HStack {
                    Text("SETTINGS").font(.headline(46))
                    Spacer()
                    LayoutMenu()
                }
                Text("Layout changes apply only inside practice. Each layout keeps its own progress.")
                    .foregroundStyle(Color.muted)
                Rule()
                HStack(spacing: 32) {
                    Toggle("Silent mode", isOn: $coach.prefs.silent)
                    if coach.prefs.silent {
                        Text("Haptics only · all sounds off").foregroundStyle(Color.muted)
                    } else {
                        Toggle("Trackpad haptics", isOn: $coach.prefs.haptics)
                        Toggle("Typewriter", isOn: $coach.prefs.clicks)
                    }
                }
                if coach.prefs.useHaptics { TrackpadSetup(feedback: coach.feedback) }
                HStack {
                    if coach.prefs.speaks {
                        Text("Mistakes: trackpad voice").foregroundStyle(Color.muted)
                    } else {
                        Picker("Mistakes", selection: $coach.prefs.mistake) {
                            ForEach(MistakeSound.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                        }.pickerStyle(.segmented).frame(maxWidth: 450)
                    }
                    Spacer()
                    if coach.prefs.speaks { Text("Typewriter") }
                    Image(systemName: "speaker.wave.2")
                    Slider(value: $coach.prefs.volume).frame(width: 205).accessibilityLabel("Volume")
                    Text("\(percent(coach.prefs.volume))")
                }.disabled(coach.prefs.silent).opacity(coach.prefs.silent ? 0.55 : 1)
                HStack {
                    Text("TEST DISTANCE FEEDBACK").font(.mono(12, bold: true)).foregroundStyle(Color.bright)
                    Spacer()
                    Toggle("Blood splash animation", isOn: $coach.prefs.splashes)
                }
                HStack(spacing: 16) {
                    ForEach(Band.allCases, id: \.self) { band in
                        Button {
                            coach.feedback.miss(band, pan: 0, preferences: coach.prefs)
                        } label: {
                            VStack(spacing: 10) {
                                if let url = Assets.bundle.url(forResource: band.rawValue, withExtension: "png"),
                                   let image = NSImage(contentsOf: url) {
                                    Image(nsImage: image).resizable().frame(width: 160, height: 40)
                                }
                                if coach.prefs.speaks {
                                    Text(band == .near ? "Near · 60%" : band == .middle ? "Medium · 80%" : "Far · 100%")
                                } else {
                                    let unit = coach.prefs.outputStrength.unit
                                    Text(band == .near ? "Near · 1 \(unit)" : band == .middle ? "Medium · 2 \(unit)s" : "Far · 3 \(unit)s")
                                }
                            }.padding(14).frame(maxWidth: .infinity)
                            .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.rule)).contentShape(Rectangle())
                        }
                    }
                }
                Text(feedbackHelp)
                    .foregroundStyle(Color.muted).lineSpacing(4).fixedSize(horizontal: false, vertical: true)
                Rule()
                Toggle("Show keyboard and finger guide", isOn: $coach.prefs.guide)
                HStack {
                    Toggle("Daily practice reminder", isOn: $coach.prefs.reminder)
                        .onChange(of: coach.prefs.reminder) { _,_ in coach.updateReminder() }
                    Spacer()
                    DatePicker("At", selection: Binding(get: {
                        Calendar.current.date(bySettingHour: coach.prefs.hour, minute: coach.prefs.minute, second: 0, of: Date()) ?? Date()
                    }, set: { date in
                        coach.prefs.hour = Calendar.current.component(.hour, from: date)
                        coach.prefs.minute = Calendar.current.component(.minute, from: date)
                        if coach.prefs.reminder { coach.updateReminder() }
                    }), displayedComponents: .hourAndMinute).fixedSize()
                }
                if !coach.reminderError.isEmpty { Text(coach.reminderError).foregroundStyle(.orange) }
            }.toggleStyle(.switch).frame(maxWidth: 800).padding(36).frame(maxWidth: .infinity)
        }
    }
    var feedbackHelp: String {
        if coach.prefs.speaks { return "The farther you miss, the louder the voice. Percentages are relative to your motor level." }
        if coach.prefs.silent { return "The farther you miss, the more pulses you’ll feel." }
        switch coach.prefs.mistake {
        case .buzz: return "The buzz pans toward the correct key. Rising pitch means move up, falling means move down. Deeper, longer buzzes mean a farther reach."
        case .splash: return "A wet splat points toward the correct side of the keyboard."
        case .scream: return "Each mistake plays one of five short screams at random, panned toward the correct key."
        }
    }
}

private struct TrackpadSetup: View {
    @EnvironmentObject var coach: Coach
    @ObservedObject var feedback: Feedback
    var direct: Bool { coach.prefs.directTaps == true }
    var previewTitle: String {
        guard coach.prefs.speaks else { return "Test 3 \(coach.prefs.outputStrength.unit)s" }
        return coach.prefs.shuffleWords == true ? "Play next" : "Play “\(coach.prefs.word.rawValue)”"
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Toggle("Direct taps (experimental)", isOn: Binding(
                    get: { direct }, set: { coach.prefs.directTaps = $0 }))
                Spacer()
                Text(feedback.testMessage).foregroundStyle(Color.bright)
                Button(previewTitle) {
                    feedback.testTrackpad(coach.prefs)
                }
                    .buttonStyle(ActionStyle(primary: true))
            }
            if direct {
                Picker("Strength", selection: Binding(
                    get: { coach.prefs.strength }, set: { coach.prefs.tapStrength = $0 })) {
                    ForEach(TapStrength.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }.pickerStyle(.segmented).frame(maxWidth: 480)
            }
            if coach.prefs.strength == .rumble {
                HStack {
                    Picker("Frequency", selection: Binding(
                        get: { coach.prefs.frequency }, set: { coach.prefs.rumbleHz = $0 })) {
                        ForEach(RumbleFrequency.allCases, id: \.self) { Text($0.label).tag($0) }
                    }.pickerStyle(.segmented).frame(maxWidth: 520)
                    Spacer()
                    if coach.prefs.voiceSelected {
                        Picker("Voice style", selection: Binding(
                            get: { coach.prefs.voice }, set: { coach.prefs.voiceStyle = $0 })) {
                            ForEach(VoiceStyle.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                        }.labelsHidden().pickerStyle(.segmented).fixedSize()
                    } else {
                        Button("Compare frequencies") { feedback.testTrackpad(coach.prefs, compare: true) }
                            .buttonStyle(ActionStyle())
                    }
                }
                if coach.prefs.voiceSelected {
                    HStack {
                        Picker("Word", selection: Binding(
                            get: { coach.prefs.word }, set: { coach.prefs.voiceWord = $0 })) {
                            ForEach(VoiceWord.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                        }.pickerStyle(.segmented).frame(maxWidth: 420)
                            .disabled(coach.prefs.shuffleWords == true)
                        Spacer()
                        Toggle("Shuffle", isOn: Binding(
                            get: { coach.prefs.shuffleWords == true }, set: { coach.prefs.shuffleWords = $0 }))
                    }
                }
                if coach.prefs.outputStrength == .rumble {
                    HStack {
                        Text("Motor level")
                        Slider(value: Binding(get: { coach.prefs.motorLevel },
                                              set: { coach.prefs.rumbleLevel = $0 }), in: 0.1...1, step: 0.05)
                            .frame(width: 230).accessibilityLabel("Trackpad motor level")
                        Text("\(percent(coach.prefs.motorLevel))")
                    }
                }
            }
            if direct && feedback.directFailed {
                Text("Direct taps unavailable. Using standard taps: keep a fingertip on the trackpad.")
                    .foregroundStyle(.orange)
            } else if feedback.rumbleFailed {
                Text("Custom vibration unavailable. Mistakes will use firm taps instead.").foregroundStyle(.orange)
            } else {
                Text(helpText)
                    .foregroundStyle(Color.muted).fixedSize(horizontal: false, vertical: true)
            }
        }.padding(16).background(Color.panel)
    }
    var helpText: String {
        guard direct else {
            return "Keep a fingertip on the trackpad during the test. For hands on the keys, try Direct taps, which uses a private macOS interface."
        }
        if coach.prefs.voiceSelected {
            if coach.prefs.silent { return "Silent mode replaces Voice with distance taps. Turn it off to hear the trackpad speak." }
            if coach.prefs.shuffleWords == true {
                return "Shuffle picks from all three words, including “Fuck”, without repeating the last one. The trackpad is audible even with speakers muted."
            }
            return "The trackpad says “\(coach.prefs.word.rawValue)” on mistakes, even with your Mac’s speakers muted. Use Silent mode for taps only."
        }
        switch coach.prefs.strength {
        case .normal: return "Light to firm taps based on distance. Direct taps use a private macOS interface and work without trackpad contact."
        case .firm: return "Every tap uses the firm preset. Try Burst if the taps are hard to feel through the keys."
        case .burst: return "Three quick impacts per burst. Test with your hands on the home row. Vibration through the keys varies by Mac."
        case .rumble: return "Rest your fingers on F and J. Compare plays two pulses at each frequency. Select the one you feel best. The motor may hum."
        }
    }
}
