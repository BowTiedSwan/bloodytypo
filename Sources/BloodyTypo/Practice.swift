import SwiftUI
import TypingCore

struct Practice: View {
    @EnvironmentObject var coach: Coach
    var body: some View {
        GeometryReader { geo in
            let width = min(geo.size.width - 84, 1210)
            let height = geo.size.height
            let keyboard = min(width * 0.747, height * 1.22, 900)
            VStack(spacing: 0) {
                Spacer(minLength: 14)
                HStack(alignment: .center) {
                    VStack(alignment: .leading, spacing: 9) {
                        HStack(spacing: 12) {
                            if let lesson = coach.lesson {
                                Stamp("Lesson \(number(lesson.id+1))")
                                let idx = lesson.drills.firstIndex { $0.id == coach.drill.id } ?? 0
                                Text("EXERCISE \(number(idx+1)) / \(number(lesson.drills.count))")
                                    .font(.mono(12, bold: true)).foregroundStyle(Color.muted)
                            } else { Stamp("Free practice") }
                        }
                        Text((coach.lesson?.title ?? coach.drill.title).uppercased())
                            .font(.headline(height < 570 ? 38 : 50)).lineLimit(1).minimumScaleFactor(0.7)
                        Text(coach.lesson?.hint ?? "Use only the keys you’ve learned so far. Keep your eyes up.")
                            .foregroundStyle(Color.muted).font(.mono(14)).fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 20)
                    LiveMetrics()
                }
                Spacer(minLength: 14)
                TypeStrip(width: width)
                Spacer(minLength: 12)
                if coach.prefs.guide {
                    HStack(spacing: 0) {
                        hand(false, width: width)
                        Spacer()
                        KeyboardView(width: keyboard)
                        Spacer()
                        hand(true, width: width)
                    }.frame(height: keyboard/3)
                } else {
                    VStack(spacing: 14) {
                        Image(systemName: "eye.slash").font(.system(size: 28))
                        Text("Guide hidden  ·  ⌘G to show")
                    }.foregroundStyle(Color.muted).frame(height: keyboard/3)
                }
                Spacer(minLength: 8)
                cue.frame(height: 32)
                Spacer(minLength: 10)
            }.frame(width: width, height: height).frame(maxWidth: .infinity)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) { controls }
        .overlay {
            if coach.paused {
                ZStack {
                    Color.ground.opacity(0.96)
                    VStack(spacing: 22) {
                        Text("PAUSED").font(.headline(58))
                        Button("Resume   ↵") { coach.togglePause() }.buttonStyle(ActionStyle(primary: true))
                        Button("Restart exercise") { coach.start(coach.drill) }.foregroundStyle(Color.muted)
                    }
                }
            }
        }
    }

    func hand(_ right: Bool, width: CGFloat) -> some View {
        Hand(right: right, finger: coach.target?.finger ?? -1, shift: coach.needsShift)
            .frame(width: width * 0.104)
    }

    @ViewBuilder var cue: some View {
        if let key = coach.target, let char = coach.session.expected {
            HStack(spacing: 12) {
                if coach.capsLock {
                    Text("Caps Lock is on").foregroundStyle(.orange)
                }
                if let wrong = coach.wrong, let typed = coach.session.wrong {
                    let correction = key.correction(from: wrong)
                    Text("\(name(typed))  →  \(correction.direction)").foregroundStyle(.orange)
                }
                if coach.prefs.guide {
                    Stamp(name(char))
                    Text(key.hand + (coach.needsShift ? key.finger < 5 ? " + right Shift" : " + left Shift" : ""))
                        .font(.mono(15, bold: true))
                }
                if coach.session.attempts == 0 {
                    Text("·  Type to begin").foregroundStyle(Color.muted)
                }
            }.font(.mono(14)).accessibilityElement(children: .combine)
        }
    }

    var controls: some View {
        VStack(spacing: 0) {
            Rule()
            HStack(spacing: 10) {
                LayoutMenu()
                Spacer()
                ToolButton(icon: "arrow.counterclockwise", hint: "Restart (⌘R)") { coach.start(coach.drill) }
                ToolButton(icon: "pause", hint: "Pause (Esc)") { coach.togglePause() }
                Divider().frame(height: 19).padding(.horizontal, 6)
                ToolButton(icon: coach.prefs.guide ? "eye" : "eye.slash", hint: "Toggle guide (⌘G)", active: coach.prefs.guide) { coach.prefs.guide.toggle() }
                ToolButton(icon: coach.prefs.useHaptics ? "waveform" : "waveform.slash", hint: "Toggle haptics", active: coach.prefs.useHaptics) {
                    coach.prefs.haptics.toggle()
                }.disabled(coach.prefs.silent)
                ToolButton(icon: coach.prefs.silent ? "speaker.slash" : "speaker.wave.2",
                           hint: coach.prefs.silent ? "Resume sounds" : "Silent mode · haptics only",
                           active: !coach.prefs.silent) {
                    coach.prefs.silent.toggle()
                }
            }.frame(height: 58).padding(.horizontal, 42)
        }
    }
}

struct LiveMetrics: View {
    @EnvironmentObject var coach: Coach
    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.25)) { _ in
            let session = coach.session
            let elapsed = session.elapsed(coach.now)
            let limit = coach.drill.seconds
            HStack(spacing: 24) {
                Metric(label: "WPM", value: session.cursor < 2 ? "—" : "\(Int(Double(session.cursor)*12/max(elapsed,1)))")
                    .frame(width: 65, alignment: .leading)
                Metric(label: "Accuracy", value: session.attempts == 0 ? "—" : percent(session.accuracy))
                    .frame(width: 82, alignment: .leading)
                Metric(label: limit == nil ? "Time" : "Left", value: clock(limit.map { ceil(Double($0)-elapsed) } ?? elapsed))
            }
        }
        .onReceive(Timer.publish(every: 0.1, on: .main, in: .common).autoconnect()) { _ in
            if coach.drill.seconds != nil && coach.session.finished(coach.now) { coach.finish() }
        }
    }
}

struct TypeStrip: View {
    @EnvironmentObject var coach: Coach
    let width: CGFloat
    var body: some View {
        let session = coach.session
        let letters = session.letters
        let total = letters.count
        let count = min(total, 27)
        let index = session.cursor
        let start = min(total-count, max(0, index - 6))
        let cell = min(width/CGFloat(count), 46)
        VStack(spacing: 0) {
            HStack {
                Text(coach.lesson == nil ? "Free practice" : coach.drill.title)
                    .foregroundStyle(Color.paper)
                Spacer()
                Text(coach.drill.seconds == nil ? "\(index) / \(total)" : "\(index) characters")
                    .foregroundStyle(Color.muted)
            }.font(.mono(13, bold: true))
            GeometryReader { geo in
                Rectangle().fill(Color.rule)
                Rectangle().fill(Color.ink).frame(width: geo.size.width * CGFloat(index) / CGFloat(total))
            }.frame(height: 2).padding(.top, 10)
            HStack(spacing: 0) {
                ForEach(start..<start+count, id: \.self) { i in
                    let c = letters[i]
                    let current = i == index
                    let space = c == " "
                    Text(space ? "␣" : String(c))
                        .font(space ? .system(size: cell*0.55) : .mono(cell*0.93, bold: current))
                        .foregroundStyle(current ? Color.white : i < index ? Color(white: 0.41) : space ? .muted : .paper)
                        .frame(width: cell, height: cell*1.35)
                        .background(current ? (session.wrong == nil ? Color.ink : .orange) : .clear,
                                    in: RoundedRectangle(cornerRadius: 4))
                }
            }.padding(.vertical, 19).frame(maxWidth: .infinity)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Upcoming: " + String(letters.dropFirst(index).prefix(25)))
            Rule()
        }
    }
}

struct Results: View {
    @EnvironmentObject var coach: Coach
    let run: Run
    var body: some View {
        let stats = coach.stats
        VStack(alignment: .leading, spacing: 30) {
            Stamp(coach.drill.title)
            HStack {
                Text(run.errors == 0 ? "CLEAN RUN" : "EXERCISE COMPLETE").font(.headline(52))
                Spacer()
                Text("+\(run.points) XP").font(.headline(38)).foregroundStyle(Color.bright)
            }
            Rule()
            HStack {
                Metric(label: "WPM", value: String(format: "%.1f", run.speed), size: 38)
                Spacer()
                Metric(label: "Accuracy", value: percent(run.accuracy), size: 38)
                Spacer()
                Metric(label: "Errors", value: "\(run.errors)", size: 38)
                Spacer()
                Metric(label: "Time", value: clock(run.duration), size: 38)
            }
            Text("\(coach.prefs.layout.rawValue) average   \(String(format: "%.1f",stats.speed)) WPM   /   \(percent(stats.accuracy)) accuracy   /   \(stats.runs.count) \(stats.runs.count == 1 ? "run" : "runs")")
                .foregroundStyle(Color.muted)
            Rule()
            if let miss = run.missed.max(by: { $0.value < $1.value }), let c = miss.key.first {
                Text("Review \(name(c))  ·  \(coach.board.byLetter[c]?.hand ?? "")  ·  \(miss.value) missed")
            } else { Text("Every key landed on the first try.") }
            HStack(spacing: 12) {
                Button(coach.next == nil ? "View lessons  ↵" : "Next exercise  ↵") { coach.advance() }.buttonStyle(ActionStyle(primary: true))
                Button("Repeat") { coach.start(coach.drill) }.buttonStyle(ActionStyle())
                if let fix = coach.session.repair(prefix: coach.course.prefix) {
                    Button("Practice misses") { coach.start(fix) }.buttonStyle(ActionStyle())
                } else {
                    Button("Personal practice") { coach.custom() }.buttonStyle(ActionStyle())
                }
            }
        }.frame(maxWidth: 770).padding(38).frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
