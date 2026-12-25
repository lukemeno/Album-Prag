import SwiftUI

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
    @State private var rows: [String: CGRect] = [:]
    @State private var candidate: String?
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

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            if isOpen {
                ViewThatFits(in: .vertical) {
                    column
                    ScrollView { column }.defaultScrollAnchor(.bottom).scrollIndicators(.hidden)
                }
                .frame(width: max(200, knob.maxX - Stitch.Space.page), height: max(200, knob.minY - 72), alignment: .bottomTrailing)
                .offset(y: -(TageslichtMetrics.plus + Stitch.Space.s))
                .transition(reduceMotion ? .opacity : .scale(scale: 0.9, anchor: .bottomTrailing).combined(with: .opacity))
            }
            trigger
        }
        .frame(width: TageslichtMetrics.plus, height: TageslichtMetrics.plus, alignment: .bottomTrailing)
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { knob = $0 }
        .sensoryFeedback(.selection, trigger: candidate) { _, value in value != nil }
        .sensoryFeedback(.impact(weight: .light), trigger: isOpen)
        .onChange(of: tracking) { _, active in if !active { candidate = nil } }
        .onChange(of: isOpen) { _, open in
            if !open { candidate = nil }
            onOpenStateChanged(open)
            focus = open ? Self.items.last?.id : "native-fab"
        }
        .onDisappear {
            guard isOpen else { return }
            isOpen = false
            onOpenStateChanged(false)
        }
    }

    private var trigger: some View {
        Button { withAnimation(motion) { isOpen.toggle() } } label: {
            PlusKreis().rotationEffect(.degrees(isOpen ? 45 : 0))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isOpen ? "Aktionen schließen" : "Aktionen öffnen")
        .accessibilityIdentifier("native-fab")
        .accessibilityFocused($focus, equals: "native-fab")
        .accessibilityAction(.escape, close)
        .simultaneousGesture(holdAndDrag)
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
                .fixedSize(horizontal: false, vertical: true)
                Image(systemName: item.symbol)
                    .font(.body.weight(.semibold)).dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                    .frame(width: 40, height: 40)
                    .foregroundStyle(ReiseStil.tinte)
                    .background(ReiseStil.auswahl, in: Circle())
            }
            .foregroundStyle(active ? ReiseStil.papier : ReiseStil.tinte)
            .padding(.leading, Stitch.Space.l)
            .padding(.trailing, Stitch.Space.xs)
            .padding(.vertical, item.hint == nil ? 0 : Stitch.Space.s)
            .frame(minHeight: 56)
            .background(active ? ReiseStil.tinte : Stitch.card, in: RoundedRectangle(cornerRadius: 34, style: .continuous))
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
                if !isOpen { withAnimation(motion) { isOpen = true } }
                if let drag { candidate = item(at: drag.location)?.id }
            }
            .onEnded { phase in
                defer { candidate = nil }
                guard case .second(true, let drag?) = phase, isOpen, let item = item(at: drag.location) else { return }
                select(item)
            }
    }

    /// Es zählt die Höhe des Fingers, nicht die Breite der Zeile.
    private func item(at point: CGPoint) -> Item? {
        Self.items.first { item in
            rows[item.id].map { $0.insetBy(dx: -300, dy: -Stitch.Space.xxs).contains(point) } ?? false
        }
    }

    private func select(_ item: Item) {
        guard isOpen else { return }
        close()
        onAction(item.action)
    }

    private func close() { withAnimation(motion) { isOpen = false } }
}
