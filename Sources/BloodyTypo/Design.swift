import SwiftUI
import TypingCore

extension Color {
    static let ground = Color(white: 10/255)
    static let paper = Color(red: 0.94, green: 0.93, blue: 0.91)
    static let ink = Color(red: 220/255, green: 31/255, blue: 58/255)
    static let bright = Color(red: 1, green: 0.26, blue: 0.35)
    static let muted = Color(white: 0.65)
    static let rule = Color(white: 0.18)
    static let panel = Color(white: 0.085)
}

extension Font {
    static func mono(_ size: CGFloat = 14, bold: Bool = false) -> Font {
        .custom(bold ? "OpenMonoKinky-Bold" : "OpenMonoKinky-Regular", fixedSize: size)
    }
    static func headline(_ size: CGFloat) -> Font { .custom("Anton-Regular", fixedSize: size) }
}

func percent(_ n: Double) -> String { "\(Int((n * 100).rounded()))%" }
func clock(_ seconds: Double) -> String { String(format: "%02d:%02d", Int(seconds)/60, Int(seconds)%60) }
func number(_ n: Int) -> String { String(format: "%02d", n) }
func name(_ c: Character) -> String { c == " " ? "Space" : String(c) }

struct Brand: View {
    var body: some View {
        HStack(spacing: 8) {
            Strikes().fill(Color.ink).frame(width: 29, height: 24)
            Text("BLOODY TYPO").font(.headline(27))
        }.foregroundStyle(Color.ink)
    }
}

struct Strikes: Shape {
    func path(in r: CGRect) -> Path {
        var path = Path()
        for i in 0..<3 {
            let x = r.width * CGFloat(i) * 0.28
            path.move(to: CGPoint(x: x, y: r.height))
            path.addLine(to: CGPoint(x: x + r.width * 0.24, y: 0))
            path.addLine(to: CGPoint(x: x + r.width * 0.44, y: 0))
            path.addLine(to: CGPoint(x: x + r.width * 0.2, y: r.height))
            path.closeSubpath()
        }
        return path
    }
}

struct Stamp: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View {
        Text(text.uppercased()).font(.mono(12, bold: true)).tracking(0.7)
            .padding(.horizontal, 7).padding(.vertical, 3).foregroundStyle(Color.ground)
            .background(Color.bright, in: RoundedRectangle(cornerRadius: 2))
    }
}

struct Rule: View {
    var body: some View { Rectangle().fill(Color.rule).frame(height: 1) }
}

struct ActionStyle: ButtonStyle {
    var primary = false
    @State private var hovered = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.mono(14, bold: true)).padding(.horizontal, 16).frame(height: 39)
            .foregroundStyle(primary ? Color.ground : Color.paper)
            .background(primary ? Color.bright : hovered ? Color.rule : Color.panel,
                        in: RoundedRectangle(cornerRadius: 5))
            .opacity(configuration.isPressed ? 0.6 : hovered && primary ? 0.84 : 1)
            .onHover { hovered = $0 }
    }
}

struct ToolButton: View {
    let icon, hint: String
    var active = true
    let action: () -> Void
    @State private var hovered = false
    var body: some View {
        Button(action: action) {
            Image(systemName: icon).font(.system(size: 16, weight: .medium)).frame(width: 34, height: 34)
                .foregroundStyle(hovered ? Color.bright : active ? Color.paper : Color.muted)
                .contentShape(Rectangle())
        }.help(hint).accessibilityLabel(hint).onHover { hovered = $0 }
    }
}

struct Metric: View {
    let label, value: String
    var size: CGFloat = 28
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label.uppercased()).font(.mono(11, bold: true)).tracking(1).foregroundStyle(Color.muted)
            Text(value).font(.mono(size, bold: true)).lineLimit(1).minimumScaleFactor(0.7)
        }.fixedSize()
    }
}

struct LayoutMenu: View {
    @EnvironmentObject var coach: Coach
    var body: some View {
        Menu {
            Picker("Keyboard", selection: Binding(get: { coach.prefs.layout }, set: coach.changeLayout)) {
                ForEach(Layout.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "keyboard")
                Text(coach.prefs.layout.rawValue.uppercased()).font(.mono(13, bold: true))
                Image(systemName: "chevron.down").font(.system(size: 10))
            }
        }.menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
        .help("Switch physical layout and resume its course")
    }
}
