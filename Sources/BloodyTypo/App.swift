import SwiftUI
import TypingCore

@main
struct BloodyTypoApp: App {
    @StateObject private var coach: Coach
    init() {
        Assets.registerFonts()
        #if DEBUG
        _coach = StateObject(wrappedValue: Coach(preview: CommandLine.arguments.contains("--snapshots")))
        #else
        _coach = StateObject(wrappedValue: Coach())
        #endif
    }

    var body: some Scene {
        Window("Bloody Typo", id: "practice") {
            Root().environmentObject(coach)
                .onAppear {
                    #if DEBUG
                    if CommandLine.arguments.contains("--snapshots") {
                        Task { await snapshots(coach) }
                        return
                    }
                    #endif
                    NSApp.setActivationPolicy(.regular)
                    NSApp.activate(ignoringOtherApps: true)
                    coach.attach()
                    if CommandLine.arguments.contains("--haptic-setup") { coach.navigate(.settings) }
                }
                .onReceive(NotificationCenter.default.publisher(for: NSWindow.didResignKeyNotification)) { _ in
                    if coach.page == .practice { coach.pause() }
                    else { coach.feedback.stop() }
                }
        }.windowStyle(.hiddenTitleBar).defaultSize(width: 1160, height: 805)
        .windowResizability(.contentMinSize)
        .commands {
            CommandGroup(replacing: .appSettings) {
                Button("Settings…") { coach.navigate(.settings) }.keyboardShortcut(",")
            }
            CommandMenu("Practice") {
                Button("Practice") { coach.navigate(.practice) }.keyboardShortcut("1")
                Button("Lessons") { coach.navigate(.lessons) }.keyboardShortcut("2")
                Button("Progress") { coach.navigate(.progress) }.keyboardShortcut("3")
                Divider()
                Button("Restart Exercise") { coach.start(coach.drill) }.keyboardShortcut("r")
                Button("Toggle Guide") { coach.prefs.guide.toggle() }.keyboardShortcut("g")
            }
        }
    }
}

struct Root: View {
    @EnvironmentObject var coach: Coach
    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                HStack(spacing: 17) {
                    Brand()
                    Spacer()
                    HStack(spacing: 7) {
                        Image(systemName: "bolt.fill").foregroundStyle(Color.bright)
                        Text("\(coach.history.points) XP").font(.mono(14, bold: true))
                    }.help("Total across all layouts")
                    ToolButton(icon: coach.page == .settings ? "xmark" : "gearshape", hint: coach.page == .settings ? "Close settings" : "Settings (⌘,)") {
                        coach.navigate(coach.page == .settings ? .practice : .settings)
                    }
                }
                HStack(spacing: 33) {
                    ForEach([Page.practice, .lessons, .progress], id: \.self) { page in
                        Button { coach.navigate(page) } label: {
                            Text(page.rawValue).font(.mono(15, bold: true))
                                .foregroundStyle(page == coach.page ? Color.paper : Color.muted)
                                .frame(height: 62).contentShape(Rectangle())
                                .overlay(alignment: .bottom) {
                                    if page == coach.page { Rectangle().fill(Color.ink).frame(height: 3) }
                                }
                        }
                    }
                }
            }.padding(.horizontal, 42)
            Rule()
            if !coach.storageError.isEmpty { Text(coach.storageError).foregroundStyle(.orange) }
            switch coach.page {
            case .practice:
                if let result = coach.result { Results(run: result) }
                else { Practice() }
            case .lessons: Lessons()
            case .progress: ProgressPage()
            case .settings: SettingsPage()
            }
        }.frame(minWidth: 960, minHeight: 680)
            .font(.mono()).foregroundStyle(Color.paper).tint(.ink)
            .buttonStyle(.plain).preferredColorScheme(.dark)
            .background(Color.ground.ignoresSafeArea())
    }
}
