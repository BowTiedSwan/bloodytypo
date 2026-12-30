import SwiftUI
import TypingCore

struct KeyboardView: View {
    @EnvironmentObject var coach: Coach
    let width: CGFloat
    var unit: CGFloat { width / 15 }
    var body: some View {
        let target = coach.target
        let shifted = coach.needsShift
        let wrong = coach.wrong
        ZStack(alignment: .topLeading) {
            ForEach(coach.board.keys) { key in
                let legend = shifted ? String(key.shifted) : key.name
                cap(key.base == " " ? "space" : legend, key.x, key.row, key.code == 42 ? 1.5 : key.width,
                    hot: target == key, miss: wrong == key && wrong != target, bump: key.bump)
            }
            cap("delete", 13, 0, 2)
            cap("tab", 0, 1, 1.5)
            cap("caps", 0, 2, 1.75, miss: coach.capsLock)
            cap("return", 12.75, 2, 2.25)
            cap("⇧ shift", 0, 3, 2.25, hot: shifted && (target?.finger ?? 0) > 4)
            cap("shift ⇧", 12.25, 3, 2.75, hot: shifted && (target?.finger ?? 0) < 5)
            cap("fn", 0, 4, 1)
            cap("⌥", 1, 4, 1.25)
            cap("⌘", 2.25, 4, 1.5)
            cap("⌘", 10, 4, 1.5)
            cap("⌥", 11.5, 4, 1.25)
            cap("◀  ▲  ▶", 12.75, 4, 2.25)
        }.frame(width: width, height: unit * 5, alignment: .topLeading)
        .overlay {
            if coach.prefs.splashes {
                Splashes(unit: unit).allowsHitTesting(false)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Type \(target?.name ?? ""). \(target?.hand ?? "")")
    }

    func cap(_ text: String, _ x: Double, _ row: Int, _ span: Double, hot: Bool = false,
             miss: Bool = false, bump: Bool = false) -> some View {
        let size = unit - 5
        let small = text.count > 1
        let shape = RoundedRectangle(cornerRadius: unit * 0.13, style: .continuous)
        return ZStack {
            shape.fill(hot ? Color.ink : miss ? Color(red: 0.24, green: 0.17, blue: 0.1) : Color(white: bump ? 0.21 : 0.135))
            shape.strokeBorder(hot ? Color.bright : miss ? .orange : Color(white: bump ? 0.42 : 0.23), lineWidth: 1)
            Text(text).font(.mono(unit * (small ? 0.226 : 0.332), bold: hot || bump))
                .foregroundStyle(hot ? .white : miss ? .orange : small ? Color.muted : Color.paper)
            if bump {
                Capsule().fill(hot ? Color.white : Color.bright).frame(width: unit * 0.26, height: 2.6)
                    .offset(y: size * 0.31)
            }
        }.frame(width: span * unit - 5, height: size - 2)
        .background(shape.fill(hot ? Color.ink.opacity(0.55) : Color(white: 0.08)).offset(y: 2.5))
        .shadow(color: hot ? Color.ink.opacity(0.35) : .clear, radius: 11)
        .offset(x: x * unit + 2.5, y: CGFloat(row) * unit + 2.5)
    }
}

private struct Splashes: View {
    struct Drop: Identifiable {
        let id = UUID()
        let key: Key
        let start = Date()
        let rotation = Double.random(in: 0...6.28)
    }

    @EnvironmentObject var coach: Coach
    @Environment(\.accessibilityReduceMotion) var reduceMotion
    @State private var drops = [Drop]()
    let unit: CGFloat

    var body: some View {
        TimelineView(.animation(minimumInterval: 1/60, paused: drops.isEmpty)) { clock in
            Canvas { context, _ in
                for drop in drops {
                    let t = min(1, max(0, clock.date.timeIntervalSince(drop.start) / 0.53))
                    guard t < 1 else { continue }
                    var c = context
                    c.opacity = min(1, (1-t)*2.5)
                    c.translateBy(x: drop.key.center * unit, y: (CGFloat(drop.key.row)+0.5)*unit)
                    c.scaleBy(x: unit, y: unit)
                    let spread = reduceMotion ? 0.54 : 1 - pow(1-t, 5)
                    let radius = 0.27 * min(1, spread * 2.8)
                    var stain = Path()
                    for j in 0..<90 {
                        let a = Double(j) * 2 * .pi / 90
                        let r = radius * (1 + 0.17 * sin(5*a) + 0.24 * sin(9*a + drop.rotation))
                        let point = CGPoint(x: r * cos(a), y: r * sin(a))
                        if j == 0 { stain.move(to: point) } else { stain.addLine(to: point) }
                    }
                    stain.closeSubpath()
                    c.fill(stain, with: .color(Color(red: 0.71, green: 0.015, blue: 0.075)))
                    for j in 0..<12 {
                        let angle = Double(j) * 2 * .pi / 12 + drop.rotation
                        let distance = (0.46 + 0.32 * abs(sin(Double(j)*7))) * spread
                        let r = (0.026 + 0.017 * Double(j % 3)) * (1 - 0.5*t)
                        var particle = c
                        particle.translateBy(x: distance*cos(angle),
                                             y: distance*sin(angle) + (reduceMotion ? 0 : 0.32*t*t))
                        particle.rotate(by: .radians(angle))
                        let rect = CGRect(x: -r*1.6, y: -r, width: r*3.2, height: r*2)
                        particle.fill(Path(ellipseIn: rect), with: .color(j % 2 == 0 ? .ink : .bright))
                    }
                }
            }
        }
        .onChange(of: coach.session.errors) { old, new in
            guard new > old, let key = coach.wrong else { drops = []; return }
            drops = Array(drops.suffix(4)) + [Drop(key: key)]
        }
        .task(id: drops.last?.id) {
            guard !drops.isEmpty else { return }
            do { try await Task.sleep(for: .milliseconds(550)) } catch { return }
            drops.removeAll()
        }
    }
}

// Dorsal view. The right hand uses the same geometry reflected around its wrist.
struct Hand: View {
    let right: Bool
    let finger: Int
    let shift: Bool
    var body: some View {
        Canvas { ctx, size in
            ctx.scaleBy(x: size.width/120, y: size.height/160)
            let tone = Color(white: 0.45)
            let fill = Color(white: 0.105)
            var palm = Path()
            palm.move(to: CGPoint(x: 8, y: 74))
            palm.addLine(to: CGPoint(x: 89, y: 64))
            palm.addQuadCurve(to: CGPoint(x: 94,y: 98), control: CGPoint(x: 89,y: 86))
            palm.addLine(to: CGPoint(x: 103, y: 112))
            palm.addQuadCurve(to: CGPoint(x: 77,y: 152), control: CGPoint(x: 90,y: 139))
            palm.addLine(to: CGPoint(x: 31, y: 152))
            palm.addCurve(to: CGPoint(x: 8, y: 74), control1: CGPoint(x: 13,y: 119), control2: CGPoint(x: 11,y: 118))
            ctx.fill(palm, with: .color(fill))
            ctx.stroke(palm, with: .color(tone), lineWidth: 1.4)
            for i in 0...4 {
                let index = right ? 9-i : i
                let active = finger == index || (finger == 4 && i == 4) || (shift && i == 0 && (finger < 5) == right)
                var c = ctx
                let length: CGFloat = [48,65,75,67,48][i]
                let width: CGFloat = [15,17,18,18,20][i]
                c.translateBy(x: [16,36,57,79,93][i], y: [86,80,78,82,117][i])
                c.rotate(by: .degrees([-9,-4,0,5,28][i]))
                let rect = CGRect(x: -width/2, y: -length, width: width, height: length+6)
                let digit = Path(roundedRect: rect, cornerRadius: width/2)
                c.fill(digit, with: .color(active ? .ink : fill))
                if active {
                    c.stroke(digit, with: .color(.bright), lineWidth: 1.4)
                } else {
                    var contour = Path()
                    contour.move(to: CGPoint(x: -width/2, y: i == 4 ? -8 : -6))
                    contour.addArc(center: CGPoint(x: 0, y: -length+width/2), radius: width/2,
                                   startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false)
                    contour.addLine(to: CGPoint(x: width/2, y: i == 4 ? 1 : -5))
                    c.stroke(contour, with: .color(tone), lineWidth: 1.4)
                }
                let tip = CGRect(x: -4, y: -length + 5, width: 8, height: 10)
                let nail = Path(roundedRect: tip, cornerRadius: 4)
                if active { c.fill(nail, with: .color(.paper)) }
                else { c.stroke(nail, with: .color(tone.opacity(0.7)), lineWidth: 1) }
                for d in [0.35,0.61] {
                    c.fill(Path(CGRect(x: -4, y: -length*d, width: 8, height: 1)),
                           with: .color(active ? .white.opacity(0.6) : tone.opacity(0.5)))
                }
            }
        }.aspectRatio(0.75, contentMode: .fit).scaleEffect(x: right ? -1 : 1)
        .accessibilityHidden(true)
    }
}
