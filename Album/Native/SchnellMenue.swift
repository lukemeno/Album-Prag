import SwiftUI
import UIKit

enum NativeFABAction {
    case memories
    case camera
    case expenses
    case documents
    case idea
    case assistant(String?)

    static let rainPrompt = "Was können wir heute bei Regen unternehmen?"
}

/// Das Plus auf der Reise: eine Spalte direkt über dem Knopf, die häufigste Aktion am nächsten am Daumen.
/// Tippen öffnet sie. Halten, zu einer Zeile ziehen und loslassen ist die Abkürzung.
struct SchnellMenue: View {
    @Binding var isOpen: Bool
    let onAction: (NativeFABAction) -> Void
    var onOpenStateChanged: (Bool) -> Void = { _ in }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AccessibilityFocusState private var focus: String?
    @State private var knob = CGRect.zero
    @State private var containerFrame = CGRect.zero
    @State private var topSafeArea: CGFloat = 0
    @State private var rows: [String: CGRect] = [:]
    @State private var candidate: String?
    @State private var holdHandledAt: TimeInterval?
    @GestureState private var tracking = false

    private struct Item: Identifiable {
        let id: String
        let title: String
        var hint: String?
        let symbol: String
        let action: NativeFABAction
    }

    /// Von oben nach unten; die Reisehilfe steht mit Abstand über den Dingen, die man anlegt.
    private static let items = [
        Item(id: "native-fan-ai", title: "Reisehilfe fragen", hint: "Regenplan, Fragen, Vorschläge", symbol: "sparkles", action: .assistant(nil)),
        Item(id: "native-fan-doc", title: "Unterlage", symbol: "doc.text", action: .documents),
        Item(id: "native-fan-exp", title: "Ausgabe", symbol: "eurosign", action: .expenses),
        Item(id: "native-fan-camera", title: "Foto", symbol: "camera", action: .camera),
        Item(id: "native-fan-idea", title: "Neue Idee", symbol: "lightbulb", action: .idea)
    ]

    private var motion: Animation? { reduceMotion ? nil : .spring(response: 0.34, dampingFraction: 0.84) }

    private var hasGeometry: Bool { knob.width > 0 && knob.height > 0 }

    private var menuMaxWidth: CGFloat? {
        guard hasGeometry else { return nil }
        return max(220, knob.maxX - Stitch.Space.page)
    }

    private var menuMaxHeight: CGFloat? {
        guard hasGeometry else { return nil }
        return max(200, knob.minY - Stitch.Space.s - topSafeArea - Stitch.Space.xs)
    }

    var body: some View {
        trigger
            .frame(width: TageslichtMetrics.plus, height: TageslichtMetrics.plus)
            .overlay(alignment: .bottomTrailing) {
                if isOpen {
                    menuPanel
                        .offset(y: -(TageslichtMetrics.plus + Stitch.Space.s))
                        .transition(reduceMotion ? .opacity : .scale(scale: 0.9, anchor: .bottomTrailing).combined(with: .opacity))
                }
            }
            .background {
            ContainerMetricsProbe { frame, top in
                containerFrame = frame
                topSafeArea = top
            }
            .frame(width: 0, height: 0)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { knob = $0 }
        .sensoryFeedback(.selection, trigger: candidate) { _, value in value != nil }
        .sensoryFeedback(.impact(weight: .light), trigger: isOpen)
        .onChange(of: tracking) { _, active in if !active { candidate = nil } }
        .onChange(of: isOpen) { _, open in
            if !open {
                candidate = nil
                rows.removeAll()
            }
            onOpenStateChanged(open)
            focus = open ? Self.items.last?.id : "native-fab"
        }
        .onDisappear {
            rows.removeAll()
            candidate = nil
            holdHandledAt = nil
            guard isOpen else { return }
            isOpen = false
            onOpenStateChanged(false)
        }
    }

    private var trigger: some View {
        Button {
            if let holdTime = holdHandledAt, ProcessInfo.processInfo.systemUptime - holdTime < 0.35 {
                holdHandledAt = nil
                return
            }
            holdHandledAt = nil
            withAnimation(motion) { isOpen.toggle() }
        } label: {
            PlusKreis().rotationEffect(.degrees(isOpen ? 45 : 0))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isOpen ? "Aktionen schließen" : "Aktionen öffnen")
        .accessibilityIdentifier("native-fab")
        .accessibilityFocused($focus, equals: "native-fab")
        .accessibilityAction(.escape, close)
        .simultaneousGesture(holdAndDrag)
    }

    private var menuPanel: some View {
        let content = column.fixedSize(horizontal: false, vertical: true)
        return ViewThatFits(in: .vertical) {
            content
            ScrollView { content }
                .defaultScrollAnchor(.bottom)
                .scrollIndicators(.hidden)
                .frame(height: menuMaxHeight)
        }
        // Das Overlay bietet nur die Höhe des Plusknopfs an. Die Spalte
        // braucht den verfügbaren Raum darüber für die Wahl der Scrollansicht.
        .frame(width: menuMaxWidth, height: menuMaxHeight, alignment: .bottomTrailing)
        .fixedSize(horizontal: false, vertical: menuMaxHeight == nil)
    }

    private var column: some View {
        VStack(alignment: .trailing, spacing: Stitch.Space.xs) {
            ForEach(Self.items) { item in
                row(item).padding(.bottom, item.hint == nil ? 0 : Stitch.Space.m)
            }
        }
        // Platz für den Schatten, den die Scrollansicht sonst abschneidet.
        .padding(.leading, Stitch.Space.m)
    }

    private func row(_ item: Item) -> some View {
        let active = candidate == item.id
        return Button { select(item) } label: {
            HStack(spacing: Stitch.Space.s) {
                VStack(alignment: .trailing, spacing: 0) {
                    Text(item.title).schrift(.text.semibold)
                    if let hint = item.hint {
                        Text(hint).schrift(.klein).foregroundStyle(active ? ReiseStil.papier : ReiseStil.sekundaer)
                    }
                }
                .multilineTextAlignment(.trailing)
                .fixedSize(horizontal: true, vertical: true)
                Image(systemName: item.symbol)
                    .font(.body.weight(.semibold)).dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                    .frame(width: 40, height: 40)
                    .foregroundStyle(ReiseStil.tinte)
                    .background(ReiseStil.auswahl, in: Circle())
            }
            .foregroundStyle(active ? ReiseStil.papier : ReiseStil.tinte)
            .padding(.leading, Stitch.Space.l)
            .padding(.trailing, Stitch.Space.xs)
            .padding(.vertical, item.hint == nil ? Stitch.Space.xs : Stitch.Space.s)
            .frame(minHeight: 56)
            .background(active ? ReiseStil.tinte : Stitch.card, in: RoundedRectangle(cornerRadius: Stitch.Radius.floating, style: .continuous))
            .stitchElevation(.floating)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { rows[item.id] = $0 }
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel(item.title)
        .accessibilityHint(item.hint ?? "")
        .accessibilityIdentifier(item.id)
        .accessibilityFocused($focus, equals: item.id)
        .accessibilityAction { select(item) }
        .accessibilityAction(.escape, close)
    }

    private var holdAndDrag: some Gesture {
        LongPressGesture(minimumDuration: 0.35, maximumDistance: 12)
            .sequenced(before: DragGesture(minimumDistance: 0, coordinateSpace: .global))
            .updating($tracking) { _, tracking, _ in tracking = true }
            .onChanged { phase in
                guard case .second(true, let drag) = phase else { return }
                holdHandledAt = ProcessInfo.processInfo.systemUptime
                if !isOpen { withAnimation(motion) { isOpen = true } }
                if let drag { candidate = item(at: drag.location)?.id }
            }
            .onEnded { phase in
                defer { candidate = nil }
                guard case .second(true, let drag?) = phase else { return }
                holdHandledAt = ProcessInfo.processInfo.systemUptime
                guard isOpen, let item = item(at: drag.location) else { return }
                select(item)
            }
    }

    /// Es zählt die Höhe des Fingers, nicht die Breite der Zeile.
    private func item(at point: CGPoint) -> Item? {
        guard hasGeometry else { return nil }
        let minX = containerFrame.width > 0 ? containerFrame.minX : 0
        let maxX = containerFrame.width > 0 ? containerFrame.maxX : knob.maxX + Stitch.Space.page
        guard point.x >= minX, point.x <= maxX else { return nil }
        return Self.items.first { item in
            guard let row = rows[item.id] else { return false }
            let hitRect = CGRect(
                x: minX,
                y: row.minY - Stitch.Space.xxs,
                width: max(0, maxX - minX),
                height: row.height + Stitch.Space.xxs * 2
            )
            return hitRect.contains(point)
        }
    }

    private func select(_ item: Item) {
        guard isOpen else { return }
        close()
        onAction(item.action)
    }

    private func close() { withAnimation(motion) { isOpen = false } }
}

private struct ContainerMetricsProbe: UIViewRepresentable {
    let onChange: (CGRect, CGFloat) -> Void

    func makeUIView(context: Context) -> ProbeView {
        let view = ProbeView()
        view.isUserInteractionEnabled = false
        view.backgroundColor = .clear
        view.onChange = onChange
        return view
    }

    func updateUIView(_ view: ProbeView, context: Context) {
        view.onChange = onChange
        view.report()
    }

    final class ProbeView: UIView {
        var onChange: ((CGRect, CGFloat) -> Void)?
        private var lastFrame: CGRect = .zero
        private var lastTop: CGFloat = -1

        override func didMoveToWindow() {
            super.didMoveToWindow()
            report()
        }

        override func layoutSubviews() {
            super.layoutSubviews()
            report()
        }

        override func safeAreaInsetsDidChange() {
            super.safeAreaInsetsDidChange()
            report()
        }

        func report() {
            guard let window else { return }
            let frame = window.bounds
            let top = window.safeAreaInsets.top
            guard frame != lastFrame || top != lastTop else { return }
            lastFrame = frame
            lastTop = top
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                self.onChange?(frame, top)
            }
        }
    }
}
