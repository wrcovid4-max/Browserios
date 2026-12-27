import SwiftUI
import Network

/// How full the Fill logo loading style starts. iOS gives apps no download-speed estimate,
/// so this goes by the kind of connection. Nothing is downloaded to find it out.
enum ConnectionGuess {
    static let monitor: NWPathMonitor = {
        let m = NWPathMonitor()
        m.start(queue: DispatchQueue(label: "hydrogen.connection"))
        return m
    }()
    static var fillStart: Double {
        let p = monitor.currentPath
        guard p.status == .satisfied else { return 0 }
        if p.isConstrained { return 0.25 }                                   // Low Data Mode
        if p.isExpensive { return 0.5 }                                      // mobile data or hotspot
        return 0.75                                                          // Wi-Fi or cable
    }
}

/// Everything below a gently waving surface. `level` is 0...1.
struct LiquidShape: Shape {
    var level: Double
    var phase: Double
    var animatableData: Double { get { level } set { level = newValue } }
    func path(in rect: CGRect) -> Path {
        var p = Path()
        guard level > 0 else { return p }
        let surface = rect.height * CGFloat(1 - level)
        let height = rect.height * 0.025 * CGFloat(min((1 - level) * 4, 1))
        p.move(to: CGPoint(x: 0, y: surface))
        for i in 0...24 {
            let f = Double(i) / 24
            p.addLine(to: CGPoint(x: rect.width * CGFloat(f), y: surface + height * CGFloat(sin(f * 2 * .pi + phase))))
        }
        p.addLine(to: CGPoint(x: rect.width, y: rect.height))
        p.addLine(to: CGPoint(x: 0, y: rect.height))
        p.closeSubpath()
        return p
    }
}

/// The Hydrogen mark (or the chosen app icon), faint when empty, filling from the bottom like a liquid.
struct LogoFill: View {
    var level: Double
    var size: CGFloat
    var useAppIcon = false

    private var imageName: String {
        guard useAppIcon else { return "HydrogenMark" }
        let current = AppIcons.current
        return AppIcons.previewName(AppIcons.every.first { $0.id == current } ?? AppIcons.defaultChoice)
    }

    private var mark: some View {
        Image(imageName).resizable().scaledToFit()
            .frame(width: size, height: size)
            .clipShape(RoundedRectangle(cornerRadius: useAppIcon ? size * 0.23 : 0))
    }

    var body: some View {
        ZStack {
            mark.opacity(0.16)
            TimelineView(.animation) { timeline in
                let phase = timeline.date.timeIntervalSinceReferenceDate * 2 * .pi / 1.1
                mark.mask(LiquidShape(level: level, phase: phase).frame(width: size, height: size))
            }
        }
        .accessibilityElement()
        .accessibilityLabel("Loading")
    }
}
