import SwiftUI
import UIKit

/// A destination without a local photograph gets its own abstract, repeatable print.
struct JournalCover: View {
    let seed: String

    private var edition: Int {
        seed.utf8.reduce(0) { ($0 &* 31 &+ Int($1)) & 0x7fff }
    }

    var body: some View {
        if let print = AtlasPrint.forDestination(seed) {
            AtlasArtwork(print: print)
        } else {
            landscape
        }
    }

    private var landscape: some View {
        let palettes: [[Color]] = [
            [Color(red: 0.26, green: 0.63, blue: 0.84), Color(red: 1, green: 0.87, blue: 0.56)],
            [Color(red: 0.15, green: 0.44, blue: 0.72), Color(red: 0.79, green: 0.91, blue: 0.95)],
            [Stitch.signal, Color(red: 0.95, green: 0.78, blue: 0.64)],
            [Color(red: 0.13, green: 0.47, blue: 0.5), Color(red: 0.94, green: 0.89, blue: 0.75)]
        ]
        let inks = palettes[edition % palettes.count]
        let phase = Double(edition % 10) * 0.48
        return Canvas { context, size in
            let w = size.width, h = size.height
            let sky = Path(CGRect(origin: .zero, size: size))
            context.fill(sky, with: .linearGradient(Gradient(colors: inks), startPoint: .zero, endPoint: CGPoint(x: 0, y: h * 0.72)))
            let r = min(w, h) * 0.14
            let center = CGPoint(x: w * (0.62 + 0.16 * sin(phase)), y: h * 0.39)
            context.fill(Path(ellipseIn: CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2)), with: .color(Color(red: 1, green: 0.92, blue: 0.75)))
            for layer in 0..<5 {
                var ridge = Path()
                ridge.move(to: CGPoint(x: 0, y: h))
                for x in stride(from: 0.0, through: 1.01, by: 0.01) {
                    let t = Double(layer)
                    let slope = sin(5 * x + phase + t * 1.65) * 0.102 + sin(12 * x - phase + t) * 0.037
                    let y = 0.47 + t * 0.09 + slope + sin(x * 37 + t) * 0.008
                    ridge.addLine(to: CGPoint(x: x * w, y: y * h))
                }
                ridge.addLine(to: CGPoint(x: w, y: h))
                ridge.closeSubpath()
                context.fill(ridge, with: .color(Stitch.scrim.opacity(0.20 + Double(layer) * 0.104)))
            }
        }
        .accessibilityHidden(true)
    }
}

struct JournalEyebrow: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View {
        Text(text.uppercased())
            .font(Stitch.Face.caption.weight(.semibold))
            .tracking(1.45)
            .accessibilityLabel(text)
    }
}

struct JournalPress: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.86 : 1)
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.975 : 1)
            .animation(reduceMotion ? nil : Stitch.Motion.press, value: configuration.isPressed)
    }
}

enum AtlasPrint: String, CaseIterable {
    case coast = "AtlasCoast"
    case prague = "AtlasPrague"

    var caption: String { self == .coast ? "Amalfiküste" : "Prag" }

    static func forDestination(_ name: String) -> Self? {
        let words = name.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "de_DE"))
            .split(whereSeparator: { !$0.isLetter })
        if words.contains(where: { ["prag", "praha", "prague"].contains($0) }) { return .prague }
        if words.contains(where: { ["amalfi", "amalfikuste", "amalfitana"].contains($0) }) { return .coast }
        return nil
    }
}

struct AtlasArtwork: View {
    let print: AtlasPrint
    var body: some View {
        Color.clear.overlay {
            Image(print.rawValue).resizable().scaledToFill()
        }
        .clipped()
        .accessibilityHidden(true)
    }
}

/// A handbill with a perforated edge, drawn at the actual width of the sheet.
struct TicketEdge: Shape {
    func path(in rect: CGRect) -> Path {
        let count = max(1, Int(rect.width / 12))
        let step = rect.width / CGFloat(count)
        var path = Path()
        path.move(to: .zero)
        for i in 0..<count {
            let x = CGFloat(i) * step
            path.addLine(to: CGPoint(x: x + step * 0.25, y: 0))
            path.addArc(center: CGPoint(x: x + step / 2, y: 0), radius: step / 4,
                        startAngle: .degrees(180), endAngle: .zero, clockwise: true)
        }
        path.addLine(to: CGPoint(x: rect.maxX, y: 0))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addLine(to: CGPoint(x: 0, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

private struct AtlasLeaf: View {
    let print: AtlasPrint
    var body: some View {
        AtlasArtwork(print: print)
            .overlay(alignment: .topLeading) {
                GeometryReader { proxy in
                    let size = min(96, proxy.size.width * 0.198)
                    VStack(alignment: .leading, spacing: 0) {
                        Text("Album").font(.system(size: size, weight: .black, design: .serif))
                            .italic().tracking(-size * 0.024)
                        HStack(spacing: 7) {
                            Image(systemName: "location.north.fill").rotationEffect(.degrees(38))
                            Text(print.caption.uppercased()).tracking(1.7)
                        }
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .padding(.leading, 6)
                    }
                    .foregroundStyle(Stitch.midnight)
                    .padding(.leading, 19).padding(.top, max(59, proxy.size.height * 0.125))
                }
            }
            .ignoresSafeArea()
    }
}

/// UIKit's page turn follows the finger and can be reversed before the page lands.
private struct AtlasBook: UIViewControllerRepresentable {
    @Binding var page: Int
    var simple: Bool

    final class Coordinator: NSObject, UIPageViewControllerDataSource, UIPageViewControllerDelegate {
        var parent: AtlasBook
        var turning = false
        let leaves = AtlasPrint.allCases.map { UIHostingController(rootView: AtlasLeaf(print: $0)) }
        init(_ parent: AtlasBook) { self.parent = parent }

        func pageViewController(_ controller: UIPageViewController, viewControllerBefore current: UIViewController) -> UIViewController? {
            current === leaves.last ? leaves.first : nil
        }
        func pageViewController(_ controller: UIPageViewController, viewControllerAfter current: UIViewController) -> UIViewController? {
            current === leaves.first ? leaves.last : nil
        }
        func pageViewController(_ controller: UIPageViewController, willTransitionTo pendingViewControllers: [UIViewController]) {
            turning = true
        }
        func pageViewController(_ controller: UIPageViewController, didFinishAnimating finished: Bool,
                                previousViewControllers: [UIViewController], transitionCompleted completed: Bool) {
            turning = false
            if completed, let index = leaves.firstIndex(where: { $0 === controller.viewControllers?.first }) {
                parent.page = index
            }
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIViewController(context: Context) -> UIPageViewController {
        let controller = UIPageViewController(transitionStyle: simple ? .scroll : .pageCurl, navigationOrientation: .horizontal)
        let coordinator = context.coordinator
        controller.dataSource = coordinator
        controller.delegate = coordinator
        controller.setViewControllers([coordinator.leaves[page]], direction: .forward, animated: false)
        return controller
    }

    func updateUIViewController(_ controller: UIPageViewController, context: Context) {
        let coordinator = context.coordinator
        coordinator.parent = self
        guard !coordinator.turning, controller.viewControllers?.first !== coordinator.leaves[page] else { return }
        coordinator.turning = true
        controller.setViewControllers([coordinator.leaves[page]], direction: page == 0 ? .reverse : .forward,
                                      animated: !simple) { _ in
            coordinator.turning = false
            if let index = coordinator.leaves.firstIndex(where: { $0 === controller.viewControllers?.first }),
               coordinator.parent.page != index { coordinator.parent.page = index }
        }
    }
}

struct JournalWelcome: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var page = 0

    var body: some View {
        AtlasBook(page: $page, simple: reduceMotion)
            .id(reduceMotion)
            .accessibilityHidden(true)
            .overlay(alignment: .bottomTrailing) {
                Button { page = 1 - page } label: {
                    HStack(spacing: 10) {
                        if page == 1 { Image(systemName: "arrow.left") }
                        Text(page == 0 ? "01 / 02" : "02 / 02").font(.system(size: 12, weight: .bold, design: .monospaced))
                        if page == 0 { Image(systemName: "arrow.right") }
                    }
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(.white).padding(.horizontal, 15).frame(height: 44)
                    .background(Stitch.midnight.opacity(0.82), in: Capsule())
                }
                .buttonStyle(JournalPress())
                .accessibilityLabel("Album, \(AtlasPrint.allCases[page].caption), Motiv wechseln")
                .padding(.trailing, 20).padding(.bottom, 28)
            }
            .sensoryFeedback(.selection, trigger: page)
    }
}
